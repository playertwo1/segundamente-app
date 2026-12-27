import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/memex_cloud_service.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/image_preview_cache_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/restore_journal.dart';
import 'package:memex/data/services/user_notification_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late PathProviderPlatform originalPathProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('backup-service-user');

    tempDir = await Directory.systemTemp.createTemp('memex_backup_service_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = FakePathProviderPlatform(tempDir.path);
    _mockPathProviderChannel(tempDir.path);
    await FileSystemService.init(tempDir.path);

    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    await workspace.create(recursive: true);
    await File(p.join(workspace.path, 'Cards', 'card.md'))
        .create(recursive: true);
    await File(p.join(workspace.path, 'Cards', 'card.md'))
        .writeAsString('hello backup');
  });

  tearDown(() async {
    _clearPathProviderChannelMock();
    _clearBackupStorageChannelMock();
    PathProviderPlatform.instance = originalPathProvider;
    // On Windows SQLite can hold the database file for a moment after close.
    for (var attempt = 0;; attempt++) {
      try {
        await tempDir.delete(recursive: true);
        break;
      } on PathNotFoundException {
        // Some restore paths can remove the fake temp root before tearDown runs.
        break;
      } on PathAccessException {
        if (attempt >= 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  test('createBackup leaves out half-written temporary files', () async {
    final cards = p.join(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
      'Cards',
    );
    for (final name in ['a.yaml.tmp', 'todo.json.tmp-123', 'tmp.md']) {
      await File(p.join(cards, name)).writeAsString('x');
    }

    final backupPath = await BackupService.createBackup(
      outputDirectory: p.join(tempDir.path, 'Backups'),
    );

    final names = ZipDecoder()
        .decodeBytes(await File(backupPath).readAsBytes())
        .files
        .map((file) => file.name);
    expect(names, contains('workspace/Cards/tmp.md'));
    expect(names.where((name) => name.contains('.tmp')), isEmpty);
  });

  test('createBackup writes manifest and workspace content', () async {
    final outputDir = Directory(p.join(tempDir.path, 'Backups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: outputDir.path,
    );

    final archive = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );

    expect(
      archive.files.map((file) => file.name),
      containsAll([
        'manifest.json',
        'settings.json',
        'workspace/Cards/card.md',
      ]),
    );

    final manifest = archive.files.firstWhere(
      (file) => file.name == 'manifest.json',
    );
    final manifestJson = jsonDecode(utf8.decode(manifest.content));

    expect(manifestJson['formatVersion'], 1);
    expect(manifestJson['entries'], isNotEmpty);
  });

  test(
    'createBackup excludes device-local notification prompt state',
    () async {
      await UserStorage.setMemexAgentNotificationPermissionPrompted();
      final outputDir = Directory(p.join(tempDir.path, 'Backups'));
      final backupPath = await BackupService.createBackup(
        outputDirectory: outputDir.path,
      );

      final archive = ZipDecoder().decodeBytes(
        await File(backupPath).readAsBytes(),
      );
      final settingsFile = archive.files.firstWhere(
        (file) => file.name == 'settings.json',
      );
      final settings = (jsonDecode(utf8.decode(settingsFile.content)) as Map)
          .cast<String, dynamic>();

      expect(settings['language'], 'en');
      expect(
        settings,
        isNot(
          contains(
            'memex_agent_notification_permission_prompted_backup-service-user',
          ),
        ),
      );
    },
  );

  test('createBackup still compresses small text files', () async {
    final outputDir = Directory(p.join(tempDir.path, 'Backups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: outputDir.path,
    );

    final archive = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );
    final archivedCard = archive.files.firstWhere(
      (file) => file.name == 'workspace/Cards/card.md',
    );

    expect(archivedCard.compression, CompressionType.deflate);
    expect(utf8.decode(archivedCard.content), 'hello backup');
  });

  test('createBackup stores compressed media without recompressing', () async {
    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final mediaFile = File(p.join(workspace.path, 'Assets', 'clip.mp4'));
    await mediaFile.create(recursive: true);
    await mediaFile.writeAsBytes(List<int>.generate(1024, (index) => index));

    final outputDir = Directory(p.join(tempDir.path, 'Backups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: outputDir.path,
    );

    final archive = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );
    final archivedMedia = archive.files.firstWhere(
      (file) => file.name == 'workspace/Assets/clip.mp4',
    );

    expect(archivedMedia.compression, CompressionType.none);
    expect(archivedMedia.content, await mediaFile.readAsBytes());
  });

  test('createBackup stores large files without recompressing', () async {
    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final largeFile = File(p.join(workspace.path, 'Cards', 'large.bin'));
    const largeFileSize = 16 * 1024 * 1024 + 1;
    await _writeDeterministicBinaryFile(
      largeFile,
      sizeBytes: largeFileSize,
      seed: 99,
    );

    final outputDir = Directory(p.join(tempDir.path, 'Backups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: outputDir.path,
    );

    final archive = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );
    final archivedLargeFile = archive.files.firstWhere(
      (file) => file.name == 'workspace/Cards/large.bin',
    );
    final manifest = archive.files.firstWhere(
      (file) => file.name == 'manifest.json',
    );
    final manifestJson = jsonDecode(utf8.decode(manifest.content));
    final entries = (manifestJson['entries'] as List).whereType<Map>().map(
          (entry) => entry.cast<String, dynamic>(),
        );
    final largeEntry = entries.firstWhere(
      (entry) => entry['path'] == 'workspace/Cards/large.bin',
    );

    expect(archivedLargeFile.compression, CompressionType.none);
    expect(archivedLargeFile.size, largeFileSize);
    expect(largeEntry['size'], largeFileSize);
    expect(largeEntry['sha256'], await _sha256File(largeFile));
  });

  test(
    'restore rejects a backup with a mismatched manifest checksum',
    () async {
      final outputDir = Directory(p.join(tempDir.path, 'Backups'));
      final backupPath = await BackupService.createBackup(
        outputDirectory: outputDir.path,
      );
      final archive = ZipDecoder().decodeBytes(
        await File(backupPath).readAsBytes(),
      );
      final corrupted = Archive();

      for (final file in archive.files) {
        if (!file.isFile) continue;
        final bytes = file.name == 'workspace/Cards/card.md'
            ? utf8.encode('tampered workspace note')
            : List<int>.from(file.content);
        corrupted.addFile(ArchiveFile(file.name, bytes.length, bytes));
      }

      final corruptedPath = p.join(outputDir.path, 'tampered.memex');
      await File(corruptedPath).writeAsBytes(ZipEncoder().encode(corrupted));

      await expectLater(
        BackupService.restoreBackup(corruptedPath),
        throwsA(
          isA<Exception>().having(
            (error) => error.toString(),
            'message',
            contains('Backup checksum mismatch'),
          ),
        ),
      );
    },
  );

  test(
    'automatic backup skips a second run within twenty-four hours',
    () async {
      await UserStorage.setAutoBackupEnabled('backup-service-user', true);

      final first = await BackupService.maybeCreateAutoBackup(
        trigger: 'test-first',
      );
      final second = await BackupService.maybeCreateAutoBackup(
        trigger: 'test-second',
      );

      expect(first, isNotNull);
      expect(second, isNull);
    },
  );

  test(
    'automatic backup short-circuits before workspace scan within 24 hours unless forced',
    () async {
      await UserStorage.setAutoBackupEnabled('backup-service-user', true);
      await UserStorage.setLastAutoBackupMetadata(
        'backup-service-user',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        fingerprint: 'stale-fingerprint',
      );

      BackupService.debugSourceStatsScanCount = 0;
      addTearDown(() => BackupService.debugSourceStatsScanCount = 0);

      final skipped = await BackupService.maybeCreateAutoBackup(
        trigger: 'test-short-circuit',
      );
      expect(skipped, isNull);
      expect(BackupService.debugSourceStatsScanCount, 0);

      final forced = await BackupService.maybeCreateAutoBackup(
        trigger: 'test-forced',
        force: true,
      );
      expect(forced, isNotNull);
      expect(BackupService.debugSourceStatsScanCount, 1);
    },
  );

  test(
    'estimateBackupSize and source fingerprint report consistent totals across nested and SQLite files',
    () async {
      final workspacePath =
          FileSystemService.instance.getWorkspacePath('backup-service-user');
      final nestedFile = File(p.join(workspacePath, 'PKM', 'sub', 'note.md'));
      await nestedFile.create(recursive: true);
      await nestedFile.writeAsString('nested markdown note');

      final dbFile = File(
        p.join(tempDir.path, 'memex_local_backup-service-user.sqlite'),
      );
      await dbFile.writeAsBytes(List<int>.filled(256, 7));

      final cardFile = File(p.join(workspacePath, 'Cards', 'card.md'));
      final expectedFiles = [cardFile, nestedFile, dbFile];
      var expectedSize = 0;
      var expectedLatestModifiedMs = 0;
      for (final file in expectedFiles) {
        final stat = await file.stat();
        expectedSize += stat.size;
        final modifiedMs = stat.modified.millisecondsSinceEpoch;
        if (modifiedMs > expectedLatestModifiedMs) {
          expectedLatestModifiedMs = modifiedMs;
        }
      }

      final estimatedSize = await BackupService.estimateBackupSize();
      final fingerprint =
          await BackupService.calculateSourceFingerprintForTesting(
        'backup-service-user',
      );

      expect(estimatedSize, expectedSize);
      expect(
        fingerprint,
        '${expectedFiles.length}:$expectedSize:$expectedLatestModifiedMs',
      );
    },
  );

  test('automatic backup retention preference defaults and persists', () async {
    expect(
      await UserStorage.getAutoBackupRetentionDays('backup-service-user'),
      UserStorage.defaultAutoBackupRetentionDays,
    );

    await UserStorage.setAutoBackupRetentionDays('backup-service-user', 14);
    expect(
      await UserStorage.getAutoBackupRetentionDays('backup-service-user'),
      14,
    );

    await UserStorage.setAutoBackupRetentionDays('backup-service-user', null);
    expect(
      await UserStorage.getAutoBackupRetentionDays('backup-service-user'),
      isNull,
    );

    expect(
      () => UserStorage.setAutoBackupRetentionDays('backup-service-user', 0),
      throwsArgumentError,
    );

    expect(
      await UserStorage.getAutoBackupMaxBytes('backup-service-user'),
      UserStorage.defaultAutoBackupMaxBytes,
    );

    await UserStorage.setAutoBackupMaxBytes('backup-service-user', 1024);
    expect(
      await UserStorage.getAutoBackupMaxBytes('backup-service-user'),
      1024,
    );

    expect(
      () => UserStorage.setAutoBackupMaxBytes('backup-service-user', 0),
      throwsArgumentError,
    );
  });

  test(
    'automatic backup retention deletes only expired automatic snapshots',
    () async {
      final backupDir = await BackupService.resolveDefaultBackupDirectory();
      final now = DateTime(2026, 5, 15, 12);
      await UserStorage.setAutoBackupRetentionDays('backup-service-user', 7);

      final recent = await _writeStoredBackupFile(
        backupDir,
        'memex_auto_recent.memex',
        modified: now.subtract(const Duration(days: 6)),
      );
      final boundary = await _writeStoredBackupFile(
        backupDir,
        'memex_auto_boundary.memex',
        modified: now.subtract(const Duration(days: 7)),
      );
      final expired = await _writeStoredBackupFile(
        backupDir,
        'memex_auto_expired.memex',
        modified: now.subtract(const Duration(days: 8)),
      );
      final safety = await _writeStoredBackupFile(
        backupDir,
        'memex_safety_before_restore.memex',
        modified: now.subtract(const Duration(days: 60)),
      );

      final deleted = await BackupService.pruneAutoBackups(now: now);

      expect(deleted, 1);
      expect(await recent.exists(), isTrue);
      expect(await boundary.exists(), isTrue);
      expect(await expired.exists(), isFalse);
      expect(await safety.exists(), isTrue);
    },
  );

  test('automatic backup pruning always keeps the newest snapshot', () async {
    final backupDir = await BackupService.resolveDefaultBackupDirectory();
    final now = DateTime(2026, 5, 15, 12);
    await UserStorage.setAutoBackupRetentionDays('backup-service-user', 7);

    final oldest = await _writeStoredBackupFile(
      backupDir,
      'memex_auto_oldest.memex',
      modified: now.subtract(const Duration(days: 30)),
    );
    final newest = await _writeStoredBackupFile(
      backupDir,
      'memex_auto_newest.memex',
      modified: now.subtract(const Duration(days: 20)),
    );

    final deleted = await BackupService.pruneAutoBackups(now: now);

    expect(deleted, 1);
    expect(await newest.exists(), isTrue);
    expect(await oldest.exists(), isFalse);
  });

  test(
    'automatic backup retention still caps forever history by total size',
    () async {
      final backupDir = await BackupService.resolveDefaultBackupDirectory();
      final now = DateTime(2026, 5, 15, 12);
      await UserStorage.setAutoBackupRetentionDays('backup-service-user', null);
      await UserStorage.setAutoBackupMaxBytes('backup-service-user', 3);

      for (var i = 0; i < 5; i += 1) {
        await _writeStoredBackupFile(
          backupDir,
          'memex_auto_${i.toString().padLeft(2, '0')}.memex',
          modified: now.subtract(Duration(minutes: i)),
          sizeBytes: 1,
        );
      }

      final deleted = await BackupService.pruneAutoBackups(now: now);
      final remainingNames = await _storedBackupNames(backupDir);

      expect(deleted, 2);
      expect(remainingNames.length, 3);
      expect(remainingNames, contains('memex_auto_00.memex'));
      expect(remainingNames, contains('memex_auto_02.memex'));
      expect(remainingNames, isNot(contains('memex_auto_03.memex')));
      expect(remainingNames, isNot(contains('memex_auto_04.memex')));
    },
  );

  test('automatic backup skip still prunes expired snapshots', () async {
    await UserStorage.setAutoBackupEnabled('backup-service-user', true);
    await UserStorage.setAutoBackupRetentionDays('backup-service-user', 7);
    await UserStorage.setLastAutoBackupMetadata(
      'backup-service-user',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      fingerprint: 'previous',
    );

    final backupDir = await BackupService.resolveDefaultBackupDirectory();
    final keep = await _writeStoredBackupFile(
      backupDir,
      'memex_auto_recent_skip.memex',
      modified: DateTime.now().subtract(const Duration(days: 1)),
    );
    final expired = await _writeStoredBackupFile(
      backupDir,
      'memex_auto_expired_skip.memex',
      modified: DateTime.now().subtract(const Duration(days: 8)),
    );

    final snapshot = await BackupService.maybeCreateAutoBackup(
      trigger: 'skip-prune-test',
    );

    expect(snapshot, isNull);
    expect(await keep.exists(), isTrue);
    expect(await expired.exists(), isFalse);
  });

  test('deleteStoredBackup removes only the selected local snapshot', () async {
    final backupDir = await BackupService.resolveDefaultBackupDirectory();
    final target = File(
      p.join(backupDir.path, 'memex_auto_2026-05-15T10-00-00.memex'),
    );
    final keepAuto = File(
      p.join(backupDir.path, 'memex_auto_2026-05-16T10-00-00.memex'),
    );
    final keepSafety = File(
      p.join(
        backupDir.path,
        'memex_safety_before_restore_2026-05-16T11-00-00.memex',
      ),
    );
    final ignoredText = File(p.join(backupDir.path, 'notes.txt'));

    await target.writeAsBytes([1]);
    await keepAuto.writeAsBytes([2]);
    await keepSafety.writeAsBytes([3]);
    await ignoredText.writeAsString('not a backup');

    final snapshots = await BackupService.listStoredBackups();
    final targetSnapshot = snapshots.firstWhere(
      (snapshot) => snapshot.name == p.basename(target.path),
    );

    await BackupService.deleteStoredBackup(targetSnapshot);

    expect(await target.exists(), isFalse);
    expect(await keepAuto.exists(), isTrue);
    expect(await keepSafety.exists(), isTrue);
    expect(await ignoredText.exists(), isTrue);

    final remainingNames = (await BackupService.listStoredBackups())
        .map((snapshot) => snapshot.name)
        .toSet();
    expect(remainingNames, isNot(contains(p.basename(target.path))));
    expect(remainingNames, contains(p.basename(keepAuto.path)));
    expect(remainingNames, contains(p.basename(keepSafety.path)));
  });

  test('deleteStoredBackup delegates Android document deletion', () async {
    final deletedUris = <String>[];
    _mockBackupStorageChannel((call) async {
      if (call.method == 'deleteDocument') {
        deletedUris.add((call.arguments as Map)['documentUri'] as String);
      }
      return null;
    });

    await BackupService.deleteStoredBackup(
      BackupSnapshot(
        id: 'content://backups/auto',
        name: 'memex_auto_2026-05-16T10-00-00.memex',
        createdAt: DateTime(2026, 5, 16, 10),
        sizeBytes: 12,
        documentUri: 'content://backups/auto',
      ),
    );

    expect(deletedUris, ['content://backups/auto']);
  });

  test('restore leaves stored backup history files untouched', () async {
    final backupDir = await BackupService.resolveDefaultBackupDirectory();
    final historyAuto = File(
      p.join(backupDir.path, 'memex_auto_2026-05-15T10-00-00.memex'),
    );
    final historySafety = File(
      p.join(
        backupDir.path,
        'memex_safety_before_restore_2026-05-16T11-00-00.memex',
      ),
    );
    await historyAuto.writeAsBytes([1, 2, 3]);
    await historySafety.writeAsBytes([4, 5, 6]);

    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    try {
      await BackupService.restoreBackup(backupPath);
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(await historyAuto.exists(), isTrue);
    expect(await historySafety.exists(), isTrue);
    expect(await File(backupPath).exists(), isTrue);
  });

  test('restore stages and applies workspace files from backup', () async {
    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final cardFile = File(p.join(workspace.path, 'Cards', 'card.md'));
    await cardFile.writeAsString('local changes after backup');
    final stalePreview =
        await ImagePreviewCacheService.instance.cacheFileForSource(
      p.join(workspace.path, 'Facts', 'assets', 'reused.png'),
    );
    await stalePreview.writeAsBytes([0xff, 0xd8, 0xff, 0xd9]);

    try {
      await BackupService.restoreBackup(backupPath);
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(await cardFile.readAsString(), 'hello backup');
    expect(await stalePreview.exists(), isFalse);
  });

  test(
    'restore ignores device-local state contained in an old backup',
    () async {
      final settings = {
        'user_id': 'backup-service-user',
        'language': 'zh',
        'memex_agent_notification_permission_prompted_backup-service-user':
            true,
      };
      final settingsBytes = utf8.encode(jsonEncode(settings));
      final archive = Archive()
        ..addFile(
          ArchiveFile('settings.json', settingsBytes.length, settingsBytes),
        );
      final backupPath = p.join(tempDir.path, 'legacy-settings.memex');
      await File(backupPath).writeAsBytes(ZipEncoder().encode(archive));

      try {
        await BackupService.restoreBackup(backupPath);
      } finally {
        if (AppDatabase.isInitialized) {
          await AppDatabase.instance.close();
        }
      }

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('language'), 'zh');
      expect(
        await UserStorage.hasPromptedMemexAgentNotificationPermission(),
        isFalse,
      );
    },
  );

  test('restore resumes a task executor that was running beforehand', () async {
    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );
    await AppDatabase.init('backup-service-user');
    final executor = LocalTaskExecutor.instance;
    await executor.start(userId: 'backup-service-user');

    try {
      await BackupService.restoreBackup(backupPath);
      expect(executor.isRunning, isTrue);
      expect(executor.currentUserId, 'backup-service-user');
    } finally {
      await executor.stop();
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }
  });

  group('interrupted restore', () {
    const user = 'backup-service-user';
    late String workspace;
    late File card;
    late File later;
    late String backup;

    Future<List<Object?>> databaseRows() async => [
          for (final row in await AppDatabase.instance
              .customSelect('SELECT value FROM prior_state')
              .get())
            row.data['value'],
        ];

    setUp(() async {
      workspace = FileSystemService.instance.getWorkspacePath(user);
      card = File(p.join(workspace, 'Cards', 'card.md'));
      later = File(p.join(workspace, 'Later', 'note.md'));
      await AppDatabase.init(user);
      await AppDatabase.instance.customStatement(
        'CREATE TABLE prior_state (value TEXT)',
      );
      await File(p.join(workspace, 'Cards', 'only-in-backup.md'))
          .writeAsString('old');
      backup = await BackupService.createBackup(
        outputDirectory: p.join(tempDir.path, 'Out'),
      );
      await File(p.join(workspace, 'Cards', 'only-in-backup.md')).delete();
      await AppDatabase.instance.customStatement(
        "INSERT INTO prior_state VALUES ('current')",
      );
      await card.writeAsString('current');
      await later.create(recursive: true);
      await later.writeAsString('written after the backup');
      await UserStorage.saveUserAvatar('current-avatar');
    });

    tearDown(() async {
      if (AppDatabase.isInitialized) await AppDatabase.instance.close();
    });

    Future<void> expectCurrentData() async {
      expect(await card.readAsString(), 'current');
      expect(await later.readAsString(), 'written after the backup');
      expect(
        await File(p.join(workspace, 'Cards', 'only-in-backup.md')).exists(),
        isFalse,
      );
      expect(await databaseRows(), ['current']);
      expect(await BackupService.hasPendingRestore(), isFalse);
    }

    test(
      'puts the diary and the database back when a late step fails',
      () async {
        await expectLater(
          BackupService.restoreBackup(
            backup,
            onProgress: (stage) {
              if (stage == BackupProgressStage.rebuildingCache) {
                throw StateError('interrupted');
              }
            },
          ),
          throwsStateError,
        );

        await expectCurrentData();
        expect(await UserStorage.getUserId(), user);
      },
    );

    test('clears AppDatabase singleton while restoring and when undo fails',
        () async {
      bool? initializedDuringWorkspaceRestore;
      await expectLater(
        BackupService.restoreBackup(
          backup,
          onProgress: (stage) {
            if (stage == BackupProgressStage.restoringWorkspace) {
              initializedDuringWorkspaceRestore = AppDatabase.isInitialized;
            }
            if (stage == BackupProgressStage.rebuildingCache) {
              File(p.join(tempDir.path, '.restore_journal', 'plan.json'))
                  .writeAsStringSync('{invalid json');
              throw StateError('interrupted');
            }
          },
        ),
        throwsStateError,
      );

      expect(initializedDuringWorkspaceRestore, isFalse);
      expect(AppDatabase.isInitialized, isFalse);
      expect(await BackupService.hasPendingRestore(), isTrue);
    });

    test(
      'clears AppDatabase singleton and keeps guarded callers safe when undo fails',
      () async {
        final executor = LocalTaskExecutor.instance;
        await executor.start(userId: user);
        addTearDown(executor.stop);

        await expectLater(
          BackupService.restoreBackup(
            backup,
            onProgress: (stage) {
              if (stage == BackupProgressStage.rebuildingCache) {
                File(p.join(tempDir.path, '.restore_journal', 'plan.json'))
                    .writeAsStringSync('{corrupted-plan');
                throw StateError('interrupted');
              }
            },
          ),
          throwsStateError,
        );

        expect(AppDatabase.isInitialized, isFalse);
        expect(await BackupService.hasPendingRestore(), isTrue);
        expect(executor.isRunning, isFalse);

        final notificationId = await UserNotificationService.instance.upsert(
          userId: user,
          notificationType: 'card_detail_update',
          subjectKey: '2026/05/15.md#ts_1',
          payload: const {'summary': 'should skip closed db'},
        );
        expect(notificationId, isEmpty);
      },
    );

    test('an automatic backup waits until the restore is over', () async {
      final events = <String>[];
      late Future<void> autoBackup;
      await BackupService.restoreBackup(
        backup,
        onProgress: (stage) {
          if (stage == BackupProgressStage.restoringDatabase) {
            autoBackup = BackupService.maybeCreateAutoBackup(
              force: true,
              onProgress: (_) => events.add('backup'),
            );
          }
          events.add('restore');
        },
      );
      await autoBackup;

      expect(events, contains('backup'));
      expect(
        events.indexOf('backup'),
        greaterThan(events.lastIndexOf('restore')),
      );
    });

    test('restores normally after a failed attempt', () async {
      await expectLater(
        BackupService.restoreBackup(
          backup,
          onProgress: (stage) {
            if (stage == BackupProgressStage.rebuildingCache) {
              throw StateError('interrupted');
            }
          },
        ),
        throwsStateError,
      );

      expect(await BackupService.restoreBackup(backup), isTrue);

      expect(await card.readAsString(), 'hello backup');
      expect(await later.exists(), isFalse);
      expect(await databaseRows(), isEmpty);
      expect(await BackupService.hasPendingRestore(), isFalse);
    });

    test('the next launch undoes a restore whose process died', () async {
      final journal = RestoreJournal(
        Directory(p.join(tempDir.path, '.restore_journal')),
      );
      final staging = p.join(tempDir.path, 'staging');
      final stagedCard = File(p.join(staging, 'workspace', 'Cards', 'card.md'));
      await stagedCard.create(recursive: true);
      await stagedCard.writeAsString('from backup');
      await File(p.join(staging, 'workspace', 'New', 'extra.md'))
          .create(recursive: true);
      final stagedDb = File(p.join(staging, 'db', 'memex_local_$user.sqlite'));
      await stagedDb.create(recursive: true);
      await stagedDb.writeAsString('from backup');
      await AppDatabase.instance.close();

      final prefs = await SharedPreferences.getInstance();
      await journal.open({'user_id': user, 'added_by_backup': null});
      await prefs.setString('user_id', 'someone-else');
      await prefs.setString('added_by_backup', 'x');
      await applyStagedBackupRestore(
        journal: journal,
        stagingWorkspacePath: p.join(staging, 'workspace'),
        stagingDbPath: p.join(staging, 'db'),
        workspacePath: workspace,
        appDocumentsPath: tempDir.path,
        appSupportPath: tempDir.path,
        activeDbName: 'memex_local_$user.sqlite',
      );
      expect(await card.readAsString(), 'from backup');
      expect(await later.exists(), isFalse);
      expect(await BackupService.hasPendingRestore(), isTrue);

      // The first undo can die too: run the file part once on its own.
      await journal.undoFiles();
      await BackupService.recoverInterruptedRestore();

      expect(prefs.getString('user_id'), user);
      expect(prefs.containsKey('added_by_backup'), isFalse);
      await AppDatabase.init(user);
      await expectCurrentData();
      expect(
        await File(p.join(workspace, 'New', 'extra.md')).exists(),
        isFalse,
      );
    });

    test(
      'undo leaves files alone when the restore died before moving them',
      () async {
        final journal = RestoreJournal(
          Directory(p.join(tempDir.path, '.restore_journal')),
        );
        await journal.open({'user_id': user});
        await journal.setAside(moved: [card.path], copied: const []);
        // As if the process had died right after the plan was written.
        await File(p.join(journal.directory.path, '0')).rename(card.path);

        await BackupService.recoverInterruptedRestore();

        await expectCurrentData();
      },
    );

    test('a committed restore is never undone', () async {
      final journal = RestoreJournal(
        Directory(p.join(tempDir.path, '.restore_journal')),
      );
      await journal.open({'user_id': 'previous'});
      await journal.setAside(moved: [card.path], copied: const []);
      await card.writeAsString('restored');
      await journal.commit();
      expect(await BackupService.hasPendingRestore(), isFalse);

      await BackupService.recoverInterruptedRestore();

      expect(await card.readAsString(), 'restored');
      expect(await UserStorage.getUserId(), user);
      expect(await journal.directory.exists(), isFalse);
    });
  });

  test('restore removes workspace files that are not in the backup', () async {
    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final extraFile = File(p.join(workspace.path, 'Cards', 'extra.md'));
    await extraFile.create(recursive: true);
    await extraFile.writeAsString('should not survive restore');
    final localBackup = File(
      p.join(workspace.path, 'Backups', 'keep-me.memex'),
    );
    await localBackup.create(recursive: true);
    await localBackup.writeAsBytes([9, 9, 9]);

    try {
      await BackupService.restoreBackup(backupPath);
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(await extraFile.exists(), isFalse);
    expect(await localBackup.exists(), isTrue);
    expect(
      await File(p.join(workspace.path, 'Cards', 'card.md')).readAsString(),
      'hello backup',
    );
  });

  test(
    'restore removes stale workspace links without touching their target',
    () async {
      final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
      final backupPath = await BackupService.createBackup(
        outputDirectory: exportedDir.path,
      );
      final workspace = Directory(
        FileSystemService.instance.getWorkspacePath('backup-service-user'),
      );
      final externalFile = File(p.join(tempDir.path, 'outside.txt'));
      await externalFile.writeAsString('outside');
      final staleLink = Link(p.join(workspace.path, 'Cards', 'outside-link'));
      await staleLink.create(externalFile.path);

      try {
        await BackupService.restoreBackup(backupPath);
      } finally {
        if (AppDatabase.isInitialized) {
          await AppDatabase.instance.close();
        }
      }

      expect(await staleLink.exists(), isFalse);
      expect(await externalFile.readAsString(), 'outside');
    },
  );

  test(
      'restore keeps the main isolate responsive while extracting a larger backup',
      () async {
    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final largeFilesDir = Directory(p.join(workspace.path, 'Cards', 'Large'));
    const largeFileCount = 32;
    const largeFileSize = 768 * 1024;

    for (var i = 0; i < largeFileCount; i += 1) {
      await _writeDeterministicBinaryFile(
        File(p.join(largeFilesDir.path, 'payload_$i.bin')),
        sizeBytes: largeFileSize,
        seed: i + 1,
      );
    }

    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    final mutatedFile = File(p.join(largeFilesDir.path, 'payload_0.bin'));
    await mutatedFile.writeAsString('local mutation after backup');

    var mainIsolateTicks = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
      mainIsolateTicks += 1;
    });
    final stopwatch = Stopwatch()..start();
    try {
      await BackupService.restoreBackup(backupPath)
          .timeout(const Duration(seconds: 30));
    } finally {
      timer.cancel();
      stopwatch.stop();
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 20)));
    expect(
      mainIsolateTicks,
      greaterThan(5),
      reason: 'Restore should yield to the main isolate during extraction.',
    );
    expect(await mutatedFile.length(), largeFileSize);
    expect(
      await mutatedFile.openRead(0, 64).expand((bytes) => bytes).toList(),
      _deterministicBytes(length: 64, seed: 1),
    );
  }, timeout: const Timeout(Duration(seconds: 60)));

  test(
      'createBackup includes rows that were only in the WAL, and restore drops sidecars',
      () async {
    await AppDatabase.init('backup-service-user');
    final database = AppDatabase.instance;
    await database.customStatement('PRAGMA wal_autocheckpoint=0;');
    await database.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
    await database.customStatement(
      "INSERT INTO kv_store (key, value, bucket, updated_at) VALUES ('wal_probe', 'kept', NULL, 1)",
    );

    File? liveDb;
    await for (final entity in tempDir.list(recursive: true)) {
      if (entity is File &&
          p.basename(entity.path) == 'memex_local_backup-service-user.sqlite') {
        liveDb = entity;
      }
    }
    expect(liveDb, isNotNull);

    final outputDir = Directory(p.join(tempDir.path, 'WalBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: outputDir.path,
    );

    final archive = ZipDecoder().decodeBytes(
      await File(backupPath).readAsBytes(),
    );
    final archivedDb = archive.files.firstWhere(
      (file) => file.name == 'db/memex_local_backup-service-user.sqlite',
    );
    final extracted = File(p.join(tempDir.path, 'extracted-no-wal.sqlite'));
    await extracted.writeAsBytes(archivedDb.content);
    final opened = sqlite3.open(extracted.path);
    try {
      final rows = opened.select(
        "SELECT value FROM kv_store WHERE key = 'wal_probe'",
      );
      expect(rows, hasLength(1));
      expect(rows.single['value'], 'kept');
    } finally {
      opened.dispose();
    }

    await database.close();
    final walFile = File('${liveDb!.path}-wal');
    final shmFile = File('${liveDb.path}-shm');
    await walFile.writeAsBytes([1, 2, 3, 4]);
    await shmFile.writeAsBytes([5]);

    try {
      await BackupService.restoreBackup(backupPath);
      // Opening the restored database creates a fresh WAL. The stale bytes
      // written before restore must not still be there.
      expect(await _fileBytes(walFile), isNot(<int>[1, 2, 3, 4]));
      expect(await _fileBytes(shmFile), isNot(<int>[5]));
      final rows = await AppDatabase.instance
          .customSelect("SELECT value FROM kv_store WHERE key = 'wal_probe'")
          .get();
      expect(rows.single.data['value'], 'kept');
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }
  });

  test(
    'createBackup emits typed BackupProgressStage values in order',
    () async {
      final stages = <BackupProgressStage>[];
      final outputDir = Directory(p.join(tempDir.path, 'Backups'));
      await BackupService.createBackup(
        outputDirectory: outputDir.path,
        onProgress: stages.add,
      );

      expect(stages, [
        BackupProgressStage.packingWorkspace,
        BackupProgressStage.packingSettings,
        BackupProgressStage.packingDatabase,
        BackupProgressStage.compressing,
      ]);
    },
  );

  test(
      'restoreBackup creates a before_restore safety snapshot by default before overwriting local state',
      () async {
    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final cardFile = File(p.join(workspace.path, 'Cards', 'card.md'));
    await cardFile.writeAsString('pre-restore local content');

    final stages = <BackupProgressStage>[];
    try {
      await BackupService.restoreBackup(backupPath, onProgress: stages.add);
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(stages, [
      BackupProgressStage.inspectingBackup,
      BackupProgressStage.preparingRestore,
      BackupProgressStage.creatingSafetySnapshot,
      BackupProgressStage.stoppingBackgroundWork,
      BackupProgressStage.restoringSettings,
      BackupProgressStage.restoringDatabase,
      BackupProgressStage.restoringWorkspace,
      BackupProgressStage.rebuildingCache,
    ]);

    // Workspace was restored to the backup content.
    expect(await cardFile.readAsString(), 'hello backup');

    // A before_restore safety snapshot was created containing the pre-restore
    // local workspace content.
    final snapshots = await BackupService.listStoredBackups();
    final safetySnapshots = snapshots
        .where((s) => s.name.startsWith('memex_safety_before_restore_'))
        .toList();
    expect(safetySnapshots, hasLength(1));

    final safetyArchive = ZipDecoder().decodeBytes(
      await File(safetySnapshots.single.filePath!).readAsBytes(),
    );
    final savedCard = safetyArchive.files.firstWhere(
      (file) => file.name == 'workspace/Cards/card.md',
    );
    expect(utf8.decode(savedCard.content), 'pre-restore local content');
  });

  test(
    'restoreBackup can skip safety snapshot when createSafetySnapshot is false',
    () async {
      final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
      final backupPath = await BackupService.createBackup(
        outputDirectory: exportedDir.path,
      );

      final stages = <BackupProgressStage>[];
      try {
        await BackupService.restoreBackup(
          backupPath,
          onProgress: stages.add,
          createSafetySnapshot: false,
        );
      } finally {
        if (AppDatabase.isInitialized) {
          await AppDatabase.instance.close();
        }
      }

      expect(
        stages,
        isNot(contains(BackupProgressStage.creatingSafetySnapshot)),
      );
      final snapshots = await BackupService.listStoredBackups();
      expect(
        snapshots.where(
          (s) => s.name.startsWith('memex_safety_before_restore_'),
        ),
        isEmpty,
      );
    },
  );

  test(
      'restoreBackup aborts without modifying local state if safety snapshot creation fails',
      () async {
    final exportedDir = Directory(p.join(tempDir.path, 'ExportedBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: exportedDir.path,
    );

    final workspace = Directory(
      FileSystemService.instance.getWorkspacePath('backup-service-user'),
    );
    final cardFile = File(p.join(workspace.path, 'Cards', 'card.md'));
    await cardFile.writeAsString('must stay intact');

    // Block the default Backups directory path with a regular file so safety
    // snapshot directory creation throws a FileSystemException.
    final blocker = File(p.join(tempDir.path, 'Backups'));
    await blocker.writeAsString('not a directory');

    await expectLater(
      BackupService.restoreBackup(backupPath),
      throwsA(isA<FileSystemException>()),
    );

    expect(await cardFile.readAsString(), 'must stay intact');
  });

  test(
      'restoreBackup refreshes UserStorage.localeNotifier when backup has a different language',
      () async {
    expect(UserStorage.localeNotifier.value, const Locale('en'));

    final settings = {'user_id': 'backup-service-user', 'language': 'pt'};
    final settingsBytes = utf8.encode(jsonEncode(settings));
    final archive = Archive()
      ..addFile(
        ArchiveFile('settings.json', settingsBytes.length, settingsBytes),
      );
    final backupPath = p.join(tempDir.path, 'pt-locale-backup.memex');
    await File(backupPath).writeAsBytes(ZipEncoder().encode(archive));

    try {
      await BackupService.restoreBackup(backupPath);
    } finally {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    }

    expect(UserStorage.localeNotifier.value, const Locale('pt'));
    expect(UserStorage.l10n.localeName, 'pt');
  });

  group('inspectBackup', () {
    test('reads backup manifest metadata', () async {
      final file = await _writeBackup(
        tempDir,
        'backup.memex',
        manifest: {
          'format': 'memex.backup',
          'backupSchemaVersion': BackupService.currentBackupSchemaVersion,
          'createdAt': '2026-05-15T00:00:00.000Z',
          'appVersion': '1.0.30',
          'buildNumber': '113',
          'flavor': 'globalEarly',
          'platform': 'android',
        },
      );

      final info = await BackupService.inspectBackup(file.path);

      expect(info.isLegacy, isFalse);
      expect(info.manifest?.appVersion, '1.0.30');
      expect(info.manifest?.buildNumber, '113');
      expect(info.manifest?.flavor, 'globalEarly');
    });

    test('accepts legacy backup without manifest', () async {
      final file = await _writeBackup(tempDir, 'legacy.memex');

      final info = await BackupService.inspectBackup(file.path);

      expect(info.isLegacy, isTrue);
      expect(info.manifest, isNull);
    });

    test('rejects newer backup schema', () async {
      final file = await _writeBackup(
        tempDir,
        'newer.memex',
        manifest: {
          'format': 'memex.backup',
          'backupSchemaVersion': BackupService.currentBackupSchemaVersion + 1,
          'createdAt': '2026-05-15T00:00:00.000Z',
        },
      );

      expect(
        () => BackupService.inspectBackup(file.path),
        throwsA(isA<UnsupportedBackupVersionException>()),
      );
    });

    test('rejects non-backup extension', () async {
      final file = await _writeBackup(tempDir, 'backup.txt');

      expect(
        () => BackupService.inspectBackup(file.path),
        throwsA(isA<InvalidBackupFileException>()),
      );
    });

    test('rejects zip without backup markers', () async {
      final archive = Archive()
        ..addFile(ArchiveFile('notes.txt', 5, utf8.encode('hello')));
      final file = File('${tempDir.path}/random.memex');
      await file.writeAsBytes(ZipEncoder().encode(archive));

      expect(
        () => BackupService.inspectBackup(file.path),
        throwsA(isA<InvalidBackupFileException>()),
      );
    });
  });

  group('fresh-install null-user restore', () {
    test(
        'succeeds when no local user exists and creates zero before_restore snapshots',
        () async {
      final outputDir = Directory(p.join(tempDir.path, 'Backups'));
      final backupPath = await BackupService.createBackup(
        outputDirectory: outputDir.path,
      );

      // Simulate a fresh install with no local user and no existing workspace.
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
      final originalWorkspace = Directory(
        FileSystemService.instance.getWorkspacePath('backup-service-user'),
      );
      if (await originalWorkspace.exists()) {
        await originalWorkspace.delete(recursive: true);
      }
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();
      expect(await UserStorage.getUserId(), isNull);

      final stages = <BackupProgressStage>[];
      final restored = await BackupService.restoreBackup(
        backupPath,
        onProgress: stages.add,
      );

      expect(restored, isTrue);
      expect(await UserStorage.getUserId(), 'backup-service-user');
      expect(
        stages,
        isNot(contains(BackupProgressStage.creatingSafetySnapshot)),
      );

      final restoredCard = File(
        p.join(
          FileSystemService.instance.getWorkspacePath('backup-service-user'),
          'Cards',
          'card.md',
        ),
      );
      expect(await restoredCard.exists(), isTrue);
      expect(await restoredCard.readAsString(), 'hello backup');

      // Verify no before_restore safety snapshot was created.
      final snapshots = await BackupService.listStoredBackups();
      expect(
        snapshots.where((s) => s.name.contains('before_restore')),
        isEmpty,
      );

      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
    });

    test(
      'throws a clear error and rolls back settings when backup has no user ID',
      () async {
        if (AppDatabase.isInitialized) {
          await AppDatabase.instance.close();
        }
        SharedPreferences.setMockInitialValues({'language': 'en'});
        await UserStorage.initL10n();
        expect(await UserStorage.getUserId(), isNull);

        final archive = Archive();
        final settingsBytes = utf8.encode(
          jsonEncode({'language': 'pt', 'custom_flag': true}),
        );
        archive.addFile(
          ArchiveFile('settings.json', settingsBytes.length, settingsBytes),
        );
        final backupFile = File(p.join(tempDir.path, 'no_user.memex'));
        await backupFile.writeAsBytes(ZipEncoder().encode(archive));

        await expectLater(
          () => BackupService.restoreBackup(backupFile.path),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('user ID'),
            ),
          ),
        );

        final prefs = await SharedPreferences.getInstance();
        expect(await UserStorage.getUserId(), isNull);
        expect(prefs.getString('language'), 'en');
        expect(prefs.getBool('custom_flag'), isNull);
      },
    );

    test(
      'rolls back cleanly on corrupt archive when no prior user existed',
      () async {
        if (AppDatabase.isInitialized) {
          await AppDatabase.instance.close();
        }
        SharedPreferences.setMockInitialValues({'language': 'en'});
        await UserStorage.initL10n();
        expect(await UserStorage.getUserId(), isNull);

        final corruptFile = File(p.join(tempDir.path, 'corrupt.memex'));
        await corruptFile.writeAsBytes(utf8.encode('not-a-valid-zip'));

        await expectLater(
          () => BackupService.restoreBackup(corruptFile.path),
          throwsA(anything),
        );

        expect(await UserStorage.getUserId(), isNull);
        expect(await BackupService.hasPendingRestore(), isFalse);
      },
    );
  });

  test('a backup cannot point the user folder somewhere else', () {
    for (final id in ['../x', r'a\b', 'a/b', '..', '.', '', '  ', 'a\x00', 7]) {
      expect(BackupService.isSafeBackupUserId(id), isFalse, reason: '$id');
    }
    for (final id in ['rafa', 'maria.silva', 'a..b', 'João 2']) {
      expect(BackupService.isSafeBackupUserId(id), isTrue, reason: id);
    }
  });

  test('a backup carries no login token', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(MemexCloudService.authTokenKey, 'token-sintetico');

    final backup = await BackupService.createBackup(
      outputDirectory: tempDir.path,
    );

    final archive = ZipDecoder().decodeBytes(await File(backup).readAsBytes());
    for (final file in archive.files.where((file) => file.isFile)) {
      expect(
        utf8.decode(file.content as List<int>, allowMalformed: true),
        isNot(contains('token-sintetico')),
        reason: file.name,
      );
    }
  });
}

Future<List<int>> _fileBytes(File file) async {
  if (!await file.exists()) return const [];
  return file.readAsBytes();
}

void _mockPathProviderChannel(String rootPath) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async {
      switch (call.method) {
        case 'getTemporaryDirectory':
        case 'getApplicationDocumentsDirectory':
        case 'getApplicationSupportDirectory':
        case 'getExternalStorageDirectory':
          return rootPath;
        case 'getExternalStorageDirectories':
          return <String>[rootPath];
      }
      return null;
    },
  );
}

void _clearPathProviderChannelMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    null,
  );
}

void _mockBackupStorageChannel(
  Future<dynamic> Function(MethodCall call) handler,
) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.memexlab.memex/backup_storage'),
    handler,
  );
}

void _clearBackupStorageChannelMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('com.memexlab.memex/backup_storage'),
    null,
  );
}

class FakePathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String rootPath;

  FakePathProviderPlatform(this.rootPath);

  @override
  Future<String?> getTemporaryPath() async => rootPath;

  @override
  Future<String?> getApplicationSupportPath() async => rootPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => rootPath;

  @override
  Future<String?> getExternalStoragePath() async => rootPath;
}

Future<File> _writeBackup(
  Directory tempDir,
  String fileName, {
  Map<String, dynamic>? manifest,
}) async {
  final archive = Archive();
  if (manifest != null) {
    final manifestBytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );
  }
  final settingsBytes = utf8.encode(jsonEncode({'userId': 'test-user'}));
  archive.addFile(
    ArchiveFile('settings.json', settingsBytes.length, settingsBytes),
  );

  final file = File('${tempDir.path}/$fileName');
  await file.writeAsBytes(ZipEncoder().encode(archive));
  return file;
}

Future<File> _writeStoredBackupFile(
  Directory backupDir,
  String fileName, {
  required DateTime modified,
  int sizeBytes = 1,
}) async {
  final file = File(p.join(backupDir.path, fileName));
  await file.writeAsBytes(List<int>.filled(sizeBytes, 1));
  await file.setLastModified(modified);
  return file;
}

Future<Set<String>> _storedBackupNames(Directory backupDir) async {
  return backupDir
      .list()
      .where((entity) => entity is File && entity.path.endsWith('.memex'))
      .map((entity) => p.basename(entity.path))
      .toSet();
}

Future<void> _writeDeterministicBinaryFile(
  File file, {
  required int sizeBytes,
  required int seed,
}) async {
  await file.parent.create(recursive: true);
  final sink = file.openWrite();
  var remaining = sizeBytes;
  var state = seed;

  while (remaining > 0) {
    final chunkLength = remaining < 64 * 1024 ? remaining : 64 * 1024;
    final chunk = _deterministicBytes(
      length: chunkLength,
      seed: state,
      nextState: (value) => state = value,
    );
    sink.add(chunk);
    remaining -= chunkLength;
  }

  await sink.close();
}

List<int> _deterministicBytes({
  required int length,
  required int seed,
  void Function(int value)? nextState,
}) {
  var state = seed;
  final bytes = List<int>.filled(length, 0);
  for (var i = 0; i < bytes.length; i += 1) {
    state = (state * 1103515245 + 12345) & 0x7fffffff;
    bytes[i] = state & 0xff;
  }
  nextState?.call(state);
  return bytes;
}

Future<String> _sha256File(File file) async {
  final digest = await sha256.bind(file.openRead()).first;
  return digest.toString();
}
