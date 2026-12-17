import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/re_engagement_metrics.dart';
import 'package:memex/domain/use_cases/re_engagement_metrics_aggregator.dart';

void main() {
  ReEngagementMetricEvent makeEvent({
    required String id,
    required ReEngagementEventFamily family,
    required DateTime utc,
    required String localDateKey,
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
    return ReEngagementMetricEvent(
      eventId: id,
      family: family,
      occurredAtUtc: utc,
      occurredAtLocal: '${localDateKey}T09:00:00+00:00',
      localDateKey: localDateKey,
      timezoneOffsetMinutes: 0,
      outcome: outcome,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      taskId: taskId,
      factId: factId,
      screenLocked: screenLocked,
      hasReferenceLink: hasReferenceLink,
      isRelevant: isRelevant,
      scheduledAtUtc: scheduledAtUtc,
      deliveryDeltaSeconds: deliveryDeltaSeconds,
      tapTargetMatched: tapTargetMatched,
      withinQuietHours: withinQuietHours,
      preferenceCompliant: preferenceCompliant,
    );
  }

  group('ReEngagementMetricsAggregator', () {
    test(
      'separates contextual_nudge and daily_greeting and excludes notification-open-only from meaningful return rate',
      () {
        final events = [
          // Day 1: contextual nudge delivered (screen-locked, with ref link)
          makeEvent(
            id: 'd1',
            family: ReEngagementEventFamily.personaDelivery,
            utc: DateTime.utc(2026, 5, 1, 9, 0),
            localDateKey: '2026-05-01',
            outcome: PersonaDeliveryOutcome.delivered.wireValue,
            messageKind: PersonaMessageKind.contextualNudge,
            episodeId: 'ep_ctx_1',
            characterId: 'char_1',
            factId: '2026/04/30.md#ts_1',
            screenLocked: true,
            hasReferenceLink: true,
          ),
          // Notification open alone on ep_ctx_1 -> must NOT count as meaningful return
          makeEvent(
            id: 'o1',
            family: ReEngagementEventFamily.notificationOpen,
            utc: DateTime.utc(2026, 5, 1, 9, 5),
            localDateKey: '2026-05-01',
            outcome: NotificationOpenOutcome.notificationOpenOnly.wireValue,
            messageKind: PersonaMessageKind.contextualNudge,
            episodeId: 'ep_ctx_1',
          ),
          // Meaningful return (reply) within 24h on ep_ctx_1
          makeEvent(
            id: 'r1',
            family: ReEngagementEventFamily.meaningfulReturn,
            utc: DateTime.utc(2026, 5, 1, 11, 0),
            localDateKey: '2026-05-01',
            outcome: MeaningfulReturnAction.reply.wireValue,
            episodeId: 'ep_ctx_1',
          ),
          // Second action (note_revisit) on same episode within 24h -> episode counted once for rate, action tracked
          makeEvent(
            id: 'r2',
            family: ReEngagementEventFamily.meaningfulReturn,
            utc: DateTime.utc(2026, 5, 1, 11, 15),
            localDateKey: '2026-05-01',
            outcome: MeaningfulReturnAction.noteRevisit.wireValue,
            episodeId: 'ep_ctx_1',
          ),
          // Day 2: second contextual nudge, ONLY notification open + late (>24h) return
          makeEvent(
            id: 'd2',
            family: ReEngagementEventFamily.personaDelivery,
            utc: DateTime.utc(2026, 5, 2, 9, 0),
            localDateKey: '2026-05-02',
            outcome: PersonaDeliveryOutcome.delivered.wireValue,
            messageKind: PersonaMessageKind.contextualNudge,
            episodeId: 'ep_ctx_2',
            characterId: 'char_1',
            hasReferenceLink: false,
          ),
          makeEvent(
            id: 'o2',
            family: ReEngagementEventFamily.notificationOpen,
            utc: DateTime.utc(2026, 5, 2, 9, 2),
            localDateKey: '2026-05-02',
            outcome: NotificationOpenOutcome.notificationOpenOnly.wireValue,
            episodeId: 'ep_ctx_2',
          ),
          // After 24h -> excluded from meaningful return
          makeEvent(
            id: 'r3_too_late',
            family: ReEngagementEventFamily.meaningfulReturn,
            utc: DateTime.utc(2026, 5, 3, 9, 1),
            localDateKey: '2026-05-03',
            outcome: MeaningfulReturnAction.ideaEdit.wireValue,
            episodeId: 'ep_ctx_2',
          ),
          // Day 3: daily greeting delivered, ONLY notification open (zero meaningful returns)
          makeEvent(
            id: 'd3',
            family: ReEngagementEventFamily.personaDelivery,
            utc: DateTime.utc(2026, 5, 3, 9, 0),
            localDateKey: '2026-05-03',
            outcome: PersonaDeliveryOutcome.delivered.wireValue,
            messageKind: PersonaMessageKind.dailyGreeting,
            episodeId: 'ep_greet_1',
            characterId: 'char_1',
            screenLocked: false,
            hasReferenceLink: false,
          ),
          makeEvent(
            id: 'o3',
            family: ReEngagementEventFamily.notificationOpen,
            utc: DateTime.utc(2026, 5, 3, 9, 10),
            localDateKey: '2026-05-03',
            outcome: NotificationOpenOutcome.notificationOpenOnly.wireValue,
            messageKind: PersonaMessageKind.dailyGreeting,
            episodeId: 'ep_greet_1',
          ),
          // Relevance samples: thumbs up on ep_ctx_1, thumbs down on ep_greet_1
          makeEvent(
            id: 'rel1',
            family: ReEngagementEventFamily.contextRelevance,
            utc: DateTime.utc(2026, 5, 1, 10, 0),
            localDateKey: '2026-05-01',
            outcome: ContextRelevanceOutcome.thumbsUp.wireValue,
            episodeId: 'ep_ctx_1',
            isRelevant: true,
            hasReferenceLink: true,
          ),
          makeEvent(
            id: 'rel2',
            family: ReEngagementEventFamily.contextRelevance,
            utc: DateTime.utc(2026, 5, 3, 10, 0),
            localDateKey: '2026-05-03',
            outcome: ContextRelevanceOutcome.thumbsDown.wireValue,
            episodeId: 'ep_greet_1',
            isRelevant: false,
            hasReferenceLink: false,
          ),
        ];

        final summary = ReEngagementMetricsAggregator.aggregateWeekly(
          events: events,
          windowEndLocal: DateTime(2026, 5, 7),
          windowDays: 7,
          generatedAtUtc: DateTime.utc(2026, 5, 7, 23, 0),
        );

        expect(summary.windowStartLocalDate, '2026-05-01');
        expect(summary.windowEndLocalDate, '2026-05-07');
        expect(summary.dailyReachDays, 3);

        // Contextual nudge metrics
        expect(summary.contextualNudge.deliveredCount, 2);
        expect(summary.contextualNudge.uniqueDaysReached, 2);
        expect(summary.contextualNudge.screenLockedDeliveryCount, 1);
        expect(summary.contextualNudge.notificationOpenCount, 2);
        expect(summary.contextualNudge.meaningfulReturnCount, 1);
        expect(
            summary.contextualNudge.meaningfulReturnRate, closeTo(0.5, 1e-9));
        expect(summary.contextualNudge.meaningfulReturnByAction['reply'], 1);
        expect(
          summary.contextualNudge.meaningfulReturnByAction['note_revisit'],
          1,
        );
        expect(
            summary.contextualNudge.meaningfulReturnByAction['idea_edit'], 0);
        expect(summary.contextualNudge.relevanceSampleCount, 1);
        expect(summary.contextualNudge.relevantCount, 1);
        expect(summary.contextualNudge.relevanceRate, closeTo(1.0, 1e-9));
        expect(summary.contextualNudge.referenceLinkPresentCount, 1);
        expect(summary.contextualNudge.referenceLinkRate, closeTo(0.5, 1e-9));

        // Daily greeting metrics (notification open alone -> 0% meaningful return!)
        expect(summary.dailyGreeting.deliveredCount, 1);
        expect(summary.dailyGreeting.uniqueDaysReached, 1);
        expect(summary.dailyGreeting.notificationOpenCount, 1);
        expect(summary.dailyGreeting.meaningfulReturnCount, 0);
        expect(summary.dailyGreeting.meaningfulReturnRate, 0.0);
        expect(summary.dailyGreeting.relevanceSampleCount, 1);
        expect(summary.dailyGreeting.relevantCount, 0);
        expect(summary.dailyGreeting.notRelevantCount, 1);
        expect(summary.dailyGreeting.relevanceRate, 0.0);
      },
    );

    test(
      'attributes cross-midnight meaningful return within 24h of last-day delivery',
      () {
        final events = [
          makeEvent(
            id: 'd_last',
            family: ReEngagementEventFamily.personaDelivery,
            utc: DateTime.utc(2026, 5, 7, 22, 0),
            localDateKey: '2026-05-07',
            outcome: PersonaDeliveryOutcome.delivered.wireValue,
            messageKind: PersonaMessageKind.contextualNudge,
            episodeId: 'ep_last_day',
          ),
          makeEvent(
            id: 'r_next_morning',
            family: ReEngagementEventFamily.meaningfulReturn,
            utc: DateTime.utc(2026, 5, 8, 8, 0),
            localDateKey: '2026-05-08',
            outcome: MeaningfulReturnAction.nextStep.wireValue,
            episodeId: 'ep_last_day',
            taskId: 'todo_99',
          ),
        ];

        final summary = ReEngagementMetricsAggregator.aggregateWeekly(
          events: events,
          windowEndLocal: DateTime(2026, 5, 7),
          windowDays: 7,
        );

        expect(summary.contextualNudge.deliveredCount, 1);
        expect(summary.contextualNudge.meaningfulReturnCount, 1);
        expect(summary.contextualNudge.meaningfulReturnRate, 1.0);
        expect(
            summary.contextualNudge.meaningfulReturnByAction['next_step'], 1);
      },
    );

    test(
      'counts late, missed, and duplicate reminder deliveries separately from on-time tap-verified deliveries',
      () {
        final sched1 = DateTime.utc(2026, 5, 2, 10, 0);
        final sched2 = DateTime.utc(2026, 5, 3, 10, 0);
        final sched3 = DateTime.utc(2026, 5, 4, 10, 0);
        final sched4 = DateTime.utc(2026, 5, 5, 10, 0);
        final sched5 = DateTime.utc(2026, 5, 6, 10, 0);

        final events = [
          // Task 1: scheduled -> delivered on time (10s delta) -> tap verified
          makeEvent(
            id: 's1',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 2, 8, 0),
            localDateKey: '2026-05-02',
            outcome: ReminderLifecycleOutcome.scheduled.wireValue,
            taskId: 't1',
            scheduledAtUtc: sched1,
          ),
          makeEvent(
            id: 'del1',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 2, 10, 0, 10),
            localDateKey: '2026-05-02',
            outcome: ReminderLifecycleOutcome.deliveredOnTime.wireValue,
            taskId: 't1',
            scheduledAtUtc: sched1,
            deliveryDeltaSeconds: 10,
          ),
          makeEvent(
            id: 'tap1',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 2, 10, 1),
            localDateKey: '2026-05-02',
            outcome: ReminderLifecycleOutcome.tapVerified.wireValue,
            taskId: 't1',
            scheduledAtUtc: sched1,
            tapTargetMatched: true,
          ),
          // Implicit duplicate delivery for Task 1 same schedule -> duplicateCount
          makeEvent(
            id: 'dup1_implicit',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 2, 10, 0, 25),
            localDateKey: '2026-05-02',
            outcome: ReminderLifecycleOutcome.deliveredOnTime.wireValue,
            taskId: 't1',
            scheduledAtUtc: sched1,
            deliveryDeltaSeconds: 25,
          ),

          // Task 2: delivered on time, but tap target MISMATCHED -> not tap-verified
          makeEvent(
            id: 's2',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 3, 8, 0),
            localDateKey: '2026-05-03',
            outcome: ReminderLifecycleOutcome.scheduled.wireValue,
            taskId: 't2',
            scheduledAtUtc: sched2,
          ),
          makeEvent(
            id: 'del2',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 3, 10, 0, 15),
            localDateKey: '2026-05-03',
            outcome: ReminderLifecycleOutcome.deliveredOnTime.wireValue,
            taskId: 't2',
            scheduledAtUtc: sched2,
            deliveryDeltaSeconds: 15,
          ),
          makeEvent(
            id: 'tap2',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 3, 10, 2),
            localDateKey: '2026-05-03',
            outcome: ReminderLifecycleOutcome.tapMismatch.wireValue,
            taskId: 't2',
            scheduledAtUtc: sched2,
            tapTargetMatched: false,
          ),

          // Task 3: explicitly delivered late (400s) + tapped -> counted as late, NOT on-time tap-verified
          makeEvent(
            id: 's3',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 4, 8, 0),
            localDateKey: '2026-05-04',
            outcome: ReminderLifecycleOutcome.scheduled.wireValue,
            taskId: 't3',
            scheduledAtUtc: sched3,
          ),
          makeEvent(
            id: 'del3',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 4, 10, 6, 40),
            localDateKey: '2026-05-04',
            outcome: ReminderLifecycleOutcome.deliveredLate.wireValue,
            taskId: 't3',
            scheduledAtUtc: sched3,
            deliveryDeltaSeconds: 400,
          ),
          makeEvent(
            id: 'tap3',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 4, 10, 7),
            localDateKey: '2026-05-04',
            outcome: ReminderLifecycleOutcome.tapVerified.wireValue,
            taskId: 't3',
            scheduledAtUtc: sched3,
            tapTargetMatched: true,
          ),

          // Task 4: marked deliveredOnTime but delta=300s (>120s threshold) -> reclassified as late
          makeEvent(
            id: 'del4_by_delta',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 5, 10, 5),
            localDateKey: '2026-05-05',
            outcome: ReminderLifecycleOutcome.deliveredOnTime.wireValue,
            taskId: 't4',
            scheduledAtUtc: sched4,
            deliveryDeltaSeconds: 300,
          ),

          // Task 5: missed + explicit duplicate event
          makeEvent(
            id: 's5',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 6, 8, 0),
            localDateKey: '2026-05-06',
            outcome: ReminderLifecycleOutcome.scheduled.wireValue,
            taskId: 't5',
            scheduledAtUtc: sched5,
          ),
          makeEvent(
            id: 'miss5',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 6, 12, 0),
            localDateKey: '2026-05-06',
            outcome: ReminderLifecycleOutcome.missed.wireValue,
            taskId: 't5',
            scheduledAtUtc: sched5,
          ),
          makeEvent(
            id: 'dup5_explicit',
            family: ReEngagementEventFamily.reminderLifecycle,
            utc: DateTime.utc(2026, 5, 6, 12, 5),
            localDateKey: '2026-05-06',
            outcome: ReminderLifecycleOutcome.duplicate.wireValue,
            taskId: 't5',
            scheduledAtUtc: sched5,
          ),
        ];

        final summary = ReEngagementMetricsAggregator.aggregateWeekly(
          events: events,
          windowEndLocal: DateTime(2026, 5, 7),
          windowDays: 7,
        );

        final r = summary.reminderReliability;
        expect(r.scheduledCount, 4);
        expect(r.onTimeDeliveredCount, 2); // t1, t2
        expect(r.onTimeTapVerifiedCount, 1); // only t1
        expect(r.lateCount, 2); // t3 (explicit) + t4 (by delta > 120s)
        expect(r.missedCount, 1); // t5
        expect(r.duplicateCount, 2); // t1 implicit + t5 explicit
        expect(r.tapTargetMatchedCount, 2); // t1, t3
        expect(r.tapTargetMismatchedCount, 1); // t2
        // Denominator = 2 on-time + 2 late + 1 missed = 5
        expect(r.onTimeRate, closeTo(2 / 5, 1e-9));
        expect(r.onTimeTapVerifiedRate, closeTo(1 / 5, 1e-9));
      },
    );

    test('aggregates feedback adaptation counts and compliance rates', () {
      final events = [
        makeEvent(
          id: 'f1',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 2, 23, 0),
          localDateKey: '2026-05-02',
          outcome: FeedbackAdaptationOutcome.quietHoursSuppressed.wireValue,
          withinQuietHours: true,
          preferenceCompliant: true,
        ),
        makeEvent(
          id: 'f2',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 3, 23, 15),
          localDateKey: '2026-05-03',
          outcome: FeedbackAdaptationOutcome.quietHoursSuppressed.wireValue,
          withinQuietHours: true,
          preferenceCompliant: true,
        ),
        makeEvent(
          id: 'f3',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 4, 23, 30),
          localDateKey: '2026-05-04',
          outcome: FeedbackAdaptationOutcome.quietHoursViolated.wireValue,
          withinQuietHours: true,
          preferenceCompliant: false,
        ),
        makeEvent(
          id: 'f4',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 5, 10, 0),
          localDateKey: '2026-05-05',
          outcome: FeedbackAdaptationOutcome.snooze.wireValue,
          taskId: 'todo_1',
        ),
        makeEvent(
          id: 'f5',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 5, 11, 0),
          localDateKey: '2026-05-05',
          outcome: FeedbackAdaptationOutcome.dismissal.wireValue,
          episodeId: 'ep_1',
        ),
        makeEvent(
          id: 'f6',
          family: ReEngagementEventFamily.feedbackAdaptation,
          utc: DateTime.utc(2026, 5, 6, 9, 0),
          localDateKey: '2026-05-06',
          outcome: FeedbackAdaptationOutcome.preferenceCompliant.wireValue,
          preferenceCompliant: true,
        ),
      ];

      final summary = ReEngagementMetricsAggregator.aggregateWeekly(
        events: events,
        windowEndLocal: DateTime(2026, 5, 7),
        windowDays: 7,
      );

      final f = summary.feedbackAdaptation;
      expect(f.snoozeCount, 1);
      expect(f.dismissalCount, 1);
      expect(f.quietHoursSuppressedCount, 2);
      expect(f.quietHoursViolatedCount, 1);
      expect(f.quietHoursComplianceRate, closeTo(2 / 3, 1e-9));
      expect(f.preferenceCompliantCount, 1);
      expect(f.preferenceViolatedCount, 0);
      expect(f.preferenceComplianceRate, 1.0);
    });
  });
}
