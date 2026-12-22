import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/domain/use_cases/persona_weekly_metrics_aggregator.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted privacy-safe metrics bucket for a single user profile.
class PersonaMetricsSnapshot {
  const PersonaMetricsSnapshot({
    this.deliveries = const [],
    this.interactions = const [],
    this.relevanceSamples = const [],
    this.reminderDeliveries = const [],
    this.reminderOpens = const [],
    this.feedbackDirectives = const [],
    this.feedbackAdaptations = const [],
  });

  final List<PersonaDeliveryMetricRecord> deliveries;
  final List<PersonaInteractionMetricRecord> interactions;
  final List<ContextRelevanceSampleRecord> relevanceSamples;
  final List<ReminderDeliveryMetricRecord> reminderDeliveries;
  final List<ReminderOpenMetricRecord> reminderOpens;
  final List<FeedbackDirectiveRecord> feedbackDirectives;
  final List<FeedbackAdaptationRecord> feedbackAdaptations;

  PersonaMetricsSnapshot copyWith({
    List<PersonaDeliveryMetricRecord>? deliveries,
    List<PersonaInteractionMetricRecord>? interactions,
    List<ContextRelevanceSampleRecord>? relevanceSamples,
    List<ReminderDeliveryMetricRecord>? reminderDeliveries,
    List<ReminderOpenMetricRecord>? reminderOpens,
    List<FeedbackDirectiveRecord>? feedbackDirectives,
    List<FeedbackAdaptationRecord>? feedbackAdaptations,
  }) {
    return PersonaMetricsSnapshot(
      deliveries: deliveries ?? this.deliveries,
      interactions: interactions ?? this.interactions,
      relevanceSamples: relevanceSamples ?? this.relevanceSamples,
      reminderDeliveries: reminderDeliveries ?? this.reminderDeliveries,
      reminderOpens: reminderOpens ?? this.reminderOpens,
      feedbackDirectives: feedbackDirectives ?? this.feedbackDirectives,
      feedbackAdaptations: feedbackAdaptations ?? this.feedbackAdaptations,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'deliveries': [for (final item in deliveries) item.toJson()],
        'interactions': [for (final item in interactions) item.toJson()],
        'relevanceSamples': [
          for (final item in relevanceSamples) item.toJson()
        ],
        'reminderDeliveries': [
          for (final item in reminderDeliveries) item.toJson(),
        ],
        'reminderOpens': [for (final item in reminderOpens) item.toJson()],
        'feedbackDirectives': [
          for (final item in feedbackDirectives) item.toJson(),
        ],
        'feedbackAdaptations': [
          for (final item in feedbackAdaptations) item.toJson(),
        ],
      };

  factory PersonaMetricsSnapshot.fromJson(Map<String, dynamic> json) {
    List<T> decodeList<T>(
      String key,
      T Function(Map<String, dynamic>) parser,
    ) {
      final raw = json[key];
      if (raw is! List) return const [];
      final out = <T>[];
      for (final item in raw) {
        if (item is Map) {
          try {
            out.add(parser(Map<String, dynamic>.from(item)));
          } catch (_) {}
        }
      }
      return out;
    }

    return PersonaMetricsSnapshot(
      deliveries: decodeList(
        'deliveries',
        PersonaDeliveryMetricRecord.fromJson,
      ),
      interactions: decodeList(
        'interactions',
        PersonaInteractionMetricRecord.fromJson,
      ),
      relevanceSamples: decodeList(
        'relevanceSamples',
        ContextRelevanceSampleRecord.fromJson,
      ),
      reminderDeliveries: decodeList(
        'reminderDeliveries',
        ReminderDeliveryMetricRecord.fromJson,
      ),
      reminderOpens: decodeList(
        'reminderOpens',
        ReminderOpenMetricRecord.fromJson,
      ),
      feedbackDirectives: decodeList(
        'feedbackDirectives',
        FeedbackDirectiveRecord.fromJson,
      ),
      feedbackAdaptations: decodeList(
        'feedbackAdaptations',
        FeedbackAdaptationRecord.fromJson,
      ),
    );
  }
}

/// Storage contract for local privacy-safe weekly persona metrics.
abstract class PersonaMetricsStore {
  Future<PersonaMetricsSnapshot> load(String userId);
  Future<void> save(String userId, PersonaMetricsSnapshot snapshot);
}

/// Local-first, privacy-safe instrumentation and weekly baseline service.
///
/// Never stores raw note contents, message bodies, or conversation transcripts.
/// All identifiers are opaque or SHA-256 prefix hashed.
class PersonaMetricsService {
  PersonaMetricsService({
    PersonaMetricsStore? store,
    DateTime Function()? clock,
    Future<String?> Function()? userIdResolver,
  })  : _store = store ?? _SharedPrefsPersonaMetricsStore(),
        _clock = clock ?? DateTime.now,
        _userIdResolver = userIdResolver ?? UserStorage.getUserId;

  @visibleForTesting
  PersonaMetricsService.forTesting({
    PersonaMetricsStore? store,
    DateTime Function()? clock,
    Future<String?> Function()? userIdResolver,
  }) : this(
          store: store ?? InMemoryPersonaMetricsStore(),
          clock: clock,
          userIdResolver: userIdResolver,
        );

  static final PersonaMetricsService instance = PersonaMetricsService();

  static const Duration retentionWindow = Duration(days: 35);
  static const Duration attributionWindow = Duration(hours: 24);
  static const Duration defaultReminderOnTimeWindow = Duration(minutes: 5);

  final PersonaMetricsStore _store;
  final DateTime Function() _clock;
  final Future<String?> Function() _userIdResolver;
  final _logger = getLogger('PersonaMetricsService');
  final Map<String, Future<void>> _pendingMutations = {};

  @visibleForTesting
  static PersonaMetricsStore createSharedPrefsStore({
    Future<SharedPreferences> Function()? getInstance,
  }) =>
      _SharedPrefsPersonaMetricsStore(getInstance: getInstance);

  Future<String?> _resolveUserId(String? userId) async {
    if (userId != null && userId.isNotEmpty) return userId;
    try {
      final resolved = await _userIdResolver();
      if (resolved != null && resolved.isNotEmpty) return resolved;
    } catch (_) {}
    return null;
  }

  Future<void> _mutate(
    String? userId,
    PersonaMetricsSnapshot Function(
      String resolvedUserId,
      PersonaMetricsSnapshot current,
      DateTime now,
    ) transform,
  ) async {
    final resolvedUserId = await _resolveUserId(userId);
    if (resolvedUserId == null) return;

    final previous = _pendingMutations[resolvedUserId] ?? Future<void>.value();
    late final Future<void> currentTask;
    currentTask = previous.catchError((_) {}).then((_) async {
      try {
        final now = _clock();
        final current = await _store.load(resolvedUserId);
        final updated = _prune(
          transform(resolvedUserId, current, now),
          now,
        );
        await _store.save(resolvedUserId, updated);
      } catch (error, stackTrace) {
        _logger.fine('Persona metrics write skipped', error, stackTrace);
      }
    }).whenComplete(() {
      if (identical(_pendingMutations[resolvedUserId], currentTask)) {
        _pendingMutations.remove(resolvedUserId);
      }
    });

    _pendingMutations[resolvedUserId] = currentTask;
    await currentTask;
  }

  /// Records a persona message delivery (contextual nudge or daily greeting).
  Future<void> recordPersonaDelivery({
    String? userId,
    required String messageRefId,
    required String characterId,
    required PersonaMessageKind kind,
    required bool deliveredOnAndroid,
    required PersonaDeliveryContext deliveryContext,
    required bool notificationBlocked,
    String? localDateKey,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final dateKey =
          localDateKey ?? PersonaDailyScheduler.formatLocalDateKey(ts);
      final opaqueRef = opaqueMetricHash(messageRefId);
      final charHash = opaqueMetricHash(characterId);
      final record = PersonaDeliveryMetricRecord(
        messageRefId: opaqueRef,
        userId: resolvedUserId,
        localDateKey: dateKey,
        characterIdHash: charHash,
        kind: kind,
        deliveredOnAndroid: deliveredOnAndroid,
        deliveryContext: deliveryContext,
        notificationBlocked: notificationBlocked,
        timestamp: ts,
      );
      final next = [
        for (final item in current.deliveries)
          if (item.messageRefId != opaqueRef) item,
        record,
      ];
      return current.copyWith(deliveries: next);
    });
  }

  /// Records a notification tap/open only. Explicitly excluded from meaningful
  /// return rate.
  Future<void> recordNotificationOpened({
    String? userId,
    String? messageRefId,
    String? characterId,
    PersonaMessageKind? messageKind,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final matched = _findDeliveryForAttribution(
        current.deliveries,
        messageRefId: messageRefId,
        characterId: characterId,
        now: ts,
      );
      final targetRef = matched?.messageRefId ??
          (messageRefId != null ? opaqueMetricHash(messageRefId) : '');
      if (targetRef.isEmpty) return current;
      final kind =
          messageKind ?? matched?.kind ?? PersonaMessageKind.dailyGreeting;
      final record = PersonaInteractionMetricRecord(
        messageRefId: targetRef,
        userId: resolvedUserId,
        messageKind: kind,
        isNotificationOpenOnly: true,
        returnAction: null,
        timestamp: ts,
      );
      return current.copyWith(
        interactions: [...current.interactions, record],
      );
    });
  }

  /// Records a meaningful downstream user action (reply, revisit note,
  /// develop idea, take next step) attributed to a persona message.
  Future<void> recordMeaningfulReturn({
    String? userId,
    String? messageRefId,
    String? characterId,
    PersonaMessageKind? messageKind,
    required PersonaReturnAction action,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final matched = _findDeliveryForAttribution(
        current.deliveries,
        messageRefId: messageRefId,
        characterId: characterId,
        now: ts,
      );
      final targetRef = matched?.messageRefId ??
          (messageRefId != null ? opaqueMetricHash(messageRefId) : '');
      if (targetRef.isEmpty) return current;
      final kind =
          messageKind ?? matched?.kind ?? PersonaMessageKind.contextualNudge;
      final record = PersonaInteractionMetricRecord(
        messageRefId: targetRef,
        userId: resolvedUserId,
        messageKind: kind,
        isNotificationOpenOnly: false,
        returnAction: action,
        timestamp: ts,
      );
      return current.copyWith(
        interactions: [...current.interactions, record],
      );
    });
  }

  /// Records a lightweight, privacy-safe context relevance sample verdict.
  Future<void> recordContextRelevanceSample({
    String? userId,
    required String messageRefId,
    required PersonaMessageKind messageKind,
    required PersonaContextTargetKind targetKind,
    required bool rightTarget,
    required bool clearWhyNow,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final opaqueRef = opaqueMetricHash(messageRefId);
      if (opaqueRef.isEmpty) return current;
      final sampleId =
          opaqueMetricHash('$opaqueRef:${ts.toUtc().toIso8601String()}');
      final record = ContextRelevanceSampleRecord(
        sampleId: sampleId,
        userId: resolvedUserId,
        messageRefId: opaqueRef,
        messageKind: messageKind,
        targetKind: targetKind,
        rightTarget: rightTarget,
        clearWhyNow: clearWhyNow,
        timestamp: ts,
      );
      final next = [
        for (final item in current.relevanceSamples)
          if (item.messageRefId != opaqueRef) item,
        record,
      ];
      return current.copyWith(relevanceSamples: next);
    });
  }

  /// Returns the set of opaque `messageRefId` hashes that already have a
  /// recorded context relevance sample for the resolved user.
  Future<Set<String>> loadRatedMessageRefHashes({
    String? userId,
  }) async {
    final resolvedUserId = await _resolveUserId(userId);
    if (resolvedUserId == null) return const <String>{};
    final pending = _pendingMutations[resolvedUserId];
    if (pending != null) {
      await pending.catchError((_) {});
    }
    try {
      final snapshot = await _store.load(resolvedUserId);
      return {
        for (final sample in snapshot.relevanceSamples)
          if (sample.messageRefId.isNotEmpty) sample.messageRefId,
      };
    } catch (error, stackTrace) {
      _logger.fine('Persona metrics read skipped', error, stackTrace);
      return const <String>{};
    }
  }

  /// Records a reminder delivery outcome, classifying a repeated delivery for
  /// the same `(taskId, scheduledAt)` occurrence automatically as `duplicate`.
  Future<void> recordReminderDelivery({
    String? userId,
    required String taskId,
    required DateTime scheduledAt,
    required DateTime observedAt,
    ReminderDeliveryStatus? explicitStatus,
    Duration onTimeWindow = defaultReminderOnTimeWindow,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final taskHash = opaqueMetricHash(taskId);
      final occurrenceKey = reminderOccurrenceKey(taskId, scheduledAt);
      final alreadyDelivered = current.reminderDeliveries.any(
        (item) =>
            item.occurrenceKey == occurrenceKey &&
            (item.status == ReminderDeliveryStatus.onTime ||
                item.status == ReminderDeliveryStatus.late),
      );

      final ReminderDeliveryStatus status;
      final int? latenessMs;
      if (explicitStatus != null) {
        status = explicitStatus;
        latenessMs = explicitStatus == ReminderDeliveryStatus.missed
            ? null
            : observedAt.difference(scheduledAt).inMilliseconds;
      } else if (alreadyDelivered) {
        status = ReminderDeliveryStatus.duplicate;
        latenessMs = observedAt.difference(scheduledAt).inMilliseconds;
      } else {
        final delta = observedAt.difference(scheduledAt);
        latenessMs = delta.inMilliseconds;
        status = delta <= onTimeWindow
            ? ReminderDeliveryStatus.onTime
            : ReminderDeliveryStatus.late;
      }

      // Avoid recording duplicate "missed" entries for the same occurrence.
      if (status == ReminderDeliveryStatus.missed &&
          current.reminderDeliveries.any(
            (item) => item.occurrenceKey == occurrenceKey,
          )) {
        return current;
      }

      final record = ReminderDeliveryMetricRecord(
        occurrenceKey: occurrenceKey,
        userId: resolvedUserId,
        taskIdHash: taskHash,
        scheduledAt: scheduledAt,
        observedAt: observedAt,
        status: status,
        latenessMs: latenessMs,
      );
      return current.copyWith(
        reminderDeliveries: [...current.reminderDeliveries, record],
      );
    });
  }

  /// Records the verified target-open outcome when a user taps a reminder.
  Future<void> recordReminderTargetOpen({
    String? userId,
    required String requestedTaskId,
    String? openedTaskId,
    required ReminderTargetOpenOutcome outcome,
    DateTime? scheduledAt,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final requestedHash = opaqueMetricHash(requestedTaskId);
      final openedHash = openedTaskId != null && openedTaskId.trim().isNotEmpty
          ? opaqueMetricHash(openedTaskId)
          : null;
      String? occurrenceKey;
      if (scheduledAt != null) {
        occurrenceKey = reminderOccurrenceKey(requestedTaskId, scheduledAt);
      } else {
        // Correlate with latest delivery record for the same task hash.
        for (var i = current.reminderDeliveries.length - 1; i >= 0; i--) {
          final delivery = current.reminderDeliveries[i];
          if (delivery.taskIdHash == requestedHash) {
            occurrenceKey = delivery.occurrenceKey;
            break;
          }
        }
      }
      final record = ReminderOpenMetricRecord(
        userId: resolvedUserId,
        requestedTaskIdHash: requestedHash,
        openedTaskIdHash: openedHash,
        occurrenceKey: occurrenceKey,
        outcome: outcome,
        timestamp: ts,
      );
      return current.copyWith(
        reminderOpens: [...current.reminderOpens, record],
      );
    });
  }

  /// Registers a user feedback directive (snooze, dismissal, or preference
  /// change) so its adherence is verified on the next relevant occasion.
  Future<void> registerFeedbackDirective({
    String? userId,
    required FeedbackDirectiveType type,
    required String scopeKey,
    required String expectedState,
    DateTime? effectiveUntil,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final scopeHash = opaqueMetricHash(scopeKey);
      final directiveId = opaqueMetricHash(
        '${type.wireValue}:$scopeHash:${ts.toUtc().microsecondsSinceEpoch}',
      );
      final directive = FeedbackDirectiveRecord(
        directiveId: directiveId,
        userId: resolvedUserId,
        type: type,
        scopeKeyHash: scopeHash,
        expectedState: expectedState,
        recordedAt: ts,
        effectiveUntil: effectiveUntil,
        evaluated: false,
      );
      // Supersede older unevaluated directives for the exact same (type, scope).
      final next = [
        for (final existing in current.feedbackDirectives)
          if (existing.evaluated ||
              existing.type != type ||
              existing.scopeKeyHash != scopeHash)
            existing,
        directive,
      ];
      return current.copyWith(feedbackDirectives: next);
    });
  }

  /// Evaluates all pending directives matching [scopeKey] (and optional [type])
  /// on the next relevant occasion, recording whether the prior feedback was
  /// honored.
  Future<void> evaluateFeedbackDirectives({
    String? userId,
    required String scopeKey,
    FeedbackDirectiveType? type,
    required bool Function(FeedbackDirectiveRecord directive) wasHonored,
    DateTime? timestamp,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = timestamp ?? now;
      final scopeHash = opaqueMetricHash(scopeKey);
      var changed = false;
      final nextDirectives = <FeedbackDirectiveRecord>[];
      final newAdaptations = <FeedbackAdaptationRecord>[];

      for (final directive in current.feedbackDirectives) {
        final matches = !directive.evaluated &&
            directive.scopeKeyHash == scopeHash &&
            (type == null || directive.type == type) &&
            !ts.isBefore(directive.recordedAt);
        if (!matches) {
          nextDirectives.add(directive);
          continue;
        }
        changed = true;
        final honored = wasHonored(directive);
        nextDirectives.add(directive.copyWith(evaluated: true));
        newAdaptations.add(
          FeedbackAdaptationRecord(
            directiveId: directive.directiveId,
            userId: resolvedUserId,
            type: directive.type,
            scopeKeyHash: directive.scopeKeyHash,
            honored: honored,
            evaluatedAt: ts,
          ),
        );
      }
      if (!changed) return current;
      return current.copyWith(
        feedbackDirectives: nextDirectives,
        feedbackAdaptations: [
          ...current.feedbackAdaptations,
          ...newAdaptations,
        ],
      );
    });
  }

  /// Records a privacy-safe persona outreach feedback compliance decision
  /// (quiet hours, temporary silence, snoozed task, or dismissed suggestion)
  /// directly into the weekly feedback adaptation store.
  ///
  /// Deduplicates retries within the same silence window (or same item/day
  /// per channel) and reconciles any matching pending directives so compliance
  /// is never double-counted. All stored identifiers are opaque SHA-256 prefix
  /// hashes; raw IDs, note titles, chat text, and suggestion bodies are never
  /// persisted.
  Future<void> recordOutreachFeedbackCompliance({
    String? userId,
    required PersonaFeedbackComplianceEvent event,
  }) async {
    await _mutate(userId, (resolvedUserId, current, now) {
      final ts = event.timestamp;
      final directiveType = _directiveTypeForGate(event.gate);
      final normalizedTarget = (event.targetId ?? '').trim();
      final directiveId = _outreachComplianceDirectiveId(
        event: event,
        normalizedTarget: normalizedTarget,
      );
      final scopeKeyHash = _outreachComplianceScopeHash(
        event: event,
        normalizedTarget: normalizedTarget,
      );

      final pendingMatch = _pendingDirectiveMatch(
        gate: event.gate,
        normalizedTarget: normalizedTarget,
      );
      var directivesChanged = false;
      final nextDirectives = <FeedbackDirectiveRecord>[];
      for (final directive in current.feedbackDirectives) {
        final shouldMarkEvaluated = !directive.evaluated &&
            pendingMatch != null &&
            directive.type == pendingMatch.type &&
            directive.scopeKeyHash == pendingMatch.scopeKeyHash &&
            !ts.isBefore(directive.recordedAt);
        if (shouldMarkEvaluated) {
          directivesChanged = true;
          nextDirectives.add(directive.copyWith(evaluated: true));
        } else {
          nextDirectives.add(directive);
        }
      }

      final alreadyRecorded = current.feedbackAdaptations.any(
        (item) => item.directiveId == directiveId,
      );
      if (alreadyRecorded) {
        return directivesChanged
            ? current.copyWith(feedbackDirectives: nextDirectives)
            : current;
      }

      final adaptation = FeedbackAdaptationRecord(
        directiveId: directiveId,
        userId: resolvedUserId,
        type: directiveType,
        scopeKeyHash: scopeKeyHash,
        honored: event.status == PersonaFeedbackComplianceStatus.respected,
        evaluatedAt: ts,
        channel: event.channel.wireValue,
        gate: event.gate.wireValue,
      );

      return current.copyWith(
        feedbackDirectives:
            directivesChanged ? nextDirectives : current.feedbackDirectives,
        feedbackAdaptations: [...current.feedbackAdaptations, adaptation],
      );
    });
  }

  static FeedbackDirectiveType _directiveTypeForGate(PersonaFeedbackGate gate) {
    return switch (gate) {
      PersonaFeedbackGate.quietHours ||
      PersonaFeedbackGate.temporarySilence =>
        FeedbackDirectiveType.preferenceChange,
      PersonaFeedbackGate.snoozedTask => FeedbackDirectiveType.snooze,
      PersonaFeedbackGate.dismissedSuggestion =>
        FeedbackDirectiveType.dismissal,
    };
  }

  static String _outreachComplianceDirectiveId({
    required PersonaFeedbackComplianceEvent event,
    required String normalizedTarget,
  }) {
    final channel = event.channel.wireValue;
    final gate = event.gate.wireValue;
    if (event.gate == PersonaFeedbackGate.quietHours ||
        event.gate == PersonaFeedbackGate.temporarySilence) {
      final deferredUntil = event.deferredUntil;
      final windowKey = deferredUntil != null
          ? 'until:${deferredUntil.toUtc().millisecondsSinceEpoch ~/ 60000}'
          : 'day:${PersonaDailyScheduler.formatLocalDateKey(event.timestamp)}';
      return opaqueMetricHash('outreach:$channel:$gate:$windowKey');
    }
    final dayKey = PersonaDailyScheduler.formatLocalDateKey(event.timestamp);
    return opaqueMetricHash(
      'outreach:$channel:$gate:$normalizedTarget:$dayKey',
    );
  }

  static String _outreachComplianceScopeHash({
    required PersonaFeedbackComplianceEvent event,
    required String normalizedTarget,
  }) {
    final channel = event.channel.wireValue;
    final gate = event.gate.wireValue;
    if (normalizedTarget.isNotEmpty) {
      return opaqueMetricHash('outreach:$channel:$gate:$normalizedTarget');
    }
    return opaqueMetricHash('outreach:$channel:$gate');
  }

  static ({FeedbackDirectiveType type, String scopeKeyHash})?
      _pendingDirectiveMatch({
    required PersonaFeedbackGate gate,
    required String normalizedTarget,
  }) {
    return switch (gate) {
      PersonaFeedbackGate.quietHours => (
          type: FeedbackDirectiveType.preferenceChange,
          scopeKeyHash: opaqueMetricHash('assistant_settings'),
        ),
      PersonaFeedbackGate.temporarySilence => (
          type: FeedbackDirectiveType.snooze,
          scopeKeyHash: opaqueMetricHash('assistant_silence'),
        ),
      PersonaFeedbackGate.snoozedTask => normalizedTarget.isNotEmpty
          ? (
              type: FeedbackDirectiveType.snooze,
              scopeKeyHash: opaqueMetricHash('stalled_task:$normalizedTarget'),
            )
          : null,
      PersonaFeedbackGate.dismissedSuggestion => normalizedTarget.isNotEmpty
          ? (
              type: FeedbackDirectiveType.dismissal,
              scopeKeyHash:
                  opaqueMetricHash('persona_suggestion:$normalizedTarget'),
            )
          : null,
    };
  }

  /// Builds the privacy-safe weekly persona effectiveness & reliability report.
  Future<PersonaWeeklyMetricsReport> buildWeeklyReport({
    String? userId,
    DateTime? now,
    int windowDays = PersonaWeeklyMetricsAggregator.defaultWindowDays,
  }) async {
    final resolvedUserId = await _resolveUserId(userId) ?? '';
    final currentTime = now ?? _clock();
    if (resolvedUserId.isEmpty) {
      return PersonaWeeklyMetricsAggregator.aggregate(
        userId: '',
        now: currentTime,
        windowDays: windowDays,
      );
    }
    final snapshot = await _store.load(resolvedUserId);
    return PersonaWeeklyMetricsAggregator.aggregate(
      userId: resolvedUserId,
      now: currentTime,
      windowDays: windowDays,
      deliveries: snapshot.deliveries,
      interactions: snapshot.interactions,
      relevanceSamples: snapshot.relevanceSamples,
      reminderDeliveries: snapshot.reminderDeliveries,
      reminderOpens: snapshot.reminderOpens,
      feedbackAdaptations: snapshot.feedbackAdaptations,
    );
  }

  @visibleForTesting
  Future<PersonaMetricsSnapshot> loadSnapshot(String userId) =>
      _store.load(userId);

  static String reminderOccurrenceKey(String taskId, DateTime scheduledAt) {
    final minuteBucket = scheduledAt.toUtc().millisecondsSinceEpoch ~/ 60000;
    return opaqueMetricHash('reminder:$taskId:$minuteBucket');
  }

  PersonaDeliveryMetricRecord? _findDeliveryForAttribution(
    List<PersonaDeliveryMetricRecord> deliveries, {
    String? messageRefId,
    String? characterId,
    required DateTime now,
  }) {
    if (messageRefId != null && messageRefId.trim().isNotEmpty) {
      final hash = opaqueMetricHash(messageRefId);
      for (var i = deliveries.length - 1; i >= 0; i--) {
        if (deliveries[i].messageRefId == hash) return deliveries[i];
      }
    }
    if (characterId != null && characterId.trim().isNotEmpty) {
      final charHash = opaqueMetricHash(characterId);
      for (var i = deliveries.length - 1; i >= 0; i--) {
        final item = deliveries[i];
        if (item.characterIdHash == charHash &&
            !now.isBefore(item.timestamp) &&
            now.difference(item.timestamp) <= attributionWindow) {
          return item;
        }
      }
    }
    return null;
  }

  PersonaMetricsSnapshot _prune(PersonaMetricsSnapshot snapshot, DateTime now) {
    final cutoff = now.subtract(retentionWindow);
    return PersonaMetricsSnapshot(
      deliveries: [
        for (final item in snapshot.deliveries)
          if (!item.timestamp.isBefore(cutoff)) item,
      ],
      interactions: [
        for (final item in snapshot.interactions)
          if (!item.timestamp.isBefore(cutoff)) item,
      ],
      relevanceSamples: [
        for (final item in snapshot.relevanceSamples)
          if (!item.timestamp.isBefore(cutoff)) item,
      ],
      reminderDeliveries: [
        for (final item in snapshot.reminderDeliveries)
          if (!item.observedAt.isBefore(cutoff)) item,
      ],
      reminderOpens: [
        for (final item in snapshot.reminderOpens)
          if (!item.timestamp.isBefore(cutoff)) item,
      ],
      feedbackDirectives: [
        for (final item in snapshot.feedbackDirectives)
          if (!item.recordedAt.isBefore(cutoff)) item,
      ],
      feedbackAdaptations: [
        for (final item in snapshot.feedbackAdaptations)
          if (!item.evaluatedAt.isBefore(cutoff)) item,
      ],
    );
  }
}

/// In-memory store for deterministic unit tests.
class InMemoryPersonaMetricsStore implements PersonaMetricsStore {
  final Map<String, PersonaMetricsSnapshot> _byUser = {};

  @override
  Future<PersonaMetricsSnapshot> load(String userId) async {
    return _byUser[userId] ?? const PersonaMetricsSnapshot();
  }

  @override
  Future<void> save(String userId, PersonaMetricsSnapshot snapshot) async {
    _byUser[userId] = snapshot;
  }
}

class _SharedPrefsPersonaMetricsStore implements PersonaMetricsStore {
  _SharedPrefsPersonaMetricsStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _getInstance;
  static const _storagePrefix = 'persona_weekly_metrics_v1_';

  @override
  Future<PersonaMetricsSnapshot> load(String userId) async {
    final prefs = await _getInstance();
    await prefs.reload();
    final raw = prefs.getString('$_storagePrefix$userId');
    if (raw == null || raw.isEmpty) {
      return const PersonaMetricsSnapshot();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return PersonaMetricsSnapshot.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const PersonaMetricsSnapshot();
  }

  @override
  Future<void> save(String userId, PersonaMetricsSnapshot snapshot) async {
    final prefs = await _getInstance();
    await prefs.setString(
      '$_storagePrefix$userId',
      jsonEncode(snapshot.toJson()),
    );
  }
}
