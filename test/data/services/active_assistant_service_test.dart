import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/persona_suggestion_governor.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingMetricsService extends PersonaMetricsService {
  _RecordingMetricsService() : super.forTesting();

  final List<String> evaluatedScopes = [];

  @override
  Future<void> evaluateFeedbackDirectives({
    String? userId,
    required String scopeKey,
    FeedbackDirectiveType? type,
    required bool Function(FeedbackDirectiveRecord directive) wasHonored,
    DateTime? timestamp,
  }) async {
    evaluatedScopes.add(scopeKey);
  }
}

void main() {
  group('ActiveAssistantService', () {
    // 2026-11-16 12:30 UTC = 2026-11-16 09:30 local (morning period active: 09:00 - 14:00)
    final fixedMorning = DateTime.utc(2026, 11, 16, 12, 30);

    ActiveAssistantSettings currentSettings = ActiveAssistantSettings.defaults;
    String? dismissedKey;
    Map<String, String> stalledSnooze = {};
    String? personaSuggestionsRaw;

    setUp(() {
      currentSettings = ActiveAssistantSettings.defaults;
      dismissedKey = null;
      stalledSnooze = {};
      personaSuggestionsRaw = null;
    });

    ActiveAssistantService createService({DateTime Function()? clock}) {
      return ActiveAssistantService.forTesting(
        clock: clock ?? () => fixedMorning,
        loadSettings: () async => currentSettings,
        saveSettings: (s) async => currentSettings = s,
        loadDismissedBriefingKey: () async => dismissedKey,
        saveDismissedBriefingKey: (k) async => dismissedKey = k,
        loadStalledSnoozeMap: () async => stalledSnooze,
        saveStalledSnoozeMap: (m) async => stalledSnooze = m,
        loadPersonaSuggestionsRaw: () async => personaSuggestionsRaw,
        savePersonaSuggestionsRaw: (j) async => personaSuggestionsRaw = j,
      );
    }

    test('buildState returns briefing when active period has items', () async {
      final service = createService();
      final items = [
        const TodoItem(
          id: '1',
          text: 'Overdue task',
          due: '2026-11-15',
          dueDate: '2026-11-15',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];

      final state = await service.buildState(items);
      expect(state.briefing, isNotNull);
      expect(state.briefing!.period, DailyBriefingPeriod.morning);
      expect(state.briefing!.overdueItems.length, 1);
    });

    test('buildState returns null briefing when items are empty', () async {
      final service = createService();
      final state = await service.buildState(const []);
      expect(state.briefing, isNull);
    });

    test('buildState returns null briefing when dismissed for this period',
        () async {
      final service = createService();
      final items = [
        const TodoItem(
          id: '1',
          text: 'Task today',
          due: '2026-11-16',
          dueDate: '2026-11-16',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];

      // Dismiss morning briefing for 2026-11-16
      dismissedKey = '2026-11-16:morning';

      final state = await service.buildState(items);
      expect(state.briefing, isNull);
    });

    test('buildState computes stalledNudges even when briefing is dismissed',
        () async {
      final service = createService();
      final items = [
        const TodoItem(
          id: 'stalled_1',
          text: 'Task stalled 4 days',
          due: '2026-11-12',
          dueDate: '2026-11-12',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];

      dismissedKey = '2026-11-16:morning';

      final state = await service.buildState(items);
      expect(state.briefing, isNull);
      expect(state.stalledNudges.length, 1);
      expect(state.stalledNudges.first.item.id, 'stalled_1');
      expect(state.stalledNudges.first.stalledDays, 4);
    });

    test('buildState computes stalledNudges when period is null', () async {
      // 2026-11-16 11:30 UTC = 2026-11-16 08:30 local (outside quiet hours 22:00-08:00, but before 09:00 morning briefing)
      final preBriefingTime = DateTime.utc(2026, 11, 16, 11, 30);
      final service = createService(clock: () => preBriefingTime);
      final items = [
        const TodoItem(
          id: 'stalled_1',
          text: 'Task stalled 4 days',
          due: '2026-11-12',
          dueDate: '2026-11-12',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];

      final state = await service.buildState(items);
      expect(state.briefing, isNull);
      expect(state.stalledNudges.length, 1);
      expect(state.stalledNudges.first.item.id, 'stalled_1');
    });

    test('dismissBriefing stores dismissed key', () async {
      final service = createService();
      const briefing = DailyBriefing(
        period: DailyBriefingPeriod.morning,
        dateKey: '2026-11-16',
      );

      await service.dismissBriefing(briefing);
      expect(dismissedKey, '2026-11-16:morning');
    });

    test('silenceFor updates settings with future timestamp', () async {
      final service = createService();
      await service.silenceFor(const Duration(hours: 2));

      expect(currentSettings.silencedUntilIso, isNotNull);
      final silencedUntil =
          DateTime.parse(currentSettings.silencedUntilIso!).toUtc();
      expect(
        silencedUntil,
        fixedMorning.add(const Duration(hours: 2)).toUtc(),
      );
    });

    test('load and save stalled snooze map works', () async {
      final service = createService();
      await service.saveStalledSnoozeMap({'item1': '2026-11-20T10:00:00Z'});
      final loaded = await service.loadStalledSnoozeMap();
      expect(loaded, {'item1': '2026-11-20T10:00:00Z'});
    });

    test('snoozeStalledTask adds snooze and prunes expired snoozes', () async {
      stalledSnooze = {
        'expired_task':
            '2026-11-15T10:00:00.000Z', // Expired relative to fixedMorning (2026-11-16 12:30 UTC)
        'valid_task': '2026-11-18T10:00:00.000Z', // Still valid
      };

      final service = createService();
      await service.snoozeStalledTask('new_task',
          duration: const Duration(days: 3));

      expect(stalledSnooze.containsKey('expired_task'), isFalse);
      expect(stalledSnooze['valid_task'], '2026-11-18T10:00:00.000Z');
      expect(
        stalledSnooze['new_task'],
        fixedMorning.add(const Duration(days: 3)).toUtc().toIso8601String(),
      );
    });

    test('clearStalledSnooze removes task from snooze map', () async {
      stalledSnooze = {
        'task_to_clear': '2026-11-20T10:00:00.000Z',
        'task_to_keep': '2026-11-20T10:00:00.000Z',
      };

      final service = createService();
      await service.clearStalledSnooze('task_to_clear');

      expect(stalledSnooze.containsKey('task_to_clear'), isFalse);
      expect(stalledSnooze['task_to_keep'], '2026-11-20T10:00:00.000Z');
    });

    PersonaTaskSuggestion createSuggestion({
      String id = 'sug-1',
      String characterId = 'yaoyao',
      String characterName = 'Yaoyao',
      String message = 'Take a break!',
      String? createdAt,
      bool dismissed = false,
    }) {
      return PersonaTaskSuggestion(
        id: id,
        characterId: characterId,
        characterName: characterName,
        message: message,
        proposal: TodoProposal(
          id: 'prop-$id',
          title: 'Rest a bit',
          dateState: TodoProposalDateState.unspecified,
          timeState: TodoProposalTimeState.unspecified,
        ),
        createdAt: createdAt ?? fixedMorning.toUtc().toIso8601String(),
        dismissed: dismissed,
      );
    }

    test('tryAddPersonaSuggestion adds suggestion when governor allows',
        () async {
      final service = createService();
      final suggestion = createSuggestion();

      final added = await service.tryAddPersonaSuggestion(suggestion);
      expect(added, isTrue);

      final loaded = await service.loadPersonaSuggestions();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'sug-1');
      expect(loaded.first.characterName, 'Yaoyao');
      expect(loaded.first.proposal.title, 'Rest a bit');
    });

    test(
        'tryAddPersonaSuggestion rejects suggestion when frequency spacing violated',
        () async {
      final service = createService();
      final suggestion1 = createSuggestion(
        id: 'sug-1',
        createdAt: fixedMorning.toUtc().toIso8601String(),
      );
      final added1 = await service.tryAddPersonaSuggestion(
        suggestion1,
        now: fixedMorning,
      );
      expect(added1, isTrue);

      // 30 minutes later - should be rejected by 2h minSpacing
      final suggestion2 = createSuggestion(
        id: 'sug-2',
        createdAt: fixedMorning
            .add(const Duration(minutes: 30))
            .toUtc()
            .toIso8601String(),
      );
      final added2 = await service.tryAddPersonaSuggestion(
        suggestion2,
        now: fixedMorning.add(const Duration(minutes: 30)),
      );
      expect(added2, isFalse);

      final loaded = await service.loadPersonaSuggestions();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'sug-1');
    });

    test('dismissPersonaSuggestion marks matching suggestion as dismissed',
        () async {
      final service = createService();
      final suggestion = createSuggestion(id: 'sug-1');
      await service.tryAddPersonaSuggestion(suggestion);

      await service.dismissPersonaSuggestion('sug-1');
      final loaded = await service.loadPersonaSuggestions();
      expect(loaded.first.dismissed, isTrue);
      expect(loaded.first.dismissedAt, fixedMorning.toUtc().toIso8601String());
      expect(currentSettings.consecutiveDismissals, 1);
      expect(
        currentSettings.lastDismissedAtIso,
        fixedMorning.toUtc().toIso8601String(),
      );
    });

    test(
        'dismissPersonaSuggestion preserves settings and silence and avoids double-counting',
        () async {
      final existingSilence =
          fixedMorning.add(const Duration(hours: 6)).toUtc().toIso8601String();
      currentSettings = ActiveAssistantSettings(
        morningBriefingEnabled: false,
        morningBriefingMinutes: 510,
        afternoonBriefingEnabled: true,
        afternoonBriefingMinutes: 900,
        stalledReminderEnabled: false,
        stalledThresholdDays: 5,
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 4,
        quietHoursEnabled: false,
        quietHoursStartMinutes: 1200,
        quietHoursEndMinutes: 420,
        silencedUntilIso: existingSilence,
      );

      final suggestion = createSuggestion(id: 'sug-1');
      personaSuggestionsRaw = jsonEncode([suggestion.toJson()]);

      var clock = fixedMorning;
      final service = createService(clock: () => clock);

      await service.dismissPersonaSuggestion('sug-1');
      expect(currentSettings.consecutiveDismissals, 1);
      expect(
        currentSettings.lastDismissedAtIso,
        fixedMorning.toUtc().toIso8601String(),
      );
      expect(currentSettings.silencedUntilIso, existingSilence);
      expect(currentSettings.morningBriefingEnabled, isFalse);
      expect(currentSettings.morningBriefingMinutes, 510);
      expect(currentSettings.afternoonBriefingMinutes, 900);
      expect(currentSettings.stalledReminderEnabled, isFalse);
      expect(currentSettings.stalledThresholdDays, 5);
      expect(currentSettings.maxPersonaSuggestionsPerDay, 4);
      expect(currentSettings.quietHoursEnabled, isFalse);

      // Re-dismissing the same suggestion or unknown ID must be a no-op.
      clock = fixedMorning.add(const Duration(hours: 1));
      await service.dismissPersonaSuggestion('sug-1');
      await service.dismissPersonaSuggestion('sug-missing');

      expect(currentSettings.consecutiveDismissals, 1);
      expect(
        currentSettings.lastDismissedAtIso,
        fixedMorning.toUtc().toIso8601String(),
      );
      expect(currentSettings.silencedUntilIso, existingSilence);
    });

    test(
        'two dismissals pause suggestions for 7 days across reload and reset after expiration',
        () async {
      var clock = fixedMorning;
      ActiveAssistantService buildReloadedService() =>
          createService(clock: () => clock);

      final service1 = buildReloadedService();
      final sug1 = createSuggestion(
        id: 'sug-1',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service1.tryAddPersonaSuggestion(sug1), isTrue);
      await service1.dismissPersonaSuggestion('sug-1');

      // Reload service after 1st dismissal: still allowed once spacing passes.
      clock = fixedMorning.add(const Duration(hours: 3));
      final service2 = buildReloadedService();
      expect(
        (await service2.loadSettings()).consecutiveDismissals,
        1,
      );
      final sug2 = createSuggestion(
        id: 'sug-2',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service2.tryAddPersonaSuggestion(sug2), isTrue);

      final secondDismissalAt = clock;
      await service2.dismissPersonaSuggestion('sug-2');

      // Reload service immediately after 2nd dismissal: paused for 7 days.
      clock = secondDismissalAt.add(const Duration(days: 1));
      final service3 = buildReloadedService();
      final pausedSettings = await service3.loadSettings();
      expect(pausedSettings.consecutiveDismissals, 2);
      expect(
        pausedSettings.lastDismissedAtIso,
        secondDismissalAt.toUtc().toIso8601String(),
      );
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock,
          settings: pausedSettings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );
      expect(
        await service3.tryAddPersonaSuggestion(
          createSuggestion(
            id: 'sug-blocked-day1',
            createdAt: clock.toUtc().toIso8601String(),
          ),
        ),
        isFalse,
      );

      // Still paused 1 hour before the 7-day boundary.
      clock = secondDismissalAt.add(const Duration(days: 6, hours: 23));
      final service4 = buildReloadedService();
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock,
          settings: await service4.loadSettings(),
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // At exactly 7 days, pause expires and suggestions resume.
      clock = secondDismissalAt.add(const Duration(days: 7));
      final service5 = buildReloadedService();
      final resumedSettings = await service5.loadSettings();
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock,
          settings: resumedSettings,
          recentSuggestionTimestamps: const [],
        ),
        isTrue,
      );
      final sug3 = createSuggestion(
        id: 'sug-3',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service5.tryAddPersonaSuggestion(sug3), isTrue);

      // Dismissing once after pause expiration resets streak to 1 (no immediate re-pause).
      await service5.dismissPersonaSuggestion('sug-3');
      final service6 = buildReloadedService();
      final afterResetSettings = await service6.loadSettings();
      expect(afterResetSettings.consecutiveDismissals, 1);
      expect(
        afterResetSettings.lastDismissedAtIso,
        clock.toUtc().toIso8601String(),
      );

      clock = clock.add(const Duration(hours: 3));
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock,
          settings: await service6.loadSettings(),
          recentSuggestionTimestamps: [
            DateTime.parse(sug3.createdAt),
          ],
        ),
        isTrue,
      );
    });

    test(
        'dismiss -> accept -> dismiss resets streak and does not pause suggestions',
        () async {
      final existingSilence = fixedMorning
          .subtract(const Duration(hours: 2))
          .toUtc()
          .toIso8601String();
      currentSettings = ActiveAssistantSettings(
        maxPersonaSuggestionsPerDay: 5,
        quietHoursEnabled: false,
        silencedUntilIso: existingSilence,
      );

      var clock = fixedMorning;
      final service = createService(clock: () => clock);

      // 1. Dismiss first suggestion -> count = 1.
      final sug1 = createSuggestion(
        id: 'sug-1',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service.tryAddPersonaSuggestion(sug1), isTrue);
      await service.dismissPersonaSuggestion('sug-1');
      expect(currentSettings.consecutiveDismissals, 1);

      // 2. Accept second suggestion (matched by proposal id, like TodoProposalCard).
      clock = fixedMorning.add(const Duration(hours: 3));
      final sug2 = createSuggestion(
        id: 'sug-2',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service.tryAddPersonaSuggestion(sug2), isTrue);
      await service.recordPersonaSuggestionAccepted(sug2.proposal.id);

      expect(currentSettings.consecutiveDismissals, 0);
      expect(currentSettings.lastDismissedAtIso, isNull);
      expect(currentSettings.silencedUntilIso, existingSilence);
      expect(currentSettings.maxPersonaSuggestionsPerDay, 5);
      expect(currentSettings.quietHoursEnabled, isFalse);

      // 3. Dismiss third suggestion -> count = 1 (NOT 2, NOT paused).
      clock = fixedMorning.add(const Duration(hours: 6));
      final sug3 = createSuggestion(
        id: 'sug-3',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service.tryAddPersonaSuggestion(sug3), isTrue);
      await service.dismissPersonaSuggestion('sug-3');
      expect(currentSettings.consecutiveDismissals, 1);

      clock = clock.add(const Duration(hours: 3));
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock,
          settings: currentSettings,
          recentSuggestionTimestamps: [DateTime.parse(sug3.createdAt)],
        ),
        isTrue,
      );
    });

    test(
        'recordPersonaSuggestionAccepted ignores unrelated or already-dismissed suggestions',
        () async {
      var clock = fixedMorning;
      final service = createService(clock: () => clock);

      final sug1 = createSuggestion(
        id: 'sug-1',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await service.tryAddPersonaSuggestion(sug1), isTrue);
      await service.dismissPersonaSuggestion('sug-1');
      expect(currentSettings.consecutiveDismissals, 1);

      // Unrelated proposal id must not reset streak.
      await service.recordPersonaSuggestionAccepted('prop-unrelated');
      expect(currentSettings.consecutiveDismissals, 1);

      // Already-dismissed suggestion id/proposal id must not reset streak.
      await service.recordPersonaSuggestionAccepted('sug-1');
      await service.recordPersonaSuggestionAccepted(sug1.proposal.id);
      expect(currentSettings.consecutiveDismissals, 1);
      expect(
        currentSettings.lastDismissedAtIso,
        fixedMorning.toUtc().toIso8601String(),
      );
    });

    test(
        'UserStorage preserves restrictive legacy settings read-only on upgrade and isolates accounts',
        () async {
      final legacySilence =
          fixedMorning.add(const Duration(hours: 4)).toUtc().toIso8601String();
      final legacyPausedAt = fixedMorning
          .subtract(const Duration(days: 1))
          .toUtc()
          .toIso8601String();
      final legacyPayload = jsonEncode(
        ActiveAssistantSettings(
          morningBriefingEnabled: false,
          personaSuggestionsEnabled: false,
          maxPersonaSuggestionsPerDay: 9,
          quietHoursEnabled: true,
          silencedUntilIso: legacySilence,
          consecutiveDismissals: 2,
          lastDismissedAtIso: legacyPausedAt,
        ).toJson(),
      );
      final legacySuggestions = jsonEncode([
        createSuggestion(
          id: 'legacy-sug',
          createdAt: fixedMorning.toUtc().toIso8601String(),
        ).toJson(),
      ]);
      SharedPreferences.setMockInitialValues({
        'active_assistant_settings': legacyPayload,
        'active_assistant_dismissed_briefing': '2026-11-16:morning',
        'active_assistant_stalled_snooze': jsonEncode({
          'legacy-task': fixedMorning
              .add(const Duration(days: 2))
              .toUtc()
              .toIso8601String(),
        }),
        'active_assistant_persona_suggestions': legacySuggestions,
      });

      var clock = fixedMorning;
      ActiveAssistantService realService() =>
          ActiveAssistantService.forTesting(clock: () => clock);

      // (a) Upgraded install with userId already saved ('alice'):
      // restrictive guards are preserved read-only; permissive cap (9) is NOT
      // copied above default (2), and legacy suggestions are NOT exposed.
      await UserStorage.saveUser('alice');
      final aliceService = realService();
      final aliceInitial = await aliceService.loadSettings();
      expect(aliceInitial.morningBriefingEnabled, isFalse);
      expect(aliceInitial.personaSuggestionsEnabled, isFalse);
      expect(aliceInitial.quietHoursEnabled, isTrue);
      expect(aliceInitial.silencedUntilIso, legacySilence);
      expect(aliceInitial.maxPersonaSuggestionsPerDay, 2);
      expect(aliceInitial.consecutiveDismissals, 2);
      expect(aliceInitial.lastDismissedAtIso, legacyPausedAt);
      expect(
        await UserStorage.getActiveAssistantDismissedBriefingKey(),
        isNull,
      );
      expect(await aliceService.loadStalledSnoozeMap(), isEmpty);
      expect(await aliceService.loadPersonaSuggestions(), isEmpty);

      // Legacy global keys remain untouched in SharedPreferences.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('active_assistant_settings'), legacyPayload);
      expect(
        prefs.getString('active_assistant_persona_suggestions'),
        legacySuggestions,
      );
      expect(
        prefs.getString('active_assistant_dismissed_briefing'),
        '2026-11-16:morning',
      );
      expect(
        jsonDecode(prefs.getString('active_assistant_stalled_snooze')!),
        contains('legacy-task'),
      );

      // Once Alice explicitly saves scoped settings, Bob never sees Alice's
      // scoped values or Alice's persona suggestions.
      final aliceSilence = fixedMorning
          .subtract(const Duration(hours: 1))
          .toUtc()
          .toIso8601String();
      await aliceService.saveSettings(
        ActiveAssistantSettings(
          maxPersonaSuggestionsPerDay: 4,
          quietHoursEnabled: false,
          silencedUntilIso: aliceSilence,
        ),
      );
      final aliceSug1 = createSuggestion(
        id: 'alice-1',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await aliceService.tryAddPersonaSuggestion(aliceSug1), isTrue);
      await aliceService.dismissPersonaSuggestion('alice-1');

      clock = fixedMorning.add(const Duration(hours: 3));
      final aliceSug2 = createSuggestion(
        id: 'alice-2',
        createdAt: clock.toUtc().toIso8601String(),
      );
      expect(await aliceService.tryAddPersonaSuggestion(aliceSug2), isTrue);
      await aliceService.dismissPersonaSuggestion('alice-2');
      await aliceService.dismissBriefing(
        const DailyBriefing(
          period: DailyBriefingPeriod.morning,
          dateKey: '2026-11-16',
        ),
      );
      await aliceService.snoozeStalledTask('alice-task');

      // (b) Second account ('bob'): never receives Alice's scoped settings,
      // Alice's snoozes, or Alice's/legacy suggestions.
      await UserStorage.saveUser('bob');
      final bobService = realService();
      final bobSettings = await bobService.loadSettings();
      expect(bobSettings.maxPersonaSuggestionsPerDay, 2);
      expect(bobSettings.silencedUntilIso, legacySilence);
      expect(await bobService.loadPersonaSuggestions(), isEmpty);
      expect(
        (await bobService.loadStalledSnoozeMap()).containsKey('alice-task'),
        isFalse,
      );

      // Switch back to Alice: Alice's scoped paused state & data are intact.
      await UserStorage.saveUser('alice');
      final aliceReloaded = realService();
      final aliceSettings = await aliceReloaded.loadSettings();
      expect(aliceSettings.consecutiveDismissals, 2);
      expect(aliceSettings.silencedUntilIso, aliceSilence);
      expect(aliceSettings.maxPersonaSuggestionsPerDay, 4);
      expect((await aliceReloaded.loadPersonaSuggestions()).length, 2);
      expect(
        (await aliceReloaded.loadStalledSnoozeMap()).containsKey('alice-task'),
        isTrue,
      );
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: clock.add(const Duration(days: 1)),
          settings: aliceSettings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // Legacy global keys are still untouched and readable with null userId.
      expect(prefs.getString('active_assistant_settings'), legacyPayload);
      await UserStorage.clearUser();
      final unscopedService = realService();
      final unscoped = await unscopedService.loadSettings();
      expect(unscoped.maxPersonaSuggestionsPerDay, 9);
      expect(
        await UserStorage.getActiveAssistantDismissedBriefingKey(),
        '2026-11-16:morning',
      );
      expect(
        (await unscopedService.loadStalledSnoozeMap())
            .containsKey('legacy-task'),
        isTrue,
      );
    });

    test(
        'named accounts never leak legacy snooze/briefing on ID collision, write, clear, expiry or metrics',
        () async {
      final legacySnoozeJson = jsonEncode({
        'shared-task':
            fixedMorning.add(const Duration(days: 5)).toUtc().toIso8601String(),
      });
      SharedPreferences.setMockInitialValues({
        'active_assistant_stalled_snooze': legacySnoozeJson,
        'active_assistant_dismissed_briefing': '2026-11-16:morning',
      });

      var clock = fixedMorning;
      final metrics = _RecordingMetricsService();
      ActiveAssistantService realService() => ActiveAssistantService.forTesting(
            clock: () => clock,
            metricsService: metrics,
          );

      const collidingTask = TodoItem(
        id: 'shared-task',
        text: 'Task stalled 4 days',
        due: '2026-11-12',
        dueDate: '2026-11-12',
        done: false,
        createdAt: '2026-11-01T10:00:00.000Z',
      );

      // Alice: buildState must not see legacy snooze or legacy dismissed briefing
      // and must not send legacy taskId/date to metrics.
      await UserStorage.saveUser('alice');
      final alice = realService();
      final aliceState = await alice.buildState([collidingTask]);
      expect(aliceState.stalledNudges.map((n) => n.item.id), ['shared-task']);
      expect(aliceState.briefing, isNotNull);
      expect(metrics.evaluatedScopes, isEmpty);

      // Alice snoozes her own task: legacy 'shared-task' must NOT be copied.
      await alice.snoozeStalledTask('alice-own-task');
      final aliceSnoozes = await alice.loadStalledSnoozeMap();
      expect(aliceSnoozes.keys, ['alice-own-task']);
      expect(aliceSnoozes.containsKey('shared-task'), isFalse);

      // Alice clears her own task: legacy 'shared-task' must NOT resurrect.
      await alice.clearStalledSnooze('alice-own-task');
      expect(await alice.loadStalledSnoozeMap(), isEmpty);

      // Bob with colliding ID 'shared-task': starts unsnoozed, no metric leak.
      await UserStorage.saveUser('bob');
      final bob = realService();
      final bobInitial = await bob.buildState([collidingTask]);
      expect(bobInitial.stalledNudges.map((n) => n.item.id), ['shared-task']);
      expect(bobInitial.briefing, isNotNull);
      expect(metrics.evaluatedScopes, isEmpty);

      // Bob snoozes and then clears 'shared-task': does NOT resurrect legacy.
      await bob.snoozeStalledTask('shared-task',
          duration: const Duration(days: 1));
      expect((await bob.loadStalledSnoozeMap()).containsKey('shared-task'),
          isTrue);
      await bob.clearStalledSnooze('shared-task');
      expect(await bob.loadStalledSnoozeMap(), isEmpty);

      // After clearing, buildState surfaces 'shared-task' again for Bob.
      final bobAfterClear = await bob.buildState([collidingTask]);
      expect(
          bobAfterClear.stalledNudges.map((n) => n.item.id), ['shared-task']);

      // Legacy global keys remain intact for unscoped (null userId) callers.
      final prefs = await SharedPreferences.getInstance();
      expect(
          prefs.getString('active_assistant_stalled_snooze'), legacySnoozeJson);
      expect(
        prefs.getString('active_assistant_dismissed_briefing'),
        '2026-11-16:morning',
      );
      await UserStorage.clearUser();
      expect(
        (await realService().loadStalledSnoozeMap()).containsKey('shared-task'),
        isTrue,
      );
      expect(
        await UserStorage.getActiveAssistantDismissedBriefingKey(),
        '2026-11-16:morning',
      );
    });

    test(
        'buildState hides pending persona suggestions during 7-day dismissal pause',
        () async {
      var clock = fixedMorning;
      final service = createService(clock: () => clock);

      final pending = createSuggestion(
        id: 'sug-pending',
        createdAt: clock.toUtc().toIso8601String(),
      );
      personaSuggestionsRaw = jsonEncode([pending.toJson()]);
      currentSettings = ActiveAssistantSettings(
        quietHoursEnabled: false,
        consecutiveDismissals: 2,
        lastDismissedAtIso:
            clock.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      );

      final pausedState = await service.buildState(const []);
      expect(pausedState.personaSuggestions, isEmpty);

      // After 7 days elapse, pending suggestion can surface again.
      clock = clock.add(const Duration(days: 6));
      final resumedState = await service.buildState(const []);
      expect(resumedState.personaSuggestions.length, 1);
      expect(resumedState.personaSuggestions.first.id, 'sug-pending');
    });

    test(
        'account switch during awaits aborts writes without touching the new account',
        () async {
      var activeUser = 'alice';
      var settingsA = ActiveAssistantSettings(quietHoursEnabled: false);
      var settingsB = ActiveAssistantSettings(
        quietHoursEnabled: false,
        consecutiveDismissals: 0,
      );
      var suggestionsA = jsonEncode([
        createSuggestion(
          id: 'sug-a',
          createdAt: fixedMorning.toUtc().toIso8601String(),
        ).toJson(),
      ]);
      var suggestionsB = jsonEncode(const []);
      var switchOnLoadSuggestions = false;
      var switchOnLoadSettings = false;

      final service = ActiveAssistantService.forTesting(
        clock: () => fixedMorning,
        getUserId: () async => activeUser,
        loadSettings: () async {
          if (switchOnLoadSettings) {
            activeUser = 'bob';
          }
          return activeUser == 'alice' ? settingsA : settingsB;
        },
        saveSettings: (s) async {
          if (activeUser == 'alice') {
            settingsA = s;
          } else {
            settingsB = s;
          }
        },
        loadPersonaSuggestionsRaw: () async {
          final raw = activeUser == 'alice' ? suggestionsA : suggestionsB;
          if (switchOnLoadSuggestions) {
            activeUser = 'bob';
          }
          return raw;
        },
        savePersonaSuggestionsRaw: (j) async {
          if (activeUser == 'alice') {
            suggestionsA = j;
          } else {
            suggestionsB = j;
          }
        },
      );

      // Account switches while dismissPersonaSuggestion awaits reading suggestions.
      switchOnLoadSuggestions = true;
      await service.dismissPersonaSuggestion('sug-a');
      switchOnLoadSuggestions = false;

      expect(suggestionsB, jsonEncode(const []));
      expect(settingsB.consecutiveDismissals, 0);
      expect(settingsB.lastDismissedAtIso, isNull);

      // Account switches while silenceFor awaits loading settings.
      activeUser = 'alice';
      switchOnLoadSettings = true;
      await service.silenceFor(const Duration(hours: 2));
      switchOnLoadSettings = false;

      expect(settingsB.silencedUntilIso, isNull);
    });

    test(
        'loadOutreachFeedbackSnapshot returns active snoozes and recent dismissals without raw text',
        () async {
      stalledSnooze = {
        'task-active':
            fixedMorning.add(const Duration(days: 2)).toUtc().toIso8601String(),
        'task-expired': fixedMorning
            .subtract(const Duration(hours: 1))
            .toUtc()
            .toIso8601String(),
      };
      final recentDismissed = createSuggestion(
        id: 'sug-recent',
        message: 'Secret raw message content that must not leak',
        createdAt: fixedMorning
            .subtract(const Duration(days: 2))
            .toUtc()
            .toIso8601String(),
        dismissed: true,
      ).copyWith(
        dismissedAt: fixedMorning
            .subtract(const Duration(hours: 4))
            .toUtc()
            .toIso8601String(),
      );
      final staleDismissed = createSuggestion(
        id: 'sug-stale',
        createdAt: fixedMorning
            .subtract(const Duration(days: 10))
            .toUtc()
            .toIso8601String(),
        dismissed: true,
      );
      final activeSuggestion = createSuggestion(id: 'sug-active');
      personaSuggestionsRaw = jsonEncode([
        recentDismissed.toJson(),
        staleDismissed.toJson(),
        activeSuggestion.toJson(),
      ]);

      final service = createService();
      final snapshot = await service.loadOutreachFeedbackSnapshot();

      expect(snapshot.activeSnoozedTaskIds, {'task-active'});
      expect(snapshot.recentDismissedSuggestions.length, 1);
      final signal = snapshot.recentDismissedSuggestions.first;
      expect(signal.suggestionId, 'sug-recent');
      expect(signal.taskId, 'prop-sug-recent');
      expect(signal.category, 'task_suggestion');
      expect(
        signal.timestamp,
        fixedMorning.subtract(const Duration(hours: 4)).toUtc(),
      );
      final encoded = jsonEncode(signal.toJson());
      expect(encoded, isNot(contains('Secret raw message')));
      expect(encoded, isNot(contains('Rest a bit')));
    });

    test(
        'buildState includes active persona suggestions and filters dismissed/silenced',
        () async {
      final service = createService();
      final suggestion1 = createSuggestion(id: 'sug-1');
      final suggestion2 = createSuggestion(
        id: 'sug-2',
        createdAt: fixedMorning
            .subtract(const Duration(hours: 3))
            .toUtc()
            .toIso8601String(),
        dismissed: true,
      );
      personaSuggestionsRaw =
          jsonEncode([suggestion1.toJson(), suggestion2.toJson()]);

      // Load with active suggestions enabled
      final state1 = await service.buildState(const []);
      expect(state1.personaSuggestions.length, 1);
      expect(state1.personaSuggestions.first.id, 'sug-1');

      // When disabled in settings
      currentSettings = currentSettings.copyWith(
        personaSuggestionsEnabled: false,
      );
      final state2 = await service.buildState(const []);
      expect(state2.personaSuggestions, isEmpty);

      // When silenced
      currentSettings = currentSettings.copyWith(
        personaSuggestionsEnabled: true,
        silencedUntilIso: fixedMorning
            .add(const Duration(hours: 1))
            .toUtc()
            .toIso8601String(),
      );
      final state3 = await service.buildState(const []);
      expect(state3.personaSuggestions, isEmpty);
    });
  });
}
