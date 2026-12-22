import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/persona_weekly_metrics_aggregator.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';

void main() {
  group('PersonaWeeklyMetricsAggregator', () {
    final now = DateTime(2026, 12, 17, 18, 0);
    const userId = 'user_alpha';

    test(
      'aggregates all 5 metrics and reports contextual_nudge vs daily_greeting separately',
      () {
        final deliveries = [
          // Day 1 (Dec 11): contextual nudge in Android background
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-1'),
            userId: userId,
            localDateKey: '2026-12-11',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.contextualNudge,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 11, 9, 0),
          ),
          // Day 2 (Dec 12): contextual nudge in Android background
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-2'),
            userId: userId,
            localDateKey: '2026-12-12',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.contextualNudge,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 12, 9, 0),
          ),
          // Day 3 (Dec 13): daily greeting fallback in Android background
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-3'),
            userId: userId,
            localDateKey: '2026-12-13',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.dailyGreeting,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 13, 9, 0),
          ),
          // Day 4 (Dec 14): daily greeting foreground reconcile
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-4'),
            userId: userId,
            localDateKey: '2026-12-14',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.dailyGreeting,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.foregroundReconcile,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 14, 10, 0),
          ),
          // Day 5 (Dec 15): blocked notification (not delivered on Android)
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-5'),
            userId: userId,
            localDateKey: '2026-12-15',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.contextualNudge,
            deliveredOnAndroid: false,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: true,
            timestamp: DateTime(2026, 12, 15, 9, 0),
          ),
          // Outside 7-day window (Dec 01): must be excluded
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-old'),
            userId: userId,
            localDateKey: '2026-12-01',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.contextualNudge,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 1, 9, 0),
          ),
        ];

        final interactions = [
          // ep-1: opened AND replied + revisited note -> 1 meaningful return
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-1'),
            userId: userId,
            messageKind: PersonaMessageKind.contextualNudge,
            isNotificationOpenOnly: true,
            timestamp: DateTime(2026, 12, 11, 9, 5),
          ),
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-1'),
            userId: userId,
            messageKind: PersonaMessageKind.contextualNudge,
            isNotificationOpenOnly: false,
            returnAction: PersonaReturnAction.reply,
            timestamp: DateTime(2026, 12, 11, 9, 6),
          ),
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-1'),
            userId: userId,
            messageKind: PersonaMessageKind.contextualNudge,
            isNotificationOpenOnly: false,
            returnAction: PersonaReturnAction.revisitNote,
            timestamp: DateTime(2026, 12, 11, 9, 7),
          ),
          // ep-2: notification opened ONLY -> MUST NOT count as meaningful return
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-2'),
            userId: userId,
            messageKind: PersonaMessageKind.contextualNudge,
            isNotificationOpenOnly: true,
            timestamp: DateTime(2026, 12, 12, 9, 10),
          ),
          // ep-3: daily greeting opened ONLY -> MUST NOT count as meaningful return
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-3'),
            userId: userId,
            messageKind: PersonaMessageKind.dailyGreeting,
            isNotificationOpenOnly: true,
            timestamp: DateTime(2026, 12, 13, 9, 15),
          ),
          // ep-4: daily greeting -> user took a next step
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-4'),
            userId: userId,
            messageKind: PersonaMessageKind.dailyGreeting,
            isNotificationOpenOnly: false,
            returnAction: PersonaReturnAction.takeNextStep,
            timestamp: DateTime(2026, 12, 14, 10, 5),
          ),
        ];

        final relevanceSamples = [
          ContextRelevanceSampleRecord(
            sampleId: 's-1',
            userId: userId,
            messageRefId: opaqueMetricHash('ep-1'),
            messageKind: PersonaMessageKind.contextualNudge,
            targetKind: PersonaContextTargetKind.note,
            rightTarget: true,
            clearWhyNow: true,
            timestamp: DateTime(2026, 12, 11, 12, 0),
          ),
          ContextRelevanceSampleRecord(
            sampleId: 's-2',
            userId: userId,
            messageRefId: opaqueMetricHash('ep-2'),
            messageKind: PersonaMessageKind.contextualNudge,
            targetKind: PersonaContextTargetKind.commitment,
            rightTarget: true,
            clearWhyNow: false,
            timestamp: DateTime(2026, 12, 12, 12, 0),
          ),
          ContextRelevanceSampleRecord(
            sampleId: 's-3',
            userId: userId,
            messageRefId: opaqueMetricHash('ep-3'),
            messageKind: PersonaMessageKind.dailyGreeting,
            targetKind: PersonaContextTargetKind.none,
            rightTarget: false,
            clearWhyNow: false,
            timestamp: DateTime(2026, 12, 13, 12, 0),
          ),
        ];

        final reminderDeliveries = [
          ReminderDeliveryMetricRecord(
            occurrenceKey: 'occ-1',
            userId: userId,
            taskIdHash: opaqueMetricHash('task-1'),
            scheduledAt: DateTime(2026, 12, 12, 14, 0),
            observedAt: DateTime(2026, 12, 12, 14, 1),
            status: ReminderDeliveryStatus.onTime,
            latenessMs: 60000,
          ),
          ReminderDeliveryMetricRecord(
            occurrenceKey: 'occ-2',
            userId: userId,
            taskIdHash: opaqueMetricHash('task-2'),
            scheduledAt: DateTime(2026, 12, 13, 14, 0),
            observedAt: DateTime(2026, 12, 13, 14, 12),
            status: ReminderDeliveryStatus.late,
            latenessMs: 720000,
          ),
          ReminderDeliveryMetricRecord(
            occurrenceKey: 'occ-3',
            userId: userId,
            taskIdHash: opaqueMetricHash('task-3'),
            scheduledAt: DateTime(2026, 12, 14, 14, 0),
            observedAt: DateTime(2026, 12, 14, 14, 30),
            status: ReminderDeliveryStatus.missed,
          ),
          ReminderDeliveryMetricRecord(
            occurrenceKey: 'occ-1',
            userId: userId,
            taskIdHash: opaqueMetricHash('task-1'),
            scheduledAt: DateTime(2026, 12, 12, 14, 0),
            observedAt: DateTime(2026, 12, 12, 14, 2),
            status: ReminderDeliveryStatus.duplicate,
            latenessMs: 120000,
          ),
        ];

        final reminderOpens = [
          ReminderOpenMetricRecord(
            userId: userId,
            requestedTaskIdHash: opaqueMetricHash('task-1'),
            openedTaskIdHash: opaqueMetricHash('task-1'),
            occurrenceKey: 'occ-1',
            outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
            timestamp: DateTime(2026, 12, 12, 14, 2),
          ),
          ReminderOpenMetricRecord(
            userId: userId,
            requestedTaskIdHash: opaqueMetricHash('task-2'),
            openedTaskIdHash: opaqueMetricHash('task-999'),
            occurrenceKey: 'occ-2',
            outcome: ReminderTargetOpenOutcome.wrongTarget,
            timestamp: DateTime(2026, 12, 13, 14, 13),
          ),
        ];

        final feedbackAdaptations = [
          FeedbackAdaptationRecord(
            directiveId: 'fb-1',
            userId: userId,
            type: FeedbackDirectiveType.snooze,
            scopeKeyHash: opaqueMetricHash('stalled_task:t1'),
            honored: true,
            evaluatedAt: DateTime(2026, 12, 13, 10, 0),
          ),
          FeedbackAdaptationRecord(
            directiveId: 'fb-2',
            userId: userId,
            type: FeedbackDirectiveType.dismissal,
            scopeKeyHash: opaqueMetricHash('persona_suggestion:s1'),
            honored: true,
            evaluatedAt: DateTime(2026, 12, 14, 10, 0),
          ),
          FeedbackAdaptationRecord(
            directiveId: 'fb-3',
            userId: userId,
            type: FeedbackDirectiveType.preferenceChange,
            scopeKeyHash: opaqueMetricHash('daily_persona:$userId'),
            honored: false,
            evaluatedAt: DateTime(2026, 12, 15, 10, 0),
          ),
        ];

        final report = PersonaWeeklyMetricsAggregator.aggregate(
          userId: userId,
          now: now,
          deliveries: deliveries,
          interactions: interactions,
          relevanceSamples: relevanceSamples,
          reminderDeliveries: reminderDeliveries,
          reminderOpens: reminderOpens,
          feedbackAdaptations: feedbackAdaptations,
        );

        // Baseline metadata
        expect(report.baseline.windowStartDateKey, '2026-12-11');
        expect(report.baseline.windowEndDateKey, '2026-12-17');
        expect(report.baseline.windowDays, 7);
        expect(report.baseline.status, BaselineStatus.established);
        expect(report.baseline.totalPersonaDeliveries, 5);
        expect(report.baseline.contextualNudgeDeliveries, 3);
        expect(report.baseline.dailyGreetingDeliveries, 2);

        // 1. Daily reach
        expect(report.dailyReach.daysWithAndroidDelivery, 4);
        expect(report.dailyReach.dailyReachRate, closeTo(4 / 7, 1e-9));
        expect(report.dailyReach.daysWithBackgroundDelivery, 3);
        expect(report.dailyReach.daysWithContextualNudge, 2);
        expect(report.dailyReach.daysWithDailyGreeting, 2);

        // 2. Meaningful return rate (separate by kind, excludes open-only)
        expect(report.contextualNudges.deliveredCount, 3);
        expect(report.contextualNudges.notificationOpenedCount, 2);
        expect(report.contextualNudges.meaningfulReturnCount, 1);
        expect(
          report.contextualNudges.meaningfulReturnRate,
          closeTo(1 / 3, 1e-9),
        );
        expect(
          report.contextualNudges.returnActionCounts[PersonaReturnAction.reply],
          1,
        );
        expect(
          report.contextualNudges
              .returnActionCounts[PersonaReturnAction.revisitNote],
          1,
        );

        expect(report.dailyGreetings.deliveredCount, 2);
        expect(report.dailyGreetings.notificationOpenedCount, 1);
        expect(report.dailyGreetings.meaningfulReturnCount, 1);
        expect(report.dailyGreetings.meaningfulReturnRate, closeTo(0.5, 1e-9));
        expect(
          report.dailyGreetings
              .returnActionCounts[PersonaReturnAction.takeNextStep],
          1,
        );

        expect(report.overallPersona.meaningfulReturnCount, 2);
        expect(
            report.overallPersona.meaningfulReturnRate, closeTo(2 / 5, 1e-9));

        // 3. Context relevance (separate by kind)
        expect(report.contextualNudges.relevanceSampleCount, 2);
        expect(report.contextualNudges.rightTargetCount, 2);
        expect(report.contextualNudges.clearWhyNowCount, 1);
        expect(report.contextualNudges.contextRelevantCount, 1);
        expect(
            report.contextualNudges.contextRelevanceRate, closeTo(0.5, 1e-9));
        expect(report.dailyGreetings.relevanceSampleCount, 1);
        expect(report.dailyGreetings.contextRelevantCount, 0);
        expect(report.dailyGreetings.contextRelevanceRate, 0.0);

        // 4. Reminder reliability (on-time, late, missed, duplicate + open rate)
        expect(report.reminderReliability.totalTrackedDeliveries, 4);
        expect(report.reminderReliability.onTimeCount, 1);
        expect(report.reminderReliability.lateCount, 1);
        expect(report.reminderReliability.missedCount, 1);
        expect(report.reminderReliability.duplicateCount, 1);
        expect(
            report.reminderReliability.onTimeDeliveryRate, closeTo(0.25, 1e-9));
        expect(report.reminderReliability.tappedCount, 2);
        expect(report.reminderReliability.correctTargetOpenCount, 1);
        expect(report.reminderReliability.wrongTargetOpenCount, 1);
        expect(report.reminderReliability.correctTargetOpenRate,
            closeTo(0.5, 1e-9));
        expect(
          report.reminderReliability.combinedOnTimeAndCorrectOpenRate,
          closeTo(0.5, 1e-9),
        );

        // 5. Feedback adaptation (snooze, dismissal, preference_change)
        expect(report.feedbackAdaptation.totalEvaluated, 3);
        expect(report.feedbackAdaptation.totalHonored, 2);
        expect(report.feedbackAdaptation.adaptationRate, closeTo(2 / 3, 1e-9));
        expect(
          report.feedbackAdaptation.byType[FeedbackDirectiveType.snooze]
              ?.adaptationRate,
          1.0,
        );
        expect(
          report.feedbackAdaptation.byType[FeedbackDirectiveType.dismissal]
              ?.adaptationRate,
          1.0,
        );
        expect(
          report.feedbackAdaptation
              .byType[FeedbackDirectiveType.preferenceChange]?.adaptationRate,
          0.0,
        );
      },
    );

    test(
      'excludes notification-open-only events from meaningful return rate even when 100% opened',
      () {
        final deliveries = [
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-open-only'),
            userId: userId,
            localDateKey: '2026-12-16',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.contextualNudge,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 16, 9, 0),
          ),
        ];
        final interactions = [
          PersonaInteractionMetricRecord(
            messageRefId: opaqueMetricHash('ep-open-only'),
            userId: userId,
            messageKind: PersonaMessageKind.contextualNudge,
            isNotificationOpenOnly: true,
            timestamp: DateTime(2026, 12, 16, 9, 5),
          ),
        ];

        final report = PersonaWeeklyMetricsAggregator.aggregate(
          userId: userId,
          now: now,
          deliveries: deliveries,
          interactions: interactions,
        );

        expect(report.contextualNudges.notificationOpenedCount, 1);
        expect(report.contextualNudges.notificationOpenRate, 1.0);
        expect(report.contextualNudges.meaningfulReturnCount, 0);
        expect(report.contextualNudges.meaningfulReturnRate, 0.0);
      },
    );

    test('reports baseline status progression based on sample sizes', () {
      final empty = PersonaWeeklyMetricsAggregator.aggregate(
        userId: userId,
        now: now,
      );
      expect(empty.baseline.status, BaselineStatus.insufficientData);
      expect(empty.contextualNudges.meaningfulReturnRate, isNull);
      expect(empty.reminderReliability.onTimeDeliveryRate, isNull);
      expect(empty.feedbackAdaptation.adaptationRate, isNull);

      final establishing = PersonaWeeklyMetricsAggregator.aggregate(
        userId: userId,
        now: now,
        deliveries: [
          PersonaDeliveryMetricRecord(
            messageRefId: opaqueMetricHash('ep-a'),
            userId: userId,
            localDateKey: '2026-12-17',
            characterIdHash: opaqueMetricHash('char-1'),
            kind: PersonaMessageKind.dailyGreeting,
            deliveredOnAndroid: true,
            deliveryContext: PersonaDeliveryContext.androidBackground,
            notificationBlocked: false,
            timestamp: DateTime(2026, 12, 17, 9, 0),
          ),
        ],
      );
      expect(establishing.baseline.status, BaselineStatus.establishing);
    });

    test('verifyReminderTargetOpen validates exact requested item ID', () {
      const item = TodoItem(
        id: 'task-42',
        text: 'Synthetic task',
        due: '',
        done: false,
        createdAt: '2026-12-17T08:00:00Z',
      );
      const other = TodoItem(
        id: 'task-99',
        text: 'Other task',
        due: '',
        done: false,
        createdAt: '2026-12-17T08:00:00Z',
      );

      expect(
        PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
          requestedTaskId: 'task-42',
          resolution: const TodoNotificationTaskResolution.open(item),
          openedTaskId: 'task-42',
        ),
        ReminderTargetOpenOutcome.openedCorrectTarget,
      );
      expect(
        PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
          requestedTaskId: 'task-42',
          resolution: const TodoNotificationTaskResolution.open(other),
          openedTaskId: 'task-99',
        ),
        ReminderTargetOpenOutcome.wrongTarget,
      );
      expect(
        PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
          requestedTaskId: 'task-42',
          resolution:
              const TodoNotificationTaskResolution.alreadyCompleted(item),
        ),
        ReminderTargetOpenOutcome.targetAlreadyCompleted,
      );
      expect(
        PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
          requestedTaskId: 'task-42',
          resolution: const TodoNotificationTaskResolution.missing(),
        ),
        ReminderTargetOpenOutcome.targetMissing,
      );
      expect(
        PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
          requestedTaskId: 'task-42',
          resolution: const TodoNotificationTaskResolution.loadFailed(),
        ),
        ReminderTargetOpenOutcome.loadFailed,
      );
    });

    test(
      'privacy enforcement: serialized JSON and Markdown reports contain zero forbidden raw content fields',
      () {
        final report = PersonaWeeklyMetricsAggregator.aggregate(
          userId: userId,
          now: now,
          deliveries: [
            PersonaDeliveryMetricRecord(
              messageRefId: opaqueMetricHash('ep-priv-1'),
              userId: userId,
              localDateKey: '2026-12-17',
              characterIdHash: opaqueMetricHash('char-1'),
              kind: PersonaMessageKind.contextualNudge,
              deliveredOnAndroid: true,
              deliveryContext: PersonaDeliveryContext.androidBackground,
              notificationBlocked: false,
              timestamp: DateTime(2026, 12, 17, 9, 0),
            ),
          ],
        );

        final jsonMap = report.toJson();
        final jsonStr = jsonEncode(jsonMap);
        final markdown = report.toSummaryMarkdown();

        const forbiddenKeys = [
          'noteContent',
          'messageBody',
          'rawText',
          'transcript',
          'conversation',
          'summary',
          'content',
        ];
        void assertNoForbiddenKeys(Object? node) {
          if (node is Map) {
            for (final entry in node.entries) {
              expect(
                forbiddenKeys,
                isNot(contains(entry.key)),
                reason: 'Forbidden privacy key "${entry.key}" found in report',
              );
              assertNoForbiddenKeys(entry.value);
            }
          } else if (node is List) {
            for (final item in node) {
              assertNoForbiddenKeys(item);
            }
          }
        }

        assertNoForbiddenKeys(jsonMap);
        expect(jsonStr, contains('contextual_nudge'));
        expect(jsonStr, contains('daily_greeting'));
        expect(markdown, contains('contextual_nudge'));
        expect(markdown, contains('daily_greeting'));
        expect(markdown, contains('Baseline status: establishing'));
      },
    );

    test(
      'correlates onTimeAndCorrectTargetCount only for opens with a matching occurrenceKey',
      () {
        final scheduledAt = DateTime.utc(2026, 12, 17, 11, 0);
        final occurrenceKey =
            opaqueMetricHash('task-tap:${scheduledAt.millisecondsSinceEpoch}');
        final deliveries = [
          ReminderDeliveryMetricRecord(
            occurrenceKey: occurrenceKey,
            userId: userId,
            taskIdHash: opaqueMetricHash('task-tap'),
            scheduledAt: scheduledAt,
            observedAt: DateTime.utc(2026, 12, 17, 11, 1),
            status: ReminderDeliveryStatus.onTime,
            latenessMs: 60000,
          ),
        ];

        final correlatedReport = PersonaWeeklyMetricsAggregator.aggregate(
          userId: userId,
          now: now,
          reminderDeliveries: deliveries,
          reminderOpens: [
            ReminderOpenMetricRecord(
              userId: userId,
              requestedTaskIdHash: opaqueMetricHash('task-tap'),
              openedTaskIdHash: opaqueMetricHash('task-tap'),
              occurrenceKey: occurrenceKey,
              outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
              timestamp: DateTime.utc(2026, 12, 17, 11, 1),
            ),
          ],
        );
        expect(
          correlatedReport.reminderReliability.tappedWithDeliveryStatusCount,
          1,
        );
        expect(
          correlatedReport.reminderReliability.onTimeAndCorrectTargetCount,
          1,
        );
        expect(
          correlatedReport.reminderReliability.combinedOnTimeAndCorrectOpenRate,
          1.0,
        );

        final uncorrelatedReport = PersonaWeeklyMetricsAggregator.aggregate(
          userId: userId,
          now: now,
          reminderDeliveries: deliveries,
          reminderOpens: [
            ReminderOpenMetricRecord(
              userId: userId,
              requestedTaskIdHash: opaqueMetricHash('task-tap'),
              openedTaskIdHash: opaqueMetricHash('task-tap'),
              occurrenceKey: null,
              outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
              timestamp: DateTime.utc(2026, 12, 17, 11, 1),
            ),
          ],
        );
        expect(
          uncorrelatedReport.reminderReliability.tappedWithDeliveryStatusCount,
          0,
        );
        expect(
          uncorrelatedReport.reminderReliability.onTimeAndCorrectTargetCount,
          0,
        );
        expect(
          uncorrelatedReport
              .reminderReliability.combinedOnTimeAndCorrectOpenRate,
          isNull,
        );
      },
    );
  });
}
