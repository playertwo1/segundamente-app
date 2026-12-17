import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PersonaMetricsService', () {
    const userId = 'u_metrics_1';

    test(
      'persists privacy-safe records via SharedPreferences, deduplicates reminder occurrences, and builds weekly baseline',
      () async {
        SharedPreferences.setMockInitialValues({});
        var fakeNow = DateTime(2026, 12, 17, 9, 0);
        final service = PersonaMetricsService(
          store: PersonaMetricsService.createSharedPrefsStore(),
          clock: () => fakeNow,
          userIdResolver: () async => userId,
        );

        // 1. Record contextual nudge delivery in Android background.
        await service.recordPersonaDelivery(
          userId: userId,
          messageRefId: 'daily_persona:u_metrics_1:2026-12-17',
          characterId: 'char_luna',
          kind: PersonaMessageKind.contextualNudge,
          deliveredOnAndroid: true,
          deliveryContext: PersonaDeliveryContext.androidBackground,
          notificationBlocked: false,
        );

        // 2. Notification open only does NOT count as meaningful return.
        fakeNow = DateTime(2026, 12, 17, 9, 5);
        await service.recordNotificationOpened(
          userId: userId,
          characterId: 'char_luna',
        );
        var report = await service.buildWeeklyReport(
          userId: userId,
          now: fakeNow,
        );
        expect(report.contextualNudges.notificationOpenedCount, 1);
        expect(report.contextualNudges.meaningfulReturnCount, 0);
        expect(report.contextualNudges.meaningfulReturnRate, 0.0);

        // 3. Downstream user reply counts as meaningful return.
        fakeNow = DateTime(2026, 12, 17, 9, 6);
        await service.recordMeaningfulReturn(
          userId: userId,
          characterId: 'char_luna',
          action: PersonaReturnAction.reply,
        );

        // 4. Context relevance sample.
        await service.recordContextRelevanceSample(
          userId: userId,
          messageRefId: 'daily_persona:u_metrics_1:2026-12-17',
          messageKind: PersonaMessageKind.contextualNudge,
          targetKind: PersonaContextTargetKind.note,
          rightTarget: true,
          clearWhyNow: true,
        );

        // 5. Reminder delivery: first on-time, second for same occurrence -> duplicate.
        final scheduledAt = DateTime(2026, 12, 17, 10, 0);
        await service.recordReminderDelivery(
          userId: userId,
          taskId: 'task-secret-id',
          scheduledAt: scheduledAt,
          observedAt: DateTime(2026, 12, 17, 10, 1),
        );
        await service.recordReminderDelivery(
          userId: userId,
          taskId: 'task-secret-id',
          scheduledAt: scheduledAt,
          observedAt: DateTime(2026, 12, 17, 10, 2),
        );
        await service.recordReminderTargetOpen(
          userId: userId,
          requestedTaskId: 'task-secret-id',
          openedTaskId: 'task-secret-id',
          outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
          scheduledAt: scheduledAt,
        );

        // 6. Feedback directives: snooze, dismissal, preference change.
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.snooze,
          scopeKey: 'stalled_task:t1',
          expectedState: 'snoozed',
          effectiveUntil: DateTime(2026, 12, 20, 9, 0),
        );
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.dismissal,
          scopeKey: 'persona_suggestion:s1',
          expectedState: 'dismissed',
        );
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.preferenceChange,
          scopeKey: 'daily_persona:$userId',
          expectedState: 'enabled=false',
        );

        fakeNow = DateTime(2026, 12, 17, 11, 0);
        await service.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: 'stalled_task:t1',
          type: FeedbackDirectiveType.snooze,
          wasHonored: (_) => true,
        );
        await service.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: 'persona_suggestion:s1',
          type: FeedbackDirectiveType.dismissal,
          wasHonored: (_) => true,
        );
        await service.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: 'daily_persona:$userId',
          type: FeedbackDirectiveType.preferenceChange,
          wasHonored: (_) => false,
        );

        report = await service.buildWeeklyReport(
          userId: userId,
          now: fakeNow,
        );
        expect(report.contextualNudges.meaningfulReturnCount, 1);
        expect(report.contextualNudges.meaningfulReturnRate, 1.0);
        expect(report.contextualNudges.contextRelevanceRate, 1.0);
        expect(report.reminderReliability.onTimeCount, 1);
        expect(report.reminderReliability.duplicateCount, 1);
        expect(report.reminderReliability.correctTargetOpenRate, 1.0);
        expect(report.feedbackAdaptation.totalEvaluated, 3);
        expect(report.feedbackAdaptation.totalHonored, 2);

        // Strict privacy assertion: raw IDs / sensitive strings are hashed and
        // never stored in plain text in SharedPreferences.
        final prefs = await SharedPreferences.getInstance();
        final rawStored = prefs.getString('persona_weekly_metrics_v1_$userId')!;
        expect(rawStored, isNot(contains('task-secret-id')));
        expect(rawStored, isNot(contains('char_luna')));
        expect(rawStored, isNot(contains('stalled_task:t1')));
        expect(rawStored, isNot(contains('persona_suggestion:s1')));
        final decoded = jsonDecode(rawStored) as Map<String, dynamic>;
        expect(decoded['schemaVersion'], 1);
      },
    );
  });
}
