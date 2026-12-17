import 'package:memex/domain/models/re_engagement_metrics.dart';

/// Deterministic local aggregator for weekly re-engagement and reminder
/// reliability metrics. Uses zero LLM calls and operates strictly on
/// privacy-safe [ReEngagementMetricEvent] records.
class ReEngagementMetricsAggregator {
  const ReEngagementMetricsAggregator._();

  /// Aggregates [events] over the inclusive local-calendar window of
  /// [windowDays] days ending on [windowEndLocal].
  ///
  /// Meaningful returns occurring up to [meaningfulReturnWindow] (24h default)
  /// after a persona delivery inside the window are attributed to that
  /// delivery even if they cross midnight past [windowEndLocal].
  static WeeklyReEngagementSummary aggregateWeekly({
    required Iterable<ReEngagementMetricEvent> events,
    required DateTime windowEndLocal,
    int windowDays = 7,
    Duration meaningfulReturnWindow = kMeaningfulReturnWindow,
    int reminderOnTimeThresholdSeconds = kReminderOnTimeThresholdSeconds,
    DateTime? generatedAtUtc,
  }) {
    if (windowDays <= 0) {
      throw ArgumentError.value(windowDays, 'windowDays', 'must be >= 1');
    }
    final normalizedEnd = DateTime(
      windowEndLocal.year,
      windowEndLocal.month,
      windowEndLocal.day,
    );
    final normalizedStart = normalizedEnd.subtract(
      Duration(days: windowDays - 1),
    );
    final startKey = formatMetricsLocalDateKey(normalizedStart);
    final endKey = formatMetricsLocalDateKey(normalizedEnd);

    final sortedEvents = events.toList()
      ..sort((a, b) {
        final timeCmp = a.occurredAtUtc.compareTo(b.occurredAtUtc);
        if (timeCmp != 0) return timeCmp;
        return a.eventId.compareTo(b.eventId);
      });

    final contextualAcc = _PersonaKindAccumulator(
      PersonaMessageKind.contextualNudge,
    );
    final greetingAcc = _PersonaKindAccumulator(
      PersonaMessageKind.dailyGreeting,
    );
    final allReachDays = <String>{};

    // Tracks earliest delivery timestamp + kind per episodeId within the window.
    final deliveredEpisodes = <String, _DeliveredEpisode>{};
    var totalProcessed = 0;

    // Pass 1: Persona deliveries inside the local-date window.
    for (final event in sortedEvents) {
      if (!_isDateKeyInWindow(event.localDateKey, startKey, endKey)) continue;
      if (event.family != ReEngagementEventFamily.personaDelivery) continue;
      totalProcessed++;

      final kind = event.messageKind ?? PersonaMessageKind.dailyGreeting;
      final acc = kind == PersonaMessageKind.contextualNudge
          ? contextualAcc
          : greetingAcc;
      final outcome = PersonaDeliveryOutcome.tryFromWire(event.outcome);
      if (outcome == null) continue;

      switch (outcome) {
        case PersonaDeliveryOutcome.delivered:
        case PersonaDeliveryOutcome.reconciled:
          acc.deliveredCount++;
          acc.reachedDays.add(event.localDateKey);
          allReachDays.add(event.localDateKey);
          if (outcome == PersonaDeliveryOutcome.reconciled) {
            acc.reconciledCount++;
          }
          if (event.screenLocked == true) {
            acc.screenLockedDeliveryCount++;
          }
          if (event.hasReferenceLink == true) {
            acc.referenceLinkPresentCount++;
          }
          final episodeId = event.episodeId;
          if (episodeId != null && !deliveredEpisodes.containsKey(episodeId)) {
            deliveredEpisodes[episodeId] = _DeliveredEpisode(
              episodeId: episodeId,
              messageKind: kind,
              deliveredAtUtc: event.occurredAtUtc,
            );
          }
          break;
        case PersonaDeliveryOutcome.historyOnlyBlocked:
          acc.historyOnlyBlockedCount++;
          break;
        case PersonaDeliveryOutcome.suppressedQuietHours:
        case PersonaDeliveryOutcome.suppressedDisabled:
        case PersonaDeliveryOutcome.failed:
          break;
      }
    }

    // Tracks latest relevance verdict per episodeId so repeated taps don't double count.
    final relevanceByEpisode =
        <String, ({PersonaMessageKind kind, bool isRelevant})>{};
    // Tracks un-episoded relevance samples if any.
    final standaloneRelevance =
        <({PersonaMessageKind kind, bool isRelevant})>[];

    // Reminder reliability accumulators.
    var reminderScheduled = 0;
    var reminderOnTimeDelivered = 0;
    var reminderLate = 0;
    var reminderMissed = 0;
    var reminderDuplicate = 0;
    var reminderTapMatched = 0;
    var reminderTapMismatched = 0;
    var reminderCancelled = 0;

    // Maps reminder delivery key ("taskId|scheduledAtUtc") -> whether on-time.
    final deliveredReminderKeys = <String, bool>{};
    // Tracks on-time delivered reminder keys that also had a verified tap.
    final onTimeTapVerifiedKeys = <String>{};
    // Maps taskId -> latest on-time delivery key (fallback when tap omits scheduledAtUtc).
    final latestOnTimeKeyByTaskId = <String, String>{};

    // Feedback adaptation accumulators.
    var snoozeCount = 0;
    var dismissalCount = 0;
    var quietHoursSuppressedCount = 0;
    var quietHoursViolatedCount = 0;
    var preferenceCompliantCount = 0;
    var preferenceViolatedCount = 0;

    // Pass 2: Attribution, relevance, reminders, and feedback adaptation.
    for (final event in sortedEvents) {
      final inWindow = _isDateKeyInWindow(event.localDateKey, startKey, endKey);

      switch (event.family) {
        case ReEngagementEventFamily.personaDelivery:
          // Already processed in Pass 1.
          break;

        case ReEngagementEventFamily.notificationOpen:
          if (!inWindow) continue;
          totalProcessed++;
          final resolvedKind = _resolveKind(event, deliveredEpisodes);
          final acc = resolvedKind == PersonaMessageKind.contextualNudge
              ? contextualAcc
              : greetingAcc;
          // Notification open alone NEVER increments meaningfulReturnCount.
          acc.notificationOpenCount++;
          break;

        case ReEngagementEventFamily.meaningfulReturn:
          final action = MeaningfulReturnAction.tryFromWire(event.outcome);
          if (action == null) continue;
          final episodeId = event.episodeId;
          final delivered =
              episodeId != null ? deliveredEpisodes[episodeId] : null;
          if (delivered == null) {
            continue;
          }
          final elapsed = event.occurredAtUtc.difference(
            delivered.deliveredAtUtc,
          );
          if (elapsed.isNegative || elapsed > meaningfulReturnWindow) {
            continue;
          }
          totalProcessed++;
          final acc =
              delivered.messageKind == PersonaMessageKind.contextualNudge
                  ? contextualAcc
                  : greetingAcc;
          acc.meaningfulReturnEpisodes.add(episodeId!);
          acc.meaningfulReturnByAction[action.wireValue] =
              (acc.meaningfulReturnByAction[action.wireValue] ?? 0) + 1;
          break;

        case ReEngagementEventFamily.contextRelevance:
          if (!inWindow) continue;
          totalProcessed++;
          final resolvedKind = _resolveKind(event, deliveredEpisodes);
          final outcome = ContextRelevanceOutcome.tryFromWire(event.outcome);
          final isRelevant = event.isRelevant ??
              (outcome == ContextRelevanceOutcome.thumbsUp
                  ? true
                  : outcome == ContextRelevanceOutcome.thumbsDown
                      ? false
                      : null);
          if (isRelevant == null) continue;
          final episodeId = event.episodeId;
          if (episodeId != null) {
            relevanceByEpisode[episodeId] = (
              kind: resolvedKind,
              isRelevant: isRelevant,
            );
          } else {
            standaloneRelevance.add((
              kind: resolvedKind,
              isRelevant: isRelevant,
            ));
          }
          break;

        case ReEngagementEventFamily.reminderLifecycle:
          if (!inWindow) continue;
          totalProcessed++;
          final outcome = ReminderLifecycleOutcome.tryFromWire(event.outcome);
          if (outcome == null) continue;
          final deliveryKey = _reminderDeliveryKey(event);

          switch (outcome) {
            case ReminderLifecycleOutcome.scheduled:
              reminderScheduled++;
              break;
            case ReminderLifecycleOutcome.deliveredOnTime:
              if (deliveryKey != null &&
                  deliveredReminderKeys.containsKey(deliveryKey)) {
                reminderDuplicate++;
              } else {
                final delta = event.deliveryDeltaSeconds;
                final isLateByDelta =
                    delta != null && delta > reminderOnTimeThresholdSeconds;
                if (isLateByDelta) {
                  reminderLate++;
                  if (deliveryKey != null) {
                    deliveredReminderKeys[deliveryKey] = false;
                  }
                } else {
                  reminderOnTimeDelivered++;
                  if (deliveryKey != null) {
                    deliveredReminderKeys[deliveryKey] = true;
                    if (event.taskId != null) {
                      latestOnTimeKeyByTaskId[event.taskId!] = deliveryKey;
                    }
                  }
                }
              }
              break;
            case ReminderLifecycleOutcome.deliveredLate:
              if (deliveryKey != null &&
                  deliveredReminderKeys.containsKey(deliveryKey)) {
                reminderDuplicate++;
              } else {
                reminderLate++;
                if (deliveryKey != null) {
                  deliveredReminderKeys[deliveryKey] = false;
                }
              }
              break;
            case ReminderLifecycleOutcome.missed:
              reminderMissed++;
              break;
            case ReminderLifecycleOutcome.duplicate:
              reminderDuplicate++;
              break;
            case ReminderLifecycleOutcome.tapVerified:
              if (event.tapTargetMatched == false) {
                reminderTapMismatched++;
              } else {
                reminderTapMatched++;
                final matchedKey = _findMatchingOnTimeKey(
                  event,
                  deliveryKey,
                  deliveredReminderKeys,
                  latestOnTimeKeyByTaskId,
                );
                if (matchedKey != null) {
                  onTimeTapVerifiedKeys.add(matchedKey);
                }
              }
              break;
            case ReminderLifecycleOutcome.tapMismatch:
              reminderTapMismatched++;
              break;
            case ReminderLifecycleOutcome.cancelled:
              reminderCancelled++;
              break;
          }
          break;

        case ReEngagementEventFamily.feedbackAdaptation:
          if (!inWindow) continue;
          totalProcessed++;
          final outcome = FeedbackAdaptationOutcome.tryFromWire(event.outcome);
          if (outcome == null) continue;
          switch (outcome) {
            case FeedbackAdaptationOutcome.snooze:
              snoozeCount++;
              break;
            case FeedbackAdaptationOutcome.dismissal:
              dismissalCount++;
              break;
            case FeedbackAdaptationOutcome.quietHoursSuppressed:
              quietHoursSuppressedCount++;
              break;
            case FeedbackAdaptationOutcome.quietHoursViolated:
              quietHoursViolatedCount++;
              break;
            case FeedbackAdaptationOutcome.preferenceCompliant:
              preferenceCompliantCount++;
              break;
            case FeedbackAdaptationOutcome.preferenceViolated:
              preferenceViolatedCount++;
              break;
          }
          break;
      }
    }

    for (final sample in relevanceByEpisode.values) {
      final acc = sample.kind == PersonaMessageKind.contextualNudge
          ? contextualAcc
          : greetingAcc;
      acc.relevanceSampleCount++;
      if (sample.isRelevant) {
        acc.relevantCount++;
      } else {
        acc.notRelevantCount++;
      }
    }
    for (final sample in standaloneRelevance) {
      final acc = sample.kind == PersonaMessageKind.contextualNudge
          ? contextualAcc
          : greetingAcc;
      acc.relevanceSampleCount++;
      if (sample.isRelevant) {
        acc.relevantCount++;
      } else {
        acc.notRelevantCount++;
      }
    }

    final reminderDenominator =
        reminderOnTimeDelivered + reminderLate + reminderMissed;
    final onTimeTapVerifiedCount = onTimeTapVerifiedKeys.length;
    final reminderSummary = ReminderReliabilityWeeklyMetrics(
      scheduledCount: reminderScheduled,
      onTimeDeliveredCount: reminderOnTimeDelivered,
      onTimeTapVerifiedCount: onTimeTapVerifiedCount,
      lateCount: reminderLate,
      missedCount: reminderMissed,
      duplicateCount: reminderDuplicate,
      tapTargetMatchedCount: reminderTapMatched,
      tapTargetMismatchedCount: reminderTapMismatched,
      cancelledCount: reminderCancelled,
      onTimeRate: _safeRate(reminderOnTimeDelivered, reminderDenominator),
      onTimeTapVerifiedRate: _safeRate(
        onTimeTapVerifiedCount,
        reminderDenominator,
      ),
    );

    final quietHoursTotal = quietHoursSuppressedCount + quietHoursViolatedCount;
    final preferenceTotal = preferenceCompliantCount + preferenceViolatedCount;
    final feedbackSummary = FeedbackAdaptationWeeklyMetrics(
      snoozeCount: snoozeCount,
      dismissalCount: dismissalCount,
      quietHoursSuppressedCount: quietHoursSuppressedCount,
      quietHoursViolatedCount: quietHoursViolatedCount,
      preferenceCompliantCount: preferenceCompliantCount,
      preferenceViolatedCount: preferenceViolatedCount,
      quietHoursComplianceRate: _safeRate(
        quietHoursSuppressedCount,
        quietHoursTotal,
      ),
      preferenceComplianceRate: _safeRate(
        preferenceCompliantCount,
        preferenceTotal,
      ),
    );

    return WeeklyReEngagementSummary(
      windowStartLocalDate: startKey,
      windowEndLocalDate: endKey,
      windowDays: windowDays,
      generatedAtUtc: (generatedAtUtc ?? DateTime.now()).toUtc(),
      totalEventsProcessed: totalProcessed,
      dailyReachDays: allReachDays.length,
      contextualNudge: contextualAcc.toMetrics(),
      dailyGreeting: greetingAcc.toMetrics(),
      reminderReliability: reminderSummary,
      feedbackAdaptation: feedbackSummary,
    );
  }

  static bool _isDateKeyInWindow(
    String dateKey,
    String startKey,
    String endKey,
  ) {
    return dateKey.compareTo(startKey) >= 0 && dateKey.compareTo(endKey) <= 0;
  }

  static PersonaMessageKind _resolveKind(
    ReEngagementMetricEvent event,
    Map<String, _DeliveredEpisode> deliveredEpisodes,
  ) {
    if (event.messageKind != null) return event.messageKind!;
    final episodeId = event.episodeId;
    if (episodeId != null) {
      final delivered = deliveredEpisodes[episodeId];
      if (delivered != null) return delivered.messageKind;
    }
    return PersonaMessageKind.dailyGreeting;
  }

  static String? _reminderDeliveryKey(ReEngagementMetricEvent event) {
    final taskId = event.taskId;
    if (taskId == null || taskId.isEmpty) return null;
    final scheduled = event.scheduledAtUtc?.toUtc().toIso8601String();
    if (scheduled != null) {
      return '$taskId|$scheduled';
    }
    return '$taskId|${event.localDateKey}';
  }

  static String? _findMatchingOnTimeKey(
    ReEngagementMetricEvent event,
    String? exactKey,
    Map<String, bool> deliveredReminderKeys,
    Map<String, String> latestOnTimeKeyByTaskId,
  ) {
    if (exactKey != null && deliveredReminderKeys[exactKey] == true) {
      return exactKey;
    }
    final taskId = event.taskId;
    if (taskId != null) {
      final latest = latestOnTimeKeyByTaskId[taskId];
      if (latest != null && deliveredReminderKeys[latest] == true) {
        return latest;
      }
    }
    return null;
  }

  static double _safeRate(int numerator, int denominator) {
    if (denominator <= 0) return 0.0;
    return numerator / denominator;
  }
}

class _DeliveredEpisode {
  const _DeliveredEpisode({
    required this.episodeId,
    required this.messageKind,
    required this.deliveredAtUtc,
  });

  final String episodeId;
  final PersonaMessageKind messageKind;
  final DateTime deliveredAtUtc;
}

class _PersonaKindAccumulator {
  _PersonaKindAccumulator(this.messageKind);

  final PersonaMessageKind messageKind;
  int deliveredCount = 0;
  final Set<String> reachedDays = {};
  int historyOnlyBlockedCount = 0;
  int reconciledCount = 0;
  int screenLockedDeliveryCount = 0;
  int notificationOpenCount = 0;
  final Set<String> meaningfulReturnEpisodes = {};
  final Map<String, int> meaningfulReturnByAction = {
    for (final action in MeaningfulReturnAction.values) action.wireValue: 0,
  };
  int relevanceSampleCount = 0;
  int relevantCount = 0;
  int notRelevantCount = 0;
  int referenceLinkPresentCount = 0;

  PersonaKindWeeklyMetrics toMetrics() {
    final meaningfulReturns = meaningfulReturnEpisodes.length;
    return PersonaKindWeeklyMetrics(
      messageKind: messageKind,
      deliveredCount: deliveredCount,
      uniqueDaysReached: reachedDays.length,
      historyOnlyBlockedCount: historyOnlyBlockedCount,
      reconciledCount: reconciledCount,
      screenLockedDeliveryCount: screenLockedDeliveryCount,
      notificationOpenCount: notificationOpenCount,
      meaningfulReturnCount: meaningfulReturns,
      meaningfulReturnRate:
          deliveredCount > 0 ? meaningfulReturns / deliveredCount : 0.0,
      meaningfulReturnByAction: Map<String, int>.unmodifiable(
        meaningfulReturnByAction,
      ),
      relevanceSampleCount: relevanceSampleCount,
      relevantCount: relevantCount,
      notRelevantCount: notRelevantCount,
      relevanceRate:
          relevanceSampleCount > 0 ? relevantCount / relevanceSampleCount : 0.0,
      referenceLinkPresentCount: referenceLinkPresentCount,
      referenceLinkRate:
          deliveredCount > 0 ? referenceLinkPresentCount / deliveredCount : 0.0,
    );
  }
}
