import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/stalled_task_detector.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ShownNotice {
  const _ShownNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.actions,
  });

  final int id;
  final String title;
  final String body;
  final String payload;
  final List<ActiveAssistantNotificationAction> actions;
}

class _FakeBackend implements ActiveAssistantNotificationBackend {
  final List<_ShownNotice> shown = [];
  final List<int> cancelledIds = [];
  bool enabled = true;

  @override
  Future<bool> notificationsEnabled() async => enabled;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelName,
    List<ActiveAssistantNotificationAction> actions = const [],
  }) async {
    shown.add(_ShownNotice(
      id: id,
      title: title,
      body: body,
      payload: payload,
      actions: actions,
    ));
  }

  @override
  Future<void> cancel({required int id}) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> openSettings() async {}

  @override
  Future<void> requestPermission() async {}
}

class _MemoryPostedStore implements ActiveAssistantPostedStore {
  Set<String> keys = {};
  bool asked = false;

  @override
  Future<Set<String>> read() async => keys;

  @override
  Future<void> write(Set<String> keys) async {
    this.keys = {...keys};
  }

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async {
    asked = true;
  }
}

TodoItem _task(String id, String text) => TodoItem(
      id: id,
      text: text,
      due: '2026-12-01 15:00',
      dueDate: '2026-12-01',
      dueTime: '15:00',
      done: false,
      createdAt: '2026-11-25T10:00:00Z',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.utc(2026, 12, 1, 18);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  test(
      'individual task notice publishes Concluir and Editar while briefings, groups, and suggestions have no Concluir action',
      () async {
    final backend = _FakeBackend();
    final store = _MemoryPostedStore();
    final notifier = ActiveAssistantNotifier(
      backend: backend,
      posted: store,
      enabled: true,
    );

    await notifier.publish(
      ActiveAssistantState(
        settings: ActiveAssistantSettings(quietHoursEnabled: false),
        briefing: DailyBriefing(
          period: DailyBriefingPeriod.afternoon,
          dateKey: '2026-12-01',
          overdueItems: [_task('late-1', 'Revisar contrato')],
        ),
        stalledNudges: [
          StalledTaskNudge(
            item: _task('single-1', 'Enviar orçamento'),
            stalledDays: 3,
            isOverdueStalled: false,
          ),
        ],
        personaSuggestions: [
          PersonaTaskSuggestion(
            id: 'sug-1',
            characterId: 'ana',
            characterName: 'Ana',
            message: 'Sugestão de teste',
            proposal: TodoProposal(
              id: 'prop-1',
              title: 'Agendar dentista',
              dateState: TodoProposalDateState.unspecified,
              timeState: TodoProposalTimeState.unspecified,
            ),
            createdAt: now.toIso8601String(),
          ),
        ],
      ),
      now: now,
    );

    final singleNotice = backend.shown.firstWhere(
      (n) => n.payload == 'aa:task:single-1',
    );
    expect(singleNotice.actions.map((a) => a.id), ['complete', 'edit']);
    expect(singleNotice.actions.map((a) => a.label), ['Concluir', 'Editar']);

    final briefingNotice = backend.shown.firstWhere(
      (n) => n.payload == 'aa:briefing:2026-12-01:afternoon',
    );
    expect(briefingNotice.actions, isEmpty);

    final suggestionNotice = backend.shown.firstWhere(
      (n) => n.payload == 'aa:suggestion:sug-1',
    );
    expect(suggestionNotice.actions, isEmpty);

    await notifier.cancelTaskNotice('single-1');
    expect(backend.cancelledIds, [singleNotice.id]);
  });

  test('stalledMany group notice publishes no Concluir action', () async {
    final backend = _FakeBackend();
    final store = _MemoryPostedStore();
    final notifier = ActiveAssistantNotifier(
      backend: backend,
      posted: store,
      enabled: true,
    );

    await notifier.publish(
      ActiveAssistantState(
        settings: ActiveAssistantSettings(quietHoursEnabled: false),
        stalledNudges: [
          StalledTaskNudge(
            item: _task('s1', 'Tarefa 1'),
            stalledDays: 3,
            isOverdueStalled: true,
          ),
          StalledTaskNudge(
            item: _task('s2', 'Tarefa 2'),
            stalledDays: 4,
            isOverdueStalled: true,
          ),
        ],
      ),
      now: now,
    );

    expect(backend.shown, hasLength(1));
    expect(backend.shown.single.payload, 'aa:assistant');
    expect(backend.shown.single.actions, isEmpty);
  });
}
