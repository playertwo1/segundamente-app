import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/persona_outreach_feedback_logger.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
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

    test(
      'serializes concurrent mutations for the same user without losing events',
      () async {
        final fakeNow = DateTime(2026, 12, 17, 12, 0);
        final store = _DelayedPersonaMetricsStore(
          loadDelay: const Duration(milliseconds: 10),
          saveDelay: const Duration(milliseconds: 10),
        );
        final service = PersonaMetricsService(
          store: store,
          clock: () => fakeNow,
          userIdResolver: () async => userId,
        );

        await service.recordPersonaDelivery(
          userId: userId,
          messageRefId: 'daily_persona:$userId:2026-12-17',
          characterId: 'char_luna',
          kind: PersonaMessageKind.contextualNudge,
          deliveredOnAndroid: true,
          deliveryContext: PersonaDeliveryContext.androidBackground,
          notificationBlocked: false,
          timestamp: fakeNow.subtract(const Duration(minutes: 5)),
        );

        final scheduledAt = DateTime(2026, 12, 17, 11, 55);
        await Future.wait([
          service.recordNotificationOpened(
            userId: userId,
            characterId: 'char_luna',
            timestamp: fakeNow,
          ),
          service.recordMeaningfulReturn(
            userId: userId,
            characterId: 'char_luna',
            action: PersonaReturnAction.reply,
            timestamp: fakeNow.add(const Duration(seconds: 1)),
          ),
          service.recordReminderTargetOpen(
            userId: userId,
            requestedTaskId: 'task-concurrent-1',
            openedTaskId: 'task-concurrent-1',
            outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
            scheduledAt: scheduledAt,
            timestamp: fakeNow.add(const Duration(seconds: 2)),
          ),
        ]);

        final snapshot = await service.loadSnapshot(userId);
        expect(snapshot.deliveries, hasLength(1));
        expect(snapshot.interactions, hasLength(2));
        expect(
          snapshot.interactions.where((item) => item.isNotificationOpenOnly),
          hasLength(1),
        );
        expect(
          snapshot.interactions.where(
            (item) =>
                !item.isNotificationOpenOnly &&
                item.returnAction == PersonaReturnAction.reply,
          ),
          hasLength(1),
        );
        expect(snapshot.reminderOpens, hasLength(1));
        expect(
          snapshot.reminderOpens.single.outcome,
          ReminderTargetOpenOutcome.openedCorrectTarget,
        );

        final report = await service.buildWeeklyReport(
          userId: userId,
          now: fakeNow.add(const Duration(minutes: 1)),
        );
        expect(report.contextualNudges.notificationOpenedCount, 1);
        expect(report.contextualNudges.meaningfulReturnCount, 1);
        expect(report.reminderReliability.correctTargetOpenRate, 1.0);
      },
    );

    test(
      'continues processing queued mutations after a storage failure',
      () async {
        final fakeNow = DateTime(2026, 12, 17, 13, 0);
        final store = _DelayedPersonaMetricsStore(
          loadDelay: const Duration(milliseconds: 5),
          saveDelay: const Duration(milliseconds: 5),
          failNextSaveCount: 1,
        );
        final service = PersonaMetricsService(
          store: store,
          clock: () => fakeNow,
          userIdResolver: () async => userId,
        );

        await Future.wait([
          service.recordNotificationOpened(
            userId: userId,
            messageRefId: 'msg-will-fail-save',
            timestamp: fakeNow,
          ),
          service.recordReminderTargetOpen(
            userId: userId,
            requestedTaskId: 'task-after-error',
            openedTaskId: 'task-after-error',
            outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
            timestamp: fakeNow.add(const Duration(seconds: 1)),
          ),
        ]);

        final snapshot = await service.loadSnapshot(userId);
        expect(snapshot.interactions, isEmpty);
        expect(snapshot.reminderOpens, hasLength(1));
        expect(
          snapshot.reminderOpens.single.outcome,
          ReminderTargetOpenOutcome.openedCorrectTarget,
        );
      },
    );

    test(
      'deduplicates relevance samples by messageRefId and loads rated hashes',
      () async {
        var fakeNow = DateTime(2026, 12, 18, 9, 0);
        final service = PersonaMetricsService.forTesting(
          clock: () => fakeNow,
          userIdResolver: () async => userId,
        );

        await service.recordContextRelevanceSample(
          userId: userId,
          messageRefId: 'daily_persona:$userId:2026-12-18',
          messageKind: PersonaMessageKind.contextualNudge,
          targetKind: PersonaContextTargetKind.note,
          rightTarget: true,
          clearWhyNow: false,
        );

        // Re-submitting for the same messageRefId replaces the prior sample.
        fakeNow = DateTime(2026, 12, 18, 9, 5);
        await service.recordContextRelevanceSample(
          userId: userId,
          messageRefId: 'daily_persona:$userId:2026-12-18',
          messageKind: PersonaMessageKind.contextualNudge,
          targetKind: PersonaContextTargetKind.note,
          rightTarget: false,
          clearWhyNow: true,
        );

        // A distinct messageRefId is kept separately.
        fakeNow = DateTime(2026, 12, 18, 9, 10);
        await service.recordContextRelevanceSample(
          userId: userId,
          messageRefId: 'daily_persona:$userId:2026-12-17',
          messageKind: PersonaMessageKind.dailyGreeting,
          targetKind: PersonaContextTargetKind.none,
          rightTarget: true,
          clearWhyNow: true,
        );

        final snapshot = await service.loadSnapshot(userId);
        expect(snapshot.relevanceSamples, hasLength(2));

        final report = await service.buildWeeklyReport(
          userId: userId,
          now: DateTime(2026, 12, 18, 10, 0),
        );
        expect(report.baseline.relevanceSamples, 2);
        expect(report.contextualNudges.relevanceSampleCount, 1);
        expect(report.contextualNudges.rightTargetCount, 0);
        expect(report.contextualNudges.clearWhyNowCount, 1);
        expect(report.dailyGreetings.relevanceSampleCount, 1);
        expect(report.dailyGreetings.contextRelevantCount, 1);

        final ratedHashes = await service.loadRatedMessageRefHashes(
          userId: userId,
        );
        expect(
          ratedHashes,
          equals({
            opaqueMetricHash('daily_persona:$userId:2026-12-18'),
            opaqueMetricHash('daily_persona:$userId:2026-12-17'),
          }),
        );
        expect(
          await service.loadRatedMessageRefHashes(userId: 'other_user'),
          isEmpty,
        );
      },
    );

    test(
      'loadRatedMessageRefHashes falls back to empty set on storage failure',
      () async {
        final service = PersonaMetricsService(
          store: _ThrowingLoadPersonaMetricsStore(),
          userIdResolver: () async => userId,
        );

        expect(
          await service.loadRatedMessageRefHashes(userId: userId),
          isEmpty,
        );
      },
    );

    test(
      'recordOutreachFeedbackCompliance maps all gates, deduplicates silence retries, reconciles pending directives, and stores only opaque hashes',
      () async {
        SharedPreferences.setMockInitialValues({});
        final baseTime = DateTime.utc(2026, 12, 18, 2, 0);
        final resumeAt = DateTime.utc(2026, 12, 18, 11, 0);
        final service = PersonaMetricsService(
          store: PersonaMetricsService.createSharedPrefsStore(),
          clock: () => baseTime,
          userIdResolver: () async => userId,
        );

        // Register pending directives like ActiveAssistantService does.
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.preferenceChange,
          scopeKey: 'assistant_settings',
          expectedState: 'quiet=true',
          timestamp: baseTime.subtract(const Duration(hours: 2)),
        );
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.snooze,
          scopeKey: 'assistant_silence',
          expectedState: 'silenced',
          effectiveUntil: resumeAt,
          timestamp: baseTime.subtract(const Duration(hours: 1)),
        );
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.snooze,
          scopeKey: 'stalled_task:secret-task-42',
          expectedState: 'snoozed',
          timestamp: baseTime.subtract(const Duration(hours: 1)),
        );
        await service.registerFeedbackDirective(
          userId: userId,
          type: FeedbackDirectiveType.dismissal,
          scopeKey: 'persona_suggestion:secret-suggestion-99',
          expectedState: 'dismissed',
          timestamp: baseTime.subtract(const Duration(hours: 1)),
        );

        // 1. Quiet hours deferral + retry in the same silence window (must count once).
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.dailyMessage,
            gate: PersonaFeedbackGate.quietHours,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime,
            characterId: 'char-secret',
            deferredUntil: resumeAt,
          ),
        );
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.dailyMessage,
            gate: PersonaFeedbackGate.quietHours,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime.add(const Duration(minutes: 30)),
            characterId: 'char-secret',
            deferredUntil: resumeAt,
          ),
        );

        // 2. Temporary silence deferral on character initiative + retry (counts once).
        final tempSilenceUntil = baseTime.add(const Duration(hours: 3));
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.characterInitiative,
            gate: PersonaFeedbackGate.temporarySilence,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime.add(const Duration(hours: 1)),
            characterId: 'char-secret',
            deferredUntil: tempSilenceUntil,
          ),
        );
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.characterInitiative,
            gate: PersonaFeedbackGate.temporarySilence,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime.add(const Duration(hours: 1, minutes: 20)),
            characterId: 'char-secret',
            deferredUntil: tempSilenceUntil,
          ),
        );

        // 3. Snoozed task exclusion.
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.dailyMessage,
            gate: PersonaFeedbackGate.snoozedTask,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime.add(const Duration(hours: 10)),
            characterId: 'char-secret',
            targetId: 'secret-task-42',
          ),
        );

        // 4. Dismissed suggestion exclusion.
        await service.recordOutreachFeedbackCompliance(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.characterInitiative,
            gate: PersonaFeedbackGate.dismissedSuggestion,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: baseTime.add(const Duration(hours: 11)),
            characterId: 'char-secret',
            targetId: 'secret-suggestion-99',
          ),
        );

        // Subsequent evaluateFeedbackDirectives must NOT double-count already-reconciled directives.
        await service.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: 'stalled_task:secret-task-42',
          type: FeedbackDirectiveType.snooze,
          timestamp: baseTime.add(const Duration(hours: 12)),
          wasHonored: (_) => true,
        );
        await service.evaluateFeedbackDirectives(
          userId: userId,
          scopeKey: 'persona_suggestion:secret-suggestion-99',
          type: FeedbackDirectiveType.dismissal,
          timestamp: baseTime.add(const Duration(hours: 12)),
          wasHonored: (_) => true,
        );

        // Read back through a fresh PersonaMetricsService instance (cross-isolate reload).
        final reader = PersonaMetricsService(
          store: PersonaMetricsService.createSharedPrefsStore(),
          clock: () => baseTime.add(const Duration(hours: 12)),
          userIdResolver: () async => userId,
        );
        final report = await reader.buildWeeklyReport(
          userId: userId,
          now: baseTime.add(const Duration(hours: 12)),
        );

        expect(report.feedbackAdaptation.totalEvaluated, 4);
        expect(report.feedbackAdaptation.totalHonored, 4);
        expect(report.feedbackAdaptation.adaptationRate, 1.0);
        expect(
          report.feedbackAdaptation
              .byType[FeedbackDirectiveType.preferenceChange]?.honoredCount,
          1,
        );
        expect(
          report.feedbackAdaptation.byType[FeedbackDirectiveType.snooze]
              ?.honoredCount,
          2,
        );
        expect(
          report.feedbackAdaptation.byType[FeedbackDirectiveType.dismissal]
              ?.honoredCount,
          1,
        );

        // Privacy & schema checks.
        final snapshot = await reader.loadSnapshot(userId);
        final temporarySilenceRecord = snapshot.feedbackAdaptations.singleWhere(
          (record) =>
              record.gate == PersonaFeedbackGate.temporarySilence.wireValue,
        );
        expect(temporarySilenceRecord.type, FeedbackDirectiveType.snooze);
        expect(
          snapshot.feedbackAdaptations.map((e) => e.channel).toSet(),
          equals({'daily_message', 'character_initiative'}),
        );
        expect(
          snapshot.feedbackAdaptations.map((e) => e.gate).toSet(),
          equals({
            'quiet_hours',
            'temporary_silence',
            'snoozed_task',
            'dismissed_suggestion',
          }),
        );
        final snapshotJson = jsonEncode(snapshot.toJson());
        expect(snapshotJson, isNot(contains('secret-task-42')));
        expect(snapshotJson, isNot(contains('secret-suggestion-99')));
        expect(snapshotJson, isNot(contains('char-secret')));
      },
    );

    test(
      'PersonaOutreachFeedbackLogger delegates to PersonaMetricsService without writing legacy prefs key',
      () async {
        SharedPreferences.setMockInitialValues({});
        final now = DateTime.utc(2026, 12, 18, 2, 0);
        final metrics = PersonaMetricsService(
          store: PersonaMetricsService.createSharedPrefsStore(),
          clock: () => now,
          userIdResolver: () async => userId,
        );
        final logger = PersonaOutreachFeedbackLogger.forTesting(
          metricsService: metrics,
        );

        await logger.record(
          PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.dailyMessage,
            gate: PersonaFeedbackGate.quietHours,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: now,
            characterId: 'aria',
            deferredUntil: now.add(const Duration(hours: 6)),
          ),
          userId: userId,
        );

        final prefs = await SharedPreferences.getInstance();
        expect(
            prefs.containsKey('persona_outreach_feedback_events_v1'), isFalse);

        final report = await metrics.buildWeeklyReport(
          userId: userId,
          now: now,
        );
        expect(report.feedbackAdaptation.totalEvaluated, 1);
        expect(report.feedbackAdaptation.totalHonored, 1);
        expect(
          report.feedbackAdaptation
              .byType[FeedbackDirectiveType.preferenceChange]?.honoredCount,
          1,
        );
      },
    );
  });
}

class _ThrowingLoadPersonaMetricsStore implements PersonaMetricsStore {
  @override
  Future<PersonaMetricsSnapshot> load(String userId) async {
    throw StateError('Simulated load failure');
  }

  @override
  Future<void> save(String userId, PersonaMetricsSnapshot snapshot) async {}
}

class _DelayedPersonaMetricsStore implements PersonaMetricsStore {
  _DelayedPersonaMetricsStore({
    required this.loadDelay,
    required this.saveDelay,
    int failNextSaveCount = 0,
  }) : _remainingSaveFailures = failNextSaveCount;

  final Duration loadDelay;
  final Duration saveDelay;
  int _remainingSaveFailures;
  final Map<String, PersonaMetricsSnapshot> _byUser = {};

  @override
  Future<PersonaMetricsSnapshot> load(String userId) async {
    await Future<void>.delayed(loadDelay);
    return _byUser[userId] ?? const PersonaMetricsSnapshot();
  }

  @override
  Future<void> save(String userId, PersonaMetricsSnapshot snapshot) async {
    await Future<void>.delayed(saveDelay);
    if (_remainingSaveFailures > 0) {
      _remainingSaveFailures--;
      throw StateError('Simulated storage failure');
    }
    _byUser[userId] = snapshot;
  }
}
