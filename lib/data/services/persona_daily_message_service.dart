import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show MethodChannel;
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_daily_diagnostic.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/persona_outreach_feedback_logger.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/agent_definitions.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/persona_daily_context_ranker.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/domain/use_cases/persona_outreach_policy.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

export 'package:memex/data/services/persona_message_notifier.dart'
    show PersonaDailyNotificationBackend;

const personaDailyMessageTask = 'persona_daily_message';
const personaDailyMessageUniqueName = 'persona_daily_message_schedule';
const personaDailyMessagePeriodicTask = 'persona_daily_message_periodic';
const personaDailyMessagePeriodicUniqueName =
    'persona_daily_message_periodic_check';

/// Persistence contract for daily persona message settings and delivery state.
abstract class PersonaDailyPrefsStore {
  Future<PersonaDailyMessageSettings> loadSettings(String userId);
  Future<void> saveSettings(
    String userId,
    PersonaDailyMessageSettings settings,
  );
  Future<PersonaDailyDeliveryRecord?> loadDeliveryRecord(
    String profileDateKey,
  );
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record);
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(String userId);
  Future<bool> wasPermissionAsked();
  Future<void> markPermissionAsked();
  Future<int?> loadLastTimezoneOffsetMinutes(String userId);
  Future<void> saveLastTimezoneOffsetMinutes(String userId, int offsetMinutes);
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(String userId);
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  );
}

/// Persistent background scheduler contract (WorkManager on Android).
abstract class PersonaDailyWorkScheduler {
  Future<void> scheduleNextRun(Duration delay);
  Future<void> cancelScheduledRun();
}

/// Context and optional AI message generator for daily persona outreach.
abstract class PersonaDailyContentGenerator {
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId, {
    Set<String> excludedIds = const {},
  });
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  });
}

/// History writer contract that persists the message before notification.
abstract class PersonaDailyHistoryWriter {
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  });
}

/// Resolves enabled characters for a profile.
abstract class PersonaDailyCharacterResolver {
  Future<List<CharacterModel>> getAllCharacters(String userId);
  Future<CharacterModel?> getCharacter(String userId, String characterId);
  Future<CharacterModel?> getPrimaryCompanion(String userId);
}

/// Orchestrates daily persona messages: settings, scheduling, local-first
/// history persistence, notification reconciliation, and fallback greetings.
class PersonaDailyMessageService {
  PersonaDailyMessageService({
    PersonaDailyPrefsStore? prefsStore,
    PersonaDailyNotificationBackend? notificationBackend,
    PersonaDailyWorkScheduler? workScheduler,
    PersonaDailyContentGenerator? contentGenerator,
    PersonaDailyHistoryWriter? historyWriter,
    PersonaDailyCharacterResolver? characterResolver,
    ActiveAssistantService? activeAssistantService,
    String quietHoursTimeZone = todoTimeZone,
    PersonaFeedbackComplianceRecorder? feedbackRecorder,
    PersonaMetricsService? metricsService,
    PersonaDailyDiagnosticStore? diagnosticStore,
    PersonaDailyRunLockStore? runLockStore,
    DateTime Function()? clock,
    String Function()? languageCodeProvider,
  })  : _prefsStore = prefsStore ?? _SharedPrefsDailyStore(),
        _notificationBackend =
            notificationBackend ?? PersonaMessageNotifier.instance,
        _workScheduler = workScheduler ?? _WorkmanagerPersonaDailyScheduler(),
        _contentGenerator = contentGenerator ??
            _DefaultPersonaDailyContentGenerator(
              prefsStore: prefsStore ?? _SharedPrefsDailyStore(),
              clock: clock ?? DateTime.now,
            ),
        _historyWriter = historyWriter ?? _DefaultPersonaDailyHistoryWriter(),
        _characterResolver =
            characterResolver ?? _DefaultPersonaDailyCharacterResolver(),
        _activeAssistantService =
            activeAssistantService ?? ActiveAssistantService.instance,
        _quietHoursTimeZone = quietHoursTimeZone,
        _feedbackRecorder = feedbackRecorder,
        _metricsService = metricsService ??
            (prefsStore == null
                ? PersonaMetricsService.instance
                : PersonaMetricsService(
                    store: InMemoryPersonaMetricsStore(),
                    clock: clock,
                  )),
        _diagnosticStore = diagnosticStore ??
            (prefsStore == null
                ? SharedPrefsPersonaDailyDiagnosticStore()
                : InMemoryPersonaDailyDiagnosticStore()),
        _runLockStore = runLockStore ??
            (prefsStore == null
                ? SqlitePersonaDailyRunLockStore()
                : InMemoryPersonaDailyRunLockStore()),
        _clock = clock ?? DateTime.now,
        _languageCodeProvider =
            languageCodeProvider ?? (() => UserStorage.l10n.localeName);

  static final PersonaDailyMessageService instance =
      PersonaDailyMessageService();

  static const String channelId = PersonaMessageNotifier.channelId;
  static const int testNotificationId = 2000000007;
  static const Duration _runLockTtl = Duration(minutes: 2);
  static const Duration _runLockRenewInterval = Duration(seconds: 45);

  final PersonaDailyPrefsStore _prefsStore;
  final PersonaDailyNotificationBackend _notificationBackend;
  final PersonaDailyWorkScheduler _workScheduler;
  final PersonaDailyContentGenerator _contentGenerator;
  final PersonaDailyHistoryWriter _historyWriter;
  final PersonaDailyCharacterResolver _characterResolver;
  final ActiveAssistantService _activeAssistantService;
  final String _quietHoursTimeZone;
  final PersonaFeedbackComplianceRecorder? _feedbackRecorder;
  final PersonaMetricsService _metricsService;
  final PersonaDailyDiagnosticStore _diagnosticStore;
  final PersonaDailyRunLockStore _runLockStore;
  final DateTime Function() _clock;
  final String Function() _languageCodeProvider;
  int _diagCounter = 0;
  final _logger = getLogger('PersonaDailyMessageService');
  final Map<String, Future<PersonaDailyRunOutcome>> _inFlightChecks = {};

  @visibleForTesting
  static PersonaDailyPrefsStore createSharedPrefsStore({
    Future<SharedPreferences> Function()? getInstance,
  }) =>
      _SharedPrefsDailyStore(getInstance: getInstance);

  @visibleForTesting
  static PersonaDailyContentGenerator createDefaultContentGenerator({
    PersonaDailyPrefsStore? prefsStore,
    DateTime Function()? clock,
    Future<List<TimelineCardModel>> Function(String userId)? loadCards,
    Future<List<TodoItem>> Function(String userId)? loadTodos,
    Future<String?> Function({required String userId, required String prompt})?
        invokeLlm,
  }) =>
      _DefaultPersonaDailyContentGenerator(
        prefsStore: prefsStore,
        clock: clock,
        loadCards: loadCards,
        loadTodos: loadTodos,
        invokeLlm: invokeLlm,
      );

  static int notificationIdForDateKey(String profileDateKey) {
    return 2000001000 + (profileDateKey.hashCode.abs() % 100000000);
  }

  static bool isDailyMessageTask(String taskName) =>
      taskName == personaDailyMessageTask ||
      taskName == personaDailyMessageUniqueName ||
      taskName == personaDailyMessagePeriodicTask ||
      taskName == personaDailyMessagePeriodicUniqueName;

  /// Background WorkManager entrypoint.
  ///
  /// Returns `false` for retryable initialization or check failures so Android
  /// WorkManager schedules a backoff retry, and `true` for terminal or
  /// non-retryable outcomes (including missing user profile).
  static const _failureRetryDelay = Duration(minutes: 15);
  static const _failureRetryWindow = Duration(hours: 3);

  static Future<bool> runBackgroundTask({
    PersonaDailyMessageService? service,
    Future<void> Function()? initL10n,
    Future<void> Function()? ensureRouterInitialized,
    Future<String?> Function()? getUserId,
  }) async {
    try {
      await (initL10n ?? UserStorage.initL10n)();
      if (ensureRouterInitialized != null) {
        await ensureRouterInitialized();
      } else {
        final router = MemexRouter();
        await router.ensureInitialized();
      }
      final userId = await (getUserId ?? UserStorage.getUserId)();
      if (userId == null || userId.isEmpty) {
        getLogger('PersonaDailyMessageService').warning(
          'Background daily persona message skipped: missing userId, retrying',
        );
        return false;
      }
      final outcome = await (service ?? instance).runScheduledCheck(
        userId: userId,
        deliveryContext: PersonaDeliveryContext.androidBackground,
      );
      return outcome != PersonaDailyRunOutcome.failed;
    } catch (error, stackTrace) {
      getLogger('PersonaDailyMessageService').warning(
        'Background daily persona message failed',
        error,
        stackTrace,
      );
      return false;
    }
  }

  Future<PersonaDailyMessageSettings> loadSettings(String userId) =>
      _prefsStore.loadSettings(userId);

  Future<PersonaDailyDeliveryRecord?> loadTodayRecord(String userId) {
    final pKey = PersonaDailyScheduler.profileDateKey(userId, _clock());
    return _prefsStore.loadDeliveryRecord(pKey);
  }

  /// Returns `true` when any persona outreach (daily message or character
  /// initiative) has already posted a system notification for [userId] on the
  /// local calendar day of [now].
  Future<bool> hasNotifiedToday({
    required String userId,
    DateTime? now,
  }) async {
    final pKey = PersonaDailyScheduler.profileDateKey(userId, now ?? _clock());
    final existing = await _prefsStore.loadDeliveryRecord(pKey);
    return existing?.notificationPosted == true;
  }

  /// Whether a character initiative may still notify today (D-095).
  Future<bool> canNotifyInitiative({
    required String userId,
    required DateTime now,
    int unansweredContacts = 0,
  }) async {
    final record = await _prefsStore.loadDeliveryRecord(
      PersonaDailyScheduler.profileDateKey(userId, now),
    );
    return PersonaOutreachPolicy.canNotify(
      now: now,
      notifiedToday: record?.notifiedAt ?? const [],
      unansweredContacts: unansweredContacts,
    );
  }

  /// The user's open tasks a character may bring up now, best first. Tasks
  /// brought up in the last days, by the daily message or by an initiative,
  /// stay out.
  Future<List<PersonaDailyContextCandidate>> openCommitmentsFor({
    required String userId,
    required List<TodoItem> todos,
    required DateTime now,
    Set<String> excludedIds = const {},
    int limit = 3,
  }) async =>
      PersonaDailyContextRanker.rankCandidates(
        cards: const [],
        todos: todos,
        recentNudges: await _prefsStore.loadRecentNudgedEntries(userId),
        now: now,
        excludedIds: excludedIds,
      ).take(limit).toList();

  /// Remembers that a character already brought up [commitment].
  Future<void> recordCommitmentMentioned({
    required String userId,
    required PersonaDailyContextCandidate commitment,
    required DateTime now,
  }) async =>
      _prefsStore.saveRecentNudgedEntries(
        userId,
        PersonaDailyContextRanker.pruneAndRecordNudge(
          await _prefsStore.loadRecentNudgedEntries(userId),
          factId: commitment.factId,
          updatedAt: commitment.effectiveUpdatedAt,
          nudgedAt: now,
        ),
      );

  /// Records a posted character initiative notification in the shared daily
  /// delivery ledger so subsequent initiative runs and daily message checks on
  /// the same local calendar day do not double-notify, and logs a privacy-safe
  /// delivery metric so downstream taps and replies can attribute to it. A
  /// daily message already delivered keeps its own record.
  Future<void> recordInitiativeNotification({
    required String userId,
    required String characterId,
    int? messageId,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
    PersonaDeliveryContext deliveryContext =
        PersonaDeliveryContext.androidBackground,
  }) async {
    final dateKey = PersonaDailyScheduler.formatLocalDateKey(timestamp);
    final pKey = PersonaDailyScheduler.profileDateKey(userId, timestamp);
    final today = await _prefsStore.loadDeliveryRecord(pKey);
    if (today != null && today.notificationPosted) {
      await _prefsStore.saveDeliveryRecord(
        today.copyWith(
          initiativeNotifiedAt: [...today.notifiedInitiatives, timestamp],
        ),
      );
    } else {
      await _prefsStore.saveDeliveryRecord(
        PersonaDailyDeliveryRecord(
          profileDateKey: pKey,
          userId: userId,
          localDateKey: dateKey,
          characterId: characterId,
          episodeId: episodeId,
          messageId: messageId,
          historySaved: true,
          notificationPosted: true,
          notificationBlocked: false,
          source: PersonaDailyMessageSource.initiative,
          factId: factId,
          timezoneOffsetMinutes: timestamp.timeZoneOffset.inMinutes,
          updatedAt: timestamp,
          initiativeNotifiedAt: [timestamp],
          deliveryContext: deliveryContext,
        ),
      );
    }
    await _metricsService.recordPersonaDelivery(
      userId: userId,
      messageRefId: episodeId,
      characterId: characterId,
      kind: PersonaMessageKind.contextualNudge,
      deliveredOnAndroid: true,
      deliveryContext: deliveryContext,
      notificationBlocked: false,
      localDateKey: dateKey,
      timestamp: timestamp,
    );
  }

  /// Records a blocked character initiative notification attempt in metrics
  /// diagnostics without consuming the daily notification budget, so it stays
  /// visible until reconciled on recovery.
  Future<void> recordBlockedInitiativeNotification({
    required String userId,
    required String characterId,
    required String episodeId,
    required DateTime timestamp,
    PersonaDeliveryContext deliveryContext =
        PersonaDeliveryContext.androidBackground,
  }) async {
    final dateKey = PersonaDailyScheduler.formatLocalDateKey(timestamp);
    await _metricsService.recordPersonaDelivery(
      userId: userId,
      messageRefId: episodeId,
      characterId: characterId,
      kind: PersonaMessageKind.contextualNudge,
      deliveredOnAndroid: false,
      deliveryContext: deliveryContext,
      notificationBlocked: true,
      localDateKey: dateKey,
      timestamp: timestamp,
    );
  }

  Future<PersonaDailyDeliveryRecord?> loadLatestRecord(String userId) =>
      _prefsStore.loadLatestDeliveryRecord(userId);

  /// Returns sanitized diagnostic entries for UI inspection (newest last).
  Future<List<PersonaDailyDiagnosticEntry>> loadDiagnostics(String userId) =>
      _diagnosticStore.loadAll(userId);

  /// Returns the most recent sanitized diagnostic entry, if any.
  Future<PersonaDailyDiagnosticEntry?> loadLatestDiagnostic(
    String userId,
  ) async {
    final all = await _diagnosticStore.loadAll(userId);
    if (all.isEmpty) return null;
    return all.last;
  }

  Future<PersonaDailyNotificationStatus> readNotificationStatus() =>
      _notificationBackend.readStatus();

  Future<bool> wasPermissionAsked() => _prefsStore.wasPermissionAsked();

  /// Requests only standard notification permission (never exact alarms).
  Future<PersonaDailyNotificationStatus> requestNotificationPermission() async {
    await _prefsStore.markPermissionAsked();
    await _notificationBackend.requestPermission();
    return _notificationBackend.readStatus();
  }

  Future<bool?> openAppNotificationSettings() =>
      _notificationBackend.openAppNotificationSettings();

  /// Saves settings and updates the persistent schedule without resetting
  /// today's already-committed delivery key.
  Future<void> updateSettings(
    String userId,
    PersonaDailyMessageSettings settings,
  ) async {
    await _prefsStore.saveSettings(userId, settings);
    final now = _clock();
    await _metricsService.registerFeedbackDirective(
      userId: userId,
      type: FeedbackDirectiveType.preferenceChange,
      scopeKey: _preferenceScopeKey(userId),
      expectedState: _encodeSettingsState(settings),
      timestamp: now,
    );
    if (!settings.enabled) {
      await _workScheduler.cancelScheduledRun();
      return;
    }
    await _prefsStore.saveLastTimezoneOffsetMinutes(
      userId,
      now.timeZoneOffset.inMinutes,
    );
    final pKey = PersonaDailyScheduler.profileDateKey(userId, now);
    final existing = await _prefsStore.loadDeliveryRecord(pKey);
    final delay = PersonaDailyScheduler.nextTriggerDelay(
      now,
      settings.hour,
      settings.minute,
      alreadyHandledToday: existing?.historySaved == true,
    );
    await _workScheduler.scheduleNextRun(delay);
  }

  /// Re-evaluates timezone changes, pending reconciliation, or today's due
  /// delivery when the app opens or resumes. Never backfills past days.
  Future<PersonaDailyRunOutcome> reconcileOnAppOpen({String? userId}) async {
    final resolvedUserId = userId ?? await UserStorage.getUserId();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      return PersonaDailyRunOutcome.disabled;
    }
    return runScheduledCheck(
      userId: resolvedUserId,
      deliveryContext: PersonaDeliveryContext.foregroundReconcile,
    );
  }

  /// Evaluates and executes at most one daily persona message for today's
  /// local calendar date.
  Future<PersonaDailyRunOutcome> runScheduledCheck({
    required String userId,
    PersonaDeliveryContext deliveryContext =
        PersonaDeliveryContext.foregroundDirect,
  }) {
    final existing = _inFlightChecks[userId];
    if (existing != null) {
      return existing;
    }

    late final Future<PersonaDailyRunOutcome> future;
    future = () async {
      try {
        return await _runScheduledCheckInternal(
          userId: userId,
          deliveryContext: deliveryContext,
        );
      } finally {
        if (identical(_inFlightChecks[userId], future)) {
          _inFlightChecks.remove(userId);
        }
      }
    }();
    _inFlightChecks[userId] = future;
    return future;
  }

  Future<PersonaDailyRunOutcome> _runScheduledCheckInternal({
    required String userId,
    required PersonaDeliveryContext deliveryContext,
  }) async {
    PersonaDailyMessageSettings? loadedSettings;
    try {
      final settings = await _prefsStore.loadSettings(userId);
      loadedSettings = settings;
      final now = _clock();
      if (!settings.enabled) {
        await _workScheduler.cancelScheduledRun();
        await _metricsService.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: _preferenceScopeKey(userId),
          type: FeedbackDirectiveType.preferenceChange,
          timestamp: now,
          wasHonored: (directive) =>
              directive.expectedState.startsWith('enabled=false'),
        );
        return PersonaDailyRunOutcome.disabled;
      }

      final character = await _resolveSenderCharacter(userId, settings);
      if (character == null || !character.enabled) {
        await _scheduleTomorrow(now, settings);
        await _recordDiagnostic(
          userId: userId,
          origin: deliveryContext.wireValue,
          scheduledFor: _scheduledTimeForDate(now, settings),
          executedAt: now,
          decision: PersonaDailyRunOutcome.noCharacter.name,
          historySaved: false,
          notificationAttempted: false,
          notificationPosted: false,
        );
        return PersonaDailyRunOutcome.noCharacter;
      }

      final currentOffset = now.timeZoneOffset.inMinutes;
      final previousOffset =
          await _prefsStore.loadLastTimezoneOffsetMinutes(userId);
      if (previousOffset != currentOffset) {
        await _prefsStore.saveLastTimezoneOffsetMinutes(userId, currentOffset);
      }

      final dateKey = PersonaDailyScheduler.formatLocalDateKey(now);
      final pKey = PersonaDailyScheduler.profileDateKey(userId, now);
      final episodeId = PersonaDailyScheduler.episodeId(userId, now);
      final scheduledFor = _scheduledTimeForDate(now, settings);

      final lockOwner =
          'run_${identityHashCode(this)}_${now.microsecondsSinceEpoch}_${_diagCounter++}';
      final acquired = await _runLockStore.tryAcquire(
        pKey,
        lockOwner,
        _clock(),
        _runLockTtl,
      );
      if (!acquired) {
        return await _handleLockNotAcquired(
          userId: userId,
          profileDateKey: pKey,
          deliveryContext: deliveryContext,
          scheduledFor: scheduledFor,
          decision: 'concurrent_skip',
        );
      }

      var leaseLost = false;
      Future<void>? activeRenew;
      final renewTimer = Timer.periodic(_runLockRenewInterval, (_) {
        if (leaseLost || activeRenew != null) return;
        final future = () async {
          try {
            final renewed = await _runLockStore.tryAcquire(
              pKey,
              lockOwner,
              _clock(),
              _runLockTtl,
            );
            if (!renewed) {
              leaseLost = true;
            }
          } catch (error, stackTrace) {
            _logger.warning(
              'Failed to renew daily persona run lock',
              error,
              stackTrace,
            );
          } finally {
            activeRenew = null;
          }
        }();
        activeRenew = future;
      });

      try {
        final existing = await _prefsStore.loadDeliveryRecord(pKey);

        if (existing != null &&
            existing.historySaved &&
            existing.notificationPosted) {
          await _scheduleTomorrow(now, settings);
          await _recordDiagnostic(
            userId: userId,
            origin: deliveryContext.wireValue,
            scheduledFor: scheduledFor,
            executedAt: now,
            decision: PersonaDailyRunOutcome.alreadyDeliveredToday.name,
            historySaved: true,
            notificationAttempted: false,
            notificationPosted: true,
          );
          return PersonaDailyRunOutcome.alreadyDeliveredToday;
        }

        final assistantSettings = await _activeAssistantService.loadSettings();

        if (existing != null &&
            existing.historySaved &&
            !existing.notificationPosted) {
          if (await _deferIfSilenced(
            assistantSettings: assistantSettings,
            userId: userId,
            now: now,
            characterId: existing.characterId,
          )) {
            await _recordDiagnostic(
              userId: userId,
              origin: deliveryContext.wireValue,
              scheduledFor: scheduledFor,
              executedAt: now,
              decision: PersonaDailyRunOutcome.deferredSilenced.name,
              historySaved: true,
              notificationAttempted: false,
              notificationPosted: false,
            );
            return PersonaDailyRunOutcome.deferredSilenced;
          }
          final targetCharacter = await _characterResolver.getCharacter(
                userId,
                existing.characterId,
              ) ??
              character;
          if (!await _confirmLockOwnership(
            pKey: pKey,
            lockOwner: lockOwner,
            leaseLost: leaseLost,
            activeRenew: activeRenew,
            requireUnsavedHistory: false,
          )) {
            return await _handleLockNotAcquired(
              userId: userId,
              profileDateKey: pKey,
              deliveryContext: deliveryContext,
              scheduledFor: scheduledFor,
              decision: 'lease_lost',
            );
          }
          final posted = await _tryPostDailyNotification(
            userId: userId,
            profileDateKey: pKey,
            character: targetCharacter,
            messageId: existing.messageId,
            timestamp: now,
          );
          final reconciledRecord = existing.copyWith(
            notificationPosted: posted,
            notificationBlocked: !posted,
            timezoneOffsetMinutes: currentOffset,
            updatedAt: now,
            deliveryContext: deliveryContext,
          );
          await _prefsStore.saveDeliveryRecord(reconciledRecord);
          await _metricsService.recordPersonaDelivery(
            userId: userId,
            messageRefId: existing.episodeId,
            characterId: targetCharacter.id,
            kind: reconciledRecord.kind,
            deliveredOnAndroid: posted,
            deliveryContext: deliveryContext,
            notificationBlocked: !posted,
            localDateKey: existing.localDateKey,
            timestamp: now,
          );
          await _scheduleTomorrow(now, settings);
          final outcome = posted
              ? PersonaDailyRunOutcome.reconciledNotification
              : PersonaDailyRunOutcome.savedHistoryNotificationBlocked;
          await _recordDiagnostic(
            userId: userId,
            origin: deliveryContext.wireValue,
            scheduledFor: scheduledFor,
            executedAt: now,
            decision: outcome.name,
            historySaved: true,
            notificationAttempted: true,
            notificationPosted: posted,
          );
          return outcome;
        }

        if (!PersonaDailyScheduler.isDueToday(
          now,
          settings.hour,
          settings.minute,
        )) {
          final delay = PersonaDailyScheduler.nextTriggerDelay(
            now,
            settings.hour,
            settings.minute,
            alreadyHandledToday: false,
          );
          await _workScheduler.scheduleNextRun(delay);
          await _recordDiagnostic(
            userId: userId,
            origin: deliveryContext.wireValue,
            scheduledFor: scheduledFor,
            executedAt: now,
            decision: PersonaDailyRunOutcome.beforeScheduledTime.name,
            historySaved: false,
            notificationAttempted: false,
            notificationPosted: false,
          );
          return PersonaDailyRunOutcome.beforeScheduledTime;
        }

        if (await _deferIfSilenced(
          assistantSettings: assistantSettings,
          userId: userId,
          now: now,
          characterId: character.id,
        )) {
          await _recordDiagnostic(
            userId: userId,
            origin: deliveryContext.wireValue,
            scheduledFor: scheduledFor,
            executedAt: now,
            decision: PersonaDailyRunOutcome.deferredSilenced.name,
            historySaved: false,
            notificationAttempted: false,
            notificationPosted: false,
          );
          return PersonaDailyRunOutcome.deferredSilenced;
        }

        final feedback = await _activeAssistantService
            .loadOutreachFeedbackSnapshot(now: now);
        final languageCode = _languageCodeProvider();
        var source = PersonaDailyMessageSource.localFallback;
        String? factId;
        String content;

        final recentNudges = await _prefsStore.loadRecentNudgedEntries(userId);
        final rawCandidate = await _loadCandidateSafely(
          userId,
          characterId: character.id,
          now: now,
          feedback: feedback,
        );
        final candidate = rawCandidate != null &&
                !PersonaDailyContextRanker.isExcludedByCooldown(
                  candidate: rawCandidate,
                  recentNudges: recentNudges,
                  now: now,
                )
            ? rawCandidate
            : null;
        if (candidate != null) {
          final aiText = await _generateWithAiSafely(
            userId: userId,
            character: character,
            candidate: candidate,
            languageCode: languageCode,
          );
          if (aiText != null && aiText.trim().isNotEmpty) {
            content = candidate.hasCardOrigin
                ? _ensureOriginLink(
                    aiText.trim(),
                    factId: candidate.factId,
                    languageCode: languageCode,
                  )
                : aiText.trim();
            factId = candidate.factId;
            source = PersonaDailyMessageSource.contextAi;
          } else {
            content = PersonaDailyScheduler.localFallbackGreeting(
              characterName: character.name,
              languageCode: languageCode,
              date: now,
            );
          }
        } else {
          content = PersonaDailyScheduler.localFallbackGreeting(
            characterName: character.name,
            languageCode: languageCode,
            date: now,
          );
        }

        if (!await _confirmLockOwnership(
          pKey: pKey,
          lockOwner: lockOwner,
          leaseLost: leaseLost,
          activeRenew: activeRenew,
          requireUnsavedHistory: true,
        )) {
          return await _handleLockNotAcquired(
            userId: userId,
            profileDateKey: pKey,
            deliveryContext: deliveryContext,
            scheduledFor: scheduledFor,
            decision: 'lease_lost',
          );
        }

        // 1. Save to persona chat history FIRST with stable episodeId & unread.
        final savedMessageId = await _historyWriter.saveDailyMessage(
          userId: userId,
          characterId: character.id,
          content: content,
          episodeId: episodeId,
          timestamp: now,
          factId: factId,
        );

        final savedRecord = PersonaDailyDeliveryRecord(
          profileDateKey: pKey,
          userId: userId,
          localDateKey: dateKey,
          characterId: character.id,
          episodeId: episodeId,
          messageId: savedMessageId,
          historySaved: true,
          notificationPosted: false,
          notificationBlocked: false,
          source: source,
          factId: factId,
          timezoneOffsetMinutes: currentOffset,
          updatedAt: now,
          deliveryContext: deliveryContext,
        );
        await _prefsStore.saveDeliveryRecord(savedRecord);

        if (source == PersonaDailyMessageSource.contextAi &&
            candidate != null) {
          final updatedNudges = PersonaDailyContextRanker.pruneAndRecordNudge(
            recentNudges,
            factId: candidate.factId,
            updatedAt: candidate.effectiveUpdatedAt,
            nudgedAt: now,
          );
          await _prefsStore.saveRecentNudgedEntries(userId, updatedNudges);
        }

        // 2. Attempt native Android notification on separate persona channel.
        final posted = await _tryPostDailyNotification(
          userId: userId,
          profileDateKey: pKey,
          character: character,
          messageId: savedMessageId,
          timestamp: now,
        );
        final finalRecord = savedRecord.copyWith(
          notificationPosted: posted,
          notificationBlocked: !posted,
          updatedAt: now,
        );
        await _prefsStore.saveDeliveryRecord(finalRecord);

        await _metricsService.recordPersonaDelivery(
          userId: userId,
          messageRefId: episodeId,
          characterId: character.id,
          kind: finalRecord.kind,
          deliveredOnAndroid: posted,
          deliveryContext: deliveryContext,
          notificationBlocked: !posted,
          localDateKey: dateKey,
          timestamp: now,
        );
        await _metricsService.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: _preferenceScopeKey(userId),
          type: FeedbackDirectiveType.preferenceChange,
          timestamp: now,
          wasHonored: (directive) => _didHonorDailyPreference(
            directive: directive,
            settings: settings,
            deliveredCharacterId: character.id,
            deliveredAt: now,
          ),
        );

        await _scheduleTomorrow(now, settings);

        final outcome = !posted
            ? PersonaDailyRunOutcome.savedHistoryNotificationBlocked
            : (source == PersonaDailyMessageSource.contextAi
                ? PersonaDailyRunOutcome.deliveredWithContext
                : PersonaDailyRunOutcome.deliveredWithFallback);
        await _recordDiagnostic(
          userId: userId,
          origin: deliveryContext.wireValue,
          scheduledFor: scheduledFor,
          executedAt: now,
          decision: outcome.name,
          historySaved: true,
          notificationAttempted: true,
          notificationPosted: posted,
        );
        return outcome;
      } finally {
        renewTimer.cancel();
        if (activeRenew != null) {
          try {
            await activeRenew;
          } catch (_) {}
        }
        try {
          await _runLockStore.release(pKey, lockOwner);
        } catch (error, stackTrace) {
          _logger.warning(
            'Failed to release daily persona run lock',
            error,
            stackTrace,
          );
        }
      }
    } catch (error, stackTrace) {
      _logger.warning('Daily persona check failed', error, stackTrace);
      final now = _clock();
      await _recordDiagnostic(
        userId: userId,
        origin: deliveryContext.wireValue,
        scheduledFor: loadedSettings != null
            ? _scheduledTimeForDate(now, loadedSettings)
            : null,
        executedAt: now,
        decision: PersonaDailyRunOutcome.failed.name,
        historySaved: false,
        notificationAttempted: false,
        notificationPosted: false,
        errorCategory: error.runtimeType.toString(),
      );
      if (loadedSettings != null && loadedSettings.enabled) {
        try {
          await _scheduleAfterFailure(now, loadedSettings);
        } catch (scheduleError, scheduleStackTrace) {
          _logger.warning(
            'Best-effort schedule after failure failed',
            scheduleError,
            scheduleStackTrace,
          );
        }
      }
      return PersonaDailyRunOutcome.failed;
    }
  }

  Future<bool> _confirmLockOwnership({
    required String pKey,
    required String lockOwner,
    required bool leaseLost,
    required Future<void>? activeRenew,
    required bool requireUnsavedHistory,
  }) async {
    if (leaseLost) return false;
    if (activeRenew != null) {
      try {
        await activeRenew;
      } catch (_) {}
    }
    final renewed = await _runLockStore.tryAcquire(
      pKey,
      lockOwner,
      _clock(),
      _runLockTtl,
    );
    if (!renewed) return false;
    if (requireUnsavedHistory) {
      final latestExisting = await _prefsStore.loadDeliveryRecord(pKey);
      if (latestExisting != null && latestExisting.historySaved) {
        return false;
      }
    }
    return true;
  }

  Future<PersonaDailyRunOutcome> _handleLockNotAcquired({
    required String userId,
    required String profileDateKey,
    required PersonaDeliveryContext deliveryContext,
    required DateTime scheduledFor,
    required String decision,
  }) async {
    final now = _clock();
    final concurrentExisting =
        await _prefsStore.loadDeliveryRecord(profileDateKey);
    await _recordDiagnostic(
      userId: userId,
      origin: deliveryContext.wireValue,
      scheduledFor: scheduledFor,
      executedAt: now,
      decision: decision,
      historySaved: concurrentExisting?.historySaved ?? false,
      notificationAttempted: false,
      notificationPosted: concurrentExisting?.notificationPosted ?? false,
    );
    if (concurrentExisting != null && concurrentExisting.historySaved) {
      return concurrentExisting.notificationPosted
          ? PersonaDailyRunOutcome.alreadyDeliveredToday
          : PersonaDailyRunOutcome.savedHistoryNotificationBlocked;
    }
    return PersonaDailyRunOutcome.alreadyDeliveredToday;
  }

  /// Publishes a synthetic test notification on the persona channel without
  /// touching chat history or consuming today's daily message slot.
  Future<bool> sendTestNotification({
    required String userId,
    CharacterModel? character,
  }) async {
    final status = await _notificationBackend.readStatus();
    if (!status.canPost) {
      return false;
    }
    final settings = await _prefsStore.loadSettings(userId);
    final resolved =
        character ?? await _resolveSenderCharacter(userId, settings);
    if (resolved == null) return false;

    final l10n = UserStorage.l10n;
    return _notificationBackend.showDailyNotification(
      id: testNotificationId,
      characterId: resolved.id,
      characterName: resolved.name,
      avatarPath: resolved.avatar,
      title: resolved.name,
      neutralBody: l10n.personaDailyNotificationNeutralBody,
      payload: 'persona:${resolved.id}',
      channelName: l10n.personaMessagesChannelName,
      timestamp: _clock(),
    );
  }

  Future<CharacterModel?> _resolveSenderCharacter(
    String userId,
    PersonaDailyMessageSettings settings,
  ) async {
    final selectedId = settings.characterId;
    if (selectedId != null && selectedId.isNotEmpty) {
      final selected =
          await _characterResolver.getCharacter(userId, selectedId);
      if (selected != null && selected.enabled) return selected;
    }
    final primary = await _characterResolver.getPrimaryCompanion(userId);
    if (primary != null && primary.enabled) return primary;
    final all = await _characterResolver.getAllCharacters(userId);
    for (final item in all) {
      if (item.enabled) return item;
    }
    return null;
  }

  Future<bool> _deferIfSilenced({
    required ActiveAssistantSettings assistantSettings,
    required String userId,
    required DateTime now,
    required String characterId,
  }) async {
    if (!assistantSettings.isSilencedAt(now, timeZone: _quietHoursTimeZone)) {
      return false;
    }
    final resumeAt = assistantSettings.nextUnsilencedAt(
      now,
      timeZone: _quietHoursTimeZone,
    );
    if (resumeAt == null) return false;
    final delta = resumeAt.difference(now);
    final delay = delta < PersonaDailyScheduler.minimumWorkDelay
        ? PersonaDailyScheduler.minimumWorkDelay
        : delta;
    await _workScheduler.scheduleNextRun(delay);
    final gate = assistantSettings.isTemporarilySilencedAt(now)
        ? PersonaFeedbackGate.temporarySilence
        : PersonaFeedbackGate.quietHours;
    await _recordFeedbackSafely(
      userId: userId,
      event: PersonaFeedbackComplianceEvent(
        channel: PersonaOutreachChannel.dailyMessage,
        gate: gate,
        status: PersonaFeedbackComplianceStatus.respected,
        timestamp: now,
        characterId: characterId,
        deferredUntil: resumeAt,
      ),
    );
    return true;
  }

  Future<void> _recordFeedbackSafely({
    required String userId,
    required PersonaFeedbackComplianceEvent event,
  }) async {
    try {
      await _metricsService.recordOutreachFeedbackCompliance(
        userId: userId,
        event: event,
      );
    } catch (error, stackTrace) {
      _logger.info(
        'Failed to record persona feedback compliance metrics',
        error,
        stackTrace,
      );
    }
    final recorder = _feedbackRecorder;
    if (recorder != null) {
      try {
        await recorder(event);
      } catch (error, stackTrace) {
        _logger.info(
          'Failed to record persona feedback compliance event',
          error,
          stackTrace,
        );
      }
    }
  }

  Future<PersonaDailyContextCandidate?> _loadCandidateSafely(
    String userId, {
    required String characterId,
    required DateTime now,
    required PersonaOutreachFeedbackSnapshot feedback,
  }) async {
    try {
      final excludedIds = feedback.excludedIds;
      final candidate = await _contentGenerator.loadEligibleContext(
        userId,
        excludedIds: excludedIds,
      );
      if (candidate != null) {
        final excludedKey =
            candidate.taskId != null && feedback.isExcludedId(candidate.taskId!)
                ? candidate.taskId!
                : (feedback.isExcludedId(candidate.factId)
                    ? candidate.factId
                    : null);
        if (excludedKey != null) {
          final gate = feedback.gateForExcludedId(excludedKey) ??
              PersonaFeedbackGate.snoozedTask;
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.dailyMessage,
              gate: gate,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: now,
              characterId: characterId,
              targetId: excludedKey,
            ),
          );
          return null;
        }
      }
      if (!feedback.isEmpty) {
        if (feedback.activeSnoozedTaskIds.isNotEmpty) {
          final sortedSnoozed = feedback.activeSnoozedTaskIds.toList()..sort();
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.dailyMessage,
              gate: PersonaFeedbackGate.snoozedTask,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: now,
              characterId: characterId,
              targetId: sortedSnoozed.first,
            ),
          );
        }
        if (feedback.recentDismissedSuggestions.isNotEmpty) {
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.dailyMessage,
              gate: PersonaFeedbackGate.dismissedSuggestion,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: now,
              characterId: characterId,
              targetId: feedback.recentDismissedSuggestions.first.suggestionId,
            ),
          );
        }
      }
      return candidate;
    } catch (error, stackTrace) {
      _logger.info(
        'Eligible context load failed, using fallback',
        error,
        stackTrace,
      );
      return null;
    }
  }

  Future<String?> _generateWithAiSafely({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async {
    try {
      return await _contentGenerator.generateFromContext(
        userId: userId,
        character: character,
        candidate: candidate,
        languageCode: languageCode,
      );
    } catch (error, stackTrace) {
      _logger.info(
          'AI daily generation failed, using fallback', error, stackTrace);
      return null;
    }
  }

  String _ensureOriginLink(
    String text, {
    required String factId,
    required String languageCode,
  }) {
    final target = 'memex://card/$factId';
    if (text.contains(target)) return text;
    final label = languageCode.toLowerCase().startsWith('pt')
        ? 'Ver origem'
        : 'View source';
    return '$text\n\n[$label]($target)';
  }

  Future<bool> _tryPostDailyNotification({
    required String userId,
    required String profileDateKey,
    required CharacterModel character,
    required int? messageId,
    required DateTime timestamp,
  }) async {
    final status = await _notificationBackend.readStatus();
    if (!status.canPost) {
      return false;
    }
    final l10n = UserStorage.l10n;
    final payload = PersonaMessageNotifier.buildPayload(
      characterId: character.id,
      messageId: messageId,
    );
    return _notificationBackend.showDailyNotification(
      id: notificationIdForDateKey(profileDateKey),
      characterId: character.id,
      characterName: character.name,
      avatarPath: character.avatar,
      title: character.name,
      neutralBody: l10n.personaDailyNotificationNeutralBody,
      payload: payload,
      channelName: l10n.personaMessagesChannelName,
      timestamp: timestamp,
      userId: userId,
      messageId: messageId,
    );
  }

  DateTime _scheduledTimeForDate(
    DateTime now,
    PersonaDailyMessageSettings settings,
  ) {
    return DateTime(
        now.year, now.month, now.day, settings.hour, settings.minute);
  }

  Future<void> _recordDiagnostic({
    required String userId,
    required String origin,
    required DateTime? scheduledFor,
    required DateTime executedAt,
    required String decision,
    required bool historySaved,
    required bool notificationAttempted,
    required bool notificationPosted,
    String? errorCategory,
  }) async {
    try {
      final entry = PersonaDailyDiagnosticEntry(
        attemptId:
            'diag_${executedAt.microsecondsSinceEpoch}_${_diagCounter++}',
        origin: origin,
        scheduledFor: scheduledFor,
        executedAt: executedAt,
        decision: decision,
        historySaved: historySaved,
        notificationAttempted: notificationAttempted,
        notificationPosted: notificationPosted,
        errorCategory: errorCategory,
      );
      await _diagnosticStore.append(userId, entry);
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to append sanitized daily diagnostic',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _scheduleTomorrow(
    DateTime now,
    PersonaDailyMessageSettings settings,
  ) async {
    final delay = PersonaDailyScheduler.nextTriggerDelay(
      now,
      settings.hour,
      settings.minute,
      alreadyHandledToday: true,
    );
    await _workScheduler.scheduleNextRun(delay);
  }

  /// Retries a failed run today while it is still close to the chosen time;
  /// later than that, waits for tomorrow.
  Future<void> _scheduleAfterFailure(
    DateTime now,
    PersonaDailyMessageSettings settings,
  ) async {
    final late = now.difference(_scheduledTimeForDate(now, settings));
    if (late.isNegative) {
      await _workScheduler.scheduleNextRun(
        PersonaDailyScheduler.nextTriggerDelay(
          now,
          settings.hour,
          settings.minute,
          alreadyHandledToday: false,
        ),
      );
    } else if (late < _failureRetryWindow) {
      await _workScheduler.scheduleNextRun(_failureRetryDelay);
    } else {
      await _scheduleTomorrow(now, settings);
    }
  }

  static String _preferenceScopeKey(String userId) => 'daily_persona:$userId';

  static String _encodeSettingsState(PersonaDailyMessageSettings settings) {
    final charHash = settings.characterId == null
        ? ''
        : opaqueMetricHash(settings.characterId!);
    return 'enabled=${settings.enabled}|char=$charHash|'
        'time=${settings.hour}:${settings.minute}';
  }

  static bool _didHonorDailyPreference({
    required FeedbackDirectiveRecord directive,
    required PersonaDailyMessageSettings settings,
    required String deliveredCharacterId,
    required DateTime deliveredAt,
  }) {
    if (!settings.enabled) return false;
    final parts = <String, String>{};
    for (final segment in directive.expectedState.split('|')) {
      final idx = segment.indexOf('=');
      if (idx > 0) {
        parts[segment.substring(0, idx)] = segment.substring(idx + 1);
      }
    }
    if (parts['enabled'] == 'false') return false;
    final expectedCharHash = parts['char'] ?? '';
    if (expectedCharHash.isNotEmpty &&
        opaqueMetricHash(deliveredCharacterId) != expectedCharHash) {
      return false;
    }
    final expectedTime = parts['time']?.split(':');
    if (expectedTime != null && expectedTime.length == 2) {
      final hour = int.tryParse(expectedTime[0]);
      final minute = int.tryParse(expectedTime[1]);
      if (hour != null &&
          minute != null &&
          !PersonaDailyScheduler.isDueToday(deliveredAt, hour, minute)) {
        return false;
      }
    }
    return true;
  }
}

class _SharedPrefsDailyStore implements PersonaDailyPrefsStore {
  _SharedPrefsDailyStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _getInstance;

  static const _settingsPrefix = 'persona_daily_settings_v1_';
  static const _recordPrefix = 'persona_daily_record_v1_';
  static const _latestPrefix = 'persona_daily_latest_v1_';
  static const _askedKey = 'persona_daily_permission_asked_v1';
  static const _tzOffsetPrefix = 'persona_daily_tz_offset_v1_';
  static const _recentNudgesPrefix = 'persona_daily_recent_nudges_v1_';

  Future<SharedPreferences> _getReloadedPrefs() async {
    final prefs = await _getInstance();
    await prefs.reload();
    return prefs;
  }

  @override
  Future<PersonaDailyMessageSettings> loadSettings(String userId) async {
    final prefs = await _getReloadedPrefs();
    final raw = prefs.getString('$_settingsPrefix$userId');
    if (raw == null || raw.isEmpty) {
      return const PersonaDailyMessageSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PersonaDailyMessageSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return PersonaDailyMessageSettings.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const PersonaDailyMessageSettings();
  }

  @override
  Future<void> saveSettings(
    String userId,
    PersonaDailyMessageSettings settings,
  ) async {
    final prefs = await _getInstance();
    await prefs.setString(
      '$_settingsPrefix$userId',
      jsonEncode(settings.toJson()),
    );
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadDeliveryRecord(
    String profileDateKey,
  ) async {
    final prefs = await _getReloadedPrefs();
    final raw = prefs.getString('$_recordPrefix$profileDateKey');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return PersonaDailyDeliveryRecord.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record) async {
    final prefs = await _getInstance();
    final encoded = jsonEncode(record.toJson());
    await prefs.setString('$_recordPrefix${record.profileDateKey}', encoded);
    await prefs.setString('$_latestPrefix${record.userId}', encoded);
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(
    String userId,
  ) async {
    final prefs = await _getReloadedPrefs();
    final raw = prefs.getString('$_latestPrefix$userId');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return PersonaDailyDeliveryRecord.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<bool> wasPermissionAsked() async {
    final prefs = await _getReloadedPrefs();
    return prefs.getBool(_askedKey) ?? false;
  }

  @override
  Future<void> markPermissionAsked() async {
    final prefs = await _getInstance();
    await prefs.setBool(_askedKey, true);
  }

  @override
  Future<int?> loadLastTimezoneOffsetMinutes(String userId) async {
    final prefs = await _getReloadedPrefs();
    return prefs.getInt('$_tzOffsetPrefix$userId');
  }

  @override
  Future<void> saveLastTimezoneOffsetMinutes(
    String userId,
    int offsetMinutes,
  ) async {
    final prefs = await _getInstance();
    await prefs.setInt('$_tzOffsetPrefix$userId', offsetMinutes);
  }

  @override
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(
    String userId,
  ) async {
    final prefs = await _getReloadedPrefs();
    final raw = prefs.getString('$_recentNudgesPrefix$userId');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final entries = <PersonaDailyNudgedEntry>[];
        for (final item in decoded) {
          if (item is Map) {
            final parsed = PersonaDailyNudgedEntry.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (parsed.factId.isNotEmpty) {
              entries.add(parsed);
            }
          }
        }
        return List.unmodifiable(entries);
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  ) async {
    final prefs = await _getInstance();
    await prefs.setString(
      '$_recentNudgesPrefix$userId',
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }
}

/// The Android alarm that wakes the daily message on time. WorkManager alone is
/// held back while the app goes unused; its delayed job stays as a backup.
class PersonaDailyAlarm {
  const PersonaDailyAlarm();

  static const channel = MethodChannel(
    'com.memexlab.memex/persona_daily_alarm',
  );

  Future<void> schedule(DateTime at) =>
      _invoke('schedule', at.millisecondsSinceEpoch);

  Future<void> cancel() => _invoke('cancel');

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } catch (e, st) {
      getLogger('PersonaDailyAlarm').warning('$method failed', e, st);
    }
  }
}

class _WorkmanagerPersonaDailyScheduler implements PersonaDailyWorkScheduler {
  static const _alarm = PersonaDailyAlarm();

  @override
  Future<void> scheduleNextRun(Duration delay) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final effectiveDelay = delay < PersonaDailyScheduler.minimumWorkDelay
        ? PersonaDailyScheduler.minimumWorkDelay
        : delay;
    await Workmanager().registerOneOffTask(
      personaDailyMessageUniqueName,
      personaDailyMessageTask,
      initialDelay: effectiveDelay,
      existingWorkPolicy: ExistingWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
    if (Platform.isAndroid) {
      await _alarm.schedule(DateTime.now().add(effectiveDelay));
    }
  }

  @override
  Future<void> cancelScheduledRun() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    if (Platform.isAndroid) await _alarm.cancel();
    await Workmanager().cancelByUniqueName(personaDailyMessageUniqueName);
  }
}

class _DefaultPersonaDailyContentGenerator
    implements PersonaDailyContentGenerator {
  _DefaultPersonaDailyContentGenerator({
    PersonaDailyPrefsStore? prefsStore,
    DateTime Function()? clock,
    Future<List<TimelineCardModel>> Function(String userId)? loadCards,
    Future<List<TodoItem>> Function(String userId)? loadTodos,
    Future<String?> Function({required String userId, required String prompt})?
        invokeLlm,
  })  : _prefsStore = prefsStore,
        _clock = clock ?? DateTime.now,
        _loadCards = loadCards,
        _loadTodos = loadTodos,
        _invokeLlm = invokeLlm;

  final PersonaDailyPrefsStore? _prefsStore;
  final DateTime Function() _clock;
  final Future<List<TimelineCardModel>> Function(String userId)? _loadCards;
  final Future<List<TodoItem>> Function(String userId)? _loadTodos;
  final Future<String?> Function({
    required String userId,
    required String prompt,
  })? _invokeLlm;

  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId, {
    Set<String> excludedIds = const {},
  }) async {
    final now = _clock();
    final recentNudges = _prefsStore != null
        ? await _prefsStore.loadRecentNudgedEntries(userId)
        : const <PersonaDailyNudgedEntry>[];

    final List<TimelineCardModel> cards;
    final List<TodoItem> todos;
    if (_loadCards != null || _loadTodos != null) {
      cards = _loadCards != null
          ? await _loadCards(userId)
          : const <TimelineCardModel>[];
      todos =
          _loadTodos != null ? await _loadTodos(userId) : const <TodoItem>[];
    } else {
      final router = MemexRouter();
      await router.ensureInitialized();
      final cardResult = await router.fetchTimelineCards(page: 1, limit: 25);
      cards = cardResult.when(
        onOk: (items) => items,
        onError: (_, __) => const <TimelineCardModel>[],
      );
      final todoResult = await router.loadTodos();
      todos = todoResult.when(
        onOk: (items) => items,
        onError: (_, __) => const <TodoItem>[],
      );
    }

    return PersonaDailyContextRanker.selectBestCandidate(
      cards: cards,
      todos: todos,
      recentNudges: recentNudges,
      now: now,
      excludedIds: excludedIds,
    );
  }

  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async {
    final prompt = PersonaDailyContextRanker.buildContextPrompt(
      character: character,
      candidate: candidate,
      languageCode: languageCode,
      now: _clock(),
    );

    if (_invokeLlm != null) {
      final text = (await _invokeLlm(userId: userId, prompt: prompt))?.trim();
      if (text == null || text.isEmpty) return null;
      return text;
    }

    final resources = await UserStorage.getAgentLLMResources(
      AgentDefinitions.characterAgent,
      defaultClientKey: LLMConfig.defaultClientKey,
    );
    final response = await resources.client.generate(
      [
        UserMessage([TextPart(prompt)]),
      ],
      modelConfig: resources.modelConfig,
    ).timeout(const Duration(seconds: 20));
    final text = response.textOutput?.trim();
    if (text == null || text.isEmpty) return null;
    return text;
  }
}

class _DefaultPersonaDailyHistoryWriter implements PersonaDailyHistoryWriter {
  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async {
    final messageId = await PersonaChatService.instance.addCharacterMessage(
      characterId,
      content,
      factId: factId,
      isRead: false,
      timestamp: timestamp,
      origin: PersonaChatMessageOrigin.initiative,
      contactEpisodeId: episodeId,
      userId: userId,
    );
    EventBusService.instance.emitEvent(
      PersonaChatMessageAddedMessage(
        characterId: characterId,
      ),
    );
    EventBusService.instance.emitEvent(
      PersonaChatUnreadChangedMessage(characterId: characterId),
    );
    return messageId;
  }
}

class _DefaultPersonaDailyCharacterResolver
    implements PersonaDailyCharacterResolver {
  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) =>
      CharacterService.instance.getAllCharacters(userId);

  @override
  Future<CharacterModel?> getCharacter(String userId, String characterId) =>
      CharacterService.instance.getCharacter(userId, characterId);

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) =>
      CharacterService.instance.getPrimaryCompanion(userId);
}
