import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/utils/result.dart';

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.items);

  List<TodoItem> items;

  @override
  Future<Result<List<TodoItem>>> loadTodos(
          {bool includeDeleted = false}) async =>
      Ok(items);

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(TodoShortcutSettings.defaults);

  TodoAlarmStatus alarmStatusResult = TodoAlarmStatus.unsupported;
  TodoAlarmStatus? requestedAlarmStatusResult;
  int synchronizeAlarmCalls = 0;

  @override
  Future<Result<TodoAlarmStatus>> todoAlarmStatus() async =>
      Ok(alarmStatusResult);

  @override
  Future<Result<TodoAlarmStatus>> requestTodoAlarmPermissions() async =>
      Ok(requestedAlarmStatusResult ?? alarmStatusResult);

  @override
  Future<Result<TodoAlarmStatus>> synchronizeTodoAlarms() async {
    synchronizeAlarmCalls += 1;
    return Ok(alarmStatusResult);
  }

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
    final index = items.indexWhere((i) => i.id == id);
    if (index >= 0) {
      items[index] = items[index].copyWith(
        text: text,
        due: due,
        dueDate: dueDate,
        dueTime: dueTime,
        timeZone: timeZone,
        alertMinutes: alertMinutes,
        priority: priority,
        subtasks: subtasks,
        recurrence: recurrence,
        clearRecurrence: clearRecurrence,
      );
    }
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTodoSyncService extends TodoSyncService {
  _FakeTodoSyncService({
    TodoSyncStatus? initialStatus,
    this.onSyncNow,
    this.onResolveConflict,
  }) : currentStatus = initialStatus ??
            TodoSyncStatus(
              state: TodoSyncBadgeState.localOnly,
              paired: false,
              deviceId: '',
              pendingOutbox: 0,
            );

  TodoSyncStatus currentStatus;
  final Future<TodoSyncStatus> Function(String? userId, String reason)?
      onSyncNow;
  final Future<TodoSyncStatus> Function({
    required String userId,
    required String conflictId,
    required bool keepLocal,
  })? onResolveConflict;

  int loadStatusCalls = 0;
  final List<String> syncReasons = [];
  final List<({String userId, String conflictId, bool keepLocal})>
      resolvedConflicts = [];

  @override
  Future<TodoSyncStatus> loadStatus({
    String? userId,
    FileSystemService? files,
  }) async {
    loadStatusCalls++;
    statusNotifier.value = currentStatus;
    return currentStatus;
  }

  @override
  Future<TodoSyncStatus> syncNow({
    String? userId,
    String reason = 'manual',
    FileSystemService? files,
  }) async {
    syncReasons.add(reason);
    if (onSyncNow != null) {
      currentStatus = await onSyncNow!(userId, reason);
    }
    statusNotifier.value = currentStatus;
    return currentStatus;
  }

  @override
  Future<TodoSyncStatus> resolveConflict({
    required String userId,
    required String conflictId,
    required bool keepLocal,
    FileSystemService? files,
  }) async {
    resolvedConflicts.add((
      userId: userId,
      conflictId: conflictId,
      keepLocal: keepLocal,
    ));
    if (onResolveConflict != null) {
      currentStatus = await onResolveConflict!(
        userId: userId,
        conflictId: conflictId,
        keepLocal: keepLocal,
      );
    }
    statusNotifier.value = currentStatus;
    return currentStatus;
  }
}

TodoItem _item(
  String id,
  String text, {
  String? date,
  String? time,
  bool done = false,
  TodoPriority priority = TodoPriority.normal,
}) =>
    TodoItem(
      id: id,
      text: text,
      due: date ?? '',
      dueDate: date,
      dueTime: time,
      done: done,
      doneAt: done ? '2026-11-13T15:00:00Z' : null,
      createdAt: '2026-11-01T00:00:00Z',
      priority: priority,
    );

void main() {
  test('groups by Sao Paulo day and searches completed tasks globally',
      () async {
    final router = _FakeRouter([
      _item('today', 'Revisar', date: '2026-11-13'),
      _item('late-time', 'Ligar', date: '2026-11-13', time: '11:00'),
      _item('late-date', 'Pagar', date: '2026-11-12'),
      _item(
        'upcoming',
        'Enviar relatório',
        date: '2026-11-14',
        priority: TodoPriority.urgent,
      ),
      _item('undated', 'Anotar'),
      _item('completed', 'Relatório concluído', done: true),
    ]);
    final viewModel = TodoViewModel(
      router: router,
      now: () => DateTime.utc(2026, 11, 13, 15),
    );
    await viewModel.load();

    expect(viewModel.itemsFor(TodoListSection.today).map((item) => item.id), [
      'late-date',
      'late-time',
      'today',
      'undated',
    ]);
    expect(viewModel.undatedTodayItems.single.id, 'undated');
    expect(viewModel.itemsFor(TodoListSection.upcoming).single.id, 'upcoming');
    expect(
      viewModel.itemsFor(TodoListSection.overdue).map((item) => item.id),
      ['late-date', 'late-time'],
    );
    expect(
      viewModel.itemsFor(TodoListSection.completed).single.id,
      'completed',
    );
    expect(
      viewModel.searchResults('relatorio').map((item) => item.id),
      ['upcoming', 'completed'],
    );

    // Global priority filter restricts both tabs and global search.
    viewModel.setPriorityFilter(TodoPriority.urgent);
    expect(viewModel.itemsFor(TodoListSection.upcoming).single.id, 'upcoming');
    expect(
      viewModel.searchResults('relatorio').map((item) => item.id),
      ['upcoming'],
    );
    viewModel.setPriorityFilter(null);
    expect(
      viewModel.searchResults('relatorio').map((item) => item.id),
      ['upcoming', 'completed'],
    );
    viewModel.dispose();
  });

  test('starts in localOnly and does not call syncNow when unpaired', () async {
    final router = _FakeRouter([_item('t1', 'Local')]);
    final fakeSync = _FakeTodoSyncService();
    final viewModel = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => null,
    );
    addTearDown(viewModel.dispose);

    expect(viewModel.syncStatus.state, TodoSyncBadgeState.localOnly);
    expect(viewModel.syncStatus.paired, isFalse);
    expect(viewModel.syncStatus.deviceId, '');
    expect(viewModel.syncStatus.pendingOutbox, 0);
    expect(viewModel.isItemSynced(router.items.single), isFalse);

    await viewModel.load();
    expect(fakeSync.loadStatusCalls, 1);
    expect(fakeSync.syncReasons, isEmpty);
    expect(viewModel.syncStatus.state, TodoSyncBadgeState.localOnly);

    await viewModel.syncNow();
    expect(fakeSync.loadStatusCalls, 2);
    expect(fakeSync.syncReasons, isEmpty);
  });

  test(
      'syncNow runs when paired, reloads router tasks, and updates isItemSynced',
      () async {
    final localTask = _item('t1', 'Local');
    final remoteTask = _item('t2', 'Do PC');
    final router = _FakeRouter([localTask]);
    final fakeSync = _FakeTodoSyncService(
      initialStatus: TodoSyncStatus(
        state: TodoSyncBadgeState.savedOnDevice,
        paired: true,
        deviceId: 'phone-1',
        pendingOutbox: 1,
        unsyncedItemIds: const {'t1'},
      ),
      onSyncNow: (userId, reason) async {
        expect(userId, 'user-1');
        router.items = [localTask, remoteTask];
        return TodoSyncStatus(
          state: TodoSyncBadgeState.synced,
          paired: true,
          deviceId: 'phone-1',
          pendingOutbox: 0,
          pendingPc: 0,
          lastSyncedAt: '2026-11-15T12:00:00.000Z',
          hasCompletedSync: true,
        );
      },
    );
    final viewModel = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => 'user-1',
      autoSyncOnLoad: false,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    expect(fakeSync.syncReasons, isEmpty);
    expect(viewModel.isItemSynced(localTask), isFalse);

    await viewModel.syncNow();
    expect(fakeSync.syncReasons, ['manual']);
    expect(viewModel.syncStatus.state, TodoSyncBadgeState.synced);
    expect(viewModel.allItems.map((e) => e.id), ['t1', 't2']);
    expect(viewModel.isItemSynced(localTask), isTrue);
    expect(viewModel.isItemSynced(remoteTask), isTrue);
  });

  test('autoSyncOnLoad triggers non-blocking sync when paired and not revoked',
      () async {
    final router = _FakeRouter([_item('t1', 'Local')]);
    final syncStarted = Completer<void>();
    final syncFinish = Completer<void>();
    final fakeSync = _FakeTodoSyncService(
      initialStatus: TodoSyncStatus(
        state: TodoSyncBadgeState.savedOnDevice,
        paired: true,
        deviceId: 'phone-1',
        pendingOutbox: 0,
      ),
      onSyncNow: (_, __) async {
        syncStarted.complete();
        await syncFinish.future;
        return TodoSyncStatus(
          state: TodoSyncBadgeState.synced,
          paired: true,
          deviceId: 'phone-1',
          pendingOutbox: 0,
          pendingPc: 0,
          hasCompletedSync: true,
          lastSyncedAt: '2026-11-15T12:05:00.000Z',
        );
      },
    );
    final viewModel = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => 'user-1',
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    expect(viewModel.loading, isFalse);
    expect(viewModel.allItems, hasLength(1));

    await syncStarted.future;
    syncFinish.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(fakeSync.syncReasons, ['screen_open']);
    expect(viewModel.syncStatus.state, TodoSyncBadgeState.synced);
  });

  test(
      'statusNotifier transitions reload items without looping and stop on dispose',
      () async {
    final router = _FakeRouter([_item('t1', 'Inicial')]);
    final fakeSync = _FakeTodoSyncService(
      initialStatus: TodoSyncStatus(
        state: TodoSyncBadgeState.savedOnDevice,
        paired: true,
        deviceId: 'phone-1',
        pendingOutbox: 0,
      ),
    );
    final viewModel = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => 'user-1',
      autoSyncOnLoad: false,
    );

    await viewModel.load();

    // Emitting syncing -> synced updates items from router.
    fakeSync.statusNotifier.value = TodoSyncStatus(
      state: TodoSyncBadgeState.syncing,
      paired: true,
      deviceId: 'phone-1',
      pendingOutbox: 0,
    );
    router.items = [_item('t1', 'Inicial'), _item('t2', 'Chegou remoto')];
    fakeSync.statusNotifier.value = TodoSyncStatus(
      state: TodoSyncBadgeState.synced,
      paired: true,
      deviceId: 'phone-1',
      pendingOutbox: 0,
      pendingPc: 0,
      hasCompletedSync: true,
      lastSyncedAt: '2026-11-15T12:10:00.000Z',
    );
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.allItems.map((e) => e.id), ['t1', 't2']);

    // Emitting a conflict change updates conflicts and reloads items.
    const conflict = TaskTextConflict(
      id: 't1:text',
      entityId: 't1',
      field: 'text',
      localText: 'Texto local',
      remoteText: 'Texto PC',
      winnerSide: 'remote',
      winnerText: 'Texto PC',
      loserText: 'Texto local',
      localUpdatedAt: '2026-11-15T12:00:00Z',
      remoteUpdatedAt: '2026-11-15T12:01:00Z',
    );
    router.items = [_item('t1', 'Texto local'), _item('t2', 'Chegou remoto')];
    fakeSync.statusNotifier.value = TodoSyncStatus(
      state: TodoSyncBadgeState.synced,
      paired: true,
      deviceId: 'phone-1',
      pendingOutbox: 0,
      pendingPc: 0,
      hasCompletedSync: true,
      lastSyncedAt: '2026-11-15T12:10:00.000Z',
      conflicts: const [conflict],
    );
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.conflicts, hasLength(1));

    // Disposing removes listener cleanly.
    viewModel.dispose();
    router.items = [];
    fakeSync.statusNotifier.value = TodoSyncStatus(
      state: TodoSyncBadgeState.synced,
      paired: true,
      deviceId: 'phone-1',
      pendingOutbox: 0,
      lastSyncedAt: '2026-11-15T12:15:00.000Z',
    );
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.allItems, hasLength(2));
  });

  test('refreshOnResume and resolveConflict handle keepLocal and useRemote',
      () async {
    const conflict = TaskTextConflict(
      id: 't1:text',
      entityId: 't1',
      field: 'text',
      localText: 'Texto celular',
      remoteText: 'Texto PC',
      winnerSide: 'remote',
      winnerText: 'Texto PC',
      loserText: 'Texto celular',
      localUpdatedAt: '2026-11-15T12:00:00Z',
      remoteUpdatedAt: '2026-11-15T12:01:00Z',
    );
    final router = _FakeRouter([_item('t1', 'Texto celular')]);
    final fakeSync = _FakeTodoSyncService(
      initialStatus: TodoSyncStatus(
        state: TodoSyncBadgeState.savedOnDevice,
        paired: true,
        deviceId: 'phone-1',
        pendingOutbox: 0,
        conflicts: const [conflict],
      ),
      onResolveConflict: ({
        required userId,
        required conflictId,
        required keepLocal,
      }) async {
        router.items = [
          _item('t1', keepLocal ? 'Texto celular' : 'Texto PC'),
        ];
        return TodoSyncStatus(
          state: TodoSyncBadgeState.synced,
          paired: true,
          deviceId: 'phone-1',
          pendingOutbox: 0,
          pendingPc: 0,
          hasCompletedSync: true,
          lastSyncedAt: '2026-11-15T12:20:00.000Z',
        );
      },
    );
    final viewModel = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => 'user-1',
      autoSyncOnLoad: false,
    );
    addTearDown(viewModel.dispose);

    await viewModel.load();
    await viewModel.refreshOnResume();
    expect(fakeSync.syncReasons, ['resume']);

    await viewModel.resolveConflict('t1:text', keepLocal: true);
    expect(fakeSync.resolvedConflicts.last, (
      userId: 'user-1',
      conflictId: 't1:text',
      keepLocal: true,
    ));
    expect(viewModel.conflicts, isEmpty);
    expect(viewModel.allItems.single.text, 'Texto celular');

    await viewModel.resolveConflict('t1:text', keepLocal: false);
    expect(fakeSync.resolvedConflicts.last, (
      userId: 'user-1',
      conflictId: 't1:text',
      keepLocal: false,
    ));
    expect(viewModel.allItems.single.text, 'Texto PC');

    // Missing userId fails safely without calling syncService.resolveConflict.
    final vmNoUser = TodoViewModel(
      router: router,
      syncService: fakeSync,
      userIdResolver: () async => null,
      autoSyncOnLoad: false,
    );
    addTearDown(vmNoUser.dispose);
    await vmNoUser.resolveConflict('t1:text', keepLocal: true);
    expect(fakeSync.resolvedConflicts, hasLength(2));
  });

  test('all tab sections come in order and collapse one at a time', () async {
    final router = _FakeRouter([
      _item('today', 'Revisar', date: '2026-11-13'),
      _item('late', 'Pagar', date: '2026-11-12'),
      _item('upcoming', 'Enviar', date: '2026-11-14'),
      _item('undated', 'Anotar'),
      _item('completed', 'Feito', done: true),
    ]);
    final viewModel = TodoViewModel(
      router: router,
      now: () => DateTime.utc(2026, 11, 13, 15),
    );
    await viewModel.load();

    expect(viewModel.section, TodoListSection.today);
    expect(viewModel.allSections.map((group) => group.key), [
      TodoSectionKey.overdue,
      TodoSectionKey.today,
      TodoSectionKey.upcoming,
      TodoSectionKey.undated,
      TodoSectionKey.completed,
    ]);
    expect(viewModel.allSections.first.items.single.id, 'late');
    expect(
      viewModel.itemsFor(TodoListSection.all).map((item) => item.id).toSet(),
      {'today', 'late', 'upcoming', 'undated', 'completed'},
    );
    expect(viewModel.isSectionCollapsed(TodoSectionKey.today), isFalse);

    var notified = 0;
    viewModel.addListener(() => notified++);
    viewModel.toggleSection(TodoSectionKey.today);
    expect(viewModel.isSectionCollapsed(TodoSectionKey.today), isTrue);
    expect(viewModel.isSectionCollapsed(TodoSectionKey.overdue), isFalse);
    expect(notified, 1);
    viewModel.toggleSection(TodoSectionKey.today);
    expect(viewModel.isSectionCollapsed(TodoSectionKey.today), isFalse);
    viewModel.dispose();
  });

  test('the priority filter applies to every section of the all tab', () async {
    final router = _FakeRouter([
      _item('late', 'Pagar', date: '2026-11-12', priority: TodoPriority.urgent),
      _item('today', 'Revisar', date: '2026-11-13'),
    ]);
    final viewModel = TodoViewModel(
      router: router,
      now: () => DateTime.utc(2026, 11, 13, 15),
    );
    await viewModel.load();

    viewModel.setPriorityFilter(TodoPriority.urgent);

    expect(viewModel.allSections.map((group) => group.key), [
      TodoSectionKey.overdue,
    ]);
    viewModel.dispose();
  });

  test('todaySections and upcomingDateGroups project Etapa 2 views and filters',
      () async {
    final router = _FakeRouter([
      _item('late', 'Atrasada', date: '2026-11-12'),
      _item('timed', 'Reunião', date: '2026-11-13', time: '16:00'),
      _item('untimed', 'Revisar', date: '2026-11-13'),
      _item('undated', 'Sem data'),
      _item('tomorrow', 'Amanhã', date: '2026-11-14', time: '09:00'),
      _item('next-week', 'Semana', date: '2026-11-20'),
      _item('later', 'Depois', date: '2026-11-25'),
      const TodoItem(
        id: 'from-note',
        text: 'De registro',
        due: '2026-11-26',
        dueDate: '2026-11-26',
        done: false,
        createdAt: '2026-11-01T00:00:00Z',
        source: TodoSource(
          sessionId: 's1',
          itemId: 'i1',
          excerpt: 'trecho',
        ),
      ),
      _item('done', 'Concluída', done: true),
    ]);
    final viewModel = TodoViewModel(
      router: router,
      now: () => DateTime.utc(2026, 11, 13, 15),
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    expect(
      viewModel.todaySections
          .map((g) => '${g.key.name}:${g.items.map((i) => i.id).join(',')}')
          .toList(),
      [
        'overdue:late',
        'timed:timed',
        'untimed:untimed',
        'undated:undated',
      ],
    );

    final upcoming = viewModel.upcomingDateGroups;
    expect(upcoming.map((g) => g.dateKey), [
      '2026-11-14',
      '2026-11-20',
      '2026-11-25',
      '2026-11-26',
    ]);
    expect(upcoming[0].isNextWeek, isTrue);
    expect(upcoming[1].isNextWeek, isTrue);
    expect(upcoming[2].isNextWeek, isFalse);
    expect(upcoming[2].isFirstLaterGroup, isTrue);
    expect(upcoming[3].isNextWeek, isFalse);
    expect(upcoming[3].isFirstLaterGroup, isFalse);

    expect(viewModel.hasOriginSourceItems, isTrue);
    viewModel.setOriginFilter(TodoOriginFilter.fromSource);
    expect(
      viewModel.allSections.expand((g) => g.items).map((i) => i.id),
      ['from-note'],
    );
    // Hoje and Próximas remain unaffected by Todas filters.
    expect(viewModel.todaySections, hasLength(4));
    expect(viewModel.upcomingDateGroups, hasLength(4));

    viewModel.reviewUndatedInAll();
    expect(viewModel.section, TodoListSection.all);
    expect(viewModel.allStatusFilter, TodoAllStatusFilter.undated);
    expect(
      viewModel.allSections.expand((g) => g.items).map((i) => i.id),
      ['undated'],
    );
    viewModel.clearAllFilters();
    expect(viewModel.hasActiveAllFilters, isFalse);
  });

  test(
      'priority filter applies across Hoje, Próximas, Todas, and search while overdueCount stays global',
      () async {
    final router = _FakeRouter([
      _item('late-norm', 'Atrasada normal', date: '2026-11-12'),
      _item(
        'late-urg',
        'Atrasada urgente',
        date: '2026-11-12',
        priority: TodoPriority.urgent,
      ),
      _item(
        'timed-high',
        'Reunião alta',
        date: '2026-11-13',
        time: '16:00',
        priority: TodoPriority.high,
      ),
      _item(
        'timed-urg',
        'Reunião urgente',
        date: '2026-11-13',
        time: '17:00',
        priority: TodoPriority.urgent,
      ),
      _item('untimed-norm', 'Sem horário normal', date: '2026-11-13'),
      _item('undated-low', 'Sem data baixa', priority: TodoPriority.low),
      _item(
        'undated-urg',
        'Sem data urgente',
        priority: TodoPriority.urgent,
      ),
      _item('up-norm', 'Futura normal', date: '2026-11-14'),
      _item(
        'up-urg',
        'Futura urgente',
        date: '2026-11-15',
        priority: TodoPriority.urgent,
      ),
      _item('done-norm', 'Concluída urgente texto', done: true),
    ]);
    final viewModel = TodoViewModel(
      router: router,
      now: () => DateTime.utc(2026, 11, 13, 15),
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    expect(viewModel.overdueCount, 2);
    expect(viewModel.hasActivePriorityFilter, isFalse);

    viewModel.setPriorityFilter(TodoPriority.urgent);
    expect(viewModel.hasActivePriorityFilter, isTrue);
    expect(viewModel.overdueCount, 2);

    expect(
      viewModel.todaySections
          .map((g) => '${g.key.name}:${g.items.map((i) => i.id).join(',')}')
          .toList(),
      [
        'overdue:late-urg',
        'timed:timed-urg',
        'undated:undated-urg',
      ],
    );
    expect(
      viewModel.upcomingDateGroups
          .map((g) => '${g.dateKey}:${g.items.map((i) => i.id).join(',')}')
          .toList(),
      ['2026-11-15:up-urg'],
    );
    expect(
      viewModel.allSections.expand((g) => g.items).map((i) => i.id).toList(),
      ['late-urg', 'timed-urg', 'up-urg', 'undated-urg'],
    );
    expect(
      viewModel.searchResults('urgente').map((i) => i.id).toList(),
      ['late-urg', 'timed-urg', 'up-urg', 'undated-urg'],
    );
    expect(
      viewModel.searchResults('').map((i) => i.id).toList(),
      ['late-urg', 'timed-urg', 'up-urg', 'undated-urg'],
    );

    viewModel.setPriorityFilter(TodoPriority.high);
    expect(
      viewModel.todaySections
          .map((g) => '${g.key.name}:${g.items.map((i) => i.id).join(',')}')
          .toList(),
      ['timed:timed-high'],
    );
    expect(viewModel.upcomingDateGroups, isEmpty);

    viewModel.setPriorityFilter(null);
    expect(viewModel.hasActivePriorityFilter, isFalse);
    expect(viewModel.upcomingDateGroups, hasLength(2));
    expect(
      viewModel.searchResults('urgente').map((i) => i.id).toList(),
      ['late-urg', 'timed-urg', 'up-urg', 'undated-urg', 'done-norm'],
    );
  });

  test('photo picks come from the injected picker', () async {
    final viewModel = TodoViewModel(
      router: _FakeRouter([]),
      pickPhoto: (source) async => '/fotos/${source.name}.jpg',
    );

    expect(await viewModel.pickPhoto(ImageSource.camera), '/fotos/camera.jpg');
    expect(
        await viewModel.pickPhoto(ImageSource.gallery), '/fotos/gallery.jpg');
    viewModel.dispose();
  });

  group('TodoViewModel - Active Assistant integration', () {
    // 2026-11-16 12:30 UTC = 2026-11-16 09:30 local
    final fixedClock = DateTime.utc(2026, 11, 16, 12, 30);

    test('loads and refreshes active assistant state on load', () async {
      final items = [
        const TodoItem(
          id: 'stalled_1',
          text: 'Stalled task',
          due: '2026-11-12',
          dueDate: '2026-11-12',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];
      final router = _FakeRouter(items);
      final assistantService = ActiveAssistantService.forTesting(
        clock: () => fixedClock,
        loadSettings: () async => ActiveAssistantSettings.defaults,
        loadStalledSnoozeMap: () async => const {},
        loadDismissedBriefingKey: () async => null,
      );

      final viewModel = TodoViewModel(
        router: router,
        now: () => fixedClock,
        activeAssistantService: assistantService,
        autoSyncOnLoad: false,
      );
      addTearDown(viewModel.dispose);

      await viewModel.load();

      expect(viewModel.activeAssistantState.briefing, isNotNull);
      expect(viewModel.activeAssistantState.stalledNudges.length, 1);
      expect(viewModel.activeAssistantState.stalledNudges.first.item.id,
          'stalled_1');
    });

    test('dismissDailyBriefing updates active assistant state', () async {
      final items = [
        const TodoItem(
          id: 't1',
          text: 'Task today',
          due: '2026-11-16',
          dueDate: '2026-11-16',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];
      final router = _FakeRouter(items);
      String? dismissedKey;
      final assistantService = ActiveAssistantService.forTesting(
        clock: () => fixedClock,
        loadSettings: () async => ActiveAssistantSettings.defaults,
        loadStalledSnoozeMap: () async => const {},
        loadDismissedBriefingKey: () async => dismissedKey,
        saveDismissedBriefingKey: (k) async => dismissedKey = k,
      );

      final viewModel = TodoViewModel(
        router: router,
        now: () => fixedClock,
        activeAssistantService: assistantService,
        autoSyncOnLoad: false,
      );
      addTearDown(viewModel.dispose);

      await viewModel.load();
      expect(viewModel.activeAssistantState.briefing, isNotNull);

      await viewModel
          .dismissDailyBriefing(viewModel.activeAssistantState.briefing!);
      expect(dismissedKey, '2026-11-16:morning');
      expect(viewModel.activeAssistantState.briefing, isNull);
    });

    test('silenceActiveAssistantFor silences briefings and nudges', () async {
      final items = [
        const TodoItem(
          id: 'stalled_1',
          text: 'Stalled task',
          due: '2026-11-12',
          dueDate: '2026-11-12',
          done: false,
          createdAt: '2026-11-01T10:00:00.000Z',
        ),
      ];
      final router = _FakeRouter(items);
      var settings = ActiveAssistantSettings.defaults;
      final assistantService = ActiveAssistantService.forTesting(
        clock: () => fixedClock,
        loadSettings: () async => settings,
        saveSettings: (s) async => settings = s,
        loadStalledSnoozeMap: () async => const {},
        loadDismissedBriefingKey: () async => null,
      );

      final viewModel = TodoViewModel(
        router: router,
        now: () => fixedClock,
        activeAssistantService: assistantService,
        autoSyncOnLoad: false,
      );
      addTearDown(viewModel.dispose);

      await viewModel.load();
      expect(viewModel.activeAssistantState.stalledNudges, isNotEmpty);

      await viewModel.silenceActiveAssistantFor(const Duration(hours: 3));
      expect(settings.silencedUntilIso, isNotNull);
      expect(viewModel.activeAssistantState.stalledNudges, isEmpty);
      expect(viewModel.activeAssistantState.briefing, isNull);
    });

    test(
        'snoozeStalledTaskNudge snoozes nudge without altering underlying TodoItem',
        () async {
      const item = TodoItem(
        id: 'stalled_1',
        text: 'Stalled task',
        due: '2026-11-12',
        dueDate: '2026-11-12',
        done: false,
        createdAt: '2026-11-01T10:00:00.000Z',
      );
      final router = _FakeRouter([item]);
      Map<String, String> snoozeMap = {};
      final assistantService = ActiveAssistantService.forTesting(
        clock: () => fixedClock,
        loadSettings: () async => ActiveAssistantSettings.defaults,
        loadStalledSnoozeMap: () async => snoozeMap,
        saveStalledSnoozeMap: (m) async => snoozeMap = m,
        loadDismissedBriefingKey: () async => null,
      );

      final viewModel = TodoViewModel(
        router: router,
        now: () => fixedClock,
        activeAssistantService: assistantService,
        autoSyncOnLoad: false,
      );
      addTearDown(viewModel.dispose);

      await viewModel.load();
      expect(viewModel.activeAssistantState.stalledNudges.length, 1);

      await viewModel.snoozeStalledTaskNudge('stalled_1',
          duration: const Duration(days: 3));

      // Nudge is now hidden
      expect(viewModel.activeAssistantState.stalledNudges, isEmpty);
      // Underlying TodoItem is untouched!
      expect(viewModel.allItems.length, 1);
      expect(viewModel.allItems.first.id, 'stalled_1');
      expect(viewModel.allItems.first.dueDate, '2026-11-12');
      expect(viewModel.allItems.first.done, isFalse);
      expect(snoozeMap.containsKey('stalled_1'), isTrue);
    });

    test(
        'scheduleStalledTaskForToday updates due date to today local and clears snooze',
        () async {
      const item = TodoItem(
        id: 'stalled_1',
        text: 'Stalled task',
        due: '2026-11-12 14:00',
        dueDate: '2026-11-12',
        dueTime: '14:00',
        done: false,
        createdAt: '2026-11-01T10:00:00.000Z',
      );
      final router = _FakeRouter([item]);
      Map<String, String> snoozeMap = {'stalled_1': '2026-11-20T10:00:00.000Z'};
      final assistantService = ActiveAssistantService.forTesting(
        clock: () => fixedClock,
        loadSettings: () async => ActiveAssistantSettings.defaults,
        loadStalledSnoozeMap: () async => snoozeMap,
        saveStalledSnoozeMap: (m) async => snoozeMap = m,
        loadDismissedBriefingKey: () async => null,
      );

      final viewModel = TodoViewModel(
        router: router,
        now: () => fixedClock,
        activeAssistantService: assistantService,
        autoSyncOnLoad: false,
      );
      addTearDown(viewModel.dispose);

      await viewModel.load();

      await viewModel.scheduleStalledTaskForToday(item);

      // Verify router updated the item with today's local date (2026-11-16) and preserved dueTime
      expect(router.items.first.dueDate, '2026-11-16');
      expect(router.items.first.dueTime, '14:00');
      expect(router.items.first.due, '2026-11-16 14:00');

      // Verify snooze was cleared
      expect(snoozeMap.containsKey('stalled_1'), isFalse);
    });
  });

  test(
      'refreshAlarmStatus and configureAlarmPermissions synchronize alarms when exactAlarmsDenied',
      () async {
    final router = _FakeRouter([])
      ..alarmStatusResult = TodoAlarmStatus.exactAlarmsDenied;
    final viewModel = TodoViewModel(
      router: router,
      autoSyncOnLoad: false,
    );
    addTearDown(viewModel.dispose);

    await viewModel.refreshAlarmStatus();
    expect(router.synchronizeAlarmCalls, 1);
    expect(viewModel.alarmStatus, TodoAlarmStatus.exactAlarmsDenied);

    await viewModel.configureAlarmPermissions();
    expect(router.synchronizeAlarmCalls, 2);
    expect(viewModel.alarmStatus, TodoAlarmStatus.exactAlarmsDenied);

    router.alarmStatusResult = TodoAlarmStatus.notificationsDenied;
    await viewModel.refreshAlarmStatus();
    expect(router.synchronizeAlarmCalls, 2);
    expect(viewModel.alarmStatus, TodoAlarmStatus.notificationsDenied);
  });

  group('Horizonte week day filter (02-11)', () {
    final fixedNow = DateTime(2026, 11, 13, 9, 0); // Friday

    TodoItem task({
      required String id,
      required String text,
      String due = 'unknown',
      String? dueDate,
      String? dueTime,
      String? plannedDay,
      TodoPriority priority = TodoPriority.normal,
      bool done = false,
      int alertMinutes = 20,
      String? deletedAt,
    }) =>
        TodoItem(
          id: id,
          text: text,
          due: due,
          dueDate: dueDate,
          dueTime: dueTime,
          plannedDay: plannedDay,
          priority: priority,
          done: done,
          alertMinutes: alertMinutes,
          deletedAt: deletedAt,
          createdAt: '2026-11-01T10:00:00.000Z',
        );

    List<TodoItem> sampleItems() => [
          task(
            id: 'overdue',
            text: 'Atrasada',
            due: '2026-11-11',
            dueDate: '2026-11-11',
            alertMinutes: 30,
          ),
          task(
            id: 'today_timed',
            text: 'Reunião hoje',
            due: '2026-11-13 10:00',
            dueDate: '2026-11-13',
            dueTime: '10:00',
          ),
          task(
            id: 'planned_sat_due_next_week',
            text: 'Planejada sábado com prazo futuro',
            due: '2026-11-18',
            dueDate: '2026-11-18',
            plannedDay: '2026-11-14',
            priority: TodoPriority.high,
            alertMinutes: 15,
          ),
          task(
            id: 'planned_sat_undated',
            text: 'Planejada sábado sem prazo',
            plannedDay: '2026-11-14',
          ),
          task(
            id: 'due_sat',
            text: 'Vence sábado',
            due: '2026-11-14',
            dueDate: '2026-11-14',
            priority: TodoPriority.urgent,
          ),
          task(
            id: 'due_sun',
            text: 'Vence domingo',
            due: '2026-11-15',
            dueDate: '2026-11-15',
          ),
          task(
            id: 'undated_free',
            text: 'Sem data livre',
          ),
          task(
            id: 'done_sat',
            text: 'Concluída sábado',
            due: '2026-11-14',
            dueDate: '2026-11-14',
            done: true,
          ),
          task(
            id: 'deleted_sat',
            text: 'Removida sábado',
            due: '2026-11-14',
            dueDate: '2026-11-14',
            deletedAt: '2026-11-12T10:00:00.000Z',
          ),
        ];

    test(
        'filters by plannedDay and dueDate without hiding overdue or mutating deadlines/alarms',
        () async {
      final router = _FakeRouter(sampleItems());
      final vm = TodoViewModel(
        router: router,
        now: () => fixedNow,
        autoSyncOnLoad: false,
      );
      addTearDown(vm.dispose);
      await vm.load();

      expect(vm.selectedDayFilter, isNull);
      expect(vm.hasActiveDayFilter, isFalse);
      expect(vm.hasOpenItemsForDay(DateTime(2026, 11, 14)), isTrue);
      expect(vm.hasOpenItemsForDay(DateTime(2026, 11, 12)), isFalse);

      // Select Saturday (2026-11-14)
      vm.toggleDayFilter(DateTime(2026, 11, 14, 23, 59));
      expect(vm.selectedDayFilter, DateTime(2026, 11, 14));
      expect(vm.selectedDayKey, '2026-11-14');
      expect(vm.hasActiveDayFilter, isTrue);

      // Hoje tab: overdue stays visible, non-overdue matches plannedDay or dueDate.
      final todayIds = [
        for (final g in vm.todaySections)
          for (final item in g.items) item.id,
      ];
      expect(
        todayIds,
        containsAll([
          'overdue',
          'planned_sat_due_next_week',
          'planned_sat_undated',
          'due_sat',
        ]),
      );
      expect(todayIds, isNot(contains('today_timed')));
      expect(todayIds, isNot(contains('due_sun')));
      expect(todayIds, isNot(contains('undated_free')));
      expect(todayIds, isNot(contains('done_sat')));
      expect(todayIds, isNot(contains('deleted_sat')));

      // Próximas tab: groups matching non-overdue tasks under selected day.
      final upcomingGroups = vm.upcomingDateGroups;
      expect(upcomingGroups, hasLength(1));
      expect(upcomingGroups.first.dateKey, '2026-11-14');
      expect(
        upcomingGroups.first.items.map((e) => e.id).toList(),
        containsAll([
          'planned_sat_due_next_week',
          'planned_sat_undated',
          'due_sat',
        ]),
      );
      expect(
        upcomingGroups.first.items.map((e) => e.id),
        isNot(contains('due_sun')),
      );

      // Todas tab: overdue stays visible; other sections filtered by day.
      final allIds = [
        for (final g in vm.allSections)
          for (final item in g.items) item.id,
      ];
      expect(
        allIds,
        containsAll([
          'overdue',
          'planned_sat_due_next_week',
          'planned_sat_undated',
          'due_sat',
          'done_sat',
        ]),
      );
      expect(allIds, isNot(contains('today_timed')));
      expect(allIds, isNot(contains('due_sun')));
      expect(allIds, isNot(contains('undated_free')));

      // Deadlines and alarm settings remain completely untouched.
      final plannedItem = vm.allItems
          .firstWhere((item) => item.id == 'planned_sat_due_next_week');
      expect(plannedItem.dueDate, '2026-11-18');
      expect(plannedItem.plannedDay, '2026-11-14');
      expect(plannedItem.alertMinutes, 15);
      final overdueItem =
          vm.allItems.firstWhere((item) => item.id == 'overdue');
      expect(overdueItem.dueDate, '2026-11-11');
      expect(overdueItem.alertMinutes, 30);

      // Search remains unaffected by day filter.
      expect(
        vm.searchResults('domingo').map((e) => e.id),
        contains('due_sun'),
      );

      // Tapping the same day again clears the filter and restores full list.
      vm.toggleDayFilter(DateTime(2026, 11, 14, 0, 1));
      expect(vm.selectedDayFilter, isNull);
      expect(vm.hasActiveDayFilter, isFalse);
      final restoredTodayIds = [
        for (final g in vm.todaySections)
          for (final item in g.items) item.id,
      ];
      expect(
        restoredTodayIds,
        containsAll(['overdue', 'today_timed', 'undated_free']),
      );
    });

    test('combines with priority filter and clears cleanly', () async {
      final router = _FakeRouter(sampleItems());
      final vm = TodoViewModel(
        router: router,
        now: () => fixedNow,
        autoSyncOnLoad: false,
      );
      addTearDown(vm.dispose);
      await vm.load();

      vm.setAllStatusFilter(TodoAllStatusFilter.overdue);
      vm.setPriorityFilter(TodoPriority.high);
      vm.toggleDayFilter(DateTime(2026, 11, 14));

      final todayIds = [
        for (final g in vm.todaySections)
          for (final item in g.items) item.id,
      ];
      expect(todayIds, ['planned_sat_due_next_week']);

      // clearTodayAndUpcomingFilters preserves allStatusFilter.
      vm.clearTodayAndUpcomingFilters();
      expect(vm.priorityFilter, isNull);
      expect(vm.selectedDayFilter, isNull);
      expect(vm.allStatusFilter, TodoAllStatusFilter.overdue);

      // clearAllFilters and reviewUndatedInAll clear selectedDayFilter too.
      vm.toggleDayFilter(DateTime(2026, 11, 14));
      vm.clearAllFilters();
      expect(vm.selectedDayFilter, isNull);
      expect(vm.allStatusFilter, TodoAllStatusFilter.all);

      vm.toggleDayFilter(DateTime(2026, 11, 14));
      vm.reviewUndatedInAll();
      expect(vm.selectedDayFilter, isNull);
      expect(vm.section, TodoListSection.all);
      expect(vm.allStatusFilter, TodoAllStatusFilter.undated);
    });
  });
}
