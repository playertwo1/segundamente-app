import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/domain/models/session_report.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:path/path.dart' as p;

void main() {
  const userId = 'todo-user';
  late Directory tempDir;
  late TodoService todos;

  ReportItem reportItem({
    String id = 'item_1',
    ReportItemKind kind = ReportItemKind.task,
    ReportItemStatus status = ReportItemStatus.approved,
    String due = '2026-11-21',
  }) =>
      ReportItem(
        id: id,
        kind: kind,
        text: 'Enviar a proposta',
        status: status,
        assignee: 'Carlos',
        due: due,
        source: const ReportSource(
          segmentId: 'seg_0',
          excerpt: 'Carlos envia a proposta',
          clock: 'p.2',
        ),
      );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_todo_');
    await FileSystemService.init(tempDir.path);
    todos = TodoService();
  });

  tearDown(() async {
    await TodoService.waitForAlarmSync();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<String> installLegacyFixture(String name, String fixtureName) async {
    final content =
        await File('test/fixtures/todo/$fixtureName.json').readAsString();
    final file = File(FileSystemService.instance.getLegacyTodoFilePath(name));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
    return content;
  }

  test('a photo is copied into the workspace and kept as an fs:// reference',
      () async {
    final source = File(p.join(tempDir.path, 'recibo.png'))
      ..writeAsBytesSync([0x89, 0x50, 0x4e, 0x47]);

    final refs = await todos.storePhotos(
      userId: userId,
      sourcePaths: [source.path],
    );
    expect(refs.single, startsWith('fs://'));
    final copied = await todos.attachmentPath(
      userId: userId,
      reference: refs.single,
    );
    expect(await File(copied!).readAsBytes(), [0x89, 0x50, 0x4e, 0x47]);

    await todos.add(userId: userId, text: 'Guardar recibo', attachments: refs);
    expect((await todos.load(userId)).single.attachments, refs);
  });

  test('edit keeps photos unless it is given a new set', () async {
    final item = await todos.add(
      userId: userId,
      text: 'Revisar planta',
      attachments: const ['fs://planta_1.jpg'],
    );
    await todos.edit(
      userId: userId,
      id: item.id,
      text: 'Revisar planta baixa',
      due: reportDueUnknown,
    );
    expect(
      (await todos.load(userId)).single.attachments,
      ['fs://planta_1.jpg'],
    );

    await todos.edit(
      userId: userId,
      id: item.id,
      text: 'Revisar planta baixa',
      due: reportDueUnknown,
      attachments: const [],
    );
    expect((await todos.load(userId)).single.attachments, isEmpty);
  });

  test('attachmentPath only resolves plain fs:// names inside the assets',
      () async {
    expect(
      await todos.attachmentPath(userId: userId, reference: '/etc/x.png'),
      isNull,
    );
    expect(
      await todos.attachmentPath(userId: userId, reference: 'fs://../x.png'),
      isNull,
    );
  });

  test('starts empty and keeps a hand-typed item across reloads', () async {
    expect(await todos.load(userId), isEmpty);
    await todos.add(userId: userId, text: '  Pagar o seguro  ');
    final loaded = await todos.load(userId);
    expect(loaded.single.text, 'Pagar o seguro');
    expect(loaded.single.due, reportDueUnknown);
    expect(loaded.single.done, isFalse);
    expect(loaded.single.source, isNull);
  });

  test('proposal id makes confirmation idempotent, including tombstones',
      () async {
    final first = await todos.add(
      userId: userId,
      id: 'proposal-123',
      text: 'Enviar relatório',
    );
    final repeated = await todos.add(
      userId: userId,
      id: 'proposal-123',
      text: 'Texto alterado',
    );

    expect(repeated.id, first.id);
    expect(repeated.text, 'Enviar relatório');
    expect(await todos.load(userId), hasLength(1));

    await todos.remove(userId: userId, id: first.id);
    final afterDelete = await todos.add(
      userId: userId,
      id: 'proposal-123',
      text: 'Enviar relatório',
    );

    expect(afterDelete.isTombstoned, isTrue);
    expect(await todos.load(userId, includeDeleted: true), hasLength(1));
  });

  test('keeps concurrent additions from separate service instances', () async {
    await Future.wait([
      for (var index = 0; index < 8; index++)
        TodoService().add(userId: userId, text: 'Tarefa $index'),
    ]);

    expect(await todos.load(userId), hasLength(8));
  });

  test('refuses an empty text', () async {
    await expectLater(
      todos.add(userId: userId, text: '   '),
      throwsArgumentError,
    );
  });

  test('recurring tasks require a date when created or edited', () async {
    await expectLater(
      todos.add(
        userId: userId,
        text: 'Revisar relatório',
        recurrence: TodoRecurrence.daily(),
      ),
      throwsArgumentError,
    );
    final item = await todos.add(
      userId: userId,
      text: 'Revisar relatório',
      dueDate: '2026-11-13',
      recurrence: TodoRecurrence.daily(),
    );

    await expectLater(
      todos.edit(
        userId: userId,
        id: item.id,
        text: item.text,
        due: '',
      ),
      throwsArgumentError,
    );
    final unchanged = (await todos.load(userId)).single;
    expect(unchanged.dueDate, '2026-11-13');
    expect(unchanged.recurrence?.frequency, TodoRepeatFrequency.daily);
  });

  test('an approved task goes in with its source and only once', () async {
    final first = await todos.addFromReport(
      userId: userId,
      sessionId: 'pdf_1',
      item: reportItem(),
    );
    final again = await todos.addFromReport(
      userId: userId,
      sessionId: 'pdf_1',
      item: reportItem(),
    );
    expect(again.id, first.id);
    final loaded = await todos.load(userId);
    expect(loaded, hasLength(1));
    expect(loaded.single.source?.sessionId, 'pdf_1');
    expect(loaded.single.source?.clock, 'p.2');
    expect(loaded.single.source?.excerpt, 'Carlos envia a proposta');
    expect(loaded.single.due, '2026-11-21');
  });

  test('unconfirmed, discarded and non-task items never get in', () async {
    for (final item in [
      reportItem(status: ReportItemStatus.unconfirmed),
      reportItem(status: ReportItemStatus.discarded),
      reportItem(kind: ReportItemKind.decision),
    ]) {
      await expectLater(
        todos.addFromReport(userId: userId, sessionId: 'pdf_1', item: item),
        throwsStateError,
      );
    }
    expect(await todos.load(userId), isEmpty);
  });

  test('complete, reopen, edit and remove', () async {
    final item = await todos.add(userId: userId, text: 'Ligar para Rui');
    await todos.setDone(userId: userId, id: item.id, done: true);
    var loaded = (await todos.load(userId)).single;
    expect(loaded.done, isTrue);
    expect(loaded.doneAt, isNotNull);

    await todos.setDone(userId: userId, id: item.id, done: false);
    loaded = (await todos.load(userId)).single;
    expect(loaded.done, isFalse);
    expect(loaded.doneAt, isNull);

    await todos.edit(
        userId: userId, id: item.id, text: 'Ligar para o Rui', due: '');
    loaded = (await todos.load(userId)).single;
    expect(loaded.text, 'Ligar para o Rui');
    expect(loaded.due, reportDueUnknown);

    await todos.remove(userId: userId, id: item.id);
    expect(await todos.load(userId), isEmpty);
    final tombstone = (await todos.load(userId, includeDeleted: true)).single;
    expect(tombstone.id, item.id);
    expect(tombstone.isTombstoned, isTrue);
    expect(tombstone.deletedAt, isNotNull);
    expect(tombstone.version, greaterThan(item.version));
  });

  test('snoozes a timed task for ten minutes and persists it', () async {
    final item = await todos.add(
      userId: userId,
      text: 'Reunião',
      dueDate: '2026-11-14',
      dueTime: '08:30',
      now: DateTime.utc(2026, 11, 13, 18),
    );
    final now = DateTime.utc(2026, 11, 13, 22, 45);

    await todos.snooze(userId: userId, id: item.id, now: now);

    final snoozed = (await todos.load(userId)).single;
    expect(snoozed.snoozedUntil, '2026-11-13T22:55:00.000Z');
    expect(snoozed.version, item.version + 1);
  });

  test('an undated task cannot be snoozed', () async {
    final item = await todos.add(userId: userId, text: 'Anotar ideia');

    await expectLater(
      todos.snooze(userId: userId, id: item.id),
      throwsStateError,
    );
  });

  test('completing a recurrence retains history and creates one next task',
      () async {
    final item = await todos.add(
      userId: userId,
      text: 'Enviar a proposta',
      dueDate: '2026-11-13',
      dueTime: '09:00',
      alertMinutes: 35,
      priority: TodoPriority.urgent,
      subtasks: const [TodoSubtask(id: 'sub_1', text: 'Revisar', done: true)],
      recurrence: TodoRecurrence.weekly([DateTime.friday]),
      source: const TodoSource(
        sessionId: 'report_1',
        itemId: 'task_1',
        excerpt: 'Enviar a proposta',
      ),
      now: DateTime.utc(2026, 11, 1),
    );
    final completedAt = DateTime.utc(2026, 11, 13, 15);

    await todos.setDone(
      userId: userId,
      id: item.id,
      done: true,
      now: completedAt,
    );
    await todos.setDone(
      userId: userId,
      id: item.id,
      done: true,
      now: completedAt,
    );

    final all = await todos.load(userId);
    expect(all, hasLength(2));
    final completed = all.firstWhere((todo) => todo.id == item.id);
    final next = all.firstWhere((todo) => todo.id != item.id);
    expect(completed.done, isTrue);
    expect(completed.doneAt, completedAt.toIso8601String());
    expect(next.done, isFalse);
    expect(next.due, '2026-11-20 09:00');
    expect(next.seriesId, item.seriesId);
    expect(next.recurrence?.frequency, TodoRepeatFrequency.weekly);
    expect(next.timeZone, 'America/Sao_Paulo');
    expect(next.alertMinutes, 35);
    expect(next.priority, TodoPriority.urgent);
    expect(next.source?.sessionId, 'report_1');
    expect(next.subtasks.single.text, 'Revisar');
    expect(next.subtasks.single.done, isFalse);
    expect(next.subtasks.single.id, isNot('sub_1'));

    await todos.setDone(userId: userId, id: item.id, done: false);
    await todos.setDone(
      userId: userId,
      id: item.id,
      done: true,
      now: completedAt,
    );
    expect(await todos.load(userId), hasLength(2));
  });

  test('late completion skips passed daily cycles in the task timezone',
      () async {
    final item = await todos.add(
      userId: userId,
      text: 'Rotina diária',
      dueDate: '2026-11-10',
      dueTime: '23:00',
      recurrence: TodoRecurrence.daily(),
    );

    await todos.setDone(
      userId: userId,
      id: item.id,
      done: true,
      now: DateTime.utc(2026, 11, 14, 1),
    );

    final next = (await todos.load(userId)).singleWhere(
      (todo) => todo.id != item.id,
    );
    expect(next.due, '2026-11-13 23:00');
  });

  test('late monthly completion skips past months and keeps day 31 cadence',
      () async {
    final item = await todos.add(
      userId: userId,
      text: 'Fechamento mensal',
      dueDate: '2027-01-31',
      recurrence: TodoRecurrence.monthly(31),
    );

    await todos.setDone(
      userId: userId,
      id: item.id,
      done: true,
      now: DateTime.utc(2027, 3, 1, 15),
    );

    final next = (await todos.load(userId)).singleWhere(
      (todo) => todo.id != item.id,
    );
    expect(next.due, '2027-03-31');
    expect(next.recurrence?.dayOfMonth, 31);
  });

  test('changing an item that does not exist fails loudly', () async {
    await expectLater(
      todos.setDone(userId: userId, id: 'todo_nope', done: true),
      throwsStateError,
    );
  });

  test('restores a tombstone and is safe to repeat', () async {
    final item = await todos.add(userId: userId, text: 'Ligar para a escola');
    await todos.remove(userId: userId, id: item.id);
    final deleted = (await todos.load(userId, includeDeleted: true)).single;

    await todos.restore(userId: userId, id: item.id);
    final restored = (await todos.load(userId)).single;
    expect(restored.isTombstoned, isFalse);
    expect(restored.version, deleted.version + 1);

    await todos.restore(userId: userId, id: item.id);
    expect((await todos.load(userId)).single.version, restored.version);
  });

  test('deleting a session removes open copies and keeps completed history',
      () async {
    final completed = await todos.addFromReport(
      userId: userId,
      sessionId: 'pdf_1',
      item: reportItem(),
    );
    await todos.setDone(userId: userId, id: completed.id, done: true);
    await todos.addFromReport(
      userId: userId,
      sessionId: 'pdf_1',
      item: reportItem(id: 'item_2'),
    );
    await todos.addFromReport(
        userId: userId, sessionId: 'pdf_2', item: reportItem());
    await todos.add(userId: userId, text: 'Item manual');

    await todos.deleteForSession(userId: userId, sessionId: 'pdf_1');

    final left = await todos.load(userId);
    expect(left, hasLength(3));
    expect(left.first.done, isTrue);
    expect(left.first.source, isNull);
    expect(left[1].source?.sessionId, 'pdf_2');
    expect(left.last.source, isNull);
  });

  for (final fixtureName in [
    'empty',
    'missing_due',
    'completed',
    'f9_linked',
  ]) {
    test('migrates $fixtureName legacy fixture once and keeps its backup',
        () async {
      final fixtureUserId = '$userId-$fixtureName';
      final legacyContent =
          await installLegacyFixture(fixtureUserId, fixtureName);
      final legacy =
          File(FileSystemService.instance.getLegacyTodoFilePath(fixtureUserId));
      final backup = File(
        FileSystemService.instance.getLegacyTodoBackupPath(fixtureUserId),
      );
      final v2 =
          File(FileSystemService.instance.getTodoV2FilePath(fixtureUserId));

      final migrated = await todos.load(fixtureUserId);
      final loadedAgain = await todos.load(fixtureUserId);

      expect(await legacy.readAsString(), legacyContent);
      expect(await backup.readAsString(), legacyContent);
      expect(await v2.exists(), isTrue);
      expect(
          loadedAgain.map((item) => item.id), migrated.map((item) => item.id));
      expect(loadedAgain, hasLength(migrated.length));
      expect(migrated.every((item) => item.timeZone == 'America/Sao_Paulo'),
          isTrue);
      expect(migrated.every((item) => item.priority == TodoPriority.normal),
          isTrue);
      switch (fixtureName) {
        case 'empty':
          expect(migrated, isEmpty);
        case 'missing_due':
          expect(migrated.single.id, 'legacy-undated');
          expect(migrated.single.dueDate, isNull);
          expect(migrated.single.dueTime, isNull);
          expect(migrated.single.hasAlarmTime, isFalse);
        case 'completed':
          expect(migrated.single.id, 'legacy-completed');
          expect(migrated.single.done, isTrue);
          expect(migrated.single.doneAt, '2026-11-02T09:00:00.000');
          expect(migrated.single.dueDate, '2026-11-20');
          expect(migrated.single.dueTime, '14:30');
        case 'f9_linked':
          expect(migrated.single.id, 'legacy-f9-task');
          expect(migrated.single.source?.sessionId, 'synthetic-session');
          expect(migrated.single.source?.itemId, 'synthetic-item');
          expect(migrated.single.source?.excerpt, 'synthetic source excerpt');
          expect(migrated.single.source?.clock, 'p.2');
      }
    });
  }

  test('corrupt legacy file is kept as a quarantine copy and the Todo works',
      () async {
    final legacyContent = await installLegacyFixture(userId, 'corrupt');
    final legacy =
        File(FileSystemService.instance.getLegacyTodoFilePath(userId));
    final backup =
        File(FileSystemService.instance.getLegacyTodoBackupPath(userId));
    final v2 = File(FileSystemService.instance.getTodoV2FilePath(userId));

    expect(await todos.load(userId), isEmpty);
    await todos.add(userId: userId, text: 'Nova tarefa');

    expect(await legacy.readAsString(), legacyContent);
    expect(await backup.readAsString(), legacyContent);
    expect(await v2.exists(), isTrue);
    expect((await todos.load(userId)).single.text, 'Nova tarefa');
    final quarantineName = await todos.damagedLegacyFileName(userId);
    expect(
      quarantineName,
      matches(RegExp(r'^todo\.json\.corrupt-\d{8}T\d{6}$')),
    );
    final quarantine = File(p.join(legacy.parent.path, quarantineName!));
    expect(
      await quarantine.readAsBytes(),
      await File('test/fixtures/todo/corrupt.json').readAsBytes(),
    );
  });

  test('a damaged todo-v2 file is never reset to an empty list', () async {
    final v2 = File(FileSystemService.instance.getTodoV2FilePath(userId));
    await v2.parent.create(recursive: true);
    await v2.writeAsString('{broken');

    await expectLater(todos.load(userId), throwsFormatException);
    await expectLater(
      todos.add(userId: userId, text: 'Nova tarefa'),
      throwsFormatException,
    );
    expect(await v2.readAsString(), '{broken');
    expect(await todos.damagedLegacyFileName(userId), isNull);
  });

  group('alarm sync', () {
    final original = TodoService.alarmSynchronizer;
    Completer<TodoAlarmStatus>? gate;

    tearDown(() async {
      if (gate?.isCompleted == false) {
        gate!.complete(TodoAlarmStatus.unsupported);
      }
      gate = null;
      await TodoService.waitForAlarmSync();
      TodoService.alarmSynchronizer = original;
    });

    test('a save completes while the alarm synchronizer never returns',
        () async {
      gate = Completer<TodoAlarmStatus>();
      TodoService.alarmSynchronizer = (_) => gate!.future;

      final item = await todos
          .add(userId: userId, text: 'Ligar para Rui')
          .timeout(const Duration(seconds: 5));
      await todos
          .setDone(userId: userId, id: item.id, done: true)
          .timeout(const Duration(seconds: 5));

      expect((await todos.load(userId)).single.done, isTrue);
    });

    test('saves during a blocked sync run exactly one more sync, newest list',
        () async {
      gate = Completer<TodoAlarmStatus>();
      final seen = <List<TodoItem>>[];
      TodoService.alarmSynchronizer = (items) {
        seen.add(items);
        return seen.length == 1
            ? gate!.future
            : Future.value(TodoAlarmStatus.unsupported);
      };

      final first = await todos
          .add(userId: userId, text: 'Tarefa A')
          .timeout(const Duration(seconds: 5));
      for (var i = 0; i < 1000 && seen.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(seen, hasLength(1));

      await todos.setDone(userId: userId, id: first.id, done: true);
      await todos.add(userId: userId, text: 'Tarefa B');
      expect(seen, hasLength(1));

      gate!.complete(TodoAlarmStatus.unsupported);
      await TodoService.waitForAlarmSync();

      expect(seen, hasLength(2));
      final newest = seen.last;
      expect(newest.firstWhere((item) => item.id == first.id).done, isTrue);
      expect(
        newest.where((item) => !item.done).map((item) => item.text),
        ['Tarefa B'],
      );
    });

    test('a failing alarm synchronizer does not fail the save', () async {
      TodoService.alarmSynchronizer =
          (_) async => throw StateError('channel down');

      await todos
          .add(userId: userId, text: 'Ligar')
          .timeout(const Duration(seconds: 5));
      await TodoService.waitForAlarmSync();

      expect(await todos.load(userId), hasLength(1));
    });

    test('synchronizeAlarms reports the status of its own run', () async {
      TodoService.alarmSynchronizer =
          (_) async => TodoAlarmStatus.exactAlarmsDenied;

      expect(
        await todos.synchronizeAlarms(userId),
        TodoAlarmStatus.exactAlarmsDenied,
      );
    });

    test(
        'applyRemoteMutationBatch triggers alarm synchronizer and never synthesizes nextOccurrence on remote done',
        () async {
      final syncCalls = <List<TodoItem>>[];
      TodoService.alarmSynchronizer = (items) async {
        syncCalls.add(items);
        return TodoAlarmStatus.ready;
      };

      final recTask = await todos.add(
        userId: userId,
        text: 'Backup diário',
        due: '2026-11-16 08:00',
        dueDate: '2026-11-16',
        dueTime: '08:00',
        recurrence: TodoRecurrence.daily(),
      );
      await TodoService.waitForAlarmSync();
      syncCalls.clear();

      // Remote mutation marks the recurring task as completed (done: true).
      final applied = await todos.applyRemoteMutationBatch(userId, (current) {
        return [
          for (final item in current)
            if (item.id == recTask.id)
              item.copyWith(
                done: true,
                doneAt: '2026-11-15T12:00:00Z',
                version: item.version + 1,
              )
            else
              item,
        ];
      });

      expect(applied, isTrue);
      await TodoService.waitForAlarmSync();

      expect(syncCalls, hasLength(1));
      expect(syncCalls.single.single.done, isTrue);

      // Verify CONTRATO-SYNC.md §7.3: remote done NEVER creates nextOccurrence on receiver.
      final allItems = await todos.load(userId);
      expect(allItems, hasLength(1));
      expect(allItems.single.id, recTask.id);
      expect(allItems.single.done, isTrue);
    });

    test(
        'local edit reschedule, snooze, and delete trigger alarm synchronization',
        () async {
      final syncCalls = <List<TodoItem>>[];
      TodoService.alarmSynchronizer = (items) async {
        syncCalls.add(items);
        return TodoAlarmStatus.ready;
      };

      final task = await todos.add(
        userId: userId,
        text: 'Reunião de equipe',
        due: '2026-11-16 09:00',
        dueDate: '2026-11-16',
        dueTime: '09:00',
      );
      await TodoService.waitForAlarmSync();
      syncCalls.clear();

      // Local edit / reschedule (T05)
      await todos.edit(
        userId: userId,
        id: task.id,
        text: 'Reunião de equipe adiada',
        due: '2026-11-16 15:00',
        dueDate: '2026-11-16',
        dueTime: '15:00',
      );
      await TodoService.waitForAlarmSync();
      expect(syncCalls, hasLength(1));
      expect(syncCalls.last.single.dueTime, '15:00');
      syncCalls.clear();

      // Local snooze
      await todos.snooze(
        userId: userId,
        id: task.id,
        now: DateTime.utc(2026, 11, 15, 12),
      );
      await TodoService.waitForAlarmSync();
      expect(syncCalls, hasLength(1));
      expect(syncCalls.last.single.snoozedUntil, isNotNull);
      syncCalls.clear();

      // Local remove (tombstone)
      await todos.remove(userId: userId, id: task.id);
      await TodoService.waitForAlarmSync();
      expect(syncCalls, hasLength(1));
      expect(syncCalls.last.single.isTombstoned, isTrue);
    });
  });

  group('widget snapshot (F15-05)', () {
    final original = TodoService.widgetSnapshotSynchronizer;

    tearDown(() => TodoService.widgetSnapshotSynchronizer = original);

    test('a save completes while the widget push never returns', () async {
      final never = Completer<void>();
      TodoService.widgetSnapshotSynchronizer = (_) => never.future;

      final item = await todos
          .add(userId: userId, text: 'Ligar para Rui')
          .timeout(const Duration(seconds: 5));
      await todos
          .setDone(userId: userId, id: item.id, done: true)
          .timeout(const Duration(seconds: 5));

      expect((await todos.load(userId)).single.done, isTrue);
    });

    test('each write pushes the list it saved, in write order', () async {
      final seen = <List<TodoItem>>[];
      TodoService.widgetSnapshotSynchronizer = (items) async => seen.add(items);
      // The first read of a new store writes an empty list: one push, not ours.
      await todos.load(userId);
      seen.clear();

      final first = await todos.add(userId: userId, text: 'Tarefa A');
      await todos.setDone(userId: userId, id: first.id, done: true);
      await todos.add(userId: userId, text: 'Tarefa B');

      expect(seen, hasLength(3));
      expect(seen.last.map((item) => item.text), ['Tarefa A', 'Tarefa B']);
      expect(seen.last.firstWhere((item) => item.id == first.id).done, isTrue);
    });

    test('a failing push does not fail the save', () async {
      TodoService.widgetSnapshotSynchronizer =
          (_) async => throw StateError('widget down');

      await todos.add(userId: userId, text: 'Ligar');

      expect(await todos.load(userId), hasLength(1));
    });

    test('startup pushes the stored list before any write', () async {
      await todos.add(userId: userId, text: 'Já salva');
      final seen = <List<TodoItem>>[];
      TodoService.widgetSnapshotSynchronizer = (items) async => seen.add(items);

      await todos.refreshWidgetSnapshot(userId);

      expect(seen.single.single.text, 'Já salva');
    });
  });

  test('report edits mark linked Todo copies as stale', () async {
    final item = await todos.addFromReport(
      userId: userId,
      sessionId: 'pdf_1',
      item: reportItem(),
    );

    await todos.markReportItemStale(
      userId: userId,
      sessionId: 'pdf_1',
      itemId: 'item_1',
    );

    final loaded = (await todos.load(userId)).single;
    expect(loaded.id, item.id);
    expect(loaded.sourceStale, isTrue);
  });

  test('search ignores accents and case; open items sort before done ones',
      () async {
    final a = await todos.add(
      userId: userId,
      text: 'Revisar orçamento',
      now: DateTime(2026, 11, 1),
    );
    await todos.add(
      userId: userId,
      text: 'Comprar café',
      now: DateTime(2026, 11, 2),
    );
    await todos.setDone(userId: userId, id: a.id, done: true);

    final all = await todos.load(userId);
    expect(sortTodos(all).map((t) => t.text),
        ['Comprar café', 'Revisar orçamento']);
    expect(searchTodos(all, 'ORCAMENTO').map((t) => t.text),
        ['Revisar orçamento']);
    expect(searchTodos(all, '  '), hasLength(2));
    expect(searchTodos(all, 'nada'), isEmpty);
  });

  test(
      'plannedDay persists on add and edit without changing dueDate or hasAlarmTime',
      () async {
    final added = await todos.add(
      userId: userId,
      text: 'Planejar semana',
      dueDate: '2026-11-20',
      plannedDay: '2026-11-18',
    );
    expect(added.plannedDay, '2026-11-18');
    expect(added.dueDate, '2026-11-20');
    expect(added.hasAlarmTime, isFalse);

    await todos.edit(
      userId: userId,
      id: added.id,
      text: 'Planejar semana',
      due: '2026-11-20',
      plannedDay: '2026-11-19',
    );
    var loaded = (await todos.load(userId)).single;
    expect(loaded.plannedDay, '2026-11-19');
    expect(loaded.dueDate, '2026-11-20');
    expect(loaded.hasAlarmTime, isFalse);

    await todos.edit(
      userId: userId,
      id: added.id,
      text: 'Planejar semana',
      due: '2026-11-20',
      clearPlannedDay: true,
    );
    loaded = (await todos.load(userId)).single;
    expect(loaded.plannedDay, isNull);
    expect(loaded.dueDate, '2026-11-20');
    expect(loaded.hasAlarmTime, isFalse);
  });

  test('the planned day survives a reload and leaves the version alone',
      () async {
    final item = await todos.add(
      userId: userId,
      text: 'Revisar pauta',
      dueDate: '2026-11-20',
    );

    await todos.setPlannedDay(userId: userId, id: item.id, day: '2026-11-18');
    final planned = (await TodoService().load(userId)).single;
    expect(planned.plannedDay, '2026-11-18');
    expect(planned.dueDate, '2026-11-20');
    expect(planned.version, item.version);

    await todos.setPlannedDay(userId: userId, id: item.id, day: null);
    expect((await TodoService().load(userId)).single.plannedDay, isNull);
    await expectLater(
      todos.setPlannedDay(userId: userId, id: item.id, day: '2026-02-31'),
      throwsArgumentError,
    );
  });

  test('separating one occurrence keeps the series going from its next date',
      () async {
    final item = await todos.add(
      userId: userId,
      text: 'Enviar a proposta',
      dueDate: '2026-11-13',
      dueTime: '09:00',
      priority: TodoPriority.high,
      recurrence: TodoRecurrence.weekly([DateTime.friday]),
    );
    final now = DateTime.utc(2026, 11, 12, 15);

    await todos.separateOccurrence(userId: userId, id: item.id, now: now);
    // A retry must not create a second successor.
    await todos.separateOccurrence(userId: userId, id: item.id, now: now);
    await todos.edit(
      userId: userId,
      id: item.id,
      text: 'Enviar a proposta revisada',
      due: '2026-11-14 10:00',
    );

    var all = await todos.load(userId);
    expect(all, hasLength(2));
    final single = all.firstWhere((todo) => todo.id == item.id);
    final next = all.firstWhere((todo) => todo.id != item.id);
    expect(single.text, 'Enviar a proposta revisada');
    expect(single.recurrence, isNull);
    expect(single.seriesId, isNull);
    expect(next.text, 'Enviar a proposta');
    expect(next.due, '2026-11-20 09:00');
    expect(next.priority, TodoPriority.high);
    expect(next.recurrence?.frequency, TodoRepeatFrequency.weekly);

    // The separated task is still open; the series must advance anyway.
    await todos.setDone(
      userId: userId,
      id: next.id,
      done: true,
      now: DateTime.utc(2026, 11, 20, 15),
    );
    all = await todos.load(userId);
    expect(all, hasLength(3));
    expect(all.any((todo) => todo.due == '2026-11-27 09:00'), isTrue);

    // Finishing the separated task creates nothing.
    await todos.setDone(userId: userId, id: item.id, done: true, now: now);
    expect(await todos.load(userId), hasLength(3));
  });
}
