import 'dart:convert';

/// Current schema version for privacy-safe re-engagement metric events and summaries.
const int kReEngagementMetricsSchemaVersion = 1;

/// Attribution window for counting a meaningful return after a persona delivery.
const Duration kMeaningfulReturnWindow = Duration(hours: 24);

/// Default threshold (in seconds) separating on-time vs. late reminder deliveries.
const int kReminderOnTimeThresholdSeconds = 120;

/// Maximum allowed length for opaque identifiers in the metrics store.
const int kMaxOpaqueIdLength = 160;

/// Thrown when a payload violates the privacy-safe metrics schema contract.
class ReEngagementMetricsSchemaException implements FormatException {
  const ReEngagementMetricsSchemaException(
    this.message, {
    this.field,
  });

  @override
  final String message;

  /// Offending field name, if applicable.
  final String? field;

  @override
  int? get offset => null;

  @override
  Object? get source => field;

  @override
  String toString() => field == null
      ? 'ReEngagementMetricsSchemaException: $message'
      : 'ReEngagementMetricsSchemaException($field): $message';
}

/// Top-level event families tracked by the local re-engagement metrics store.
enum ReEngagementEventFamily {
  personaDelivery('persona_delivery'),
  notificationOpen('notification_open'),
  meaningfulReturn('meaningful_return'),
  contextRelevance('context_relevance'),
  reminderLifecycle('reminder_lifecycle'),
  feedbackAdaptation('feedback_adaptation');

  const ReEngagementEventFamily(this.wireValue);
  final String wireValue;

  static ReEngagementEventFamily? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Persona message classification kept separate in weekly rollups.
enum PersonaMessageKind {
  contextualNudge('contextual_nudge'),
  dailyGreeting('daily_greeting');

  const PersonaMessageKind(this.wireValue);
  final String wireValue;

  static PersonaMessageKind? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Outcome codes for [ReEngagementEventFamily.personaDelivery].
enum PersonaDeliveryOutcome {
  delivered('delivered'),
  historyOnlyBlocked('history_only_blocked'),
  reconciled('reconciled'),
  suppressedQuietHours('suppressed_quiet_hours'),
  suppressedDisabled('suppressed_disabled'),
  failed('failed');

  const PersonaDeliveryOutcome(this.wireValue);
  final String wireValue;

  static PersonaDeliveryOutcome? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Outcome code for [ReEngagementEventFamily.notificationOpen].
enum NotificationOpenOutcome {
  notificationOpenOnly('notification_open_only');

  const NotificationOpenOutcome(this.wireValue);
  final String wireValue;

  static NotificationOpenOutcome? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Action codes for [ReEngagementEventFamily.meaningfulReturn].
enum MeaningfulReturnAction {
  reply('reply'),
  noteRevisit('note_revisit'),
  ideaEdit('idea_edit'),
  nextStep('next_step');

  const MeaningfulReturnAction(this.wireValue);
  final String wireValue;

  static MeaningfulReturnAction? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Outcome codes for [ReEngagementEventFamily.contextRelevance].
enum ContextRelevanceOutcome {
  thumbsUp('thumbs_up'),
  thumbsDown('thumbs_down');

  const ContextRelevanceOutcome(this.wireValue);
  final String wireValue;

  static ContextRelevanceOutcome? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Outcome codes for [ReEngagementEventFamily.reminderLifecycle].
enum ReminderLifecycleOutcome {
  scheduled('scheduled'),
  deliveredOnTime('delivered_on_time'),
  deliveredLate('delivered_late'),
  missed('missed'),
  duplicate('duplicate'),
  tapVerified('tap_verified'),
  tapMismatch('tap_mismatch'),
  cancelled('cancelled');

  const ReminderLifecycleOutcome(this.wireValue);
  final String wireValue;

  static ReminderLifecycleOutcome? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Outcome codes for [ReEngagementEventFamily.feedbackAdaptation].
enum FeedbackAdaptationOutcome {
  snooze('snooze'),
  dismissal('dismissal'),
  quietHoursSuppressed('quiet_hours_suppressed'),
  quietHoursViolated('quiet_hours_violated'),
  preferenceCompliant('preference_compliant'),
  preferenceViolated('preference_violated');

  const FeedbackAdaptationOutcome(this.wireValue);
  final String wireValue;

  static FeedbackAdaptationOutcome? tryFromWire(String? value) {
    if (value == null) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Enforces the strict ID-only, zero-free-text schema contract on every metric payload.
class ReEngagementMetricsSchemaGuard {
  const ReEngagementMetricsSchemaGuard._();

  static const Set<String> allowedKeys = {
    'schema_version',
    'event_id',
    'family',
    'occurred_at_utc',
    'occurred_at_local',
    'local_date_key',
    'timezone_offset_minutes',
    'message_kind',
    'episode_id',
    'character_id',
    'task_id',
    'fact_id',
    'outcome',
    'screen_locked',
    'has_reference_link',
    'is_relevant',
    'scheduled_at_utc',
    'delivery_delta_seconds',
    'tap_target_matched',
    'within_quiet_hours',
    'preference_compliant',
  };

  /// Known free-text field names explicitly rejected with a clear privacy error.
  static const Set<String> forbiddenContentKeys = {
    'text',
    'body',
    'content',
    'title',
    'description',
    'message',
    'note',
    'notes',
    'summary',
    'snippet',
    'prompt',
    'reply',
    'card_title',
    'cardtitle',
    'todo_title',
    'todotitle',
    'chat_body',
    'chatbody',
    'raw_text',
    'rawtext',
    'fact',
    'transcript',
    'metadata',
    'payload',
    'comment',
    'reason',
  };

  static const Set<String> _opaqueIdKeys = {
    'event_id',
    'episode_id',
    'character_id',
    'task_id',
    'fact_id',
  };

  static const Set<String> _boolKeys = {
    'screen_locked',
    'has_reference_link',
    'is_relevant',
    'tap_target_matched',
    'within_quiet_hours',
    'preference_compliant',
  };

  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _localIsoPattern = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$',
  );
  static final RegExp _whitespacePattern = RegExp(r'\s');

  /// Validates [payload] against the strict privacy-safe allowlist and types.
  ///
  /// Throws [ReEngagementMetricsSchemaException] on any forbidden free-text
  /// field, unknown key, nested object/list, invalid enum, or malformed ID.
  static void validatePayload(Map<String, dynamic> payload) {
    for (final entry in payload.entries) {
      final key = entry.key;
      final normalizedKey = key.toLowerCase();
      if (forbiddenContentKeys.contains(normalizedKey)) {
        throw ReEngagementMetricsSchemaException(
          'Forbidden free-text content field "$key" is not allowed in metrics store.',
          field: key,
        );
      }
      if (!allowedKeys.contains(key)) {
        throw ReEngagementMetricsSchemaException(
          'Unknown field "$key" is not permitted by the metrics schema.',
          field: key,
        );
      }
      final value = entry.value;
      if (value is Map || value is List) {
        throw ReEngagementMetricsSchemaException(
          'Nested structures are not permitted in flat privacy-safe metrics.',
          field: key,
        );
      }
    }

    final schemaVersion = payload['schema_version'];
    if (schemaVersion is! int || schemaVersion <= 0) {
      throw const ReEngagementMetricsSchemaException(
        'schema_version must be a positive integer.',
        field: 'schema_version',
      );
    }

    final eventId = payload['event_id'];
    if (eventId is! String || !_isValidOpaqueId(eventId)) {
      throw const ReEngagementMetricsSchemaException(
        'event_id must be a non-empty single-token opaque identifier.',
        field: 'event_id',
      );
    }

    final rawFamily = payload['family'];
    final family = rawFamily is String
        ? ReEngagementEventFamily.tryFromWire(rawFamily)
        : null;
    if (family == null) {
      throw ReEngagementMetricsSchemaException(
        'Invalid or missing event family "$rawFamily".',
        field: 'family',
      );
    }

    final rawOccurredUtc = payload['occurred_at_utc'];
    if (rawOccurredUtc is! String ||
        DateTime.tryParse(rawOccurredUtc) == null) {
      throw const ReEngagementMetricsSchemaException(
        'occurred_at_utc must be a valid ISO-8601 timestamp.',
        field: 'occurred_at_utc',
      );
    }

    final rawOccurredLocal = payload['occurred_at_local'];
    if (rawOccurredLocal is! String ||
        !_localIsoPattern.hasMatch(rawOccurredLocal)) {
      throw const ReEngagementMetricsSchemaException(
        'occurred_at_local must be an ISO-8601 timestamp with timezone offset.',
        field: 'occurred_at_local',
      );
    }

    final rawDateKey = payload['local_date_key'];
    if (rawDateKey is! String || !_dateKeyPattern.hasMatch(rawDateKey)) {
      throw const ReEngagementMetricsSchemaException(
        'local_date_key must match YYYY-MM-DD.',
        field: 'local_date_key',
      );
    }

    final tzOffset = payload['timezone_offset_minutes'];
    if (tzOffset is! int || tzOffset < -840 || tzOffset > 840) {
      throw const ReEngagementMetricsSchemaException(
        'timezone_offset_minutes must be an integer between -840 and 840.',
        field: 'timezone_offset_minutes',
      );
    }

    final rawOutcome = payload['outcome'];
    if (rawOutcome is! String ||
        !_isValidOutcomeForFamily(family, rawOutcome)) {
      throw ReEngagementMetricsSchemaException(
        'Invalid outcome "$rawOutcome" for family "${family.wireValue}".',
        field: 'outcome',
      );
    }

    final rawKind = payload['message_kind'];
    if (rawKind != null) {
      if (rawKind is! String ||
          PersonaMessageKind.tryFromWire(rawKind) == null) {
        throw ReEngagementMetricsSchemaException(
          'Invalid message_kind "$rawKind".',
          field: 'message_kind',
        );
      }
    }

    for (final idKey in _opaqueIdKeys) {
      final value = payload[idKey];
      if (value == null) continue;
      if (value is! String || !_isValidOpaqueId(value)) {
        throw ReEngagementMetricsSchemaException(
          '$idKey must be an opaque identifier without whitespace or newlines.',
          field: idKey,
        );
      }
    }

    for (final boolKey in _boolKeys) {
      final value = payload[boolKey];
      if (value != null && value is! bool) {
        throw ReEngagementMetricsSchemaException(
          '$boolKey must be a boolean.',
          field: boolKey,
        );
      }
    }

    final rawScheduled = payload['scheduled_at_utc'];
    if (rawScheduled != null) {
      if (rawScheduled is! String || DateTime.tryParse(rawScheduled) == null) {
        throw const ReEngagementMetricsSchemaException(
          'scheduled_at_utc must be a valid ISO-8601 timestamp.',
          field: 'scheduled_at_utc',
        );
      }
    }

    final rawDelta = payload['delivery_delta_seconds'];
    if (rawDelta != null && rawDelta is! int) {
      throw const ReEngagementMetricsSchemaException(
        'delivery_delta_seconds must be an integer.',
        field: 'delivery_delta_seconds',
      );
    }
  }

  static bool _isValidOpaqueId(String value) {
    if (value.isEmpty || value.length > kMaxOpaqueIdLength) return false;
    if (_whitespacePattern.hasMatch(value)) return false;
    return true;
  }

  static bool _isValidOutcomeForFamily(
    ReEngagementEventFamily family,
    String outcome,
  ) {
    return switch (family) {
      ReEngagementEventFamily.personaDelivery =>
        PersonaDeliveryOutcome.tryFromWire(outcome) != null,
      ReEngagementEventFamily.notificationOpen =>
        NotificationOpenOutcome.tryFromWire(outcome) != null,
      ReEngagementEventFamily.meaningfulReturn =>
        MeaningfulReturnAction.tryFromWire(outcome) != null,
      ReEngagementEventFamily.contextRelevance =>
        ContextRelevanceOutcome.tryFromWire(outcome) != null,
      ReEngagementEventFamily.reminderLifecycle =>
        ReminderLifecycleOutcome.tryFromWire(outcome) != null,
      ReEngagementEventFamily.feedbackAdaptation =>
        FeedbackAdaptationOutcome.tryFromWire(outcome) != null,
    };
  }
}

/// Formats a local [DateTime] as `YYYY-MM-DD`.
String formatMetricsLocalDateKey(DateTime localTime) {
  final year = localTime.year.toString().padLeft(4, '0');
  final month = localTime.month.toString().padLeft(2, '0');
  final day = localTime.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Formats a local [DateTime] as an ISO-8601 string with explicit timezone offset
/// (e.g. `2026-05-01T09:00:00-03:00`).
String formatMetricsLocalIso8601(DateTime localTime) {
  final year = localTime.year.toString().padLeft(4, '0');
  final month = localTime.month.toString().padLeft(2, '0');
  final day = localTime.day.toString().padLeft(2, '0');
  final hour = localTime.hour.toString().padLeft(2, '0');
  final minute = localTime.minute.toString().padLeft(2, '0');
  final second = localTime.second.toString().padLeft(2, '0');
  final offset = localTime.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final absMinutes = offset.inMinutes.abs();
  final offsetHours = (absMinutes ~/ 60).toString().padLeft(2, '0');
  final offsetMinutes = (absMinutes % 60).toString().padLeft(2, '0');
  return '$year-$month-${day}T$hour:$minute:$second$sign$offsetHours:$offsetMinutes';
}

/// Privacy-safe, ID-only local metric event.
class ReEngagementMetricEvent {
  const ReEngagementMetricEvent({
    this.schemaVersion = kReEngagementMetricsSchemaVersion,
    required this.eventId,
    required this.family,
    required this.occurredAtUtc,
    required this.occurredAtLocal,
    required this.localDateKey,
    required this.timezoneOffsetMinutes,
    required this.outcome,
    this.messageKind,
    this.episodeId,
    this.characterId,
    this.taskId,
    this.factId,
    this.screenLocked,
    this.hasReferenceLink,
    this.isRelevant,
    this.scheduledAtUtc,
    this.deliveryDeltaSeconds,
    this.tapTargetMatched,
    this.withinQuietHours,
    this.preferenceCompliant,
  });

  /// Constructs an event capturing both UTC and local calendar coordinates from [timestamp].
  factory ReEngagementMetricEvent.create({
    required String eventId,
    required ReEngagementEventFamily family,
    required DateTime timestamp,
    required String outcome,
    PersonaMessageKind? messageKind,
    String? episodeId,
    String? characterId,
    String? taskId,
    String? factId,
    bool? screenLocked,
    bool? hasReferenceLink,
    bool? isRelevant,
    DateTime? scheduledAtUtc,
    int? deliveryDeltaSeconds,
    bool? tapTargetMatched,
    bool? withinQuietHours,
    bool? preferenceCompliant,
  }) {
    final local = timestamp.isUtc ? timestamp.toLocal() : timestamp;
    final utc = timestamp.toUtc();
    return ReEngagementMetricEvent(
      schemaVersion: kReEngagementMetricsSchemaVersion,
      eventId: eventId,
      family: family,
      occurredAtUtc: utc,
      occurredAtLocal: formatMetricsLocalIso8601(local),
      localDateKey: formatMetricsLocalDateKey(local),
      timezoneOffsetMinutes: local.timeZoneOffset.inMinutes,
      outcome: outcome,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      taskId: taskId,
      factId: factId,
      screenLocked: screenLocked,
      hasReferenceLink: hasReferenceLink,
      isRelevant: isRelevant,
      scheduledAtUtc: scheduledAtUtc?.toUtc(),
      deliveryDeltaSeconds: deliveryDeltaSeconds,
      tapTargetMatched: tapTargetMatched,
      withinQuietHours: withinQuietHours,
      preferenceCompliant: preferenceCompliant,
    );
  }

  final int schemaVersion;
  final String eventId;
  final ReEngagementEventFamily family;
  final DateTime occurredAtUtc;
  final String occurredAtLocal;
  final String localDateKey;
  final int timezoneOffsetMinutes;
  final String outcome;
  final PersonaMessageKind? messageKind;
  final String? episodeId;
  final String? characterId;
  final String? taskId;
  final String? factId;
  final bool? screenLocked;
  final bool? hasReferenceLink;
  final bool? isRelevant;
  final DateTime? scheduledAtUtc;
  final int? deliveryDeltaSeconds;
  final bool? tapTargetMatched;
  final bool? withinQuietHours;
  final bool? preferenceCompliant;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'schema_version': schemaVersion,
      'event_id': eventId,
      'family': family.wireValue,
      'occurred_at_utc': occurredAtUtc.toUtc().toIso8601String(),
      'occurred_at_local': occurredAtLocal,
      'local_date_key': localDateKey,
      'timezone_offset_minutes': timezoneOffsetMinutes,
      'outcome': outcome,
      if (messageKind != null) 'message_kind': messageKind!.wireValue,
      if (episodeId != null) 'episode_id': episodeId,
      if (characterId != null) 'character_id': characterId,
      if (taskId != null) 'task_id': taskId,
      if (factId != null) 'fact_id': factId,
      if (screenLocked != null) 'screen_locked': screenLocked,
      if (hasReferenceLink != null) 'has_reference_link': hasReferenceLink,
      if (isRelevant != null) 'is_relevant': isRelevant,
      if (scheduledAtUtc != null)
        'scheduled_at_utc': scheduledAtUtc!.toUtc().toIso8601String(),
      if (deliveryDeltaSeconds != null)
        'delivery_delta_seconds': deliveryDeltaSeconds,
      if (tapTargetMatched != null) 'tap_target_matched': tapTargetMatched,
      if (withinQuietHours != null) 'within_quiet_hours': withinQuietHours,
      if (preferenceCompliant != null)
        'preference_compliant': preferenceCompliant,
    };
    ReEngagementMetricsSchemaGuard.validatePayload(map);
    return map;
  }

  factory ReEngagementMetricEvent.fromJson(Map<String, dynamic> json) {
    ReEngagementMetricsSchemaGuard.validatePayload(json);
    return ReEngagementMetricEvent(
      schemaVersion: json['schema_version'] as int,
      eventId: json['event_id'] as String,
      family: ReEngagementEventFamily.tryFromWire(json['family'] as String)!,
      occurredAtUtc: DateTime.parse(json['occurred_at_utc'] as String).toUtc(),
      occurredAtLocal: json['occurred_at_local'] as String,
      localDateKey: json['local_date_key'] as String,
      timezoneOffsetMinutes: json['timezone_offset_minutes'] as int,
      outcome: json['outcome'] as String,
      messageKind: PersonaMessageKind.tryFromWire(
        json['message_kind'] as String?,
      ),
      episodeId: json['episode_id'] as String?,
      characterId: json['character_id'] as String?,
      taskId: json['task_id'] as String?,
      factId: json['fact_id'] as String?,
      screenLocked: json['screen_locked'] as bool?,
      hasReferenceLink: json['has_reference_link'] as bool?,
      isRelevant: json['is_relevant'] as bool?,
      scheduledAtUtc: json['scheduled_at_utc'] != null
          ? DateTime.parse(json['scheduled_at_utc'] as String).toUtc()
          : null,
      deliveryDeltaSeconds: json['delivery_delta_seconds'] as int?,
      tapTargetMatched: json['tap_target_matched'] as bool?,
      withinQuietHours: json['within_quiet_hours'] as bool?,
      preferenceCompliant: json['preference_compliant'] as bool?,
    );
  }
}

/// Weekly metrics broken out for a single [PersonaMessageKind].
class PersonaKindWeeklyMetrics {
  const PersonaKindWeeklyMetrics({
    required this.messageKind,
    required this.deliveredCount,
    required this.uniqueDaysReached,
    required this.historyOnlyBlockedCount,
    required this.reconciledCount,
    required this.screenLockedDeliveryCount,
    required this.notificationOpenCount,
    required this.meaningfulReturnCount,
    required this.meaningfulReturnRate,
    required this.meaningfulReturnByAction,
    required this.relevanceSampleCount,
    required this.relevantCount,
    required this.notRelevantCount,
    required this.relevanceRate,
    required this.referenceLinkPresentCount,
    required this.referenceLinkRate,
  });

  final PersonaMessageKind messageKind;
  final int deliveredCount;
  final int uniqueDaysReached;
  final int historyOnlyBlockedCount;
  final int reconciledCount;
  final int screenLockedDeliveryCount;
  final int notificationOpenCount;
  final int meaningfulReturnCount;
  final double meaningfulReturnRate;
  final Map<String, int> meaningfulReturnByAction;
  final int relevanceSampleCount;
  final int relevantCount;
  final int notRelevantCount;
  final double relevanceRate;
  final int referenceLinkPresentCount;
  final double referenceLinkRate;

  Map<String, dynamic> toJson() => {
        'message_kind': messageKind.wireValue,
        'delivered_count': deliveredCount,
        'unique_days_reached': uniqueDaysReached,
        'history_only_blocked_count': historyOnlyBlockedCount,
        'reconciled_count': reconciledCount,
        'screen_locked_delivery_count': screenLockedDeliveryCount,
        'notification_open_count': notificationOpenCount,
        'meaningful_return_count': meaningfulReturnCount,
        'meaningful_return_rate': meaningfulReturnRate,
        'meaningful_return_by_action': meaningfulReturnByAction,
        'relevance_sample_count': relevanceSampleCount,
        'relevant_count': relevantCount,
        'not_relevant_count': notRelevantCount,
        'relevance_rate': relevanceRate,
        'reference_link_present_count': referenceLinkPresentCount,
        'reference_link_rate': referenceLinkRate,
      };
}

/// Weekly reminder reliability rollup separating on-time, late, missed, and duplicate deliveries.
class ReminderReliabilityWeeklyMetrics {
  const ReminderReliabilityWeeklyMetrics({
    required this.scheduledCount,
    required this.onTimeDeliveredCount,
    required this.onTimeTapVerifiedCount,
    required this.lateCount,
    required this.missedCount,
    required this.duplicateCount,
    required this.tapTargetMatchedCount,
    required this.tapTargetMismatchedCount,
    required this.cancelledCount,
    required this.onTimeRate,
    required this.onTimeTapVerifiedRate,
  });

  final int scheduledCount;
  final int onTimeDeliveredCount;
  final int onTimeTapVerifiedCount;
  final int lateCount;
  final int missedCount;
  final int duplicateCount;
  final int tapTargetMatchedCount;
  final int tapTargetMismatchedCount;
  final int cancelledCount;
  final double onTimeRate;
  final double onTimeTapVerifiedRate;

  Map<String, dynamic> toJson() => {
        'scheduled_count': scheduledCount,
        'on_time_delivered_count': onTimeDeliveredCount,
        'on_time_tap_verified_count': onTimeTapVerifiedCount,
        'late_count': lateCount,
        'missed_count': missedCount,
        'duplicate_count': duplicateCount,
        'tap_target_matched_count': tapTargetMatchedCount,
        'tap_target_mismatched_count': tapTargetMismatchedCount,
        'cancelled_count': cancelledCount,
        'on_time_rate': onTimeRate,
        'on_time_tap_verified_rate': onTimeTapVerifiedRate,
      };
}

/// Weekly feedback adaptation and preference compliance metrics.
class FeedbackAdaptationWeeklyMetrics {
  const FeedbackAdaptationWeeklyMetrics({
    required this.snoozeCount,
    required this.dismissalCount,
    required this.quietHoursSuppressedCount,
    required this.quietHoursViolatedCount,
    required this.preferenceCompliantCount,
    required this.preferenceViolatedCount,
    required this.quietHoursComplianceRate,
    required this.preferenceComplianceRate,
  });

  final int snoozeCount;
  final int dismissalCount;
  final int quietHoursSuppressedCount;
  final int quietHoursViolatedCount;
  final int preferenceCompliantCount;
  final int preferenceViolatedCount;
  final double quietHoursComplianceRate;
  final double preferenceComplianceRate;

  Map<String, dynamic> toJson() => {
        'snooze_count': snoozeCount,
        'dismissal_count': dismissalCount,
        'quiet_hours_suppressed_count': quietHoursSuppressedCount,
        'quiet_hours_violated_count': quietHoursViolatedCount,
        'preference_compliant_count': preferenceCompliantCount,
        'preference_violated_count': preferenceViolatedCount,
        'quiet_hours_compliance_rate': quietHoursComplianceRate,
        'preference_compliance_rate': preferenceComplianceRate,
      };
}

/// Deterministic privacy-safe weekly summary across all five metric families.
class WeeklyReEngagementSummary {
  const WeeklyReEngagementSummary({
    this.schemaVersion = kReEngagementMetricsSchemaVersion,
    required this.windowStartLocalDate,
    required this.windowEndLocalDate,
    required this.windowDays,
    required this.generatedAtUtc,
    required this.totalEventsProcessed,
    required this.dailyReachDays,
    required this.contextualNudge,
    required this.dailyGreeting,
    required this.reminderReliability,
    required this.feedbackAdaptation,
  });

  final int schemaVersion;
  final String windowStartLocalDate;
  final String windowEndLocalDate;
  final int windowDays;
  final DateTime generatedAtUtc;
  final int totalEventsProcessed;
  final int dailyReachDays;
  final PersonaKindWeeklyMetrics contextualNudge;
  final PersonaKindWeeklyMetrics dailyGreeting;
  final ReminderReliabilityWeeklyMetrics reminderReliability;
  final FeedbackAdaptationWeeklyMetrics feedbackAdaptation;

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'window_start_local_date': windowStartLocalDate,
        'window_end_local_date': windowEndLocalDate,
        'window_days': windowDays,
        'generated_at_utc': generatedAtUtc.toUtc().toIso8601String(),
        'total_events_processed': totalEventsProcessed,
        'daily_reach_days': dailyReachDays,
        'contextual_nudge': contextualNudge.toJson(),
        'daily_greeting': dailyGreeting.toJson(),
        'reminder_reliability': reminderReliability.toJson(),
        'feedback_adaptation': feedbackAdaptation.toJson(),
      };

  /// Serializes this summary as a privacy-safe JSON document.
  String toPrivacySafeJsonString({bool pretty = true}) {
    final json = toJson();
    if (!pretty) return jsonEncode(json);
    return const JsonEncoder.withIndent('  ').convert(json);
  }
}
