import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/main.dart' show AppActionReadiness, TodoNotificationGate;
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeFlowRouter implements MemexRouter {
  _FakeFlowRouter(List<TodoItem> initial) : stored = [...initial];

  final List<TodoItem> stored;
  final List<String> editedIds = [];
  final List<({String id, bool done})> doneCalls = [];
  final List<String> snoozeCalls = [];
  bool failLoad = false;

  @override
  Future<void> ensureInitialized() async {}

  @override
  Future<Result<void>> snoozeTodo(
    String id, {
    int minutes = todoAlarmSnoozeMinutes,
  }) async {
    snoozeCalls.add(id);
    final index = stored.indexWhere((item) => item.id == id);
    if (index < 0) return Error(StateError('not found: $id'));
    stored[index] = stored[index].copyWith(
      snoozedUntil: '2026-12-01T15:10:00.000Z',
      version: stored[index].version + 1,
    );
    return const Ok.v();
  }

  @override
  Future<Result<List<TodoItem>>> loadTodos(
      {bool includeDeleted = false}) async {
    if (failLoad) return Error(StateError('synthetic load error'));
    return Ok([
      for (final item in stored)
        if (includeDeleted || !item.isTombstoned) item,
    ]);
  }

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(TodoShortcutSettings.defaults);

  @override
  Future<Result<TodoAlarmStatus>> todoAlarmStatus() async =>
      const Ok(TodoAlarmStatus.ready);

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<TodoAlarmStatus>> synchronizeTodoAlarms() async =>
      const Ok(TodoAlarmStatus.ready);

  @override
  Future<Result<void>> editTodo({
    required String id,
    required String text,
    required String due,
    String? dueDate,
    String? dueTime,
    String? timeZone,
    int? alertMinutes,
    TodoPriority? priority,
    List<TodoSubtask>? subtasks,
    TodoRecurrence? recurrence,
    bool clearRecurrence = false,
    List<String>? attachments,
  }) async {
    editedIds.add(id);
    final index = stored.indexWhere((item) => item.id == id);
    if (index < 0) return Error(StateError('not found: $id'));
    stored[index] = stored[index].copyWith(
      text: text.trim(),
      due: due,
      dueDate: dueDate ?? stored[index].dueDate,
      dueTime: dueTime ?? stored[index].dueTime,
      priority: priority,
      subtasks: subtasks,
      recurrence: recurrence,
      clearRecurrence: clearRecurrence,
      attachments: attachments,
      version: stored[index].version + 1,
    );
    return const Ok.v();
  }

  @override
  Future<Result<void>> setTodoDone({
    required String id,
    required bool done,
  }) async {
    doneCalls.add((id: id, done: done));
    final index = stored.indexWhere((item) => item.id == id);
    if (index < 0) return Error(StateError('not found: $id'));
    final item = stored[index];
    if (item.done == done) return const Ok.v();
    stored[index] = item.copyWith(
      done: done,
      doneAt: done ? '2026-12-01T15:00:00Z' : null,
      clearDoneAt: !done,
      version: item.version + 1,
    );
    if (done && item.recurrence != null) {
      final seriesId = item.seriesId ?? item.id;
      final hasSuccessor = stored.any(
        (c) => c.id != item.id && c.seriesId == seriesId && !c.done,
      );
      if (!hasSuccessor) {
        stored.add(TodoItem(
          id: '${item.id}-next',
          text: item.text,
          due: '2026-12-02 15:00',
          dueDate: '2026-12-02',
          dueTime: '15:00',
          priority: item.priority,
          recurrence: item.recurrence,
          seriesId: seriesId,
          done: false,
          createdAt: '2026-12-01T15:00:00Z',
        ));
      }
    }
    return const Ok.v();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TodoItem _task(
  String id, {
  required String text,
  String due = '2026-12-01 15:00',
  String? dueDate = '2026-12-01',
  String? dueTime = '15:00',
  TodoPriority priority = TodoPriority.normal,
  bool done = false,
  String? deletedAt,
  TodoRecurrence? recurrence,
  String createdAt = '2026-11-25T10:00:00Z',
}) =>
    TodoItem(
      id: id,
      text: text,
      due: due,
      dueDate: dueDate,
      dueTime: dueTime,
      priority: priority,
      done: done,
      deletedAt: deletedAt,
      recurrence: recurrence,
      seriesId: recurrence == null ? null : 'series-$id',
      createdAt: createdAt,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 2026-12-01 12:30 UTC = 09:30 BRT (morning briefing window)
  final fixedNow = DateTime.utc(2026, 12, 1, 12, 30);

  late ActiveAssistantSettings settings;

  setUp(() async {
    AppFlavor.init('global');
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    TodoNotificationLaunch.resetForTesting();
    ActiveAssistantLaunch.pending.value = null;
    settings = ActiveAssistantSettings(
      morningBriefingEnabled: true,
      afternoonBriefingEnabled: true,
      stalledReminderEnabled: true,
      stalledThresholdDays: 3,
      personaSuggestionsEnabled: true,
      quietHoursEnabled: false,
    );
  });

  ActiveAssistantService assistantService() =>
      ActiveAssistantService.forTesting(
        clock: () => fixedNow,
        loadSettings: () async => settings,
        saveSettings: (s) async => settings = s,
        loadDismissedBriefingKey: () async => null,
        saveDismissedBriefingKey: (_) async {},
        loadStalledSnoozeMap: () async => {},
        saveStalledSnoozeMap: (_) async {},
        loadPersonaSuggestionsRaw: () async => null,
        savePersonaSuggestionsRaw: (_) async {},
      );

  Widget buildApp(TodoViewModel vm) => MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: TodoScreen(viewModel: vm),
      );

  testWidgets(
      'body tap and alarm Open open exact task A even with duplicate title, wrong tab, and active filter; edit updates only A',
      (tester) async {
    final taskA = _task(
      'task-a',
      text: 'Enviar orçamento',
      due: '2026-12-01 15:00',
      dueDate: '2026-12-01',
      dueTime: '15:00',
      priority: TodoPriority.normal,
    );
    final taskB = _task(
      'task-b',
      text: 'Enviar orçamento',
      due: '2026-11-30 10:00',
      dueDate: '2026-11-30',
      dueTime: '10:00',
      priority: TodoPriority.high,
    );
    final router = _FakeFlowRouter([taskB, taskA]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    )
      ..selectSection(TodoListSection.completed)
      ..setPriorityFilter(TodoPriority.high);

    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'aa:task:task-a')!,
    );

    await tester.pumpWidget(buildApp(vm));
    await tester.pumpAndSettle();

    // Editor opened for task A (15:00), not task B (10:00).
    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('todo_text')),
      'Enviar orçamento revisado',
    );
    await tester.tap(find.byKey(const ValueKey('todo_dialog_save')));
    await tester.pumpAndSettle();

    expect(router.editedIds, ['task-a']);
    expect(router.stored.firstWhere((i) => i.id == 'task-a').text,
        'Enviar orçamento revisado');
    expect(router.stored.firstWhere((i) => i.id == 'task-b').text,
        'Enviar orçamento');

    // Now simulate alarm "Abrir" action for task-b while screen is already open.
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:task-b',
        actionId: 'open',
      )!,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
    expect(find.text('10:00'), findsOneWidget);

    // Cancelling edit does not write anything.
    await tester.enterText(
      find.byKey(const ValueKey('todo_text')),
      'Alteração cancelada',
    );
    await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
    await tester.pumpAndSettle();

    expect(router.editedIds, ['task-a']);
    expect(router.stored.firstWhere((i) => i.id == 'task-b').text,
        'Enviar orçamento');
  });

  testWidgets(
      'Editar action opens exact task and avoids stacking duplicate editor when route already open',
      (tester) async {
    final taskA = _task('task-a', text: 'Revisar contrato');
    final router = _FakeFlowRouter([taskA]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );

    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(
        payload: 'aa:task:task-a',
        actionId: 'edit',
      )!,
    );

    await tester.pumpWidget(buildApp(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);

    // Triggering a second notification for the same already-open task does not stack a second editor.
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'todoAlarm:task-a')!,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
    await tester.pumpAndSettle();

    // Closing once returns directly to the Todo list (only one editor was pushed).
    expect(find.byKey(const ValueKey('todo_text')), findsNothing);
    expect(find.text('Revisar contrato'), findsOneWidget);
  });

  testWidgets(
      'complete action from individual notice via queue completes recurring task once and generates next occurrence',
      (tester) async {
    final recurring = _task(
      'rec-1',
      text: 'Tomar vitamina',
      recurrence: TodoRecurrence.daily(),
    );
    final router = _FakeFlowRouter([recurring]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );
    final messengerKey = GlobalKey<ScaffoldMessengerState>();

    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: AppActionReadiness(
          canHandleActions: true,
          child: TodoNotificationGate(
            router: router,
            scaffoldMessengerKey: messengerKey,
            onOpenTodoScreen: () {},
            cancelNotice: (_) async {},
            ensureInitialized: false,
            child: TodoScreen(viewModel: vm),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'aa:task:rec-1',
        actionId: 'complete',
      )!,
    );
    await tester.pumpAndSettle();

    expect(router.doneCalls, [(id: 'rec-1', done: true)]);
    expect(router.stored.where((i) => i.id == 'rec-1').single.done, isTrue);
    expect(router.stored.where((i) => i.id == 'rec-1-next'), hasLength(1));

    // Repeated complete tap does not write again or create a 2nd successor.
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'aa:task:rec-1',
        actionId: 'complete',
      )!,
    );
    await tester.pumpAndSettle();

    expect(router.doneCalls, hasLength(1));
    expect(router.stored.where((i) => !i.done), hasLength(1));
  });

  testWidgets(
      'notification actions queued while locked execute only after app unlocks',
      (tester) async {
    final task1 = _task('t-lock-1', text: 'Pagar luz');
    final task2 = _task('t-lock-2', text: 'Confirmar consulta');
    final router = _FakeFlowRouter([task1, task2]);
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    var openCount = 0;

    Widget buildLockedShell(bool locked) => MaterialApp(
          scaffoldMessengerKey: messengerKey,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('pt'),
          home: AppActionReadiness(
            canHandleActions: !locked,
            child: TodoNotificationGate(
              router: router,
              scaffoldMessengerKey: messengerKey,
              onOpenTodoScreen: () => openCount++,
              cancelNotice: (_) async {},
              ensureInitialized: false,
              child: const Scaffold(body: Text('locked-shell')),
            ),
          ),
        );

    await tester.pumpWidget(buildLockedShell(true));
    await tester.pumpAndSettle();

    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'aa:task:t-lock-1',
        actionId: 'complete',
      )!,
    );
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:t-lock-2',
        actionId: 'open',
      )!,
    );
    await tester.pumpAndSettle();

    // While locked, nothing is executed or drained.
    expect(router.doneCalls, isEmpty);
    expect(openCount, 0);
    expect(TodoNotificationLaunch.hasPending, isTrue);
    expect(TodoNotificationLaunch.pendingScreenTarget.value, isNull);

    // Unlocking drains and executes the queued actions.
    await tester.pumpWidget(buildLockedShell(false));
    await tester.pumpAndSettle();

    expect(TodoNotificationLaunch.hasPending, isFalse);
    expect(router.doneCalls, [(id: 't-lock-1', done: true)]);
    expect(openCount, 1);
    expect(TodoNotificationLaunch.takeScreenTarget()?.taskId, 't-lock-2');
  });

  testWidgets('alarm snooze action via queue snoozes task and refreshes screen',
      (tester) async {
    final task = _task('snooze-1', text: 'Tomar remédio');
    final router = _FakeFlowRouter([task]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );
    final messengerKey = GlobalKey<ScaffoldMessengerState>();

    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: AppActionReadiness(
          canHandleActions: true,
          child: TodoNotificationGate(
            router: router,
            scaffoldMessengerKey: messengerKey,
            onOpenTodoScreen: () {},
            cancelNotice: (_) async {},
            ensureInitialized: false,
            child: TodoScreen(viewModel: vm),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:snooze-1',
        actionId: 'snooze',
      )!,
    );
    await tester.pumpAndSettle();

    expect(router.snoozeCalls, ['snooze-1']);
    expect(
      vm.allItems.singleWhere((i) => i.id == 'snooze-1').snoozedUntil,
      isNotNull,
    );
    expect(find.text(UserStorage.l10n.todoNotificationSnoozed), findsOneWidget);
  });

  testWidgets(
      'deleted before tap, already completed, and load failure never break or substitute another task',
      (tester) async {
    final other = _task('other', text: 'Outra tarefa');
    final deleted = _task(
      'gone',
      text: 'Apagada',
      deletedAt: '2026-12-01T11:00:00Z',
    );
    final done = _task('done', text: 'Já concluída', done: true);
    final router = _FakeFlowRouter([other, deleted, done]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );

    await tester.pumpWidget(buildApp(vm));
    await tester.pumpAndSettle();

    // Deleted task tap: shows message, never opens "Outra tarefa".
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'aa:task:gone')!,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('todo_text')), findsNothing);
    expect(
      find.text(UserStorage.l10n.todoNotificationUnavailable),
      findsOneWidget,
    );

    // Already completed task tap: shows clear state message, writes nothing.
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'todoAlarm:done')!,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('todo_text')), findsNothing);
    expect(
      find.text(UserStorage.l10n.todoNotificationAlreadyCompleted),
      findsOneWidget,
    );
    expect(router.doneCalls, isEmpty);

    // Load failure: shows retry state instead of claiming task is deleted.
    router.failLoad = true;
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'todoAlarm:remote-only')!,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('todo_text')), findsNothing);
    expect(find.byKey(const ValueKey('todo_error')), findsOneWidget);
  });

  testWidgets(
      'briefing notice opens ActiveAssistantSheet without completing and tapping a task inside opens its editor',
      (tester) async {
    final overdue = _task(
      'late-1',
      text: 'Pagar boleto',
      due: '2026-11-30 14:00',
      dueDate: '2026-11-30',
      dueTime: '14:00',
    );
    final router = _FakeFlowRouter([overdue]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );

    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(
        payload: 'aa:briefing:2026-12-01:morning',
      )!,
    );

    await tester.pumpWidget(buildApp(vm));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('active_assistant_focus_briefing')),
      findsOneWidget,
    );
    expect(router.doneCalls, isEmpty);

    await tester.tap(
      find.byKey(const ValueKey('active_assistant_briefing_task_late-1')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
  });

  testWidgets(
      'notification launch opens shared detail with Concluir that completes recurring task via CompleteTodoTask',
      (tester) async {
    final recurring = _task(
      'task-rec',
      text: 'Tomar remédio',
      recurrence: TodoRecurrence.daily(),
    );
    final router = _FakeFlowRouter([recurring]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => fixedNow,
      autoSyncOnLoad: false,
    );

    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'aa:task:task-rec')!,
    );

    await tester.pumpWidget(buildApp(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_detail_complete')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('todo_detail_complete')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsNothing);
    expect(router.doneCalls, [(id: 'task-rec', done: true)]);
    expect(
      router.stored.singleWhere((i) => i.id == 'task-rec').done,
      isTrue,
    );
    expect(
      router.stored.where((i) => i.seriesId == 'series-task-rec' && !i.done),
      hasLength(1),
    );
  });

  testWidgets(
      'tapping todoAlarm notification records reminder delivery and correlates target open occurrenceKey',
      (tester) async {
    const userId = 'u_screen_tap';
    final scheduledAt = DateTime.utc(2026, 12, 1, 14, 0);
    final tappedAt = DateTime.utc(2026, 12, 1, 14, 1);
    final metrics = PersonaMetricsService.forTesting(
      clock: () => tappedAt,
      userIdResolver: () async => userId,
    );
    final observationStore = InMemoryTodoAlarmObservationStore();
    await observationStore.save(
      TodoAlarmObservationSnapshot(
        pendingObservationDates: {
          'task-alarm-1': scheduledAt,
          'task-aa-future': DateTime.utc(2026, 12, 2, 14, 0),
        },
      ),
    );
    final alarmService = TodoAlarmService.forTesting(
      backend: _NoopTodoAlarmBackend(),
      now: () => tappedAt,
      metricsService: metrics,
      observationStore: observationStore,
    );

    final taskAlarm = _task('task-alarm-1', text: 'Ligar para cliente');
    final taskAa = _task('task-aa-future', text: 'Revisar escopo');
    final router = _FakeFlowRouter([taskAlarm, taskAa]);
    final vm = TodoViewModel(
      router: router,
      activeAssistantService: assistantService(),
      now: () => tappedAt,
      autoSyncOnLoad: false,
    );

    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'todoAlarm:task-alarm-1')!,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: TodoScreen(
          viewModel: vm,
          alarmService: alarmService,
          metricsService: metrics,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
    await tester.pumpAndSettle();

    // Tapping an activeAssistant notification must not consume a pending alarm
    // observation for a future scheduled alarm.
    TodoNotificationLaunch.askScreenTarget(
      parseTodoNotificationIntent(payload: 'aa:task:task-aa-future')!,
    );
    await tester.pumpAndSettle();

    final persisted = await observationStore.load();
    expect(
        persisted.pendingObservationDates.containsKey('task-alarm-1'), isFalse);
    expect(
      persisted.pendingObservationDates['task-aa-future'],
      DateTime.utc(2026, 12, 2, 14, 0),
    );

    final report = await metrics.buildWeeklyReport(
      userId: userId,
      now: tappedAt,
    );
    expect(report.reminderReliability.onTimeCount, 1);
    expect(report.reminderReliability.missedCount, 0);
    expect(report.reminderReliability.tappedWithDeliveryStatusCount, 1);
    expect(report.reminderReliability.onTimeAndCorrectTargetCount, 1);
    expect(report.reminderReliability.combinedOnTimeAndCorrectOpenRate, 1.0);
  });

  testWidgets(
      'TodoNotificationGate records alarm tap before completeTask and snoozeAlarm, skips activeAssistant, and tolerates telemetry errors',
      (tester) async {
    final callOrder = <String>[];
    final taskComplete = _task('task-complete-1', text: 'Pagar boleto');
    final taskSnooze = _task('task-snooze-1', text: 'Reunião semanal');
    final taskAssistant = _task('task-aa-1', text: 'Revisar proposta');
    final taskTelemetryFail = _task('task-fail-1', text: 'Enviar contrato');
    final router = _OrderedFakeFlowRouter(
      [taskComplete, taskSnooze, taskAssistant, taskTelemetryFail],
      callOrder: callOrder,
    );
    final messengerKey = GlobalKey<ScaffoldMessengerState>();
    var throwOnRecordTap = false;

    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: AppActionReadiness(
          canHandleActions: true,
          child: TodoNotificationGate(
            router: router,
            scaffoldMessengerKey: messengerKey,
            onOpenTodoScreen: () {},
            cancelNotice: (_) async {},
            ensureInitialized: false,
            recordNotificationTapped: ({required taskId}) async {
              callOrder.add('recordTap:$taskId');
              if (throwOnRecordTap) {
                throw StateError('synthetic telemetry failure');
              }
            },
            child: const Scaffold(body: SizedBox.shrink()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Alarm Complete action records tap before mutating the task.
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:task-complete-1',
        actionId: 'complete',
      )!,
    );
    await tester.pumpAndSettle();

    expect(
      callOrder,
      ['recordTap:task-complete-1', 'setTodoDone:task-complete-1'],
    );
    expect(
      router.stored.singleWhere((t) => t.id == 'task-complete-1').done,
      isTrue,
    );

    // 2. Alarm Snooze action records tap before calling snoozeTodo.
    callOrder.clear();
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:task-snooze-1',
        actionId: 'snooze',
      )!,
    );
    await tester.pumpAndSettle();

    expect(
      callOrder,
      ['recordTap:task-snooze-1', 'snoozeTodo:task-snooze-1'],
    );
    expect(router.snoozeCalls, ['task-snooze-1']);

    // 3. ActiveAssistant Complete action does NOT call recordNotificationTapped.
    callOrder.clear();
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'aa:task:task-aa-1',
        actionId: 'complete',
      )!,
    );
    await tester.pumpAndSettle();

    expect(callOrder, ['setTodoDone:task-aa-1']);
    expect(
      router.stored.singleWhere((t) => t.id == 'task-aa-1').done,
      isTrue,
    );

    // 4. Telemetry failure must not block task completion.
    callOrder.clear();
    throwOnRecordTap = true;
    TodoNotificationLaunch.enqueue(
      parseTodoNotificationIntent(
        payload: 'todoAlarm:task-fail-1',
        actionId: 'complete',
      )!,
    );
    await tester.pumpAndSettle();

    expect(
      callOrder,
      ['recordTap:task-fail-1', 'setTodoDone:task-fail-1'],
    );
    expect(
      router.stored.singleWhere((t) => t.id == 'task-fail-1').done,
      isTrue,
    );
  });
}

class _OrderedFakeFlowRouter extends _FakeFlowRouter {
  _OrderedFakeFlowRouter(
    super.initial, {
    required this.callOrder,
  });

  final List<String> callOrder;

  @override
  Future<Result<void>> setTodoDone({
    required String id,
    required bool done,
  }) async {
    callOrder.add('setTodoDone:$id');
    return super.setTodoDone(id: id, done: done);
  }

  @override
  Future<Result<void>> snoozeTodo(
    String id, {
    int minutes = todoAlarmSnoozeMinutes,
  }) async {
    callOrder.add('snoozeTodo:$id');
    return super.snoozeTodo(id, minutes: minutes);
  }
}

class _NoopTodoAlarmBackend implements TodoAlarmBackend {
  @override
  bool get isSupported => false;

  @override
  Future<bool?> initialize({required TodoAlarmActionHandler onAction}) async =>
      true;

  @override
  Future<NotificationAppLaunchDetails?>
      getNotificationAppLaunchDetails() async =>
          const NotificationAppLaunchDetails(false);

  @override
  Future<TodoAlarmStatus> readStatus({required String channelId}) async =>
      TodoAlarmStatus.unsupported;

  @override
  Future<bool?> areNotificationsEnabled() async => null;

  @override
  Future<bool?> exactAlarmsEnabled() async => null;

  @override
  Future<bool?> channelEnabled({required String channelId}) async => null;

  @override
  Future<bool?> openAppNotificationSettings() async => null;

  @override
  Future<bool?> requestNotificationsPermission() async => null;

  @override
  Future<bool?> requestExactAlarmsPermission() async => null;

  @override
  Future<List<PendingNotificationRequest>>
      pendingNotificationRequests() async => const [];

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async => const [];

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationDetails notificationDetails,
    required String payload,
  }) async {}

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required String payload,
  }) async {}
}
