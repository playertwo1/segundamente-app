import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/active_assistant_notices.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/stalled_task_detector.dart';

void main() {
  final now = DateTime.utc(2026, 11, 28, 18);

  TodoItem task(String id, String text) => TodoItem(
        id: id,
        text: text,
        due: text,
        done: false,
        createdAt: '2026-11-01T12:00:00.000Z',
      );

  PersonaTaskSuggestion suggestion(String id, String createdAt) =>
      PersonaTaskSuggestion(
        id: id,
        characterId: 'persona',
        characterName: 'Persona',
        message: 'Sugestão $id',
        proposal: TodoProposal(
          id: 'prop-$id',
          title: 'Sugestão $id',
          dateState: TodoProposalDateState.unspecified,
          timeState: TodoProposalTimeState.unspecified,
        ),
        createdAt: createdAt,
      );

  ActiveAssistantState state({
    ActiveAssistantSettings? settings,
    DailyBriefing? briefing,
    List<StalledTaskNudge> stalled = const [],
    List<PersonaTaskSuggestion> suggestions = const [],
  }) =>
      ActiveAssistantState(
        settings: settings ??
            ActiveAssistantSettings(
              quietHoursEnabled: false,
            ),
        briefing: briefing,
        stalledNudges: stalled,
        personaSuggestions: suggestions,
      );

  test('plans the three categories and skips silence, empties and old days',
      () {
    final notices = ActiveAssistantNotices.plan(
      state: state(
        briefing: DailyBriefing(
          period: DailyBriefingPeriod.afternoon,
          dateKey: '2026-11-28',
          priorityItems: [task('p', 'Entregar o relatório')],
        ),
        stalled: [
          StalledTaskNudge(
            item: task('s1', 'Revisar nota'),
            stalledDays: 4,
            isOverdueStalled: false,
          ),
        ],
        suggestions: [
          suggestion('today', '2026-11-28T18:00:00.000Z'),
          suggestion('yesterday', '2026-11-27T18:00:00.000Z'),
        ],
      ),
      now: now,
      alreadyPosted: const {},
    );

    expect(notices.map((notice) => notice.payload), [
      'aa:briefing:2026-11-28:afternoon',
      'aa:task:s1',
      'aa:suggestion:today',
    ]);

    final silent = ActiveAssistantNotices.plan(
      state: state(
        settings: ActiveAssistantSettings(
          quietHoursEnabled: false,
          silencedUntilIso: now.add(const Duration(hours: 1)).toIso8601String(),
        ),
        briefing: DailyBriefing(
          period: DailyBriefingPeriod.morning,
          dateKey: '2026-11-28',
          overdueItems: [task('late', 'Atrasada')],
        ),
      ),
      now: now,
      alreadyPosted: const {},
    );
    expect(silent, isEmpty);

    final empty = ActiveAssistantNotices.plan(
      state: state(
        briefing: const DailyBriefing(
          period: DailyBriefingPeriod.morning,
          dateKey: '2026-11-28',
        ),
        stalled: [
          StalledTaskNudge(
            item: task('blank', '   '),
            stalledDays: 2,
            isOverdueStalled: false,
          ),
        ],
      ),
      now: now,
      alreadyPosted: const {},
    );
    expect(empty, isEmpty);
  });

  test('several stalled tasks become one notice and posted keys stay quiet',
      () {
    final stalled = [
      StalledTaskNudge(
        item: task('b', 'Beta'),
        stalledDays: 3,
        isOverdueStalled: true,
      ),
      StalledTaskNudge(
        item: task('a', 'Alfa'),
        stalledDays: 5,
        isOverdueStalled: true,
      ),
    ];
    final first = ActiveAssistantNotices.plan(
      state: state(stalled: stalled),
      now: now,
      alreadyPosted: const {},
    );
    expect(first, hasLength(1));
    expect(first.single.kind, ActiveAssistantNoticeKind.stalledMany);
    expect(first.single.payload, ActiveAssistantNotices.assistantPayload);
    expect(first.single.dedupKey, 'stalled:a,b');
    expect(first.single.count, 2);

    final again = ActiveAssistantNotices.plan(
      state: state(stalled: stalled),
      now: now,
      alreadyPosted: {first.single.dedupKey},
    );
    expect(again, isEmpty);
  });
}
