import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/active_assistant_focus.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';

TodoItem _task(String id, {bool done = false, String? deletedAt}) => TodoItem(
      id: id,
      text: id,
      due: '',
      done: done,
      createdAt: '2026-11-28T12:00:00Z',
      deletedAt: deletedAt,
    );

PersonaTaskSuggestion _suggestion(String id, {bool dismissed = false}) =>
    PersonaTaskSuggestion(
      id: id,
      characterId: 'persona',
      characterName: 'Ana',
      message: 'Mensagem $id',
      proposal: TodoProposal(
        id: 'proposal-$id',
        title: 'Titulo $id',
        dateState: TodoProposalDateState.unspecified,
        timeState: TodoProposalTimeState.unspecified,
      ),
      createdAt: '2026-11-28T12:00:00Z',
      dismissed: dismissed,
    );

ActiveAssistantState _state({
  DailyBriefing? briefing,
  List<PersonaTaskSuggestion> suggestions = const [],
}) =>
    ActiveAssistantState(
      settings: ActiveAssistantSettings.defaults,
      briefing: briefing,
      personaSuggestions: suggestions,
    );

void main() {
  final items = [_task('a'), _task('b'), _task('done', done: true)];
  final suggestions = [_suggestion('s1'), _suggestion('s2')];
  final state = _state(suggestions: suggestions);

  test('selects only the task id from the notice', () {
    final focus = resolveActiveAssistantFocus(
      payload: 'aa:task:a',
      items: items,
      state: state,
    );
    expect(focus.kind, ActiveAssistantFocusKind.task);
    expect(focus.id, 'a');
    expect(focus.missing, isFalse);

    final other = resolveActiveAssistantFocus(
      payload: 'aa:task:b',
      items: items,
      state: state,
    );
    expect(other.id, 'b');
  });

  test('selects only the suggestion id and ignores a dismissed one', () {
    final focus = resolveActiveAssistantFocus(
      payload: 'aa:suggestion:s1',
      items: items,
      state: _state(
          suggestions: [_suggestion('s1'), _suggestion('s2', dismissed: true)]),
    );
    expect(focus.kind, ActiveAssistantFocusKind.suggestion);
    expect(focus.id, 's1');

    final missing = resolveActiveAssistantFocus(
      payload: 'aa:suggestion:s2',
      items: items,
      state: _state(suggestions: [_suggestion('s2', dismissed: true)]),
    );
    expect(missing.missing, isTrue);
    expect(missing.id, isNull);
  });

  test('done, removed, and invalid payloads open the panel as missing', () {
    expect(
      resolveActiveAssistantFocus(
        payload: 'aa:task:done',
        items: items,
        state: state,
      ).missing,
      isTrue,
    );
    expect(
      resolveActiveAssistantFocus(
        payload: 'aa:task:gone',
        items: [_task('gone', deletedAt: '2026-11-28T12:00:00Z')],
        state: state,
      ).missing,
      isTrue,
    );
    expect(
      resolveActiveAssistantFocus(
        payload: 'aa:',
        items: items,
        state: state,
      ).missing,
      isTrue,
    );
  });

  test('briefing matches date and period, and rejects the other window', () {
    final morning = _state(
      briefing: const DailyBriefing(
        period: DailyBriefingPeriod.morning,
        dateKey: '2026-11-28',
      ),
    );
    final match = resolveActiveAssistantFocus(
      payload: 'aa:briefing:2026-11-28:morning',
      items: items,
      state: morning,
    );
    expect(match.kind, ActiveAssistantFocusKind.briefing);
    expect(match.dateKey, '2026-11-28');
    expect(match.period, DailyBriefingPeriod.morning);

    expect(
      resolveActiveAssistantFocus(
        payload: 'aa:briefing:2026-11-28:afternoon',
        items: items,
        state: morning,
      ).missing,
      isTrue,
    );
    expect(
      resolveActiveAssistantFocus(
        payload: 'aa:briefing:2026-11-29:morning',
        items: items,
        state: morning,
      ).missing,
      isTrue,
    );
  });

  test('a launch payload is consumed once', () {
    ActiveAssistantLaunch.pending.value = null;
    ActiveAssistantLaunch.ask('aa:task:a');
    expect(ActiveAssistantLaunch.take(), 'aa:task:a');
    expect(ActiveAssistantLaunch.take(), isNull);
  });
}
