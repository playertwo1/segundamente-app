import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';

/// Deterministic pure aggregator for weekly persona effectiveness and reminder
/// reliability baseline reports.
class PersonaWeeklyMetricsAggregator {
  const PersonaWeeklyMetricsAggregator._();

  static const int defaultWindowDays = 7;

  /// Deterministic lightweight sampling check for context relevance audits.
  ///
  /// Always returns true when [modulus] <= 1. Uses opaque hashing so sampling
  /// is stable across runs without depending on message text.
  static bool shouldSampleForRelevance(
    String messageRefId, {
    int modulus = 3,
  }) {
    if (messageRefId.trim().isEmpty) return false;
    if (modulus <= 1) return true;
    final hash = opaqueMetricHash(messageRefId);
    final bucket = int.tryParse(hash.substring(0, 8), radix: 16) ?? 0;
    return bucket % modulus == 0;
  }

  /// Verifies whether tapping a reminder notification opened the exact
  /// requested task item.
  static ReminderTargetOpenOutcome verifyReminderTargetOpen({
    required String requestedTaskId,
    required TodoNotificationTaskResolution resolution,
    String? openedTaskId,
  }) {
    final normalizedRequested = requestedTaskId.trim();
    if (normalizedRequested.isEmpty) {
      return ReminderTargetOpenOutcome.targetMissing;
    }
    switch (resolution.status) {
      case TodoNotificationTaskStatus.loadFailed:
        return ReminderTargetOpenOutcome.loadFailed;
      case TodoNotificationTaskStatus.missing:
        return ReminderTargetOpenOutcome.targetMissing;
      case TodoNotificationTaskStatus.alreadyCompleted:
        return ReminderTargetOpenOutcome.targetAlreadyCompleted;
      case TodoNotificationTaskStatus.open:
        final actualId = (openedTaskId ?? resolution.item?.id ?? '').trim();
        if (actualId == normalizedRequested) {
          return ReminderTargetOpenOutcome.openedCorrectTarget;
        }
        return ReminderTargetOpenOutcome.wrongTarget;
    }
  }

  /// Builds a privacy-safe weekly baseline report over `[windowEnd - windowDays + 1, windowEnd]`.
  static PersonaWeeklyMetricsReport aggregate({
    required String userId,
    required DateTime now,
    int windowDays = defaultWindowDays,
    List<PersonaDeliveryMetricRecord> deliveries = const [],
    List<PersonaInteractionMetricRecord> interactions = const [],
    List<ContextRelevanceSampleRecord> relevanceSamples = const [],
    List<ReminderDeliveryMetricRecord> reminderDeliveries = const [],
    List<ReminderOpenMetricRecord> reminderOpens = const [],
    List<FeedbackAdaptationRecord> feedbackAdaptations = const [],
  }) {
    final effectiveWindowDays = windowDays < 1 ? defaultWindowDays : windowDays;
    final localEnd = DateTime(now.year, now.month, now.day);
    final localStart =
        localEnd.subtract(Duration(days: effectiveWindowDays - 1));
    final windowEndExclusive = localEnd.add(const Duration(days: 1));
    final windowDateKeys = <String>{
      for (var i = 0; i < effectiveWindowDays; i++)
        _formatDateKey(localStart.add(Duration(days: i))),
    };

    bool inWindowTimestamp(DateTime ts) {
      final local = ts.toLocal();
      return !local.isBefore(localStart) && local.isBefore(windowEndExclusive);
    }

    final scopedDeliveries = [
      for (final d in deliveries)
        if (d.userId == userId &&
            (windowDateKeys.contains(d.localDateKey) ||
                inWindowTimestamp(d.timestamp)))
          d,
    ];

    final scopedInteractions = [
      for (final i in interactions)
        if (i.userId == userId && inWindowTimestamp(i.timestamp)) i,
    ];

    final scopedRelevance = [
      for (final r in relevanceSamples)
        if (r.userId == userId && inWindowTimestamp(r.timestamp)) r,
    ];

    final scopedReminderDeliveries = [
      for (final r in reminderDeliveries)
        if (r.userId == userId && inWindowTimestamp(r.observedAt)) r,
    ];

    final scopedReminderOpens = [
      for (final r in reminderOpens)
        if (r.userId == userId && inWindowTimestamp(r.timestamp)) r,
    ];

    final scopedFeedback = [
      for (final f in feedbackAdaptations)
        if (f.userId == userId && inWindowTimestamp(f.evaluatedAt)) f,
    ];

    // Daily reach across all persona messages (Android deliveries).
    final androidDays = <String>{};
    final backgroundDays = <String>{};
    final contextualDays = <String>{};
    final greetingDays = <String>{};
    final activeObservedDays = <String>{};

    for (final d in scopedDeliveries) {
      activeObservedDays.add(d.localDateKey);
      if (d.deliveredOnAndroid && !d.notificationBlocked) {
        androidDays.add(d.localDateKey);
        if (d.deliveryContext.isBackgroundOrLockScreen) {
          backgroundDays.add(d.localDateKey);
        }
        if (d.kind == PersonaMessageKind.contextualNudge) {
          contextualDays.add(d.localDateKey);
        } else {
          greetingDays.add(d.localDateKey);
        }
      }
    }
    for (final r in scopedReminderDeliveries) {
      activeObservedDays.add(_formatDateKey(r.observedAt.toLocal()));
    }
    for (final f in scopedFeedback) {
      activeObservedDays.add(_formatDateKey(f.evaluatedAt.toLocal()));
    }

    final dailyReach = DailyReachMetricsReport(
      windowDays: effectiveWindowDays,
      daysWithAndroidDelivery: androidDays.length,
      daysWithBackgroundDelivery: backgroundDays.length,
      daysWithContextualNudge: contextualDays.length,
      daysWithDailyGreeting: greetingDays.length,
    );

    final contextualReport = _buildKindReport(
      deliveries: scopedDeliveries
          .where((d) => d.kind == PersonaMessageKind.contextualNudge)
          .toList(growable: false),
      interactions: scopedInteractions
          .where((i) => i.messageKind == PersonaMessageKind.contextualNudge)
          .toList(growable: false),
      relevanceSamples: scopedRelevance
          .where((r) => r.messageKind == PersonaMessageKind.contextualNudge)
          .toList(growable: false),
      windowDays: effectiveWindowDays,
    );

    final greetingReport = _buildKindReport(
      deliveries: scopedDeliveries
          .where((d) => d.kind == PersonaMessageKind.dailyGreeting)
          .toList(growable: false),
      interactions: scopedInteractions
          .where((i) => i.messageKind == PersonaMessageKind.dailyGreeting)
          .toList(growable: false),
      relevanceSamples: scopedRelevance
          .where((r) => r.messageKind == PersonaMessageKind.dailyGreeting)
          .toList(growable: false),
      windowDays: effectiveWindowDays,
    );

    final overallReport = _buildKindReport(
      deliveries: scopedDeliveries,
      interactions: scopedInteractions,
      relevanceSamples: scopedRelevance,
      windowDays: effectiveWindowDays,
    );

    final reminderReport = _buildReminderReport(
      deliveries: scopedReminderDeliveries,
      opens: scopedReminderOpens,
    );

    final feedbackReport = _buildFeedbackReport(scopedFeedback);

    final baselineStatus = _computeBaselineStatus(
      daysObserved: activeObservedDays.length,
      totalDeliveries: scopedDeliveries.length,
      reminderDeliveries: scopedReminderDeliveries.length,
      feedbackEvaluations: scopedFeedback.length,
    );

    final baseline = WeeklyBaselineMetadata(
      windowStartDateKey: _formatDateKey(localStart),
      windowEndDateKey: _formatDateKey(localEnd),
      windowDays: effectiveWindowDays,
      generatedAt: now,
      status: baselineStatus,
      daysWithObservedActivity: activeObservedDays.length,
      totalPersonaDeliveries: scopedDeliveries.length,
      contextualNudgeDeliveries: contextualReport.deliveredCount,
      dailyGreetingDeliveries: greetingReport.deliveredCount,
      relevanceSamples: scopedRelevance.length,
      reminderDeliveries: scopedReminderDeliveries.length,
      reminderOpens: scopedReminderOpens.length,
      feedbackEvaluations: scopedFeedback.length,
    );

    return PersonaWeeklyMetricsReport(
      userId: userId,
      baseline: baseline,
      dailyReach: dailyReach,
      contextualNudges: contextualReport,
      dailyGreetings: greetingReport,
      overallPersona: overallReport,
      reminderReliability: reminderReport,
      feedbackAdaptation: feedbackReport,
    );
  }

  static PersonaKindMetricsReport _buildKindReport({
    required List<PersonaDeliveryMetricRecord> deliveries,
    required List<PersonaInteractionMetricRecord> interactions,
    required List<ContextRelevanceSampleRecord> relevanceSamples,
    required int windowDays,
  }) {
    final deliveredMessageIds = <String>{};
    final androidDays = <String>{};
    var deliveredOnAndroidCount = 0;
    var deliveredInBackgroundCount = 0;

    for (final d in deliveries) {
      deliveredMessageIds.add(d.messageRefId);
      if (d.deliveredOnAndroid && !d.notificationBlocked) {
        deliveredOnAndroidCount++;
        androidDays.add(d.localDateKey);
        if (d.deliveryContext.isBackgroundOrLockScreen) {
          deliveredInBackgroundCount++;
        }
      }
    }

    final openedMessageIds = <String>{};
    final meaningfulReturnMessageIds = <String>{};
    final actionCounts = <PersonaReturnAction, int>{
      for (final action in PersonaReturnAction.values) action: 0,
    };

    for (final interaction in interactions) {
      if (deliveredMessageIds.isNotEmpty &&
          !deliveredMessageIds.contains(interaction.messageRefId)) {
        continue;
      }
      if (interaction.isNotificationOpenOnly) {
        // Track notification opens separately; NEVER count as meaningful return.
        openedMessageIds.add(interaction.messageRefId);
      } else if (interaction.isMeaningfulReturn) {
        meaningfulReturnMessageIds.add(interaction.messageRefId);
        final action = interaction.returnAction!;
        actionCounts[action] = (actionCounts[action] ?? 0) + 1;
      }
    }

    var rightTargetCount = 0;
    var clearWhyNowCount = 0;
    var contextRelevantCount = 0;
    for (final sample in relevanceSamples) {
      if (sample.rightTarget) rightTargetCount++;
      if (sample.clearWhyNow) clearWhyNowCount++;
      if (sample.isRelevant) contextRelevantCount++;
    }

    return PersonaKindMetricsReport(
      deliveredCount: deliveredMessageIds.length,
      deliveredOnAndroidCount: deliveredOnAndroidCount,
      deliveredInBackgroundCount: deliveredInBackgroundCount,
      daysWithAndroidDelivery: androidDays.length,
      windowDays: windowDays,
      notificationOpenedCount: openedMessageIds.length,
      meaningfulReturnCount: meaningfulReturnMessageIds.length,
      returnActionCounts: Map.unmodifiable(actionCounts),
      relevanceSampleCount: relevanceSamples.length,
      rightTargetCount: rightTargetCount,
      clearWhyNowCount: clearWhyNowCount,
      contextRelevantCount: contextRelevantCount,
    );
  }

  static ReminderReliabilityMetricsReport _buildReminderReport({
    required List<ReminderDeliveryMetricRecord> deliveries,
    required List<ReminderOpenMetricRecord> opens,
  }) {
    var onTimeCount = 0;
    var lateCount = 0;
    var missedCount = 0;
    var duplicateCount = 0;

    final statusByOccurrence = <String, ReminderDeliveryStatus>{};
    for (final delivery in deliveries) {
      switch (delivery.status) {
        case ReminderDeliveryStatus.onTime:
          onTimeCount++;
        case ReminderDeliveryStatus.late:
          lateCount++;
        case ReminderDeliveryStatus.missed:
          missedCount++;
        case ReminderDeliveryStatus.duplicate:
          duplicateCount++;
      }
      if (delivery.occurrenceKey.isNotEmpty) {
        // Preserve non-duplicate primary status when correlating taps.
        statusByOccurrence.putIfAbsent(
          delivery.occurrenceKey,
          () => delivery.status,
        );
      }
    }

    var correctTargetOpenCount = 0;
    var wrongTargetOpenCount = 0;
    var missingOrCompletedTargetCount = 0;
    var loadFailedOpenCount = 0;
    var onTimeAndCorrectTargetCount = 0;
    var tappedWithDeliveryStatusCount = 0;

    for (final open in opens) {
      switch (open.outcome) {
        case ReminderTargetOpenOutcome.openedCorrectTarget:
          correctTargetOpenCount++;
        case ReminderTargetOpenOutcome.wrongTarget:
          wrongTargetOpenCount++;
        case ReminderTargetOpenOutcome.targetMissing:
        case ReminderTargetOpenOutcome.targetAlreadyCompleted:
          missingOrCompletedTargetCount++;
        case ReminderTargetOpenOutcome.loadFailed:
          loadFailedOpenCount++;
      }
      final occurrenceKey = open.occurrenceKey;
      if (occurrenceKey != null &&
          statusByOccurrence.containsKey(occurrenceKey)) {
        tappedWithDeliveryStatusCount++;
        if (open.openedCorrectTarget &&
            statusByOccurrence[occurrenceKey] ==
                ReminderDeliveryStatus.onTime) {
          onTimeAndCorrectTargetCount++;
        }
      }
    }

    return ReminderReliabilityMetricsReport(
      totalTrackedDeliveries: deliveries.length,
      onTimeCount: onTimeCount,
      lateCount: lateCount,
      missedCount: missedCount,
      duplicateCount: duplicateCount,
      tappedCount: opens.length,
      correctTargetOpenCount: correctTargetOpenCount,
      wrongTargetOpenCount: wrongTargetOpenCount,
      missingOrCompletedTargetCount: missingOrCompletedTargetCount,
      loadFailedOpenCount: loadFailedOpenCount,
      onTimeAndCorrectTargetCount: onTimeAndCorrectTargetCount,
      tappedWithDeliveryStatusCount: tappedWithDeliveryStatusCount,
    );
  }

  static FeedbackAdaptationMetricsReport _buildFeedbackReport(
    List<FeedbackAdaptationRecord> records,
  ) {
    final evaluatedByType = <FeedbackDirectiveType, int>{
      for (final t in FeedbackDirectiveType.values) t: 0,
    };
    final honoredByType = <FeedbackDirectiveType, int>{
      for (final t in FeedbackDirectiveType.values) t: 0,
    };

    var totalHonored = 0;
    for (final record in records) {
      evaluatedByType[record.type] = (evaluatedByType[record.type] ?? 0) + 1;
      if (record.honored) {
        totalHonored++;
        honoredByType[record.type] = (honoredByType[record.type] ?? 0) + 1;
      }
    }

    return FeedbackAdaptationMetricsReport(
      totalEvaluated: records.length,
      totalHonored: totalHonored,
      byType: Map.unmodifiable({
        for (final type in FeedbackDirectiveType.values)
          type: FeedbackCategoryMetrics(
            evaluatedCount: evaluatedByType[type] ?? 0,
            honoredCount: honoredByType[type] ?? 0,
          ),
      }),
    );
  }

  static BaselineStatus _computeBaselineStatus({
    required int daysObserved,
    required int totalDeliveries,
    required int reminderDeliveries,
    required int feedbackEvaluations,
  }) {
    final totalSignals =
        totalDeliveries + reminderDeliveries + feedbackEvaluations;
    if (totalSignals == 0 || daysObserved == 0) {
      return BaselineStatus.insufficientData;
    }
    if (daysObserved >= 5 && totalDeliveries >= 5) {
      return BaselineStatus.established;
    }
    return BaselineStatus.establishing;
  }

  static String _formatDateKey(DateTime localDate) {
    final y = localDate.year.toString().padLeft(4, '0');
    final m = localDate.month.toString().padLeft(2, '0');
    final d = localDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
