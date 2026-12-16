import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/agent_background_coordinator.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_operation_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/global_event_bus.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/user_notification_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/system_event.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/workspace_test_paths.dart';

const _cardId = '2026/11/26.md#ts_1';

CardData _sampleCard(String text) => CardData(
      factId: _cardId,
      timestamp: 1,
      status: 'completed',
      tags: const [],
      uiConfigs: const [],
      fact: text,
    );

TimelineCardModel _sampleTimelineCard(String text) => TimelineCardModel(
      id: _cardId,
      html: '<p>$text</p>',
      timestamp: DateTime.fromMillisecondsSinceEpoch(1000),
      tags: const [],
      status: 'completed',
      rawText: text,
      uiConfigs: const [],
    );

void main() {
  late Directory root;
  late PathProviderPlatform previousPaths;
  MemexRouter router() => MemexRouter();
  final executor = LocalTaskExecutor.instance;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppFlavor.init('global');
    root = await Directory.systemTemp.createTemp('backup-restore-router');
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = WorkspaceTestPaths(root.path);
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await EventBusService.instance.connect();
    await UserStorage.saveUser('ana');
    await router().ensureInitialized();
  });

  tearDown(() async {
    final journalDir = Directory(p.join(root.path, '.restore_journal'));
    if (await journalDir.exists()) {
      await journalDir.delete(recursive: true);
    }
    await router().changeLocalUser(null);
    await EventBusService.instance.disconnect();
    await LocalAssetServer.stopServer();
    PathProviderPlatform.instance = previousPaths;
    await _deleteWhenReleased(root);
  });

  Future<void> expectAttachmentEventOnMutation(
    Future<void> Function() mutate,
  ) async {
    final received = Completer<void>();
    void handler(EventBusMessage _) {
      if (!received.isCompleted) received.complete();
    }

    EventBusService.instance.addHandler(
      EventBusMessageType.attachmentsChanged,
      handler,
    );
    try {
      await mutate();
      await received.future.timeout(const Duration(seconds: 5));
    } finally {
      EventBusService.instance.removeHandler(
        EventBusMessageType.attachmentsChanged,
        handler,
      );
    }
  }

  Future<String> captureBridgedPkmEventUserId(String userId) async {
    final capturedUserId = Completer<String>();
    final subscriptionId =
        'test_pkm_bridge_${DateTime.now().microsecondsSinceEpoch}';
    GlobalEventBus.instance.subscribeSync<DataChangeRecord>(
      eventType: SystemEventTypes.dataChanged,
      subscription: EventSyncSubscription<DataChangeRecord>(
        subscriptionId: subscriptionId,
        handler: (eventUserId, event) async {
          if (event.payload.ns == DataChangeNs.pkmFile &&
              !capturedUserId.isCompleted) {
            capturedUserId.complete(eventUserId);
          }
        },
      ),
    );
    try {
      final pkmFile = File(
        p.join(FileSystemService.instance.getPkmPath(userId), 'note.md'),
      );
      await pkmFile.create(recursive: true);
      await pkmFile.writeAsString('restored note');

      final callback = FileOperationService.instance.onFileChanged;
      expect(callback, isNotNull);
      callback!(pkmFile.path, 'modified');

      return await capturedUserId.future.timeout(const Duration(seconds: 5));
    } finally {
      GlobalEventBus.instance.unsubscribeSync(
        eventType: SystemEventTypes.dataChanged,
        subscriptionId: subscriptionId,
      );
    }
  }

  test(
    'same-user restore resets router state, re-runs _initCore on reload, rebinds table watchers, and clears caches',
    () async {
      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('from backup'),
      );
      final backupPath = await BackupService.createBackup(
        outputDirectory: p.join(root.path, 'Exported'),
      );

      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('mutated after backup'),
      );
      HydratedCardCache.instance.put(
        'ana',
        _cardId,
        'stale-hash',
        _sampleTimelineCard('stale cached card'),
      );
      expect(HydratedCardCache.instance.length, 1);

      expect(
        await router().restoreBackup(backupPath, createSafetySnapshot: false),
        isTrue,
      );

      // Shared teardown must clear caches and reset SearchService immediately.
      expect(HydratedCardCache.instance.length, 0);
      expect(FileOperationService.instance.onFileChanged, isNull);
      expect(executor.isRunning, isFalse);

      // Reloading the same user must not short-circuit in _ensureInitialized().
      await router().ensureInitialized();
      expect(await UserStorage.getUserId(), 'ana');
      expect(AppDatabase.isInitialized, isTrue);
      expect(executor.isRunning, isTrue);
      expect(executor.currentUserId, 'ana');

      // Mutating watched tables must emit AttachmentsChangedMessage via
      // CardAttachmentService and UserNotificationService.
      await expectAttachmentEventOnMutation(() async {
        final id = await UserNotificationService.instance.upsert(
          userId: 'ana',
          notificationType: 'card_detail_update',
          subjectKey: _cardId,
          payload: const {'summary': 'live after restore'},
        );
        expect(id, isNotEmpty);
      });

      await expectAttachmentEventOnMutation(() async {
        final db = AppDatabase.instance;
        await db.into(db.systemActions).insert(
              SystemActionsCompanion.insert(
                id: 'sys-action-1',
                actionType: 'reminder',
                status: 'pending',
                factId: const Value(_cardId),
              ),
            );
      });

      await expectAttachmentEventOnMutation(() async {
        final db = AppDatabase.instance;
        await db.into(db.clarificationRequests).insert(
              ClarificationRequestsCompanion.insert(
                id: 'clarification-1',
                question: 'Confirm restored event?',
                responseType: 'confirm',
                status: 'pending',
                factId: const Value(_cardId),
              ),
            );
      });

      expect(await captureBridgedPkmEventUserId('ana'), 'ana');
    },
  );

  test(
    'restoreStoredBackup routes through the shared workspace reset and rebinds watchers on reload',
    () async {
      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('stored snapshot card'),
      );
      final backupPath = await BackupService.createBackup(
        outputDirectory: p.join(root.path, 'StoredSnapshots'),
      );
      final snapshot = BackupSnapshot(
        id: 'snapshot-1',
        name: p.basename(backupPath),
        createdAt: DateTime(2026, 5, 15),
        sizeBytes: await File(backupPath).length(),
        filePath: backupPath,
      );

      HydratedCardCache.instance.put(
        'ana',
        _cardId,
        'stored-stale-hash',
        _sampleTimelineCard('stale before stored restore'),
      );

      expect(
        await router().restoreStoredBackup(
          snapshot,
          createSafetySnapshot: false,
        ),
        isTrue,
      );
      expect(HydratedCardCache.instance.length, 0);
      expect(FileOperationService.instance.onFileChanged, isNull);

      await router().ensureInitialized();
      expect(await UserStorage.getUserId(), 'ana');
      expect(executor.isRunning, isTrue);

      await expectAttachmentEventOnMutation(() async {
        final id = await UserNotificationService.instance.upsert(
          userId: 'ana',
          notificationType: 'card_detail_update',
          subjectKey: _cardId,
          payload: const {'summary': 'live after stored restore'},
        );
        expect(id, isNotEmpty);
      });
    },
  );

  test(
    'cross-user restore clears previous user cache and rebinds watchers and search for the restored user',
    () async {
      await router().changeLocalUser('bia');
      await router().ensureInitialized();
      await FileSystemService.instance.safeWriteCardFile(
        'bia',
        _cardId,
        _sampleCard('bia backup card'),
      );
      final biaBackupPath = await BackupService.createBackup(
        outputDirectory: p.join(root.path, 'ExportedBia'),
      );

      await router().changeLocalUser('ana');
      await router().ensureInitialized();
      HydratedCardCache.instance.put(
        'ana',
        _cardId,
        'ana-hash',
        _sampleTimelineCard('ana cached card'),
      );
      expect(HydratedCardCache.instance.length, 1);

      expect(
        await router().restoreBackup(
          biaBackupPath,
          createSafetySnapshot: false,
        ),
        isTrue,
      );
      expect(HydratedCardCache.instance.length, 0);

      await router().ensureInitialized();
      expect(await UserStorage.getUserId(), 'bia');
      expect(executor.currentUserId, 'bia');
      expect(
          HydratedCardCache.instance.get('ana', _cardId, 'ana-hash'), isNull);

      await expectAttachmentEventOnMutation(() async {
        final id = await UserNotificationService.instance.upsert(
          userId: 'bia',
          notificationType: 'card_detail_update',
          subjectKey: _cardId,
          payload: const {'summary': 'bia live notification'},
        );
        expect(id, isNotEmpty);
      });

      expect(await captureBridgedPkmEventUserId('bia'), 'bia');
    },
  );

  test(
    'failed restore with successful rollback re-initializes active workspace and restores watchers',
    () async {
      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('original backup'),
      );
      final backupPath = await BackupService.createBackup(
        outputDirectory: p.join(root.path, 'ExportedRollback'),
      );
      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('current unsaved state'),
      );
      HydratedCardCache.instance.put(
        'ana',
        _cardId,
        'pre-failure-hash',
        _sampleTimelineCard('cached before failure'),
      );

      await expectLater(
        router().restoreBackup(
          backupPath,
          createSafetySnapshot: false,
          onProgress: (stage) {
            if (stage == BackupProgressStage.rebuildingCache) {
              throw StateError('simulated late failure');
            }
          },
        ),
        throwsStateError,
      );

      expect(await BackupService.hasPendingRestore(), isFalse);
      expect(await UserStorage.getUserId(), 'ana');
      expect(AppDatabase.isInitialized, isTrue);
      expect(executor.isRunning, isTrue);
      expect(HydratedCardCache.instance.length, 0);

      await expectAttachmentEventOnMutation(() async {
        final id = await UserNotificationService.instance.upsert(
          userId: 'ana',
          notificationType: 'card_detail_update',
          subjectKey: _cardId,
          payload: const {'summary': 'live after rollback'},
        );
        expect(id, isNotEmpty);
      });

      expect(await captureBridgedPkmEventUserId('ana'), 'ana');
    },
  );

  test(
    'failed restore with failed rollback keeps AppDatabase uninitialized and background services stopped',
    () async {
      await FileSystemService.instance.safeWriteCardFile(
        'ana',
        _cardId,
        _sampleCard('original backup'),
      );
      final backupPath = await BackupService.createBackup(
        outputDirectory: p.join(root.path, 'ExportedFailedUndo'),
      );

      await expectLater(
        router().restoreBackup(
          backupPath,
          createSafetySnapshot: false,
          onProgress: (stage) {
            if (stage == BackupProgressStage.rebuildingCache) {
              File(p.join(root.path, '.restore_journal', 'plan.json'))
                  .writeAsStringSync('{corrupted-plan');
              throw StateError('simulated late failure');
            }
          },
        ),
        throwsStateError,
      );

      expect(await BackupService.hasPendingRestore(), isTrue);
      expect(AppDatabase.isInitialized, isFalse);
      expect(executor.isRunning, isFalse);
      expect(AgentBackgroundCoordinator.instance.isStarted, isFalse);

      final notificationId = await UserNotificationService.instance.upsert(
        userId: 'ana',
        notificationType: 'card_detail_update',
        subjectKey: _cardId,
        payload: const {'summary': 'must not throw on closed db'},
      );
      expect(notificationId, isEmpty);
    },
  );
}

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
