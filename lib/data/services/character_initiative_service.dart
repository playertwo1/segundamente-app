import 'package:flutter/foundation.dart';
import 'package:memex/data/services/character_initiative_wake_scheduler.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum CharacterInitiativeAttemptOutcome {
  speak,
  silence,
  deferred,
  skipped,
  failed,
}

/// Privacy-safe diagnostic trace for a single initiative wake attempt.
/// Contains no message text, persona name, or personal user identifier.
class CharacterInitiativeAttemptTrace {
  const CharacterInitiativeAttemptTrace({
    required this.attemptId,
    required this.origin,
    required this.scheduledWakeAt,
    required this.executedAt,
    required this.outcome,
    required this.historySaved,
    this.notificationOutcome,
    this.nextWakeAt,
  });

  final String attemptId;
  final String origin;
  final DateTime? scheduledWakeAt;
  final DateTime executedAt;
  final CharacterInitiativeAttemptOutcome outcome;
  final bool historySaved;
  final PersonaNotificationOutcome? notificationOutcome;
  final DateTime? nextWakeAt;
}

class CharacterInitiativeService {
  CharacterInitiativeService._({
    required LocalTaskExecutor taskExecutor,
    required CharacterInitiativeWakeScheduler wakeScheduler,
    required DateTime Function() clock,
  })  : _taskExecutor = taskExecutor,
        _wakeScheduler = wakeScheduler,
        _clock = clock;

  static final CharacterInitiativeService instance =
      CharacterInitiativeService._(
    taskExecutor: LocalTaskExecutor.instance,
    wakeScheduler: WorkmanagerCharacterInitiativeWakeScheduler(),
    clock: DateTime.now,
  );

  @visibleForTesting
  factory CharacterInitiativeService.forTesting({
    required LocalTaskExecutor taskExecutor,
    CharacterInitiativeWakeScheduler? wakeScheduler,
    DateTime Function()? clock,
  }) {
    return CharacterInitiativeService._(
      taskExecutor: taskExecutor,
      wakeScheduler:
          wakeScheduler ?? const NoopCharacterInitiativeWakeScheduler(),
      clock: clock ?? DateTime.now,
    );
  }

  static const taskType = 'character_initiative_task';
  static const taskBizId = 'character_initiative_wake:primary';
  static const _bootstrapReason =
      'Restore your own ongoing rhythm of contact from recent interaction '
      'and memory.';

  static const int _maxTraceHistory = 20;

  final LocalTaskExecutor _taskExecutor;
  final CharacterInitiativeWakeScheduler _wakeScheduler;
  final DateTime Function() _clock;
  final List<CharacterInitiativeAttemptTrace> _attemptTraces = [];
  final _logger = getLogger('CharacterInitiativeService');

  List<CharacterInitiativeAttemptTrace> get recentAttemptTraces =>
      List.unmodifiable(_attemptTraces);

  void recordAttemptTrace(CharacterInitiativeAttemptTrace trace) {
    _attemptTraces.add(trace);
    if (_attemptTraces.length > _maxTraceHistory) {
      _attemptTraces.removeAt(0);
    }
  }

  @visibleForTesting
  void clearAttemptTracesForTesting() {
    _attemptTraces.clear();
  }

  static const _lastThoughtPrefix = 'persona_last_thought_v1_';

  /// When a character last thought about contacting [userId]. Null when it
  /// never did or the preference cannot be read. The background worker writes
  /// it too, from its own isolate.
  Future<DateTime?> lastThoughtAt(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      return DateTime.tryParse(
        prefs.getString('$_lastThoughtPrefix$userId') ?? '',
      );
    } catch (error, stackTrace) {
      _logger.warning('Failed to read the last thought', error, stackTrace);
      return null;
    }
  }

  Future<void> recordThought(String userId, DateTime at) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_lastThoughtPrefix$userId',
        at.toUtc().toIso8601String(),
      );
    } catch (error, stackTrace) {
      _logger.warning('Failed to save the last thought', error, stackTrace);
    }
  }

  /// Restores the primary companion's wake loop after an upgrade or restart.
  /// Existing pending or processing work is left at the time the character
  /// previously chose.
  Future<void> ensureScheduled({required String userId}) async {
    final hasWake = await _taskExecutor.hasActiveTask(
      taskType: taskType,
      bizId: taskBizId,
    );
    if (hasWake) return;

    final now = _clock();
    await _enqueueWake(
      userId: userId,
      wakeAt: now,
      reason: _bootstrapReason,
    );
  }

  Future<void> scheduleNextWake({
    required String userId,
    required DateTime wakeAt,
    required String reason,
  }) async {
    final now = _clock();
    final normalizedReason = reason.trim();
    if (normalizedReason.isEmpty) {
      throw ArgumentError.value(reason, 'reason', 'Must not be empty.');
    }
    await _enqueueWake(
      userId: userId,
      // A short wake can become due while the model is still thinking. In
      // that case the character should wake immediately, not lose the loop.
      wakeAt: wakeAt.isAfter(now) ? wakeAt : now,
      reason: normalizedReason,
    );
  }

  /// Defers the current initiative task without losing its source or pending
  /// thought identity while Conversation owns an unanswered user turn.
  Future<void> scheduleConversationDeferredRetry({
    required String userId,
    required String characterId,
    required Map<String, dynamic> payload,
    required DateTime retryAt,
    required String reason,
  }) async {
    final retryPayload = Map<String, dynamic>.from(payload)
      ..['character_id'] = characterId
      ..['wake_reason'] = reason;
    await _taskExecutor.enqueueOrRescheduleTask(
      userId: userId,
      taskType: taskType,
      payload: retryPayload,
      bizId: taskBizId,
      scheduledAt: retryAt.millisecondsSinceEpoch ~/ 1000,
      maxRetries: 3,
    );
    await _wakeScheduler.schedule(wakeAt: retryAt);
  }

  Future<void> _enqueueWake({
    required String userId,
    required DateTime wakeAt,
    required String reason,
  }) async {
    await _taskExecutor.enqueueOrRescheduleTask(
      userId: userId,
      taskType: taskType,
      payload: {
        'source_event_id': 'character_wake:${wakeAt.microsecondsSinceEpoch}',
        'wake_reason': reason,
        'scheduled_wake_at': wakeAt.toIso8601String(),
      },
      bizId: taskBizId,
      scheduledAt: wakeAt.millisecondsSinceEpoch ~/ 1000,
      maxRetries: 3,
    );
    await _wakeScheduler.schedule(wakeAt: wakeAt);
  }
}
