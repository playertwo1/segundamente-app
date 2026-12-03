import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/complete_todo_task.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/utils/result.dart';

class _RecordingRouter implements MemexRouter {
  _RecordingRouter(this.items);

  final List<TodoItem> items;
  final List<({String id, bool done})> setDoneCalls = [];
  Object? loadError;
  Object? writeError;

  @override
  Future<Result<List<TodoItem>>> loadTodos(
      {bool includeDeleted = false}) async {
    if (loadError != null) return Error(loadError!);
    return Ok([
      for (final item in items)
        if (includeDeleted || !item.isTombstoned) item,
    ]);
  }

  @override
  Future<Result<void>> setTodoDone({
    required String id,
    required bool done,
  }) async {
    setDoneCalls.add((id: id, done: done));
    if (writeError != null) return Error(writeError!);
    final index = items.indexWhere((item) => item.id == id);
    if (index < 0) return Error(StateError('missing: $id'));
    items[index] = items[index].copyWith(
      done: done,
      doneAt: done ? '2026-12-01T15:00:00Z' : null,
      clearDoneAt: !done,
      version: items[index].version + 1,
    );
    return const Ok.v();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RealServiceRouter implements MemexRouter {
  _RealServiceRouter(this._service, this._userId);

  final TodoService _service;
  final String _userId;

  @override
  Future<Result<List<TodoItem>>> loadTodos({bool includeDeleted = false}) =>
      runResult(
        () => _service.load(_userId, includeDeleted: includeDeleted),
      );

  @override
  Future<Result<void>> setTodoDone({
    required String id,
    required bool done,
  }) =>
      runResult(() => _service.setDone(userId: _userId, id: id, done: done));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TodoItem _item(
  String id, {
  String text = 'Enviar orçamento',
  bool done = false,
  String? deletedAt,
  TodoRecurrence? recurrence,
}) =>
    TodoItem(
      id: id,
      text: text,
      due: '2026-12-01 15:00',
      dueDate: '2026-12-01',
      dueTime: '15:00',
      done: done,
      deletedAt: deletedAt,
      recurrence: recurrence,
      seriesId: recurrence == null ? null : 'series-$id',
      createdAt: '2026-11-30T10:00:00Z',
    );

void main() {
  group('parseTodoNotificationIntent', () {
    test('routes todoAlarm body and open action to the exact task id', () {
      final bodyTap = parseTodoNotificationIntent(
        payload: 'todoAlarm:task-42',
      );
      expect(bodyTap?.kind, TodoNotificationActionKind.openTask);
      expect(bodyTap?.source, TodoNotificationSource.alarm);
      expect(bodyTap?.taskId, 'task-42');

      final openBtn = parseTodoNotificationIntent(
        payload: 'todoAlarm:task-42',
        actionId: 'open',
      );
      expect(openBtn?.kind, TodoNotificationActionKind.openTask);
      expect(openBtn?.source, TodoNotificationSource.alarm);
      expect(openBtn?.taskId, 'task-42');
    });

    test('routes todoAlarm complete and snooze actions to the exact task id',
        () {
      final complete = parseTodoNotificationIntent(
        payload: 'todoAlarm:task-42',
        actionId: 'complete',
      );
      expect(complete?.kind, TodoNotificationActionKind.completeTask);
      expect(complete?.taskId, 'task-42');

      final snooze = parseTodoNotificationIntent(
        payload: 'todoAlarm:task-42',
        actionId: 'snooze',
      );
      expect(snooze?.kind, TodoNotificationActionKind.snoozeAlarm);
      expect(snooze?.taskId, 'task-42');
    });

    test('routes aa:task body, edit, and complete to the exact task id', () {
      final bodyTap = parseTodoNotificationIntent(payload: 'aa:task:aa-99');
      expect(bodyTap?.kind, TodoNotificationActionKind.openTask);
      expect(bodyTap?.source, TodoNotificationSource.activeAssistant);
      expect(bodyTap?.taskId, 'aa-99');

      final edit = parseTodoNotificationIntent(
        payload: 'aa:task:aa-99',
        actionId: 'edit',
      );
      expect(edit?.kind, TodoNotificationActionKind.editTask);
      expect(edit?.source, TodoNotificationSource.activeAssistant);
      expect(edit?.taskId, 'aa-99');

      final complete = parseTodoNotificationIntent(
        payload: 'aa:task:aa-99',
        actionId: 'complete',
      );
      expect(complete?.kind, TodoNotificationActionKind.completeTask);
      expect(complete?.source, TodoNotificationSource.activeAssistant);
      expect(complete?.taskId, 'aa-99');
    });

    test('briefing, group, and suggestion never route to completion', () {
      for (final payload in const [
        'aa:briefing:2026-12-01:morning',
        'aa:briefing:2026-12-01:afternoon',
        'aa:assistant',
        'aa:suggestion:sug-1',
      ]) {
        final open = parseTodoNotificationIntent(payload: payload);
        expect(open?.kind, TodoNotificationActionKind.openAssistant);
        expect(open?.rawPayload, payload);

        expect(
          parseTodoNotificationIntent(payload: payload, actionId: 'complete'),
          isNull,
        );
        expect(
          parseTodoNotificationIntent(payload: payload, actionId: 'snooze'),
          isNull,
        );
      }
    });

    test('ignores todoAlarm with empty id regardless of action', () {
      for (final action in [null, 'open', 'edit', 'complete', 'snooze']) {
        expect(
          parseTodoNotificationIntent(
            payload: 'todoAlarm:',
            actionId: action,
          ),
          isNull,
          reason: 'actionId=$action',
        );
      }
    });

    test('leaves synthetic test reminder and unrelated payloads alone', () {
      expect(parseTodoNotificationIntent(payload: 'todoAlarmTest'), isNull);
      expect(parseTodoNotificationIntent(payload: 'persona:ana'), isNull);
      expect(parseTodoNotificationIntent(payload: null), isNull);
    });
  });

  group('resolveTodoNotificationTask', () {
    test('matches strictly by id even when titles are identical', () {
      final a = _item('id-a', text: 'Enviar orçamento');
      final b = _item('id-b', text: 'Enviar orçamento');

      final resolved = resolveTodoNotificationTask(
        taskId: 'id-a',
        items: [b, a],
      );
      expect(resolved.status, TodoNotificationTaskStatus.open);
      expect(resolved.item?.id, 'id-a');
    });

    test('distinguishes already-completed, tombstoned, wrong-account, and load error',
        () {
      final done = _item('done-1', done: true);
      final tombstoned = _item(
        'del-1',
        deletedAt: '2026-12-01T12:00:00Z',
      );
      final otherAccountTask = _item('other-user-task');

      expect(
        resolveTodoNotificationTask(taskId: 'done-1', items: [done]).status,
        TodoNotificationTaskStatus.alreadyCompleted,
      );
      expect(
        resolveTodoNotificationTask(taskId: 'del-1', items: [tombstoned])
            .status,
        TodoNotificationTaskStatus.missing,
      );
      // Wrong active account: storage has no matching ID, never substitutes.
      expect(
        resolveTodoNotificationTask(
          taskId: 'missing-id',
          items: [otherAccountTask],
        ).status,
        TodoNotificationTaskStatus.missing,
      );
      expect(
        resolveTodoNotificationTask(
          taskId: 'id-a',
          items: const [],
          loadError: 'disk read failed',
        ).status,
        TodoNotificationTaskStatus.loadFailed,
      );
    });
  });

  group('CompleteTodoTask', () {
    test('completes once with done=true and cancels notice only after write',
        () async {
      final router = _RecordingRouter([
        _item('a', text: 'Enviar orçamento'),
        _item('b', text: 'Enviar orçamento'),
      ]);
      final cancelled = <String>[];
      final useCase = CompleteTodoTask(
        router: router,
        cancelNotice: (id) async => cancelled.add(id),
      );

      final first = await useCase.completeById('a');
      expect(first.status, CompleteTodoStatus.completed);
      expect(router.setDoneCalls, [(id: 'a', done: true)]);
      expect(cancelled, ['a']);
      expect(router.items.firstWhere((i) => i.id == 'b').done, isFalse);

      // Repeated tap on already completed notification does not write again.
      final second = await useCase.completeById('a');
      expect(second.status, CompleteTodoStatus.alreadyCompleted);
      expect(router.setDoneCalls, hasLength(1));
      expect(cancelled, hasLength(1));
    });

    test('tombstone, load failure, and write failure do not fake success',
        () async {
      final cancelled = <String>[];
      final missingRouter = _RecordingRouter([
        _item('gone', deletedAt: '2026-12-01T09:00:00Z'),
      ]);
      final missingUseCase = CompleteTodoTask(
        router: missingRouter,
        cancelNotice: (id) async => cancelled.add(id),
      );
      expect(
        (await missingUseCase.completeById('gone')).status,
        CompleteTodoStatus.missing,
      );
      expect(missingRouter.setDoneCalls, isEmpty);
      expect(cancelled, isEmpty);

      final loadFailRouter = _RecordingRouter([_item('a')])
        ..loadError = StateError('read error');
      final loadFailUseCase = CompleteTodoTask(
        router: loadFailRouter,
        cancelNotice: (id) async => cancelled.add(id),
      );
      expect(
        (await loadFailUseCase.completeById('a')).status,
        CompleteTodoStatus.loadFailed,
      );
      expect(loadFailRouter.setDoneCalls, isEmpty);
      expect(cancelled, isEmpty);

      final writeFailRouter = _RecordingRouter([_item('a')])
        ..writeError = StateError('write error');
      final writeFailUseCase = CompleteTodoTask(
        router: writeFailRouter,
        cancelNotice: (id) async => cancelled.add(id),
      );
      expect(
        (await writeFailUseCase.completeById('a')).status,
        CompleteTodoStatus.writeFailed,
      );
      expect(cancelled, isEmpty);
    });

    test(
        'recurring task completion generates exactly one successor and records offline sync',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('memex_notif_');
      addTearDown(() async {
        await TodoService.waitForAlarmSync();
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      await FileSystemService.init(tempDir.path);
      final prevAlarmSync = TodoService.alarmSynchronizer;
      final prevWidgetSync = TodoService.widgetSnapshotSynchronizer;
      TodoService.alarmSynchronizer = (_) async => prevAlarmSync(const []);
      TodoService.widgetSnapshotSynchronizer = (_) async {};
      addTearDown(() {
        TodoService.alarmSynchronizer = prevAlarmSync;
        TodoService.widgetSnapshotSynchronizer = prevWidgetSync;
      });

      final service = TodoService();
      const userId = 'offline-user';
      final created = await service.add(
        userId: userId,
        text: 'Pagar aluguel',
        due: '2026-12-01 09:00',
        recurrence: TodoRecurrence.monthly(1),
        now: DateTime.utc(2026, 11, 20),
      );

      final router = _RealServiceRouter(service, userId);
      final useCase = CompleteTodoTask(router: router);

      final first = await useCase.completeById(created.id);
      expect(first.status, CompleteTodoStatus.completed);

      // Repeated tap on the same notification id must not create a 2nd successor.
      final second = await useCase.completeById(created.id);
      expect(second.status, CompleteTodoStatus.alreadyCompleted);

      final all = await service.load(userId);
      final completed = all.where((i) => i.id == created.id).single;
      expect(completed.done, isTrue);
      final successors = all
          .where((i) => i.seriesId == completed.seriesId && !i.done)
          .toList();
      expect(successors, hasLength(1));
      expect(successors.single.dueDate, isNot('2026-12-01'));
      expect(successors.single.recurrence?.frequency,
          TodoRepeatFrequency.monthly);

      // Outbox status remains safe offline without network errors.
      final syncStatus =
          await TodoSyncService.instance.loadStatus(userId: userId);
      expect(syncStatus.paired, isFalse);
    });
  });

  group('TodoNotificationLaunch', () {
    test('enqueues and takes pending screen targets once', () {
      TodoNotificationLaunch.resetForTesting();
      const intent = TodoNotificationIntent.editTask(
        't1',
        source: TodoNotificationSource.activeAssistant,
        rawPayload: 'aa:task:t1',
      );
      TodoNotificationLaunch.enqueue(intent);
      expect(TodoNotificationLaunch.hasPending, isTrue);
      expect(TodoNotificationLaunch.takeNext()?.taskId, 't1');
      expect(TodoNotificationLaunch.takeNext(), isNull);

      TodoNotificationLaunch.askScreenTarget(intent);
      expect(TodoNotificationLaunch.takeScreenTarget()?.taskId, 't1');
      expect(TodoNotificationLaunch.takeScreenTarget(), isNull);
    });
  });
}
