import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/re_engagement_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/agent_definitions.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/re_engagement_metrics.dart'
    as re_engagement;
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/persona_daily_context_ranker.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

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

/// Platform notification contract for daily persona messages.
abstract class PersonaDailyNotificationBackend {
  Future<PersonaDailyNotificationStatus> readStatus();
  Future<bool?> requestPermission();
  Future<bool?> openAppNotificationSettings();
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  });
}

/// Persistent background scheduler contract (WorkManager on Android).
abstract class PersonaDailyWorkScheduler {
  Future<void> scheduleNextRun(Duration delay);
  Future<void> cancelScheduledRun();
}

/// Context and optional AI message generator for daily persona outreach.
abstract class PersonaDailyContentGenerator {
  Future<PersonaDailyContextCandidate?> loadEligibleContext(String userId);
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
    PersonaMetricsService? metricsService,
    ReEngagementMetricsService? reEngagementMetricsService,
    DateTime Function()? clock,
    String Function()? languageCodeProvider,
  })  : _prefsStore = prefsStore ?? _SharedPrefsDailyStore(),
        _notificationBackend =
            notificationBackend ?? _PluginPersonaDailyNotificationBackend(),
        _workScheduler = workScheduler ?? _WorkmanagerPersonaDailyScheduler(),
        _contentGenerator = contentGenerator ??
            _DefaultPersonaDailyContentGenerator(
              prefsStore: prefsStore ?? _SharedPrefsDailyStore(),
              clock: clock ?? DateTime.now,
            ),
        _historyWriter = historyWriter ?? _DefaultPersonaDailyHistoryWriter(),
        _characterResolver =
            characterResolver ?? _DefaultPersonaDailyCharacterResolver(),
        _metricsService = metricsService ??
            (prefsStore == null
                ? PersonaMetricsService.instance
                : PersonaMetricsService(
                    store: InMemoryPersonaMetricsStore(),
                    clock: clock,
                  )),
        _reEngagementMetricsService = reEngagementMetricsService,
        _clock = clock ?? DateTime.now,
        _languageCodeProvider =
            languageCodeProvider ?? (() => UserStorage.l10n.localeName);

  static final PersonaDailyMessageService instance =
      PersonaDailyMessageService();

  static const String channelId = 'persona_messages';
  static const int testNotificationId = 2000000007;

  final PersonaDailyPrefsStore _prefsStore;
  final PersonaDailyNotificationBackend _notificationBackend;
  final PersonaDailyWorkScheduler _workScheduler;
  final PersonaDailyContentGenerator _contentGenerator;
  final PersonaDailyHistoryWriter _historyWriter;
  final PersonaDailyCharacterResolver _characterResolver;
  final PersonaMetricsService _metricsService;
  final ReEngagementMetricsService? _reEngagementMetricsService;
  final DateTime Function() _clock;
  final String Function() _languageCodeProvider;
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
      if (userId == null || userId.isEmpty) return true;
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

  Future<PersonaDailyDeliveryRecord?> loadLatestRecord(String userId) =>
      _prefsStore.loadLatestDeliveryRecord(userId);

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
    bool? screenLocked,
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
          screenLocked: screenLocked,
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
    bool? screenLocked,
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
      final existing = await _prefsStore.loadDeliveryRecord(pKey);

      if (existing != null &&
          existing.historySaved &&
          existing.notificationPosted) {
        await _scheduleTomorrow(now, settings);
        return PersonaDailyRunOutcome.alreadyDeliveredToday;
      }

      if (existing != null &&
          existing.historySaved &&
          !existing.notificationPosted) {
        final targetCharacter = await _characterResolver.getCharacter(
              userId,
              existing.characterId,
            ) ??
            character;
        final posted = await _tryPostDailyNotification(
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
        await _recordDeliveryMetricSafely(
          userId: userId,
          source: existing.source,
          outcome: posted
              ? re_engagement.PersonaDeliveryOutcome.reconciled
              : re_engagement.PersonaDeliveryOutcome.historyOnlyBlocked,
          episodeId: existing.episodeId,
          characterId: targetCharacter.id,
          factId: existing.factId,
          screenLocked: screenLocked,
          hasReferenceLink: existing.factId != null,
          timestamp: now,
        );
        return posted
            ? PersonaDailyRunOutcome.reconciledNotification
            : PersonaDailyRunOutcome.savedHistoryNotificationBlocked;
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
        return PersonaDailyRunOutcome.beforeScheduledTime;
      }

      final languageCode = _languageCodeProvider();
      var source = PersonaDailyMessageSource.localFallback;
      String? factId;
      String content;

      final recentNudges = await _prefsStore.loadRecentNudgedEntries(userId);
      final rawCandidate = await _loadCandidateSafely(userId);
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
          );
        }
      } else {
        content = PersonaDailyScheduler.localFallbackGreeting(
          characterName: character.name,
          languageCode: languageCode,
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

      if (source == PersonaDailyMessageSource.contextAi && candidate != null) {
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

      await _recordDeliveryMetricSafely(
        userId: userId,
        source: source,
        outcome: posted
            ? re_engagement.PersonaDeliveryOutcome.delivered
            : re_engagement.PersonaDeliveryOutcome.historyOnlyBlocked,
        episodeId: episodeId,
        characterId: character.id,
        factId: factId,
        screenLocked: screenLocked,
        hasReferenceLink: factId != null,
        timestamp: now,
      );

      if (!posted) {
        return PersonaDailyRunOutcome.savedHistoryNotificationBlocked;
      }
      return source == PersonaDailyMessageSource.contextAi
          ? PersonaDailyRunOutcome.deliveredWithContext
          : PersonaDailyRunOutcome.deliveredWithFallback;
    } catch (error, stackTrace) {
      _logger.warning('Daily persona check failed', error, stackTrace);
      if (loadedSettings != null && loadedSettings.enabled) {
        try {
          await _scheduleTomorrow(_clock(), loadedSettings);
        } catch (scheduleError, scheduleStackTrace) {
          _logger.warning(
            'Best-effort schedule tomorrow fallback failed',
            scheduleError,
            scheduleStackTrace,
          );
        }
      }
      return PersonaDailyRunOutcome.failed;
    }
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

  Future<PersonaDailyContextCandidate?> _loadCandidateSafely(
    String userId,
  ) async {
    try {
      return await _contentGenerator.loadEligibleContext(userId);
    } catch (error, stackTrace) {
      _logger.info(
          'Eligible context load failed, using fallback', error, stackTrace);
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
    final payload = messageId == null
        ? 'persona:${character.id}'
        : 'persona:${character.id}:$messageId';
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
    );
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

  ReEngagementMetricsService? _resolveReEngagementMetricsService() {
    if (_reEngagementMetricsService != null) {
      return _reEngagementMetricsService;
    }
    if (FileSystemService.isInitialized) {
      return FileSystemService.instance.reEngagementMetricsService;
    }
    return null;
  }

  Future<void> _recordDeliveryMetricSafely({
    required String userId,
    required PersonaDailyMessageSource source,
    required re_engagement.PersonaDeliveryOutcome outcome,
    required String episodeId,
    required String characterId,
    required String? factId,
    required bool? screenLocked,
    required bool hasReferenceLink,
    required DateTime timestamp,
  }) async {
    final metrics = _resolveReEngagementMetricsService();
    if (metrics == null) return;
    final kind = source == PersonaDailyMessageSource.contextAi
        ? re_engagement.PersonaMessageKind.contextualNudge
        : re_engagement.PersonaMessageKind.dailyGreeting;
    try {
      await metrics.recordPersonaDelivery(
        userId: userId,
        messageKind: kind,
        outcome: outcome,
        episodeId: episodeId,
        characterId: characterId,
        factId: factId,
        screenLocked: screenLocked,
        hasReferenceLink: hasReferenceLink,
        timestamp: timestamp,
      );
    } catch (error, stackTrace) {
      _logger.warning(
        'Best-effort persona delivery metric failed',
        error,
        stackTrace,
      );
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

class _PluginPersonaDailyNotificationBackend
    implements PersonaDailyNotificationBackend {
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _ensureReady() async {
    if (_ready) return;
    if (!TodoAlarmService.instance.isInitialized) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_todo_notification'),
        ),
      );
    }
    _ready = true;
  }

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async {
    if (!Platform.isAndroid) {
      return const PersonaDailyNotificationStatus(
        notificationsEnabled: false,
        channelEnabled: false,
        isSupported: false,
      );
    }
    await _ensureReady();
    final android = _android;
    if (android == null) {
      return const PersonaDailyNotificationStatus(
        notificationsEnabled: false,
        channelEnabled: false,
        isSupported: false,
      );
    }
    final appEnabled = await android.areNotificationsEnabled() ?? false;
    final channels = await android.getNotificationChannels();
    var channelEnabled = true;
    if (channels != null) {
      for (final channel in channels) {
        if (channel.id == PersonaDailyMessageService.channelId) {
          channelEnabled = channel.importance != Importance.none;
          break;
        }
      }
    }
    return PersonaDailyNotificationStatus(
      notificationsEnabled: appEnabled,
      channelEnabled: channelEnabled,
    );
  }

  @override
  Future<bool?> requestPermission() async {
    if (!Platform.isAndroid) return false;
    await _ensureReady();
    return _android?.requestNotificationsPermission();
  }

  @override
  Future<bool?> openAppNotificationSettings() async {
    if (!Platform.isAndroid) return false;
    await _ensureReady();
    return _android?.openAppNotificationSettings();
  }

  @override
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  }) async {
    if (!Platform.isAndroid) return false;
    await _ensureReady();

    AndroidIcon<Object>? icon;
    if (avatarPath != null &&
        avatarPath.isNotEmpty &&
        File(avatarPath).existsSync()) {
      icon = BitmapFilePathAndroidIcon(avatarPath);
    }

    final person = Person(
      name: characterName,
      key: characterId,
      icon: icon,
    );

    try {
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          PersonaDailyMessageService.channelId,
          channelName,
          importance: Importance.defaultImportance,
          enableVibration: true,
          showBadge: true,
        ),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: neutralBody,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            PersonaDailyMessageService.channelId,
            channelName,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
            visibility: NotificationVisibility.private,
            showWhen: true,
            category: AndroidNotificationCategory.message,
            styleInformation: MessagingStyleInformation(
              person,
              conversationTitle: characterName,
              messages: [
                Message(neutralBody, timestamp, person),
              ],
            ),
          ),
        ),
        payload: payload,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

class _WorkmanagerPersonaDailyScheduler implements PersonaDailyWorkScheduler {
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
  }

  @override
  Future<void> cancelScheduledRun() async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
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
    String userId,
  ) async {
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
