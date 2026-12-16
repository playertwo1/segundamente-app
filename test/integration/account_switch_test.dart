import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/ui/settings/view_models/debug_settings_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/workspace_test_paths.dart';

const _cardId = '2026/11/26.md#ts_1';
const _card = CardData(
  factId: _cardId,
  timestamp: 1,
  status: 'completed',
  tags: [],
  uiConfigs: [],
  fact: 'Passeio da ana',
);

void main() {
  late Directory root;
  late PathProviderPlatform previousPaths;
  MemexRouter router() => MemexRouter();
  final executor = LocalTaskExecutor.instance;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppFlavor.init('global');
    root = await Directory.systemTemp.createTemp('account-switch');
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = WorkspaceTestPaths(root.path);
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('ana');
    await router().ensureInitialized();
  });

  tearDown(() async {
    await router().changeLocalUser(null);
    await LocalAssetServer.stopServer();
    PathProviderPlatform.instance = previousPaths;
    await _deleteWhenReleased(root);
  });

  /// Queues a task for ana that blocks until the returned completer fires, then
  /// writes a card, a database row and asks the router for the timeline.
  Future<({String taskId, Completer<void> release, int Function() runs})>
      startBlockedTask() async {
    final started = Completer<void>();
    final release = Completer<void>();
    var runs = 0;
    executor.registerHandler('test_account_write', (owner, _, __) async {
      runs++;
      if (!started.isCompleted) started.complete();
      await release.future;
      (await router().fetchTimelineCards()).valueOrThrow;
      await FileSystemService.instance.safeWriteCardFile(
        owner,
        _cardId,
        _card.copyWith(fact: 'Terminado antes de sair'),
      );
      final db = AppDatabase.instance;
      await db.into(db.kvStore).insertOnConflictUpdate(
            KvStoreCompanion.insert(
              key: 'written-by-$owner',
              value: const Value('conteudo da ana'),
            ),
          );
    });
    final taskId = await executor.enqueueTask(
      userId: 'ana',
      taskType: 'test_account_write',
      payload: {},
      priority: 100,
    );
    await started.future.timeout(const Duration(seconds: 10));
    return (taskId: taskId, release: release, runs: () => runs);
  }

  Future<List<String?>> visibleText() async =>
      (await router().fetchTimelineCards())
          .valueOrThrow
          .where((card) => card.id == _cardId)
          .map((card) => card.rawText)
          .toList();

  Future<bool> hasAnaRow() async {
    final db = AppDatabase.instance;
    return await (db.select(db.kvStore)
              ..where((row) => row.key.equals('written-by-ana')))
            .getSingleOrNull() !=
        null;
  }

  Future<Task?> taskRow(String id) {
    final db = AppDatabase.instance;
    return (db.select(db.tasks)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  test('signing out lets the running task finish in its own account', () async {
    await FileSystemService.instance.safeWriteCardFile('ana', _cardId, _card);
    final settings = DebugSettingsViewModel(
      dataController: MemexRouterDebugSettingsDataController(router()),
    );
    addTearDown(settings.dispose);
    final task = await startBlockedTask();

    final leaving = settings.clearToken();
    try {
      await Future.doWhile(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        return executor.isRunning;
      }).timeout(const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(await UserStorage.getUserId(), 'ana');
      expect(AppDatabase.isInitialized, isTrue);
    } finally {
      task.release.complete();
    }
    await leaving.timeout(const Duration(seconds: 10));
    expect(await UserStorage.getUserId(), isNull);
    expect(AppDatabase.isInitialized, isFalse);

    await UserStorage.saveUser('bia');
    expect(await visibleText(), isEmpty);
    expect(await hasAnaRow(), isFalse);
    expect(await taskRow(task.taskId), isNull);

    await router().changeLocalUser('ana');
    expect(await visibleText(), ['Terminado antes de sair']);
    expect(await hasAnaRow(), isTrue);
    expect((await taskRow(task.taskId))?.status, 'completed');
    expect(task.runs(), 1);
  });

  test('a task that does not finish in time keeps the account signed in',
      () async {
    final task = await startBlockedTask();

    await expectLater(
      router().changeLocalUser(
        'bia',
        taskTimeout: const Duration(milliseconds: 100),
      ),
      throwsA(
        isA<ActiveTasksTimeoutException>()
            .having(
              (e) => e.timeout,
              'timeout',
              const Duration(milliseconds: 100),
            )
            .having(
              (e) => e.activeTaskCount,
              'activeTaskCount',
              greaterThanOrEqualTo(1),
            ),
      ),
    );

    expect(await UserStorage.getUserId(), 'ana');
    expect(AppDatabase.isInitialized, isTrue);
    expect(executor.isRunning, isTrue);
    expect(await visibleText(), isEmpty);

    task.release.complete();
    await router().changeLocalUser('bia');
    expect(await UserStorage.getUserId(), 'bia');
    expect(await visibleText(), isEmpty);
    expect(await hasAnaRow(), isFalse);
  });

  group('deleting an account', () {
    test('keeps other accounts and other files of a shared folder', () async {
      final shared = await Directory('${root.path}/escolhida').create();
      final ownFile = File('${shared.path}/ferias.txt');
      await ownFile.writeAsString('arquivo do dono');
      await UserStorage.setWorkspaceStorageToCustom('ana', shared.path);
      await UserStorage.setWorkspaceStorageToCustom('bia', shared.path);
      await router().changeLocalUser('bia');
      await router().ensureInitialized();
      await FileSystemService.instance
          .safeWriteCardFile('bia', _cardId, _card.copyWith(fact: 'Da bia'));
      await router().changeLocalUser('ana');
      await router().ensureInitialized();
      await FileSystemService.instance.safeWriteCardFile('ana', _cardId, _card);
      final task = await startBlockedTask();

      final widgetSync = TodoService.widgetSnapshotSynchronizer;
      final alarmSync = TodoService.alarmSynchronizer;
      addTearDown(() {
        TodoService.widgetSnapshotSynchronizer = widgetSync;
        TodoService.alarmSynchronizer = alarmSync;
      });
      final cleared = <String>[];
      TodoService.widgetSnapshotSynchronizer = (items) async {
        if (items.isEmpty) cleared.add('widget');
      };
      TodoService.alarmSynchronizer = (items) async {
        if (items.isEmpty) cleared.add('alarms');
        return TodoAlarmStatus.unsupported;
      };
      final deleting = router().deleteLocalAccount('ana');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(await UserStorage.getUserId(), 'ana');
      task.release.complete();
      await deleting;
      expect(cleared, ['alarms', 'widget']);

      expect(await UserStorage.getUserId(), isNull);
      expect(AppDatabase.isInitialized, isFalse);
      expect(
          await Directory('${shared.path}/workspace/_ana').exists(), isFalse);
      expect(
        await File('${root.path}/memex_local_ana.sqlite').exists(),
        isFalse,
      );
      expect(await ownFile.readAsString(), 'arquivo do dono');

      await UserStorage.saveUser('bia');
      expect(await visibleText(), ['Da bia']);
    });

    test('deletes nothing while a task is still running', () async {
      await FileSystemService.instance.safeWriteCardFile('ana', _cardId, _card);
      final task = await startBlockedTask();

      await expectLater(
        router().deleteLocalAccount(
          'ana',
          taskTimeout: const Duration(milliseconds: 100),
        ),
        throwsA(
          isA<ActiveTasksTimeoutException>()
              .having(
                (e) => e.timeout,
                'timeout',
                const Duration(milliseconds: 100),
              )
              .having(
                (e) => e.activeTaskCount,
                'activeTaskCount',
                greaterThanOrEqualTo(1),
              ),
        ),
      );

      expect(await UserStorage.getUserId(), 'ana');
      expect(await visibleText(), ['Passeio da ana']);
      task.release.complete();
    });

    test('refuses an account that is not the active one', () async {
      await FileSystemService.instance.safeWriteCardFile('ana', _cardId, _card);

      await expectLater(router().deleteLocalAccount('bia'), throwsStateError);

      expect(await UserStorage.getUserId(), 'ana');
      expect(await visibleText(), ['Passeio da ana']);
    });
  });

  test('two account changes in a row run in order', () async {
    final first = router().changeLocalUser('bia');
    final second = router().changeLocalUser('caio');
    await Future.wait([first, second]);

    await router().ensureInitialized();
    expect(await UserStorage.getUserId(), 'caio');
    expect(executor.currentUserId, 'caio');
  });
}

/// Windows keeps the SQLite files locked for a moment after the background
/// isolate closes them. A connection that is never closed still fails here.
Future<void> _deleteWhenReleased(Directory root) async {
  for (var attempt = 0;; attempt++) {
    try {
      await root.delete(recursive: true);
      return;
    } on FileSystemException {
      if (attempt == 50) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}
