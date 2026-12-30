import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/journal_pdf_export_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/main.dart' show runExternalBackupRestoreFlow;
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/settings/widgets/backup_restore_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('backup-test-user');
    EventBusService.instance.clearHandlers();
    await EventBusService.instance.connect();
  });

  testWidgets('renders automatic backup settings and persists toggle', (
    tester,
  ) async {
    await _pumpBackupPage(tester);

    // Once as the group label, once as the switch title.
    expect(find.text(UserStorage.l10n.automaticBackup), findsNWidgets(2));
    expect(find.text(UserStorage.l10n.createSnapshotNow), findsOneWidget);
    expect(await UserStorage.isAutoBackupEnabled('backup-test-user'), isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(await UserStorage.isAutoBackupEnabled('backup-test-user'), isTrue);
  });

  testWidgets('shows estimated backup size and persists retention policy', (
    tester,
  ) async {
    var pruneCalls = 0;

    await _pumpBackupPage(
      tester,
      estimateBackupSize: () async => 5 * 1024 * 1024,
      pruneAutoBackups: () async {
        pruneCalls += 1;
      },
    );

    expect(find.text(UserStorage.l10n.estimatedSize), findsOneWidget);
    expect(find.text('5.0 MB'), findsWidgets);
    expect(
      find.text(UserStorage.l10n.autoBackupRetentionDays(30)),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.autoBackupMaxSize), findsOneWidget);
    expect(find.text('2.0 GB'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('auto-backup-retention-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UserStorage.l10n.autoBackupRetentionDays(14)));
    await tester.pumpAndSettle();

    expect(
      await UserStorage.getAutoBackupRetentionDays('backup-test-user'),
      14,
    );
    expect(pruneCalls, 1);
    expect(
      find.text(UserStorage.l10n.autoBackupRetentionDays(14)),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('auto-backup-retention-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UserStorage.l10n.autoBackupRetentionForever));
    await tester.pumpAndSettle();

    expect(
      await UserStorage.getAutoBackupRetentionDays('backup-test-user'),
      isNull,
    );
    expect(pruneCalls, 2);
    expect(
      find.text(UserStorage.l10n.autoBackupRetentionForever),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('auto-backup-max-size-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.0 GB'));
    await tester.pumpAndSettle();

    expect(
      await UserStorage.getAutoBackupMaxBytes('backup-test-user'),
      1024 * 1024 * 1024,
    );
    expect(pruneCalls, 3);
    expect(find.text('1.0 GB'), findsOneWidget);
  });

  testWidgets(
    'shows stored automatic and safety snapshots with restore confirmation',
    (tester) async {
      const autoName = 'memex_auto_2026-05-15T10-00-00.memex';
      const safetyName =
          'memex_safety_before_restore_2026-05-15T10-05-00.memex';
      const manualName = 'memex_backup_2026-05-15T09-00-00.memex';
      final autoSnapshot = BackupSnapshot(
        id: 'auto',
        name: autoName,
        createdAt: DateTime(2026, 5, 15, 10),
        sizeBytes: 3,
        filePath: '/tmp/$autoName',
      );
      final safetySnapshot = BackupSnapshot(
        id: 'safety',
        name: safetyName,
        createdAt: DateTime(2026, 5, 15, 10, 5),
        sizeBytes: 3,
        filePath: '/tmp/$safetyName',
      );
      final manualSnapshot = BackupSnapshot(
        id: 'manual',
        name: manualName,
        createdAt: DateTime(2026, 5, 15, 9),
        sizeBytes: 4,
        filePath: '/tmp/$manualName',
      );

      await _pumpBackupPage(
        tester,
        listStoredBackups: () async => [
          safetySnapshot,
          autoSnapshot,
          manualSnapshot,
        ],
      );
      await _scrollUntilVisible(tester, find.text(autoName));
      await _scrollUntilVisible(tester, find.text(manualName));

      expect(find.text(autoName), findsOneWidget);
      expect(find.text(safetyName), findsOneWidget);
      expect(find.text(manualName), findsOneWidget);
      expect(
        find.textContaining(UserStorage.l10n.backupTypeAutoSnapshot),
        findsOneWidget,
      );
      expect(
        find.textContaining(UserStorage.l10n.backupTypeSafetySnapshot),
        findsOneWidget,
      );
      expect(
        find.textContaining(UserStorage.l10n.backupTypeManualBackup),
        findsOneWidget,
      );
      expect(find.textContaining('3 B'), findsWidgets);
      expect(find.byTooltip(UserStorage.l10n.restoreThisBackup), findsWidgets);

      await tester.ensureVisible(find.text(autoName));
      await tester.pump();
      await tester.tap(
        find.byTooltip(UserStorage.l10n.restoreThisBackup).first,
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(UserStorage.l10n.confirmRestore), findsOneWidget);
      expect(find.text(UserStorage.l10n.confirmRestoreMessage), findsOneWidget);
    },
  );

  testWidgets('deletes one backup from a mixed history after confirmation', (
    tester,
  ) async {
    const oldAutoName = 'memex_auto_2026-05-14T10-00-00.memex';
    const latestAutoName = 'memex_auto_2026-05-15T10-00-00.memex';
    const safetyName = 'memex_safety_before_restore_2026-05-15T10-05-00.memex';
    final oldAutoSnapshot = BackupSnapshot(
      id: 'old-auto',
      name: oldAutoName,
      createdAt: DateTime(2026, 5, 14, 10),
      sizeBytes: 3,
      filePath: '/tmp/$oldAutoName',
    );
    final latestAutoSnapshot = BackupSnapshot(
      id: 'android-latest-auto',
      name: latestAutoName,
      createdAt: DateTime(2026, 5, 15, 10),
      sizeBytes: 5 * 1024 * 1024,
      documentUri: 'content://backups/latest',
    );
    final safetySnapshot = BackupSnapshot(
      id: 'local-safety',
      name: safetyName,
      createdAt: DateTime(2026, 5, 15, 10, 5),
      sizeBytes: 8,
      filePath: '/tmp/$safetyName',
    );
    final snapshots = <BackupSnapshot>[
      safetySnapshot,
      latestAutoSnapshot,
      oldAutoSnapshot,
    ];
    final deletedIds = <String>[];

    await _pumpBackupPage(
      tester,
      listStoredBackups: () async => List<BackupSnapshot>.of(snapshots),
      deleteStoredBackup: (snapshot) async {
        deletedIds.add(snapshot.id);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        snapshots.removeWhere((item) => item.id == snapshot.id);
      },
    );

    await _scrollUntilVisible(tester, find.text(oldAutoName));
    await tester.tap(find.byKey(const ValueKey('backup-delete-old-auto')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(UserStorage.l10n.confirmDeleteBackup), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.confirmDeleteBackupMessage(oldAutoName)),
      findsOneWidget,
    );

    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pump(const Duration(milliseconds: 300));

    expect(deletedIds, isEmpty);
    expect(find.text(oldAutoName), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('backup-delete-old-auto')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(UserStorage.l10n.delete));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pumpAndSettle();

    expect(deletedIds, ['old-auto']);
    expect(find.text(oldAutoName), findsNothing);
    expect(find.text(latestAutoName), findsOneWidget);
    expect(find.text(safetyName), findsOneWidget);

    expect(
      find.text(UserStorage.l10n.backupDeleted(oldAutoName)),
      findsOneWidget,
    );
  });

  testWidgets('manual snapshot button refreshes list and status', (
    tester,
  ) async {
    final snapshots = <BackupSnapshot>[];
    final snapshot = BackupSnapshot(
      id: 'manual',
      name: 'memex_auto_2026-05-15T11-00-00.memex',
      createdAt: DateTime(2026, 5, 15, 11),
      sizeBytes: 8,
      filePath: '/tmp/memex_auto_2026-05-15T11-00-00.memex',
    );

    await _pumpBackupPage(
      tester,
      listStoredBackups: () async => List<BackupSnapshot>.of(snapshots),
      createAutoBackup: ({
        String trigger = 'automatic',
        bool force = false,
        BackupProgressCallback? onProgress,
      }) async {
        expect(trigger, 'manual');
        expect(force, isTrue);
        onProgress?.call(BackupProgressStage.compressing);
        snapshots.add(snapshot);
        return snapshot;
      },
    );

    await tester.tap(find.text(UserStorage.l10n.createSnapshotNow));
    await _scrollUntilVisible(tester, find.text(snapshot.name));

    expect(find.text(snapshot.name), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.autoBackupCreated(snapshot.name)),
      findsOneWidget,
    );
  });

  testWidgets(
      'a snapshot that worked is not reported as failed when the list '
      'cannot be read afterwards', (tester) async {
    var listCalls = 0;
    final snapshot = BackupSnapshot(
      id: 'manual',
      name: 'memex_auto_2026-05-15T11-15-00.memex',
      createdAt: DateTime(2026, 5, 15, 11, 15),
      sizeBytes: 8,
      filePath: '/tmp/memex_auto_2026-05-15T11-15-00.memex',
    );
    await _pumpBackupPage(
      tester,
      listStoredBackups: () async {
        if (++listCalls > 1) throw Exception('LIST_BOOM');
        return const [];
      },
      createAutoBackup: ({
        String trigger = 'automatic',
        bool force = false,
        BackupProgressCallback? onProgress,
      }) async =>
          snapshot,
    );

    await tester.tap(find.text(UserStorage.l10n.createSnapshotNow));
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.autoBackupCreated(snapshot.name)),
      findsOneWidget,
    );
    expect(find.textContaining('LIST_BOOM'), findsNothing);
  });

  testWidgets('manual snapshot refresh does not rescan estimated source size', (
    tester,
  ) async {
    var estimateCalls = 0;
    final snapshot = BackupSnapshot(
      id: 'manual',
      name: 'memex_auto_2026-05-15T11-30-00.memex',
      createdAt: DateTime(2026, 5, 15, 11, 30),
      sizeBytes: 8,
      filePath: '/tmp/memex_auto_2026-05-15T11-30-00.memex',
    );
    final snapshots = <BackupSnapshot>[];

    await _pumpBackupPage(
      tester,
      estimateBackupSize: () async {
        estimateCalls += 1;
        return 42;
      },
      listStoredBackups: () async => List<BackupSnapshot>.of(snapshots),
      createAutoBackup: ({
        String trigger = 'automatic',
        bool force = false,
        BackupProgressCallback? onProgress,
      }) async {
        snapshots.add(snapshot);
        return snapshot;
      },
    );

    expect(estimateCalls, 1);

    await tester.tap(find.text(UserStorage.l10n.createSnapshotNow));
    await _scrollUntilVisible(tester, find.text(snapshot.name));

    expect(estimateCalls, 1);
  });

  testWidgets('refreshes stored backup list when backup event is emitted', (
    tester,
  ) async {
    final snapshots = <BackupSnapshot>[];
    final snapshot = BackupSnapshot(
      id: 'background-auto',
      name: 'memex_auto_2026-05-15T12-00-00.memex',
      createdAt: DateTime(2026, 5, 15, 12),
      sizeBytes: 12,
      filePath: '/tmp/memex_auto_2026-05-15T12-00-00.memex',
    );

    await _pumpBackupPage(
      tester,
      listStoredBackups: () async => List<BackupSnapshot>.of(snapshots),
    );

    expect(find.text(snapshot.name), findsNothing);

    snapshots.add(snapshot);
    EventBusService.instance.emitEvent(
      BackupSnapshotsChangedMessage(reason: 'created', snapshotId: snapshot.id),
    );

    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    await _scrollUntilVisible(tester, find.text(snapshot.name));
    expect(find.text(snapshot.name), findsOneWidget);
  });

  testWidgets('shows Android backup location picker menu', (tester) async {
    await _pumpBackupPage(tester, isAndroid: true);

    final locationButton = find.widgetWithText(
      OutlinedButton,
      UserStorage.l10n.backupLocationMenu,
    );
    expect(locationButton, findsOneWidget);

    await tester.tap(locationButton);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(UserStorage.l10n.defaultBackupLocation), findsOneWidget);
    expect(find.text(UserStorage.l10n.chooseBackupLocation), findsOneWidget);
  });

  testWidgets('opens copyable full backup location details', (tester) async {
    const fullPath =
        '/very/long/device/path/that/does/not/fit/in/two/lines/Memex/Backups';

    await _pumpBackupPage(
      tester,
      currentBackupLocationInfo: () async => const BackupLocationInfo(
        kind: BackupLocationKind.fileSystem,
        label: fullPath,
        detail: fullPath,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('backup-location-row')));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.backupLocationDetails), findsOneWidget);
    expect(find.text(UserStorage.l10n.backupLocationFullPath), findsOneWidget);
    final detail = tester.widget<SelectableText>(
      find.byKey(const ValueKey('backup-location-detail-value')),
    );
    expect(detail.data, fullPath);
    expect(find.text(UserStorage.l10n.copyBackupLocationPath), findsOneWidget);
  });

  testWidgets('shows iOS Files label with full sandbox path in details', (
    tester,
  ) async {
    const fullPath =
        '/private/var/mobile/Library/Mobile Documents/iCloud~com~memexlab~memex/Documents/Backups';

    await _pumpBackupPage(
      tester,
      currentBackupLocationInfo: () async => const BackupLocationInfo(
        kind: BackupLocationKind.iosICloud,
        label: fullPath,
        detail: fullPath,
      ),
    );

    expect(find.text(UserStorage.l10n.iosICloudBackupLocation), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('backup-location-row')));
    await tester.pumpAndSettle();

    final detail = tester.widget<SelectableText>(
      find.byKey(const ValueKey('backup-location-detail-value')),
    );
    expect(detail.data, fullPath);
  });

  testWidgets('shows Android SAF folder name and URI details', (tester) async {
    const treeUri = 'content://com.android.externalstorage.documents/tree/'
        'primary%3ADownload%2FMemexBackups';

    await _pumpBackupPage(
      tester,
      isAndroid: true,
      currentBackupLocationInfo: () async => const BackupLocationInfo(
        kind: BackupLocationKind.androidTree,
        label: 'MemexBackups',
        detail: treeUri,
      ),
    );

    expect(
      find.text(UserStorage.l10n.androidBackupLocationSelected('MemexBackups')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('backup-location-row')));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.backupLocationUri), findsOneWidget);
    expect(find.text(UserStorage.l10n.backupLocationMenu), findsWidgets);
    final detail = tester.widget<SelectableText>(
      find.byKey(const ValueKey('backup-location-detail-value')),
    );
    expect(detail.data, treeUri);
  });

  testWidgets(
    'restoring a stored snapshot shows Portuguese progress, pops to root, and resets RootShell',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();
      await UserStorage.saveUser('backup-test-user');

      const autoName = 'memex_auto_2026-05-15T10-00-00.memex';
      final autoSnapshot = BackupSnapshot(
        id: 'auto',
        name: autoName,
        createdAt: DateTime(2026, 5, 15, 10),
        sizeBytes: 3,
        filePath: '/tmp/$autoName',
      );
      final restoreCompleter = Completer<bool>();
      var resetCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BackupRestorePage(
                        estimateBackupSize: () async => 0,
                        currentBackupLocationLabel: () async => '/tmp/Backups',
                        listStoredBackups: () async => [autoSnapshot],
                        restoreStoredBackup: (snapshot, {onProgress}) async {
                          onProgress?.call(
                            BackupProgressStage.creatingSafetySnapshot,
                          );
                          await Future<void>.delayed(Duration.zero);
                          onProgress?.call(
                            BackupProgressStage.restoringWorkspace,
                          );
                          return restoreCompleter.future;
                        },
                        onResetRootShell: () {
                          resetCalls += 1;
                        },
                      ),
                    ),
                  );
                },
                child: const Text('open-backup'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-backup'));
      await tester.pumpAndSettle();
      await _scrollUntilVisible(tester, find.text(autoName));
      await tester.tap(find.byTooltip(UserStorage.l10n.restoreThisBackup));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserStorage.l10n.confirm));
      await tester.pump();
      await tester.pump(Duration.zero);

      expect(
        find.text(UserStorage.l10n.backupProgressRestoringWorkspace),
        findsOneWidget,
      );

      restoreCompleter.complete(true);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(UserStorage.l10n.restoreComplete),
        ),
        findsOneWidget,
      );
      expect(find.text(UserStorage.l10n.restoreRestartHint), findsOneWidget);
      expect(resetCalls, 0);

      await tester.tap(find.text(UserStorage.l10n.ok));
      await tester.pumpAndSettle();

      expect(resetCalls, 1);
      expect(find.text('open-backup'), findsOneWidget);
    },
  );

  testWidgets(
    'external backup restore flow shows localized progress, pops routes, and resets RootShell',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();
      await UserStorage.saveUser('backup-test-user');

      final restoreCompleter = Completer<bool>();
      var resetCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (rootContext) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(rootContext).push(
                    MaterialPageRoute<void>(
                      builder: (childContext) => Scaffold(
                        body: ElevatedButton(
                          onPressed: () {
                            runExternalBackupRestoreFlow(
                              dialogContext: childContext,
                              isMounted: () => true,
                              restoreBackup: (onProgress) async {
                                onProgress(
                                  BackupProgressStage.creatingSafetySnapshot,
                                );
                                await Future<void>.delayed(Duration.zero);
                                onProgress(BackupProgressStage.rebuildingCache);
                                return restoreCompleter.future;
                              },
                              resetRootShell: () {
                                resetCalls += 1;
                              },
                            );
                          },
                          child: const Text('trigger-external-restore'),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('root-screen'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('root-screen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('trigger-external-restore'));
      await tester.pump();

      expect(
        find.text(UserStorage.l10n.creatingSafetySnapshot),
        findsOneWidget,
      );

      await tester.pump(const Duration(milliseconds: 10));
      expect(
        find.text(UserStorage.l10n.backupProgressRebuildingCache),
        findsOneWidget,
      );

      restoreCompleter.complete(true);
      await tester.pumpAndSettle();

      expect(find.text(UserStorage.l10n.restoreComplete), findsOneWidget);
      expect(find.text(UserStorage.l10n.restoreRestartHint), findsOneWidget);
      expect(resetCalls, 0);

      await tester.tap(find.text(UserStorage.l10n.ok));
      await tester.pumpAndSettle();

      expect(resetCalls, 1);
      expect(find.text('root-screen'), findsOneWidget);
    },
  );

  testWidgets(
    'pinned status banner shows live progress and completion without scrolling',
    (tester) async {
      final snapshotCompleter = Completer<BackupSnapshot?>();
      final snapshot = BackupSnapshot(
        id: 'pinned-test',
        name: 'memex_auto_2026-12-15T10-00-00.memex',
        createdAt: DateTime(2026, 12, 15, 10),
        sizeBytes: 1024,
        filePath: '/tmp/memex_auto_2026-12-15T10-00-00.memex',
      );

      await _pumpBackupPage(
        tester,
        estimateBackupSize: () async => 5 * 1024 * 1024,
        createAutoBackup: ({
          String trigger = 'automatic',
          bool force = false,
          BackupProgressCallback? onProgress,
        }) async {
          onProgress?.call(BackupProgressStage.compressing);
          return snapshotCompleter.future;
        },
      );

      expect(find.byKey(const ValueKey('backup-status-banner')), findsNothing);

      await tester.tap(find.text(UserStorage.l10n.createSnapshotNow));
      await tester.pump();

      final bannerFinder = find.byKey(const ValueKey('backup-status-banner'));
      expect(bannerFinder, findsOneWidget);
      expect(
        find.text(UserStorage.l10n.backupProgressCompressing),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      final bannerRect = tester.getRect(bannerFinder);
      final listViewRect = tester.getRect(find.byType(ListView));
      expect(bannerRect.bottom, lessThanOrEqualTo(listViewRect.top + 1));

      final semantics = tester.widget<Semantics>(
        find.ancestor(of: bannerFinder, matching: find.byType(Semantics)).first,
      );
      expect(semantics.properties.liveRegion, isTrue);

      snapshotCompleter.complete(snapshot);
      await tester.pumpAndSettle();

      expect(
        find.text(UserStorage.l10n.autoBackupCreated(snapshot.name)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: bannerFinder,
          matching: find.byIcon(Icons.check_circle_outline),
        ),
        findsOneWidget,
      );
      final statusTextWidget = tester.widget<Text>(
        find.text(UserStorage.l10n.autoBackupCreated(snapshot.name)),
      );
      expect(statusTextWidget.style?.color, AppColors.success);
    },
  );

  testWidgets(
    'blocks header back tap and system back navigation while an operation is busy',
    (tester) async {
      final restoreCompleter = Completer<bool>();
      final snapshot = BackupSnapshot(
        id: 'busy-back',
        name: 'memex_auto_2026-12-15T10-00-00.memex',
        createdAt: DateTime(2026, 12, 15, 10),
        sizeBytes: 1024,
        filePath: '/tmp/memex_auto_2026-12-15T10-00-00.memex',
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => BackupRestorePage(
                        estimateBackupSize: () async => 1024,
                        currentBackupLocationLabel: () async => '/tmp/Backups',
                        listStoredBackups: () async => [snapshot],
                        restoreStoredBackup: (s, {onProgress}) async {
                          onProgress?.call(
                            BackupProgressStage.restoringWorkspace,
                          );
                          return restoreCompleter.future;
                        },
                        onResetRootShell: () {},
                      ),
                    ),
                  );
                },
                child: const Text('open-backup'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open-backup'));
      await tester.pumpAndSettle();

      await _scrollUntilVisible(tester, find.text(snapshot.name));
      await tester.tap(find.byKey(const ValueKey('backup-restore-busy-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserStorage.l10n.confirm));
      await tester.pump();
      await tester.pump();

      expect(
        find.text(UserStorage.l10n.backupProgressRestoringWorkspace),
        findsOneWidget,
      );

      // Header back button tap stays on page and displays notice.
      await tester.tap(find.byTooltip(UserStorage.l10n.lockBack));
      await tester.pump();
      expect(find.byType(BackupRestorePage), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.backupOperationInProgressNotice),
        findsOneWidget,
      );

      // System back / maybePop is intercepted by PopScope and keeps page open.
      final popScope = tester.widget<PopScope<dynamic>>(
        find.byWidgetPredicate((widget) => widget is PopScope),
      );
      expect(popScope.canPop, isFalse);
      final navigator = Navigator.of(
        tester.element(find.byType(BackupRestorePage)),
      );
      await navigator.maybePop();
      await tester.pump();
      expect(find.byType(BackupRestorePage), findsOneWidget);
      expect(find.text('open-backup'), findsNothing);

      // Completing restore allows normal dismissal.
      restoreCompleter.complete(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserStorage.l10n.ok));
      await tester.pumpAndSettle();
      expect(find.text('open-backup'), findsOneWidget);
    },
  );

  testWidgets(
    'enforces 48dp minimum touch targets and flat editorial layout without shadows',
    (tester) async {
      final snapshot = BackupSnapshot(
        id: 'target-check',
        name: 'memex_auto_2026-12-15T10-00-00.memex',
        createdAt: DateTime(2026, 12, 15, 10),
        sizeBytes: 5 * 1024 * 1024,
        filePath: '/tmp/memex_auto_2026-12-15T10-00-00.memex',
      );

      await _pumpBackupPage(
        tester,
        isAndroid: true,
        estimateBackupSize: () async => 5 * 1024 * 1024,
        listStoredBackups: () async => [snapshot],
      );

      expect(find.byType(EditorialScaffold), findsOneWidget);
      expect(
        find.widgetWithText(
          EditorialSectionLabel,
          UserStorage.l10n.automaticBackup,
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(
          EditorialSectionLabel,
          UserStorage.l10n.manualBackupAndRestore,
        ),
        findsOneWidget,
      );

      expect(
        tester
            .getSize(find.byKey(const ValueKey('backup-location-row')))
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('auto-backup-retention-menu')))
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('auto-backup-max-size-menu')))
            .height,
        greaterThanOrEqualTo(48),
      );

      await _scrollUntilVisible(tester, find.text(snapshot.name));

      expect(
        find.widgetWithText(
          EditorialSectionLabel,
          UserStorage.l10n.storedBackups,
        ),
        findsOneWidget,
      );

      final restoreSize = tester.getSize(
        find.byKey(const ValueKey('backup-restore-target-check')),
      );
      final deleteSize = tester.getSize(
        find.byKey(const ValueKey('backup-delete-target-check')),
      );
      expect(restoreSize.width, greaterThanOrEqualTo(48));
      expect(restoreSize.height, greaterThanOrEqualTo(48));
      expect(deleteSize.width, greaterThanOrEqualTo(48));
      expect(deleteSize.height, greaterThanOrEqualTo(48));

      // Verify no BoxShadow exists inside BackupRestorePage.
      final decoratedBoxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: find.byType(BackupRestorePage),
          matching: find.byType(DecoratedBox),
        ),
      );
      for (final box in decoratedBoxes) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow ?? const [], isEmpty);
        }
      }
    },
  );

  testWidgets('renders cleanly at 2.0x text scale without overflow', (
    tester,
  ) async {
    final snapshot = BackupSnapshot(
      id: 'scale-check',
      name: 'memex_auto_2026-12-15T10-00-00.memex',
      createdAt: DateTime(2026, 12, 15, 10),
      sizeBytes: 5 * 1024 * 1024,
      filePath: '/tmp/memex_auto_2026-12-15T10-00-00.memex',
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(2.0),
          ),
          child: BackupRestorePage(
            isAndroidOverride: true,
            estimateBackupSize: () async => 5 * 1024 * 1024,
            currentBackupLocationLabel: () async => '/tmp/Backups',
            listStoredBackups: () async => [snapshot],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'restore timeout shows localized message with retry SnackBarAction',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();
      await UserStorage.saveUser('backup-test-user');

      const autoName = 'memex_auto_2026-05-15T10-00-00.memex';
      final autoSnapshot = BackupSnapshot(
        id: 'auto',
        name: autoName,
        createdAt: DateTime(2026, 5, 15, 10),
        sizeBytes: 3,
        filePath: '/tmp/$autoName',
      );
      var restoreAttempts = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BackupRestorePage(
            isAndroidOverride: false,
            estimateBackupSize: () async => 0,
            currentBackupLocationLabel: () async => '/tmp/Backups',
            listStoredBackups: () async => [autoSnapshot],
            restoreStoredBackup: (snapshot, {onProgress}) async {
              restoreAttempts += 1;
              if (restoreAttempts == 1) {
                throw const ActiveTasksTimeoutException(
                  timeout: Duration(seconds: 30),
                  activeTaskCount: 1,
                );
              }
              return true;
            },
            onResetRootShell: () {},
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      await _scrollUntilVisible(tester, find.text(autoName));
      await tester.tap(find.byTooltip(UserStorage.l10n.restoreThisBackup));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserStorage.l10n.confirm));
      await tester.pumpAndSettle();

      expect(restoreAttempts, 1);
      expect(
        find.text(UserStorage.l10n.backgroundTasksStillRunningError),
        findsOneWidget,
      );
      expect(find.textContaining('ActiveTasksTimeoutException'), findsNothing);
      expect(find.text(UserStorage.l10n.retry), findsOneWidget);

      await tester.tap(find.text(UserStorage.l10n.retry));
      await tester.pumpAndSettle();

      expect(restoreAttempts, 2);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(UserStorage.l10n.restoreComplete),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'exports journal as Markdown zip with progress feedback and share handoff',
    (tester) async {
      final exportCompleter = Completer<JournalMarkdownExportResult>();
      JournalMarkdownExportProgressCallback? capturedProgress;
      String? sharedPath;
      String? sharedMimeType;

      await _pumpBackupPage(
        tester,
        exportMarkdownArchive: ({onProgress}) {
          capturedProgress = onProgress;
          return exportCompleter.future;
        },
        shareExportedFile: (filePath, {required mimeType}) async {
          sharedPath = filePath;
          sharedMimeType = mimeType;
        },
      );

      final rowFinder = find.byKey(const ValueKey('export-markdown-row'));
      await _scrollUntilVisible(tester, rowFinder);

      expect(find.text(UserStorage.l10n.exportAsMarkdown), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.exportAsMarkdownDescription),
        findsOneWidget,
      );
      expect(tester.getSize(rowFinder).height, greaterThanOrEqualTo(48));

      await tester.tap(rowFinder);
      await tester.pump();

      expect(
        find.text(UserStorage.l10n.exportMarkdownProgressScanningEntries),
        findsOneWidget,
      );

      capturedProgress?.call(
        JournalMarkdownExportProgressStage.packingArchive,
      );
      await tester.pump();
      expect(
        find.text(UserStorage.l10n.exportMarkdownProgressPackingArchive),
        findsOneWidget,
      );

      exportCompleter.complete(
        const JournalMarkdownExportResult(
          archivePath: '/tmp/segunda_mente_markdown_2026-05-16T09-30-00.zip',
          entryCount: 3,
          knowledgeCount: 2,
          assetCount: 1,
          sizeBytes: 1024,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(UserStorage.l10n.exportMarkdownComplete),
        findsOneWidget,
      );
      expect(
        sharedPath,
        '/tmp/segunda_mente_markdown_2026-05-16T09-30-00.zip',
      );
      expect(sharedMimeType, JournalMarkdownExportService.zipMimeType);
    },
  );

  testWidgets(
    'shows localized Portuguese empty-journal message without sharing when workspace has no entries',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();
      await UserStorage.saveUser('backup-test-user');

      var shareCalled = false;

      await _pumpBackupPage(
        tester,
        exportMarkdownArchive: ({onProgress}) async {
          throw const EmptyJournalExportException();
        },
        shareExportedFile: (filePath, {required mimeType}) async {
          shareCalled = true;
        },
      );

      final rowFinder = find.byKey(const ValueKey('export-markdown-row'));
      await _scrollUntilVisible(tester, rowFinder);

      expect(find.text('Exportar como Markdown'), findsOneWidget);

      await tester.tap(rowFinder);
      await tester.pumpAndSettle();

      expect(shareCalled, isFalse);
      expect(find.text(UserStorage.l10n.exportMarkdownEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-status-banner')), findsNothing);
    },
  );

  testWidgets(
    'exports journal as PDF with date-range dialog, progress, busy-state disabling, and share handoff',
    (tester) async {
      final exportCompleter = Completer<JournalPdfExportResult>();
      JournalPdfExportOptions? capturedOptions;
      JournalPdfExportProgressCallback? capturedProgress;
      String? sharedPath;
      String? sharedMimeType;

      await _pumpBackupPage(
        tester,
        now: () => DateTime(2026, 5, 16, 10, 0),
        exportPdfBook: ({
          options = const JournalPdfExportOptions(),
          onProgress,
        }) {
          capturedOptions = options;
          capturedProgress = onProgress;
          return exportCompleter.future;
        },
        shareExportedFile: (filePath, {required mimeType}) async {
          sharedPath = filePath;
          sharedMimeType = mimeType;
        },
      );

      final pdfRowFinder = find.byKey(const ValueKey('export-pdf-row'));
      await _scrollUntilVisible(tester, pdfRowFinder);

      expect(find.text(UserStorage.l10n.exportAsPdf), findsOneWidget);
      expect(tester.getSize(pdfRowFinder).height, greaterThanOrEqualTo(48));

      await tester.tap(pdfRowFinder);
      await tester.pumpAndSettle();

      expect(find.text(UserStorage.l10n.exportPdfDialogTitle), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('export-pdf-range-30d')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('export-pdf-confirm')));
      await tester.pump();

      expect(capturedOptions?.startDate, DateTime(2026, 4, 17));
      expect(capturedOptions?.endDate, DateTime(2026, 5, 16));
      expect(
        find.text(UserStorage.l10n.exportPdfProgressScanningEntries),
        findsOneWidget,
      );

      // Busy state disables Markdown export row while PDF export is running.
      final markdownRow = tester.widget<EditorialRow>(
        find.byKey(const ValueKey('export-markdown-row')),
      );
      expect(markdownRow.onTap, isNull);

      capturedProgress?.call(JournalPdfExportProgressStage.compilingPdf);
      await tester.pump();
      expect(
        find.text(UserStorage.l10n.exportPdfProgressCompilingPdf),
        findsOneWidget,
      );

      exportCompleter.complete(
        const JournalPdfExportResult(
          pdfPath: '/tmp/segunda_mente_journal_2026-05-16T10-00-00.pdf',
          entryCount: 4,
          sizeBytes: 4096,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(UserStorage.l10n.exportPdfComplete),
        findsOneWidget,
      );
      expect(
        sharedPath,
        '/tmp/segunda_mente_journal_2026-05-16T10-00-00.pdf',
      );
      expect(sharedMimeType, JournalPdfExportService.pdfMimeType);
    },
  );

  testWidgets(
    'shows informational toast without sharing when PDF export range has no entries',
    (tester) async {
      var shareCalled = false;

      await _pumpBackupPage(
        tester,
        exportPdfBook: ({
          options = const JournalPdfExportOptions(),
          onProgress,
        }) async {
          throw const EmptyJournalExportException();
        },
        shareExportedFile: (filePath, {required mimeType}) async {
          shareCalled = true;
        },
      );

      final pdfRowFinder = find.byKey(const ValueKey('export-pdf-row'));
      await _scrollUntilVisible(tester, pdfRowFinder);
      await tester.tap(pdfRowFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('export-pdf-confirm')));
      await tester.pumpAndSettle();

      expect(shareCalled, isFalse);
      expect(find.text(UserStorage.l10n.exportPdfEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('backup-status-banner')), findsNothing);
    },
  );

  testWidgets(
    'PDF export range dialog uses dialogTheme surface, 48dp radio rows with semantics, and no overflow at 1.5x text scale',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true).copyWith(
              dialogTheme: const DialogThemeData(
                backgroundColor: AppColors.surface,
              ),
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.5),
              ),
              child: child!,
            ),
            home: BackupRestorePage(
              isAndroidOverride: false,
              estimateBackupSize: () async => 0,
              currentBackupLocationLabel: () async => '/tmp/Backups',
              listStoredBackups: () async => const [],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pdfRowFinder = find.byKey(const ValueKey('export-pdf-row'));
        await _scrollUntilVisible(tester, pdfRowFinder);
        await tester.tap(pdfRowFinder);
        await tester.pumpAndSettle();

        // AlertDialog does not override backgroundColor to pure black; inherits dialogTheme AppColors.surface.
        final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(dialog.backgroundColor, isNull);
        final themeDialogBg = Theme.of(
          tester.element(find.byType(AlertDialog)),
        ).dialogTheme.backgroundColor;
        expect(themeDialogBg, AppColors.surface);

        // Verify 48dp minimum height and mutually-exclusive radio semantics on preset rows.
        for (final keyName in [
          'export-pdf-range-all',
          'export-pdf-range-30d',
          'export-pdf-range-year',
          'export-pdf-range-custom',
        ]) {
          final rowFinder = find.byKey(ValueKey(keyName));
          expect(tester.getSize(rowFinder).height, greaterThanOrEqualTo(48));
        }

        final allSemantics = tester.getSemantics(
          find.ancestor(
            of: find.byKey(const ValueKey('export-pdf-range-all')),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Semantics &&
                  w.properties.inMutuallyExclusiveGroup == true,
            ),
          ),
        );
        expect(allSemantics.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(allSemantics.flagsCollection.isSelected, Tristate.isTrue);

        // Select custom preset and verify vertical date buttons render cleanly at 1.5x scale with >=48dp height.
        await tester.tap(find.byKey(const ValueKey('export-pdf-range-custom')));
        await tester.pumpAndSettle();

        final startBtn = find.byKey(const ValueKey('export-pdf-custom-start'));
        final endBtn = find.byKey(const ValueKey('export-pdf-custom-end'));
        expect(startBtn, findsOneWidget);
        expect(endBtn, findsOneWidget);
        expect(tester.getSize(startBtn).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(endBtn).height, greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'shows explicit loading state while stored backups load and transitions to true empty state',
    (tester) async {
      final backupsCompleter = Completer<List<BackupSnapshot>>();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BackupRestorePage(
            isAndroidOverride: false,
            estimateBackupSize: () async => 2048,
            currentBackupLocationLabel: () async => '/tmp/Backups',
            listStoredBackups: () => backupsCompleter.future,
          ),
        ),
      );
      await tester.pump();

      await _scrollUntilVisible(
        tester,
        find.byKey(const ValueKey('stored-backups-loading')),
      );
      expect(
          find.byKey(const ValueKey('stored-backups-loading')), findsOneWidget);
      expect(find.text(UserStorage.l10n.noStoredBackups), findsNothing);

      // Refresh button is disabled while loading.
      final refreshBtn = tester.widget<IconButton>(
        find.byKey(const ValueKey('stored-backups-refresh')),
      );
      expect(refreshBtn.onPressed, isNull);

      backupsCompleter.complete(const []);
      await tester.pumpAndSettle();

      expect(
          find.byKey(const ValueKey('stored-backups-loading')), findsNothing);
      expect(find.text(UserStorage.l10n.noStoredBackups), findsOneWidget);
    },
  );

  testWidgets(
    'isolates estimateBackupSize failure so stored backups still render',
    (tester) async {
      final snapshot = BackupSnapshot(
        id: 'snap-1',
        name: 'memex_auto_2026-05-15T10-00-00.memex',
        createdAt: DateTime(2026, 5, 15, 10),
        sizeBytes: 1024,
        filePath: '/tmp/memex_auto_2026-05-15T10-00-00.memex',
      );

      await _pumpBackupPage(
        tester,
        estimateBackupSize: () async => throw Exception('disk read error'),
        listStoredBackups: () async => [snapshot],
      );

      expect(
          find.byKey(const ValueKey('estimated-size-error')), findsOneWidget);
      expect(
          find.text(UserStorage.l10n.estimatedSizeLoadError), findsOneWidget);

      await _scrollUntilVisible(tester, find.text(snapshot.name));
      expect(find.text(snapshot.name), findsOneWidget);
      expect(find.text(UserStorage.l10n.noStoredBackups), findsNothing);
    },
  );

  testWidgets(
    'shows inline error with Retry when listStoredBackups fails and recovers on Retry tap',
    (tester) async {
      var attempts = 0;
      final snapshot = BackupSnapshot(
        id: 'recovered-1',
        name: 'memex_backup_recovered.memex',
        createdAt: DateTime(2026, 5, 16, 12),
        sizeBytes: 4096,
        filePath: '/tmp/memex_backup_recovered.memex',
      );

      await _pumpBackupPage(
        tester,
        estimateBackupSize: () async => 4096,
        listStoredBackups: () async {
          attempts += 1;
          if (attempts == 1) {
            throw Exception('SAF permission revoked');
          }
          return [snapshot];
        },
      );

      await _scrollUntilVisible(
        tester,
        find.byKey(const ValueKey('stored-backups-error')),
      );
      expect(
          find.byKey(const ValueKey('stored-backups-error')), findsOneWidget);
      expect(
          find.text(UserStorage.l10n.storedBackupsLoadError), findsOneWidget);
      expect(find.text(UserStorage.l10n.noStoredBackups), findsNothing);

      await tester.tap(find.byKey(const ValueKey('stored-backups-retry')));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byKey(const ValueKey('stored-backups-error')), findsNothing);
      expect(find.text(snapshot.name), findsOneWidget);
    },
  );
}

Future<void> _pumpBackupPage(
  WidgetTester tester, {
  bool isAndroid = false,
  Future<int> Function()? estimateBackupSize,
  Future<BackupLocationInfo> Function()? currentBackupLocationInfo,
  Future<List<BackupSnapshot>> Function()? listStoredBackups,
  AutoBackupCreator? createAutoBackup,
  StoredBackupDeleter? deleteStoredBackup,
  MarkdownArchiveExporter? exportMarkdownArchive,
  PdfBookExporter? exportPdfBook,
  ExportedFileSharer? shareExportedFile,
  DateTime Function()? now,
  Future<void> Function()? pruneAutoBackups,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: BackupRestorePage(
        isAndroidOverride: isAndroid,
        estimateBackupSize: estimateBackupSize ?? () async => 0,
        currentBackupLocationInfo: currentBackupLocationInfo,
        currentBackupLocationLabel: () async => '/tmp/Backups',
        listStoredBackups: listStoredBackups ?? () async => const [],
        createAutoBackup: createAutoBackup,
        deleteStoredBackup: deleteStoredBackup,
        exportMarkdownArchive: exportMarkdownArchive,
        exportPdfBook: exportPdfBook,
        shareExportedFile: shareExportedFile,
        now: now,
        pruneAutoBackups: pruneAutoBackups,
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump();
}

Future<void> _scrollUntilVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump(const Duration(milliseconds: 100));
}
