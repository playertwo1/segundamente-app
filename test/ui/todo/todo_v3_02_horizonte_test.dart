import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/todo/view_models/todo_shortcut_settings_viewmodel.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/ui/todo/widgets/todo_screen.dart';
import 'package:memex/ui/todo/widgets/todo_shortcut_settings_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubTodoRouter implements MemexRouter {
  _StubTodoRouter(this.items);

  List<TodoItem> items;
  TodoShortcutSettings shortcutSettings = TodoShortcutSettings.defaults;
  final List<({String id, bool done})> doneCalls = [];

  @override
  Future<Result<List<TodoItem>>> loadTodos(
          {bool includeDeleted = false}) async =>
      Ok(List.of(items));

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<TodoAlarmStatus>> todoAlarmStatus() async =>
      const Ok(TodoAlarmStatus.unsupported);

  @override
  Future<Result<TodoAlarmStatus>> synchronizeTodoAlarms() async =>
      const Ok(TodoAlarmStatus.unsupported);

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(shortcutSettings);

  @override
  Future<Result<void>> saveTodoShortcutSettings(
    TodoShortcutSettings settings,
  ) async {
    shortcutSettings = settings;
    return const Ok.v();
  }

  @override
  Future<Result<void>> setTodoDone({
    required String id,
    required bool done,
  }) async {
    doneCalls.add((id: id, done: done));
    items = [
      for (final item in items)
        if (item.id == id)
          item.copyWith(
            done: done,
            doneAt: done ? '2026-05-12T12:00:00Z' : null,
            clearDoneAt: !done,
          )
        else
          item,
    ];
    return const Ok.v();
  }

  bool failPlannedDay = false;
  final List<String> writes = [];

  @override
  Future<Result<void>> setTodoPlannedDay({
    required String id,
    required String? day,
  }) async {
    if (failPlannedDay) return Error(StateError('disk full'));
    writes.add('plan $day');
    items = [
      for (final item in items)
        if (item.id == id)
          item.copyWith(plannedDay: day, clearPlannedDay: day == null)
        else
          item,
    ];
    return const Ok.v();
  }

  @override
  Future<Result<void>> separateTodoOccurrence(String id) async {
    writes.add('separate');
    return const Ok.v();
  }

  @override
  Future<Result<void>> editTodo({
    required String id,
    required String text,
    required String due,
    String? dueDate,
    String? dueTime,
    String? timeZone,
    TodoRecurrence? recurrence,
    bool clearRecurrence = false,
    TodoPriority? priority,
    List<TodoSubtask>? subtasks,
    int? alertMinutes,
    List<String>? attachments,
  }) async {
    writes.add('edit $text ${recurrence == null} $clearRecurrence');
    return const Ok.v();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapApp({
  required Locale locale,
  required Widget home,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    locale: locale,
    theme: ThemeData.dark(useMaterial3: true),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: disableAnimations,
      ),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

TodoItem _makeItem({
  required String id,
  required String text,
  String due = '2026-05-15',
  String? dueDate = '2026-05-15',
  String? dueTime,
  String? plannedDay,
  int alertMinutes = 10,
  bool done = false,
  TodoRecurrence? recurrence,
  String? seriesId,
}) {
  return TodoItem(
    id: id,
    text: text,
    due: due,
    dueDate: dueDate,
    dueTime: dueTime,
    plannedDay: plannedDay,
    alertMinutes: alertMinutes,
    done: done,
    recurrence: recurrence,
    seriesId: seriesId,
    createdAt: '2026-05-12T08:00:00Z',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting('pt');
    await initializeDateFormatting('en');
  });

  group('02-02 · Planejar o dia (TodoViewModel)', () {
    test('planForDay updates plannedDay without altering due or alertMinutes',
        () async {
      final item = _makeItem(
        id: 't1',
        text: 'Revisar pauta',
        due: '2026-05-20 09:30',
        dueDate: '2026-05-20',
        dueTime: '09:30',
        alertMinutes: 15,
      );
      final router = _StubTodoRouter([item]);
      final vm = TodoViewModel(
        router: router,
        now: () => DateTime(2026, 5, 12, 9, 0),
        autoSyncOnLoad: false,
      );
      addTearDown(vm.dispose);
      await vm.load();

      expect(vm.isPlannedForToday(item), isFalse);
      expect(vm.plannedTodayCount, 0);

      vm.togglePlannedForToday(item);
      expect(vm.isPlannedForToday(item), isTrue);
      expect(vm.effectivePlannedDay(item), '2026-05-12');
      expect(vm.plannedTodayCount, 1);

      // Deadline and reminder remain strictly untouched.
      final stored = vm.allItems.single;
      expect(stored.due, '2026-05-20 09:30');
      expect(stored.dueDate, '2026-05-20');
      expect(stored.dueTime, '09:30');
      expect(stored.alertMinutes, 15);

      vm.togglePlannedForToday(item);
      expect(vm.isPlannedForToday(item), isFalse);
      expect(vm.plannedTodayCount, 0);
    });

    test('the plan is stored, and a failed write is undone', () async {
      final item = _makeItem(id: 't1', text: 'Revisar pauta');
      final router = _StubTodoRouter([item]);
      TodoViewModel create() {
        final vm = TodoViewModel(
          router: router,
          now: () => DateTime(2026, 5, 12, 9, 0),
          autoSyncOnLoad: false,
        );
        addTearDown(vm.dispose);
        return vm;
      }

      await create().togglePlannedForToday(item);
      final reopened = create();
      await reopened.load();
      expect(reopened.plannedTodayCount, 1);

      router.failPlannedDay = true;
      await reopened.togglePlannedForToday(reopened.allItems.single);
      expect(reopened.plannedTodayCount, 1);
      expect(reopened.errorMessage, contains('disk full'));
    });

    test('editing one occurrence separates it before the edit', () async {
      final item = _makeItem(
        id: 't1',
        text: 'Revisar pauta',
        recurrence: TodoRecurrence.daily(),
      );
      final router = _StubTodoRouter([item]);
      final vm = TodoViewModel(router: router, autoSyncOnLoad: false);
      addTearDown(vm.dispose);

      await vm.edit(
        item,
        text: 'Outra',
        due: item.due,
        recurrence: item.recurrence,
        onlyThisOccurrence: true,
      );
      expect(router.writes, ['separate', 'edit Outra true true']);

      router.writes.clear();
      await vm.edit(
        item,
        text: 'Outra',
        due: item.due,
        recurrence: item.recurrence,
      );
      expect(router.writes, ['edit Outra false false']);
    });
  });

  group('02-03 · Repetição (next occurrence preview)', () {
    test('computes next date for daily, weekly, and monthly clamp', () {
      expect(
        todoPreviewNextOccurrence(
          DateTime(2026, 5, 12),
          TodoRecurrence.daily(),
        ),
        DateTime(2026, 5, 13),
      );
      // Tuesday (2) -> next Tuesday (2) is +7 days.
      expect(
        todoPreviewNextOccurrence(
          DateTime(2026, 5, 12),
          TodoRecurrence.weekly([DateTime.tuesday]),
        ),
        DateTime(2026, 5, 19),
      );
      // Jan 31 monthly -> Feb 28 (2026 is not a leap year).
      expect(
        todoPreviewNextOccurrence(
          DateTime(2026, 1, 31),
          TodoRecurrence.monthly(31),
        ),
        DateTime(2026, 2, 28),
      );
    });

    testWidgets(
      'editor shows next occurrence preview and series scope selector',
      (tester) async {
        final recurring = _makeItem(
          id: 'rec1',
          text: 'Revisar ata semanal',
          due: '2026-05-12 09:00',
          dueDate: '2026-05-12',
          dueTime: '09:00',
          recurrence: TodoRecurrence.weekly([DateTime.tuesday]),
          seriesId: 'series-1',
        );
        final router = _StubTodoRouter([recurring]);
        final vm = TodoViewModel(
          router: router,
          now: () => DateTime(2026, 5, 12, 8, 0),
          autoSyncOnLoad: false,
        );
        addTearDown(vm.dispose);
        await vm.load();

        Future<TodoDraft?>? draftFuture;
        await tester.pumpWidget(
          _wrapApp(
            locale: const Locale('pt'),
            disableAnimations: true,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const ValueKey('open'),
                    onPressed: () => draftFuture = showTodoEditorDialog(
                      context: context,
                      settings: TodoShortcutSettings.defaults,
                      item: recurring,
                      photos: vm,
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('open')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('todo_repeat_next_occurrence')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('todo_repeat_scope_selector')),
          findsOneWidget,
        );
        expect(find.text('Só esta ocorrência'), findsOneWidget);
        expect(find.text('Toda a série'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const ValueKey('todo_repeat_scope_this')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('todo_repeat_scope_this')));
        await tester.pump();
        final thisChip = tester.widget<ChoiceChip>(
          find.byKey(const ValueKey('todo_repeat_scope_this')),
        );
        expect(thisChip.selected, isTrue);

        // Planned day toggle is visible and separate from deadline.
        expect(
          find.byKey(const ValueKey('todo_planned_day_row')),
          findsOneWidget,
        );
        expect(
          find.text('Não altera o prazo nem o lembrete'),
          findsOneWidget,
        );

        // The toggle is a draft: nothing is stored until Save.
        final planSwitch =
            find.byKey(const ValueKey('todo_planned_day_switch'));
        await tester.ensureVisible(planSwitch);
        await tester.pumpAndSettle();
        await tester.tap(planSwitch);
        await tester.pumpAndSettle();
        expect(router.writes, isEmpty);

        await tester.enterText(
          find.byKey(const ValueKey('todo_text')),
          'Só desta vez',
        );
        await tester.tap(find.byKey(const ValueKey('todo_dialog_save')));
        await tester.pumpAndSettle();
        final draft = await draftFuture;
        expect(draft?.text, 'Só desta vez');
        expect(draft?.onlyThisOccurrence, isTrue);
        expect(router.writes, ['plan 2026-05-12']);
      },
    );
  });

  group('02-01 · Tarefa concluída (Undo & InkCheckmark)', () {
    testWidgets(
      'completing shows Horizonte snackbar with InkCheckmark and undo button',
      (tester) async {
        final item = _makeItem(
          id: 'done1',
          text: 'Revisar pauta',
          due: '2026-05-12',
          dueDate: '2026-05-12',
        );
        final router = _StubTodoRouter([item]);
        final vm = TodoViewModel(
          router: router,
          now: () => DateTime(2026, 5, 12, 8, 0),
          autoSyncOnLoad: false,
        );
        addTearDown(vm.dispose);

        await tester.pumpWidget(
          _wrapApp(
            locale: const Locale('pt'),
            disableAnimations: true,
            home: TodoScreen(viewModel: vm),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('todo_done_done1')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.byKey(const ValueKey('todo_completed_snackbar_done1')),
          findsOneWidget,
        );
        expect(find.byType(InkCheckmark), findsOneWidget);
        expect(find.text('Desfazer conclusão'), findsOneWidget);
        expect(
          tester
              .widget<SnackBar>(
                find.byKey(const ValueKey('todo_completed_snackbar_done1')),
              )
              .persist,
          isFalse,
        );

        await tester.tap(find.text('Desfazer conclusão'));
        await tester.pumpAndSettle();

        expect(
          router.doneCalls.any((c) => c.id == 'done1' && !c.done),
          isTrue,
        );
      },
    );
  });

  group('02-10 · Atalhos de tarefas (Interruptor de luz)', () {
    testWidgets('shows explicit enabled/disabled state text on day switches',
        (tester) async {
      final router = _StubTodoRouter(const []);
      final vm = TodoShortcutSettingsViewModel(router: router);
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        _wrapApp(
          locale: const Locale('pt'),
          disableAnimations: true,
          home: TodoShortcutSettingsPage(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('todo_shortcut_day_state_today')),
        findsOneWidget,
      );
      expect(find.text('Ativado'), findsWidgets);
    });
  });
}
