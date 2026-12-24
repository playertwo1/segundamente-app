import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/persona_outreach_feedback_logger.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef PersonaNotificationSender = Future<PersonaNotificationOutcome>
    Function({
  required String characterId,
  required String characterName,
  required String body,
  int? messageId,
});

typedef InitiativeCharacterNameLoader = Future<String?> Function(
  String userId,
  String characterId,
);

typedef InitiativeMessageLoader = Future<ResolvedInitiativeMessage> Function(
  String userId,
  String characterId,
  String episodeId,
);

class ResolvedInitiativeMessage {
  const ResolvedInitiativeMessage._({
    required this.alreadyRead,
    required this.body,
    this.messageId,
    this.factId,
  });

  const ResolvedInitiativeMessage.alreadyRead()
      : this._(alreadyRead: true, body: '');

  const ResolvedInitiativeMessage.message(
    String body, {
    int? messageId,
    String? factId,
  }) : this._(
          alreadyRead: false,
          body: body,
          messageId: messageId,
          factId: factId,
        );

  final bool alreadyRead;
  final String body;
  final int? messageId;
  final String? factId;
}

/// Minimal persisted marker for a blocked persona initiative notification.
///
/// Intentionally omits message body and persona name so no chat text is stored
/// unencrypted in preferences.
class PendingBlockedInitiativeMarker {
  const PendingBlockedInitiativeMarker({
    required this.characterId,
    required this.episodeId,
    required this.createdAt,
    this.messageId,
  });

  final String characterId;
  final String episodeId;
  final DateTime createdAt;
  final int? messageId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'episodeId': episodeId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        if (messageId != null) 'messageId': messageId,
      };

  static PendingBlockedInitiativeMarker? fromJson(
    String characterId,
    Object? raw,
  ) {
    if (characterId.isEmpty || raw is! Map<String, dynamic>) return null;
    final episodeId = raw['episodeId'];
    final createdAtRaw = raw['createdAt'];
    if (episodeId is! String || episodeId.isEmpty) return null;
    if (createdAtRaw is! String) return null;
    final createdAt = DateTime.tryParse(createdAtRaw);
    if (createdAt == null) return null;
    final rawMessageId = raw['messageId'];
    final messageId = rawMessageId is int
        ? rawMessageId
        : (rawMessageId is num ? rawMessageId.toInt() : null);
    return PendingBlockedInitiativeMarker(
      characterId: characterId,
      episodeId: episodeId,
      createdAt: createdAt.toUtc(),
      messageId: messageId,
    );
  }
}

class InitiativeRecoveryProfileState {
  InitiativeRecoveryProfileState({
    Map<String, PendingBlockedInitiativeMarker>? pending,
    Set<String>? handledEpisodeIds,
  })  : pending = pending ?? <String, PendingBlockedInitiativeMarker>{},
        handledEpisodeIds = handledEpisodeIds ?? <String>{};

  final Map<String, PendingBlockedInitiativeMarker> pending;
  final Set<String> handledEpisodeIds;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pending': pending.map(
          (characterId, marker) => MapEntry(characterId, marker.toJson()),
        ),
        'handledEpisodeIds': handledEpisodeIds.toList(growable: false),
      };

  static InitiativeRecoveryProfileState fromJson(String? raw) {
    if (raw == null || raw.isEmpty) {
      return InitiativeRecoveryProfileState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return InitiativeRecoveryProfileState();
      }
      final pending = <String, PendingBlockedInitiativeMarker>{};
      final rawPending = decoded['pending'];
      if (rawPending is Map<String, dynamic>) {
        for (final entry in rawPending.entries) {
          final marker = PendingBlockedInitiativeMarker.fromJson(
            entry.key,
            entry.value,
          );
          if (marker != null) {
            pending[entry.key] = marker;
          }
        }
      }
      final handled = <String>{};
      final rawHandled = decoded['handledEpisodeIds'];
      if (rawHandled is List) {
        for (final item in rawHandled) {
          if (item is String && item.isNotEmpty) {
            handled.add(item);
          }
        }
      }
      return InitiativeRecoveryProfileState(
        pending: pending,
        handledEpisodeIds: handled,
      );
    } catch (_) {
      return InitiativeRecoveryProfileState();
    }
  }
}

abstract class InitiativeNotificationMarkerStore {
  Future<InitiativeRecoveryProfileState> load(String userId);
  Future<void> save(String userId, InitiativeRecoveryProfileState state);
}

/// SharedPreferences-backed per-profile marker store.
///
/// Reloads before reading so markers written in a WorkManager background isolate
/// are visible to the main isolate and across process restarts.
class SharedPrefsInitiativeNotificationMarkerStore
    implements InitiativeNotificationMarkerStore {
  SharedPrefsInitiativeNotificationMarkerStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  static const String keyPrefix =
      'character_initiative_notification_recovery_v1:';

  final Future<SharedPreferences> Function() _getInstance;

  @override
  Future<InitiativeRecoveryProfileState> load(String userId) async {
    final prefs = await _getInstance();
    await prefs.reload();
    return InitiativeRecoveryProfileState.fromJson(
      prefs.getString('$keyPrefix$userId'),
    );
  }

  @override
  Future<void> save(String userId, InitiativeRecoveryProfileState state) async {
    final prefs = await _getInstance();
    if (state.pending.isEmpty && state.handledEpisodeIds.isEmpty) {
      await prefs.remove('$keyPrefix$userId');
      return;
    }
    await prefs.setString('$keyPrefix$userId', jsonEncode(state.toJson()));
  }
}

/// Recovers blocked persona initiative notifications across isolates/restarts.
///
/// Persists only minimal per-profile markers (`characterId`, `episodeId`,
/// `createdAt`) without message body or persona name, enforces idempotency by
/// `episodeId`, honors account isolation and expiration, and preserves markers
/// when suppressed in foreground so they can be re-evaluated on backgrounding.
class CharacterInitiativeNotificationRecovery {
  CharacterInitiativeNotificationRecovery._({
    PersonaNotificationSender? notify,
    InitiativeNotificationMarkerStore? store,
    InitiativeCharacterNameLoader? characterNameLoader,
    InitiativeMessageLoader? messageLoader,
    PersonaDailyMessageService? dailyMessageService,
    ActiveAssistantService? activeAssistantService,
    String quietHoursTimeZone = todoTimeZone,
    PersonaFeedbackComplianceRecorder? feedbackRecorder,
    PersonaMetricsService? metricsService,
    DateTime Function()? clock,
    Duration maxAge = const Duration(hours: 24),
  })  : _notify = notify ?? PersonaMessageNotifier.instance.notify,
        _store = store ?? SharedPrefsInitiativeNotificationMarkerStore(),
        _characterNameLoader =
            characterNameLoader ?? _defaultCharacterNameLoader,
        _messageLoader = messageLoader ?? _defaultMessageLoader,
        _dailyMessageService =
            dailyMessageService ?? PersonaDailyMessageService.instance,
        _activeAssistantService =
            activeAssistantService ?? ActiveAssistantService.instance,
        _quietHoursTimeZone = quietHoursTimeZone,
        _feedbackRecorder = feedbackRecorder,
        _metricsService = metricsService ?? PersonaMetricsService.instance,
        _clock = clock ?? DateTime.now,
        _maxAge = maxAge;

  static final CharacterInitiativeNotificationRecovery instance =
      CharacterInitiativeNotificationRecovery._();

  @visibleForTesting
  factory CharacterInitiativeNotificationRecovery.forTesting({
    required PersonaNotificationSender notify,
    InitiativeNotificationMarkerStore? store,
    InitiativeCharacterNameLoader? characterNameLoader,
    InitiativeMessageLoader? messageLoader,
    PersonaDailyMessageService? dailyMessageService,
    ActiveAssistantService? activeAssistantService,
    String quietHoursTimeZone = todoTimeZone,
    PersonaFeedbackComplianceRecorder? feedbackRecorder,
    PersonaMetricsService? metricsService,
    DateTime Function()? clock,
    Duration maxAge = const Duration(hours: 24),
  }) {
    return CharacterInitiativeNotificationRecovery._(
      notify: notify,
      store: store,
      characterNameLoader: characterNameLoader,
      messageLoader: messageLoader,
      dailyMessageService: dailyMessageService,
      activeAssistantService: activeAssistantService,
      quietHoursTimeZone: quietHoursTimeZone,
      feedbackRecorder: feedbackRecorder,
      metricsService: metricsService,
      clock: clock,
      maxAge: maxAge,
    );
  }

  static const int _maxTrackedEpisodes = 128;
  static const String _fallbackCharacterName = 'Segunda Mente';
  static const String _fallbackGenericBody = 'You have a new message';
  static final _logger = getLogger('CharacterInitiativeNotificationRecovery');

  final PersonaNotificationSender _notify;
  final InitiativeNotificationMarkerStore _store;
  final InitiativeCharacterNameLoader _characterNameLoader;
  final InitiativeMessageLoader _messageLoader;

  /// The ledger of persona notifications of the day, shared with the daily
  /// message and the initiative handler.
  final PersonaDailyMessageService _dailyMessageService;
  final ActiveAssistantService _activeAssistantService;
  final String _quietHoursTimeZone;
  final PersonaFeedbackComplianceRecorder? _feedbackRecorder;
  final PersonaMetricsService _metricsService;
  final DateTime Function() _clock;
  final Duration _maxAge;
  final Map<String, Future<void>> _userQueues = <String, Future<void>>{};

  Future<void> recordBlocked({
    required String userId,
    required String characterId,
    required String episodeId,
    int? messageId,
  }) {
    if (userId.isEmpty || characterId.isEmpty || episodeId.isEmpty) {
      return Future<void>.value();
    }
    return _enqueue(userId, () async {
      final state = await _store.load(userId);
      if (state.handledEpisodeIds.contains(episodeId)) return;

      state.pending[characterId] = PendingBlockedInitiativeMarker(
        characterId: characterId,
        episodeId: episodeId,
        createdAt: _clock().toUtc(),
        messageId: messageId,
      );
      await _store.save(userId, state);
    });
  }

  Future<void> recoverForUser(
    String userId, {
    PersonaDeliveryContext deliveryContext =
        PersonaDeliveryContext.foregroundReconcile,
  }) {
    if (userId.isEmpty) return Future<void>.value();
    return _enqueue(userId, () async {
      final state = await _store.load(userId);
      if (state.pending.isEmpty) return;

      final nowLocal = _clock();
      final now = nowLocal.toUtc();
      var dirty = false;
      final characterIds = state.pending.keys.toList(growable: false);

      ActiveAssistantSettings? assistantSettings;
      try {
        assistantSettings = await _activeAssistantService.loadSettings();
      } catch (e, st) {
        _logger.warning(
          'Failed to load active assistant settings during initiative '
          'notification recovery',
          e,
          st,
        );
      }
      final isSilenced = assistantSettings != null &&
          assistantSettings.isSilencedAt(
            nowLocal,
            timeZone: _quietHoursTimeZone,
          );

      for (final characterId in characterIds) {
        final marker = state.pending[characterId];
        if (marker == null) continue;

        if (now.difference(marker.createdAt) > _maxAge) {
          state.pending.remove(characterId);
          dirty = true;
          continue;
        }
        if (state.handledEpisodeIds.contains(marker.episodeId)) {
          state.pending.remove(characterId);
          dirty = true;
          continue;
        }

        final resolvedMessage = await _resolveMessageSafely(
          userId,
          characterId,
          marker.episodeId,
        );
        if (resolvedMessage.alreadyRead) {
          state.pending.remove(characterId);
          _markHandled(state.handledEpisodeIds, marker.episodeId);
          dirty = true;
          continue;
        }

        if (isSilenced) {
          final resumeAt = assistantSettings.nextUnsilencedAt(
            nowLocal,
            timeZone: _quietHoursTimeZone,
          );
          final gate = assistantSettings.isTemporarilySilencedAt(nowLocal)
              ? PersonaFeedbackGate.temporarySilence
              : PersonaFeedbackGate.quietHours;
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.characterInitiative,
              gate: gate,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: nowLocal,
              characterId: characterId,
              deferredUntil: resumeAt,
            ),
          );
          _logger.info(
            'Deferring recovered initiative notification for $characterId: '
            'quiet hours or temporary silence is active',
          );
          continue;
        }

        var alreadyNotifiedToday = false;
        try {
          alreadyNotifiedToday = await _dailyMessageService.hasNotifiedToday(
            userId: userId,
            now: nowLocal,
          );
        } catch (e, st) {
          _logger.warning(
            'Failed to check daily persona notification ledger during recovery',
            e,
            st,
          );
        }
        if (alreadyNotifiedToday) {
          _logger.info(
            'Skipping recovered initiative notification for $characterId: '
            'daily persona notification budget already used today',
          );
          continue;
        }

        final characterName = await _resolveCharacterNameSafely(
          userId,
          characterId,
        );

        final outcome = await _notify(
          characterId: characterId,
          characterName: characterName,
          body: resolvedMessage.body,
          messageId: marker.messageId ?? resolvedMessage.messageId,
        );

        switch (outcome) {
          case PersonaNotificationOutcome.posted:
            try {
              await _dailyMessageService.recordInitiativeNotification(
                userId: userId,
                characterId: characterId,
                messageId: marker.messageId ?? resolvedMessage.messageId,
                episodeId: marker.episodeId,
                timestamp: nowLocal,
                factId: resolvedMessage.factId,
                deliveryContext: deliveryContext,
              );
            } catch (e, st) {
              _logger.warning(
                'Failed to record recovered initiative notification in daily '
                'ledger',
                e,
                st,
              );
            }
            state.pending.remove(characterId);
            _markHandled(state.handledEpisodeIds, marker.episodeId);
            dirty = true;
          case PersonaNotificationOutcome.suppressedUnsupportedPlatform:
            state.pending.remove(characterId);
            _markHandled(state.handledEpisodeIds, marker.episodeId);
            dirty = true;
          case PersonaNotificationOutcome.suppressedForeground:
            // Preserve the marker while in foreground so going to background
            // can re-evaluate and post once without discarding.
            break;
          case PersonaNotificationOutcome.failed:
            // Still blocked; keep for a future attempt while within maxAge.
            break;
        }
      }

      if (dirty) {
        await _store.save(userId, state);
      }
    });
  }

  @visibleForTesting
  Future<int> pendingCountForUser(String userId) async {
    if (userId.isEmpty) return 0;
    final state = await _store.load(userId);
    return state.pending.length;
  }

  Future<void> _enqueue(String userId, Future<void> Function() action) {
    final previous = _userQueues[userId] ?? Future<void>.value();
    final next = previous.catchError((_) {}).then((_) => action());
    _userQueues[userId] = next.whenComplete(() {
      if (identical(_userQueues[userId], next)) {
        _userQueues.remove(userId);
      }
    });
    return next;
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
    } catch (e, st) {
      _logger.info(
        'Failed to record initiative recovery feedback compliance metrics',
        e,
        st,
      );
    }
    final recorder = _feedbackRecorder;
    if (recorder != null) {
      try {
        await recorder(event);
      } catch (e, st) {
        _logger.info(
          'Failed to record initiative recovery feedback compliance event',
          e,
          st,
        );
      }
    }
  }

  Future<String> _resolveCharacterNameSafely(
    String userId,
    String characterId,
  ) async {
    try {
      final name = await _characterNameLoader(userId, characterId);
      if (name != null && name.trim().isNotEmpty) {
        return name.trim();
      }
    } catch (e, st) {
      _logger.warning(
        'Failed to resolve character name for $characterId',
        e,
        st,
      );
    }
    return _fallbackCharacterName;
  }

  Future<ResolvedInitiativeMessage> _resolveMessageSafely(
    String userId,
    String characterId,
    String episodeId,
  ) async {
    try {
      final resolved = await _messageLoader(userId, characterId, episodeId);
      if (resolved.alreadyRead || resolved.body.trim().isNotEmpty) {
        return resolved;
      }
    } catch (e, st) {
      _logger.warning(
        'Failed to resolve initiative message for $characterId',
        e,
        st,
      );
    }
    return ResolvedInitiativeMessage.message(_safeGenericBody());
  }

  static Future<String?> _defaultCharacterNameLoader(
    String userId,
    String characterId,
  ) async {
    final character = await CharacterService.instance.getCharacter(
      userId,
      characterId,
      returnPlaceholder: false,
    );
    return character?.name;
  }

  static Future<ResolvedInitiativeMessage> _defaultMessageLoader(
    String userId,
    String characterId,
    String episodeId,
  ) async {
    final messages = await PersonaChatService.instance.getMessages(
      characterId,
      limit: 24,
      userId: userId,
    );
    final matching = messages
        .where(
          (m) => m.isFromCharacter && m.contactEpisodeId == episodeId,
        )
        .toList(growable: false);
    if (matching.isNotEmpty) {
      if (matching.every((m) => m.isRead)) {
        return const ResolvedInitiativeMessage.alreadyRead();
      }
      for (final message in matching) {
        if (!message.isRead && message.content.trim().isNotEmpty) {
          return ResolvedInitiativeMessage.message(
            message.content.trim(),
            messageId: message.id,
            factId: message.factId,
          );
        }
      }
      for (final message in matching) {
        if (message.content.trim().isNotEmpty) {
          return ResolvedInitiativeMessage.message(
            message.content.trim(),
            messageId: message.id,
            factId: message.factId,
          );
        }
      }
    }
    return ResolvedInitiativeMessage.message(_safeGenericBody());
  }

  static String _safeGenericBody() {
    try {
      final localized = UserStorage.l10n.personaDailyNotificationNeutralBody;
      if (localized.trim().isNotEmpty) return localized;
    } catch (_) {
      // UserStorage.l10n may be uninitialized in isolated unit tests.
    }
    return _fallbackGenericBody;
  }

  static void _markHandled(
    Set<String> handledEpisodeIds,
    String episodeId,
  ) {
    handledEpisodeIds.add(episodeId);
    while (handledEpisodeIds.length > _maxTrackedEpisodes) {
      handledEpisodeIds.remove(handledEpisodeIds.first);
    }
  }
}
