import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Produces a deterministic opaque SHA-256 prefix hash so analytics records
/// can correlate items without storing raw IDs or user text.
String opaqueMetricHash(String rawValue) {
  final normalized = rawValue.trim();
  if (normalized.isEmpty) return '';
  final digest = sha256.convert(utf8.encode(normalized)).toString();
  return digest.substring(0, 16);
}

/// Classification of persona outreach messages.
///
/// Contextual nudges and fallback daily greetings are always tracked and
/// reported separately.
enum PersonaMessageKind {
  contextualNudge('contextual_nudge'),
  dailyGreeting('daily_greeting');

  const PersonaMessageKind(this.wireValue);
  final String wireValue;

  static PersonaMessageKind fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => PersonaMessageKind.dailyGreeting,
    );
  }
}

/// Execution context in which a persona message was delivered on Android.
enum PersonaDeliveryContext {
  /// Delivered via standalone Android background worker (e.g. WorkManager)
  /// without needing the desktop/notebook or an unlocked foreground screen.
  androidBackground('android_background'),

  /// Delivered during foreground reconciliation after app open/resume.
  foregroundReconcile('foreground_reconcile'),

  /// Delivered directly while the app was in foreground.
  foregroundDirect('foreground_direct');

  const PersonaDeliveryContext(this.wireValue);
  final String wireValue;

  bool get isBackgroundOrLockScreen =>
      this == PersonaDeliveryContext.androidBackground;

  static PersonaDeliveryContext fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => PersonaDeliveryContext.foregroundDirect,
    );
  }
}

/// Downstream user actions that qualify as a meaningful return.
///
/// Notification opens/taps alone are explicitly excluded from this enum.
enum PersonaReturnAction {
  reply('reply'),
  revisitNote('revisit_note'),
  developIdea('develop_idea'),
  takeNextStep('take_next_step');

  const PersonaReturnAction(this.wireValue);
  final String wireValue;

  static PersonaReturnAction? fromWire(String? value) {
    if (value == null || value.isEmpty) return null;
    for (final item in values) {
      if (item.wireValue == value) return item;
    }
    return null;
  }
}

/// Type of target referenced by a sampled persona message.
enum PersonaContextTargetKind {
  note('note'),
  conversation('conversation'),
  commitment('commitment'),
  none('none');

  const PersonaContextTargetKind(this.wireValue);
  final String wireValue;

  static PersonaContextTargetKind fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => PersonaContextTargetKind.none,
    );
  }
}

/// Delivery timing/integrity status for a scheduled reminder occurrence.
enum ReminderDeliveryStatus {
  onTime('on_time'),
  late('late'),
  missed('missed'),
  duplicate('duplicate');

  const ReminderDeliveryStatus(this.wireValue);
  final String wireValue;

  static ReminderDeliveryStatus fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => ReminderDeliveryStatus.missed,
    );
  }
}

/// Result of verifying the target item opened when a user taps a reminder.
enum ReminderTargetOpenOutcome {
  openedCorrectTarget('opened_correct_target'),
  targetAlreadyCompleted('target_already_completed'),
  targetMissing('target_missing'),
  wrongTarget('wrong_target'),
  loadFailed('load_failed');

  const ReminderTargetOpenOutcome(this.wireValue);
  final String wireValue;

  bool get isCorrectTarget =>
      this == ReminderTargetOpenOutcome.openedCorrectTarget;

  static ReminderTargetOpenOutcome fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => ReminderTargetOpenOutcome.loadFailed,
    );
  }
}

/// Type of user feedback directive whose adherence is tracked on the next
/// relevant occasion.
enum FeedbackDirectiveType {
  snooze('snooze'),
  dismissal('dismissal'),
  preferenceChange('preference_change');

  const FeedbackDirectiveType(this.wireValue);
  final String wireValue;

  static FeedbackDirectiveType fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => FeedbackDirectiveType.preferenceChange,
    );
  }
}

/// Readiness state of the weekly baseline (no premature hardcoded targets).
enum BaselineStatus {
  insufficientData('insufficient_data'),
  establishing('establishing'),
  established('established');

  const BaselineStatus(this.wireValue);
  final String wireValue;
}

/// Privacy-safe record of a single persona message delivery attempt/outcome.
/// Contains zero raw note contents or message bodies.
class PersonaDeliveryMetricRecord {
  const PersonaDeliveryMetricRecord({
    required this.messageRefId,
    required this.userId,
    required this.localDateKey,
    required this.characterIdHash,
    required this.kind,
    required this.deliveredOnAndroid,
    required this.deliveryContext,
    required this.notificationBlocked,
    required this.timestamp,
  });

  final String messageRefId;
  final String userId;
  final String localDateKey;
  final String characterIdHash;
  final PersonaMessageKind kind;
  final bool deliveredOnAndroid;
  final PersonaDeliveryContext deliveryContext;
  final bool notificationBlocked;
  final DateTime timestamp;

  Map<String, dynamic> toJson() => {
        'messageRefId': messageRefId,
        'userId': userId,
        'localDateKey': localDateKey,
        'characterIdHash': characterIdHash,
        'kind': kind.wireValue,
        'deliveredOnAndroid': deliveredOnAndroid,
        'deliveryContext': deliveryContext.wireValue,
        'notificationBlocked': notificationBlocked,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  factory PersonaDeliveryMetricRecord.fromJson(Map<String, dynamic> json) {
    return PersonaDeliveryMetricRecord(
      messageRefId: json['messageRefId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      localDateKey: json['localDateKey'] as String? ?? '',
      characterIdHash: json['characterIdHash'] as String? ?? '',
      kind: PersonaMessageKind.fromWire(json['kind'] as String?),
      deliveredOnAndroid: json['deliveredOnAndroid'] == true,
      deliveryContext: PersonaDeliveryContext.fromWire(
        json['deliveryContext'] as String?,
      ),
      notificationBlocked: json['notificationBlocked'] == true,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// Privacy-safe record of a user interaction following a persona message.
///
/// When [isNotificationOpenOnly] is true, [returnAction] is null and this
/// record is explicitly excluded from meaningful return rate.
class PersonaInteractionMetricRecord {
  const PersonaInteractionMetricRecord({
    required this.messageRefId,
    required this.userId,
    required this.messageKind,
    required this.isNotificationOpenOnly,
    required this.timestamp,
    this.returnAction,
  });

  final String messageRefId;
  final String userId;
  final PersonaMessageKind messageKind;
  final bool isNotificationOpenOnly;
  final PersonaReturnAction? returnAction;
  final DateTime timestamp;

  bool get isMeaningfulReturn =>
      !isNotificationOpenOnly && returnAction != null;

  Map<String, dynamic> toJson() => {
        'messageRefId': messageRefId,
        'userId': userId,
        'messageKind': messageKind.wireValue,
        'isNotificationOpenOnly': isNotificationOpenOnly,
        if (returnAction != null) 'returnAction': returnAction!.wireValue,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  factory PersonaInteractionMetricRecord.fromJson(Map<String, dynamic> json) {
    final openOnly = json['isNotificationOpenOnly'] == true;
    return PersonaInteractionMetricRecord(
      messageRefId: json['messageRefId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      messageKind: PersonaMessageKind.fromWire(json['messageKind'] as String?),
      isNotificationOpenOnly: openOnly,
      returnAction: openOnly
          ? null
          : PersonaReturnAction.fromWire(json['returnAction'] as String?),
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// Privacy-safe structured verdict for a sampled persona message's relevance.
class ContextRelevanceSampleRecord {
  const ContextRelevanceSampleRecord({
    required this.sampleId,
    required this.userId,
    required this.messageRefId,
    required this.messageKind,
    required this.targetKind,
    required this.rightTarget,
    required this.clearWhyNow,
    required this.timestamp,
  });

  final String sampleId;
  final String userId;
  final String messageRefId;
  final PersonaMessageKind messageKind;
  final PersonaContextTargetKind targetKind;
  final bool rightTarget;
  final bool clearWhyNow;
  final DateTime timestamp;

  bool get isRelevant => rightTarget && clearWhyNow;

  Map<String, dynamic> toJson() => {
        'sampleId': sampleId,
        'userId': userId,
        'messageRefId': messageRefId,
        'messageKind': messageKind.wireValue,
        'targetKind': targetKind.wireValue,
        'rightTarget': rightTarget,
        'clearWhyNow': clearWhyNow,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  factory ContextRelevanceSampleRecord.fromJson(Map<String, dynamic> json) {
    return ContextRelevanceSampleRecord(
      sampleId: json['sampleId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      messageRefId: json['messageRefId'] as String? ?? '',
      messageKind: PersonaMessageKind.fromWire(json['messageKind'] as String?),
      targetKind: PersonaContextTargetKind.fromWire(
        json['targetKind'] as String?,
      ),
      rightTarget: json['rightTarget'] == true,
      clearWhyNow: json['clearWhyNow'] == true,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// Privacy-safe record of a reminder delivery outcome.
class ReminderDeliveryMetricRecord {
  const ReminderDeliveryMetricRecord({
    required this.occurrenceKey,
    required this.userId,
    required this.taskIdHash,
    required this.scheduledAt,
    required this.observedAt,
    required this.status,
    this.latenessMs,
  });

  final String occurrenceKey;
  final String userId;
  final String taskIdHash;
  final DateTime scheduledAt;
  final DateTime observedAt;
  final ReminderDeliveryStatus status;
  final int? latenessMs;

  Map<String, dynamic> toJson() => {
        'occurrenceKey': occurrenceKey,
        'userId': userId,
        'taskIdHash': taskIdHash,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        'observedAt': observedAt.toUtc().toIso8601String(),
        'status': status.wireValue,
        if (latenessMs != null) 'latenessMs': latenessMs,
      };

  factory ReminderDeliveryMetricRecord.fromJson(Map<String, dynamic> json) {
    final rawLateness = json['latenessMs'];
    return ReminderDeliveryMetricRecord(
      occurrenceKey: json['occurrenceKey'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      taskIdHash: json['taskIdHash'] as String? ?? '',
      scheduledAt: DateTime.tryParse(json['scheduledAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      observedAt: DateTime.tryParse(json['observedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      status: ReminderDeliveryStatus.fromWire(json['status'] as String?),
      latenessMs: rawLateness is num ? rawLateness.toInt() : null,
    );
  }
}

/// Privacy-safe record of opening a reminder notification and verifying whether
/// the exact requested target item was opened.
class ReminderOpenMetricRecord {
  const ReminderOpenMetricRecord({
    required this.userId,
    required this.requestedTaskIdHash,
    required this.outcome,
    required this.timestamp,
    this.openedTaskIdHash,
    this.occurrenceKey,
  });

  final String userId;
  final String requestedTaskIdHash;
  final String? openedTaskIdHash;
  final String? occurrenceKey;
  final ReminderTargetOpenOutcome outcome;
  final DateTime timestamp;

  bool get openedCorrectTarget => outcome.isCorrectTarget;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'requestedTaskIdHash': requestedTaskIdHash,
        if (openedTaskIdHash != null) 'openedTaskIdHash': openedTaskIdHash,
        if (occurrenceKey != null) 'occurrenceKey': occurrenceKey,
        'outcome': outcome.wireValue,
        'timestamp': timestamp.toUtc().toIso8601String(),
      };

  factory ReminderOpenMetricRecord.fromJson(Map<String, dynamic> json) {
    return ReminderOpenMetricRecord(
      userId: json['userId'] as String? ?? '',
      requestedTaskIdHash: json['requestedTaskIdHash'] as String? ?? '',
      openedTaskIdHash: json['openedTaskIdHash'] as String?,
      occurrenceKey: json['occurrenceKey'] as String?,
      outcome: ReminderTargetOpenOutcome.fromWire(json['outcome'] as String?),
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

/// Pending user feedback directive awaiting verification on the next relevant
/// occasion.
class FeedbackDirectiveRecord {
  const FeedbackDirectiveRecord({
    required this.directiveId,
    required this.userId,
    required this.type,
    required this.scopeKeyHash,
    required this.expectedState,
    required this.recordedAt,
    this.effectiveUntil,
    this.evaluated = false,
  });

  final String directiveId;
  final String userId;
  final FeedbackDirectiveType type;
  final String scopeKeyHash;
  final String expectedState;
  final DateTime recordedAt;
  final DateTime? effectiveUntil;
  final bool evaluated;

  FeedbackDirectiveRecord copyWith({bool? evaluated}) {
    return FeedbackDirectiveRecord(
      directiveId: directiveId,
      userId: userId,
      type: type,
      scopeKeyHash: scopeKeyHash,
      expectedState: expectedState,
      recordedAt: recordedAt,
      effectiveUntil: effectiveUntil,
      evaluated: evaluated ?? this.evaluated,
    );
  }

  Map<String, dynamic> toJson() => {
        'directiveId': directiveId,
        'userId': userId,
        'type': type.wireValue,
        'scopeKeyHash': scopeKeyHash,
        'expectedState': expectedState,
        'recordedAt': recordedAt.toUtc().toIso8601String(),
        if (effectiveUntil != null)
          'effectiveUntil': effectiveUntil!.toUtc().toIso8601String(),
        'evaluated': evaluated,
      };

  factory FeedbackDirectiveRecord.fromJson(Map<String, dynamic> json) {
    return FeedbackDirectiveRecord(
      directiveId: json['directiveId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      type: FeedbackDirectiveType.fromWire(json['type'] as String?),
      scopeKeyHash: json['scopeKeyHash'] as String? ?? '',
      expectedState: json['expectedState'] as String? ?? '',
      recordedAt: DateTime.tryParse(json['recordedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      effectiveUntil: json['effectiveUntil'] is String
          ? DateTime.tryParse(json['effectiveUntil'] as String)
          : null,
      evaluated: json['evaluated'] == true,
    );
  }
}

/// Recorded adherence outcome for a user feedback directive evaluated on the
/// next relevant occasion.
class FeedbackAdaptationRecord {
  const FeedbackAdaptationRecord({
    required this.directiveId,
    required this.userId,
    required this.type,
    required this.scopeKeyHash,
    required this.honored,
    required this.evaluatedAt,
    this.channel,
    this.gate,
  });

  final String directiveId;
  final String userId;
  final FeedbackDirectiveType type;
  final String scopeKeyHash;
  final bool honored;
  final DateTime evaluatedAt;
  final String? channel;
  final String? gate;

  Map<String, dynamic> toJson() => {
        'directiveId': directiveId,
        'userId': userId,
        'type': type.wireValue,
        'scopeKeyHash': scopeKeyHash,
        'honored': honored,
        'evaluatedAt': evaluatedAt.toUtc().toIso8601String(),
        if (channel != null) 'channel': channel,
        if (gate != null) 'gate': gate,
      };

  factory FeedbackAdaptationRecord.fromJson(Map<String, dynamic> json) {
    return FeedbackAdaptationRecord(
      directiveId: json['directiveId'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      type: FeedbackDirectiveType.fromWire(json['type'] as String?),
      scopeKeyHash: json['scopeKeyHash'] as String? ?? '',
      honored: json['honored'] == true,
      evaluatedAt: DateTime.tryParse(json['evaluatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      channel: json['channel'] as String?,
      gate: json['gate'] as String?,
    );
  }
}

/// Aggregated metrics for a single persona message kind (or combined).
class PersonaKindMetricsReport {
  const PersonaKindMetricsReport({
    required this.deliveredCount,
    required this.deliveredOnAndroidCount,
    required this.deliveredInBackgroundCount,
    required this.daysWithAndroidDelivery,
    required this.windowDays,
    required this.notificationOpenedCount,
    required this.meaningfulReturnCount,
    required this.returnActionCounts,
    required this.relevanceSampleCount,
    required this.rightTargetCount,
    required this.clearWhyNowCount,
    required this.contextRelevantCount,
  });

  final int deliveredCount;
  final int deliveredOnAndroidCount;
  final int deliveredInBackgroundCount;
  final int daysWithAndroidDelivery;
  final int windowDays;
  final int notificationOpenedCount;
  final int meaningfulReturnCount;
  final Map<PersonaReturnAction, int> returnActionCounts;
  final int relevanceSampleCount;
  final int rightTargetCount;
  final int clearWhyNowCount;
  final int contextRelevantCount;

  double? get dailyReachRate =>
      windowDays > 0 ? daysWithAndroidDelivery / windowDays : null;

  double? get notificationOpenRate =>
      deliveredCount > 0 ? notificationOpenedCount / deliveredCount : null;

  double? get meaningfulReturnRate =>
      deliveredCount > 0 ? meaningfulReturnCount / deliveredCount : null;

  double? get rightTargetRate =>
      relevanceSampleCount > 0 ? rightTargetCount / relevanceSampleCount : null;

  double? get clearWhyNowRate =>
      relevanceSampleCount > 0 ? clearWhyNowCount / relevanceSampleCount : null;

  double? get contextRelevanceRate => relevanceSampleCount > 0
      ? contextRelevantCount / relevanceSampleCount
      : null;

  Map<String, dynamic> toJson() => {
        'deliveredCount': deliveredCount,
        'deliveredOnAndroidCount': deliveredOnAndroidCount,
        'deliveredInBackgroundCount': deliveredInBackgroundCount,
        'daysWithAndroidDelivery': daysWithAndroidDelivery,
        'dailyReachRate': dailyReachRate,
        'notificationOpenedCount': notificationOpenedCount,
        'notificationOpenRate': notificationOpenRate,
        'meaningfulReturnCount': meaningfulReturnCount,
        'meaningfulReturnRate': meaningfulReturnRate,
        'returnActionCounts': {
          for (final entry in returnActionCounts.entries)
            entry.key.wireValue: entry.value,
        },
        'relevanceSampleCount': relevanceSampleCount,
        'rightTargetCount': rightTargetCount,
        'rightTargetRate': rightTargetRate,
        'clearWhyNowCount': clearWhyNowCount,
        'clearWhyNowRate': clearWhyNowRate,
        'contextRelevantCount': contextRelevantCount,
        'contextRelevanceRate': contextRelevanceRate,
      };
}

/// Aggregated daily reach metrics across the reporting window.
class DailyReachMetricsReport {
  const DailyReachMetricsReport({
    required this.windowDays,
    required this.daysWithAndroidDelivery,
    required this.daysWithBackgroundDelivery,
    required this.daysWithContextualNudge,
    required this.daysWithDailyGreeting,
  });

  final int windowDays;
  final int daysWithAndroidDelivery;
  final int daysWithBackgroundDelivery;
  final int daysWithContextualNudge;
  final int daysWithDailyGreeting;

  double? get dailyReachRate =>
      windowDays > 0 ? daysWithAndroidDelivery / windowDays : null;

  double? get backgroundReachRate =>
      windowDays > 0 ? daysWithBackgroundDelivery / windowDays : null;

  Map<String, dynamic> toJson() => {
        'windowDays': windowDays,
        'daysWithAndroidDelivery': daysWithAndroidDelivery,
        'dailyReachRate': dailyReachRate,
        'daysWithBackgroundDelivery': daysWithBackgroundDelivery,
        'backgroundReachRate': backgroundReachRate,
        'daysWithContextualNudge': daysWithContextualNudge,
        'daysWithDailyGreeting': daysWithDailyGreeting,
      };
}

/// Aggregated reminder reliability metrics across the reporting window.
class ReminderReliabilityMetricsReport {
  const ReminderReliabilityMetricsReport({
    required this.totalTrackedDeliveries,
    required this.onTimeCount,
    required this.lateCount,
    required this.missedCount,
    required this.duplicateCount,
    required this.tappedCount,
    required this.correctTargetOpenCount,
    required this.wrongTargetOpenCount,
    required this.missingOrCompletedTargetCount,
    required this.loadFailedOpenCount,
    required this.onTimeAndCorrectTargetCount,
    required this.tappedWithDeliveryStatusCount,
  });

  final int totalTrackedDeliveries;
  final int onTimeCount;
  final int lateCount;
  final int missedCount;
  final int duplicateCount;
  final int tappedCount;
  final int correctTargetOpenCount;
  final int wrongTargetOpenCount;
  final int missingOrCompletedTargetCount;
  final int loadFailedOpenCount;
  final int onTimeAndCorrectTargetCount;
  final int tappedWithDeliveryStatusCount;

  double? get onTimeDeliveryRate =>
      totalTrackedDeliveries > 0 ? onTimeCount / totalTrackedDeliveries : null;

  double? get correctTargetOpenRate =>
      tappedCount > 0 ? correctTargetOpenCount / tappedCount : null;

  /// Percentage of tapped reminders (with correlated delivery status) that
  /// both delivered within the requested window AND opened the exact target.
  double? get combinedOnTimeAndCorrectOpenRate =>
      tappedWithDeliveryStatusCount > 0
          ? onTimeAndCorrectTargetCount / tappedWithDeliveryStatusCount
          : null;

  Map<String, dynamic> toJson() => {
        'totalTrackedDeliveries': totalTrackedDeliveries,
        'onTimeCount': onTimeCount,
        'lateCount': lateCount,
        'missedCount': missedCount,
        'duplicateCount': duplicateCount,
        'onTimeDeliveryRate': onTimeDeliveryRate,
        'tappedCount': tappedCount,
        'correctTargetOpenCount': correctTargetOpenCount,
        'wrongTargetOpenCount': wrongTargetOpenCount,
        'missingOrCompletedTargetCount': missingOrCompletedTargetCount,
        'loadFailedOpenCount': loadFailedOpenCount,
        'correctTargetOpenRate': correctTargetOpenRate,
        'onTimeAndCorrectTargetCount': onTimeAndCorrectTargetCount,
        'tappedWithDeliveryStatusCount': tappedWithDeliveryStatusCount,
        'combinedOnTimeAndCorrectOpenRate': combinedOnTimeAndCorrectOpenRate,
      };
}

/// Aggregated feedback adaptation metrics for a single directive category.
class FeedbackCategoryMetrics {
  const FeedbackCategoryMetrics({
    required this.evaluatedCount,
    required this.honoredCount,
  });

  final int evaluatedCount;
  final int honoredCount;

  double? get adaptationRate =>
      evaluatedCount > 0 ? honoredCount / evaluatedCount : null;

  Map<String, dynamic> toJson() => {
        'evaluatedCount': evaluatedCount,
        'honoredCount': honoredCount,
        'adaptationRate': adaptationRate,
      };
}

/// Aggregated feedback adaptation metrics across snoozes, dismissals, and
/// persona preference changes.
class FeedbackAdaptationMetricsReport {
  const FeedbackAdaptationMetricsReport({
    required this.totalEvaluated,
    required this.totalHonored,
    required this.byType,
  });

  final int totalEvaluated;
  final int totalHonored;
  final Map<FeedbackDirectiveType, FeedbackCategoryMetrics> byType;

  double? get adaptationRate =>
      totalEvaluated > 0 ? totalHonored / totalEvaluated : null;

  Map<String, dynamic> toJson() => {
        'totalEvaluated': totalEvaluated,
        'totalHonored': totalHonored,
        'adaptationRate': adaptationRate,
        'byType': {
          for (final entry in byType.entries)
            entry.key.wireValue: entry.value.toJson(),
        },
      };
}

/// Baseline metadata describing the measurement period and sample sizes.
class WeeklyBaselineMetadata {
  const WeeklyBaselineMetadata({
    required this.windowStartDateKey,
    required this.windowEndDateKey,
    required this.windowDays,
    required this.generatedAt,
    required this.status,
    required this.daysWithObservedActivity,
    required this.totalPersonaDeliveries,
    required this.contextualNudgeDeliveries,
    required this.dailyGreetingDeliveries,
    required this.relevanceSamples,
    required this.reminderDeliveries,
    required this.reminderOpens,
    required this.feedbackEvaluations,
  });

  final String windowStartDateKey;
  final String windowEndDateKey;
  final int windowDays;
  final DateTime generatedAt;
  final BaselineStatus status;
  final int daysWithObservedActivity;
  final int totalPersonaDeliveries;
  final int contextualNudgeDeliveries;
  final int dailyGreetingDeliveries;
  final int relevanceSamples;
  final int reminderDeliveries;
  final int reminderOpens;
  final int feedbackEvaluations;

  Map<String, dynamic> toJson() => {
        'windowStartDateKey': windowStartDateKey,
        'windowEndDateKey': windowEndDateKey,
        'windowDays': windowDays,
        'generatedAt': generatedAt.toUtc().toIso8601String(),
        'status': status.wireValue,
        'sampleSizes': {
          'daysWithObservedActivity': daysWithObservedActivity,
          'totalPersonaDeliveries': totalPersonaDeliveries,
          'contextualNudgeDeliveries': contextualNudgeDeliveries,
          'dailyGreetingDeliveries': dailyGreetingDeliveries,
          'relevanceSamples': relevanceSamples,
          'reminderDeliveries': reminderDeliveries,
          'reminderOpens': reminderOpens,
          'feedbackEvaluations': feedbackEvaluations,
        },
      };
}

/// Complete privacy-safe weekly persona effectiveness and reliability report.
///
/// Reports `contextual_nudge` and `daily_greeting` separately, establishes
/// baseline status with sample sizes rather than hardcoded targets, and
/// contains zero raw note or conversation text.
class PersonaWeeklyMetricsReport {
  const PersonaWeeklyMetricsReport({
    required this.userId,
    required this.baseline,
    required this.dailyReach,
    required this.contextualNudges,
    required this.dailyGreetings,
    required this.overallPersona,
    required this.reminderReliability,
    required this.feedbackAdaptation,
  });

  final String userId;
  final WeeklyBaselineMetadata baseline;
  final DailyReachMetricsReport dailyReach;
  final PersonaKindMetricsReport contextualNudges;
  final PersonaKindMetricsReport dailyGreetings;
  final PersonaKindMetricsReport overallPersona;
  final ReminderReliabilityMetricsReport reminderReliability;
  final FeedbackAdaptationMetricsReport feedbackAdaptation;

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'userId': userId,
        'baseline': baseline.toJson(),
        'dailyReach': dailyReach.toJson(),
        'byMessageKind': {
          PersonaMessageKind.contextualNudge.wireValue:
              contextualNudges.toJson(),
          PersonaMessageKind.dailyGreeting.wireValue: dailyGreetings.toJson(),
        },
        'overallPersona': overallPersona.toJson(),
        'reminderReliability': reminderReliability.toJson(),
        'feedbackAdaptation': feedbackAdaptation.toJson(),
      };

  /// Deterministic privacy-safe Markdown summary suitable for local export or
  /// diagnostics. Contains zero note contents or conversation transcripts.
  String toSummaryMarkdown() {
    String pct(double? value) =>
        value == null ? 'n/a' : '${(value * 100).toStringAsFixed(1)}%';

    final lines = <String>[
      '# Weekly Persona Effectiveness Baseline',
      '- Period: ${baseline.windowStartDateKey} to ${baseline.windowEndDateKey} (${baseline.windowDays} days)',
      '- Baseline status: ${baseline.status.wireValue}',
      '- Samples: deliveries=${baseline.totalPersonaDeliveries} '
          '(contextual_nudge=${baseline.contextualNudgeDeliveries}, '
          'daily_greeting=${baseline.dailyGreetingDeliveries}), '
          'relevance=${baseline.relevanceSamples}, '
          'reminders=${baseline.reminderDeliveries} (taps=${baseline.reminderOpens}), '
          'feedback=${baseline.feedbackEvaluations}',
      '',
      '## 1. Daily Reach',
      '- Android delivery days: ${dailyReach.daysWithAndroidDelivery}/${dailyReach.windowDays} (${pct(dailyReach.dailyReachRate)})',
      '- Background/lock-screen delivery days: ${dailyReach.daysWithBackgroundDelivery}/${dailyReach.windowDays} (${pct(dailyReach.backgroundReachRate)})',
      '- Days with contextual_nudge: ${dailyReach.daysWithContextualNudge}',
      '- Days with daily_greeting: ${dailyReach.daysWithDailyGreeting}',
      '',
      '## 2. Meaningful Return Rate (excludes open-only)',
      '- contextual_nudge: ${contextualNudges.meaningfulReturnCount}/${contextualNudges.deliveredCount} (${pct(contextualNudges.meaningfulReturnRate)}) | opens: ${contextualNudges.notificationOpenedCount} (${pct(contextualNudges.notificationOpenRate)})',
      '- daily_greeting: ${dailyGreetings.meaningfulReturnCount}/${dailyGreetings.deliveredCount} (${pct(dailyGreetings.meaningfulReturnRate)}) | opens: ${dailyGreetings.notificationOpenedCount} (${pct(dailyGreetings.notificationOpenRate)})',
      '- overall: ${overallPersona.meaningfulReturnCount}/${overallPersona.deliveredCount} (${pct(overallPersona.meaningfulReturnRate)})',
      '',
      '## 3. Context Relevance',
      '- contextual_nudge: ${contextualNudges.contextRelevantCount}/${contextualNudges.relevanceSampleCount} (${pct(contextualNudges.contextRelevanceRate)})',
      '- daily_greeting: ${dailyGreetings.contextRelevantCount}/${dailyGreetings.relevanceSampleCount} (${pct(dailyGreetings.contextRelevanceRate)})',
      '',
      '## 4. Reminder Reliability',
      '- On-time: ${reminderReliability.onTimeCount}/${reminderReliability.totalTrackedDeliveries} (${pct(reminderReliability.onTimeDeliveryRate)})',
      '- Late: ${reminderReliability.lateCount} | Missed: ${reminderReliability.missedCount} | Duplicate: ${reminderReliability.duplicateCount}',
      '- Correct target open rate: ${reminderReliability.correctTargetOpenCount}/${reminderReliability.tappedCount} (${pct(reminderReliability.correctTargetOpenRate)})',
      '',
      '## 5. Feedback Adaptation',
      '- Overall honored: ${feedbackAdaptation.totalHonored}/${feedbackAdaptation.totalEvaluated} (${pct(feedbackAdaptation.adaptationRate)})',
      for (final type in FeedbackDirectiveType.values)
        '- ${type.wireValue}: ${feedbackAdaptation.byType[type]?.honoredCount ?? 0}/${feedbackAdaptation.byType[type]?.evaluatedCount ?? 0} (${pct(feedbackAdaptation.byType[type]?.adaptationRate)})',
    ];
    return lines.join('\n');
  }
}
