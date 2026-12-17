import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/ui/settings/widgets/data_storage_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const testUserId = 'user-test-1';

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Future<void> initStoragePrefs({
    String language = 'en',
    StorageLocation initialLocation = StorageLocation.app,
    String? customPath,
  }) async {
    SharedPreferences.setMockInitialValues({
      'language': language,
      'user_id': testUserId,
      'memex_storage_location_$testUserId': initialLocation.index,
      if (customPath != null)
        'memex_custom_data_root_path_$testUserId': customPath,
    });
    await UserStorage.initL10n();
  }

  Future<void> pumpDataStoragePage(
    WidgetTester tester, {
    String language = 'en',
    StorageLocation initialLocation = StorageLocation.app,
    String? customPath,
    bool onboardingMode = false,
    bool isIOS = false,
    bool showCustomFolderOption = false,
    bool icloudAvailable = true,
    Future<String?> Function()? pickDirectoryPath,
    Future<bool> Function(String path)? verifyPathWritable,
    Future<void> Function()? createSafetySnapshot,
    Future<void> Function(String userId)? setWorkspaceStorageToApp,
    Future<void> Function(String userId, String path)?
        setWorkspaceStorageToCustom,
    Future<void> Function(String userId)? setWorkspaceStorageToICloud,
    Future<void> Function()? applyWorkspaceStorageChange,
    VoidCallback? onResetAndRecheck,
  }) async {
    await initStoragePrefs(
      language: language,
      initialLocation: initialLocation,
      customPath: customPath,
    );
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: DataStoragePage(
          onboardingMode: onboardingMode,
          isIOSOverride: isIOS,
          showCustomFolderOption: showCustomFolderOption,
          pickDirectoryPath: pickDirectoryPath,
          verifyPathWritable: verifyPathWritable,
          isICloudAvailable: () async => icloudAvailable,
          createSafetySnapshot: createSafetySnapshot ?? () async {},
          setWorkspaceStorageToApp: setWorkspaceStorageToApp,
          setWorkspaceStorageToCustom: setWorkspaceStorageToCustom,
          setWorkspaceStorageToICloud: setWorkspaceStorageToICloud,
          applyWorkspaceStorageChange:
              applyWorkspaceStorageChange ?? () async {},
          onResetAndRecheck: onResetAndRecheck ?? () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpFromLauncher(
    WidgetTester tester, {
    StorageLocation initialLocation = StorageLocation.app,
    bool onboardingMode = false,
    bool isIOS = false,
    bool showCustomFolderOption = false,
    bool icloudAvailable = true,
    Future<String?> Function()? pickDirectoryPath,
    Future<bool> Function(String path)? verifyPathWritable,
    Future<void> Function()? createSafetySnapshot,
    Future<void> Function(String userId)? setWorkspaceStorageToApp,
    Future<void> Function(String userId, String path)?
        setWorkspaceStorageToCustom,
    Future<void> Function(String userId)? setWorkspaceStorageToICloud,
    Future<void> Function()? applyWorkspaceStorageChange,
    VoidCallback? onResetAndRecheck,
    void Function(Object? result)? onResult,
  }) async {
    await initStoragePrefs(initialLocation: initialLocation);
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => DataStoragePage(
                        onboardingMode: onboardingMode,
                        isIOSOverride: isIOS,
                        showCustomFolderOption: showCustomFolderOption,
                        pickDirectoryPath: pickDirectoryPath,
                        verifyPathWritable: verifyPathWritable,
                        isICloudAvailable: () async => icloudAvailable,
                        createSafetySnapshot:
                            createSafetySnapshot ?? () async {},
                        setWorkspaceStorageToApp: setWorkspaceStorageToApp,
                        setWorkspaceStorageToCustom:
                            setWorkspaceStorageToCustom,
                        setWorkspaceStorageToICloud:
                            setWorkspaceStorageToICloud,
                        applyWorkspaceStorageChange:
                            applyWorkspaceStorageChange ?? () async {},
                        onResetAndRecheck: onResetAndRecheck ?? () {},
                      ),
                    ),
                  );
                  onResult?.call(result);
                },
                child: const Text('Open data storage'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open data storage'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
  }

  testWidgets('app storage switch succeeds and clears loading overlay',
      (WidgetTester tester) async {
    final pendingSwitch = Completer<void>();
    var applyCount = 0;
    var resetCount = 0;

    await pumpDataStoragePage(
      tester,
      initialLocation: StorageLocation.custom,
      customPath: '/storage/old',
      setWorkspaceStorageToApp: (_) => pendingSwitch.future,
      applyWorkspaceStorageChange: () async {
        applyCount += 1;
      },
      onResetAndRecheck: () {
        resetCount += 1;
      },
    );

    expect(
      find.text('Current: Device storage (custom folder)'),
      findsOneWidget,
    );

    await tester.tap(find.text('App storage'));
    await tester.pump();

    expect(find.text('Switching storage…'), findsOneWidget);

    pendingSwitch.complete();
    await tester.pumpAndSettle();

    expect(find.text('Switching storage…'), findsNothing);
    expect(find.text('Current: App storage'), findsOneWidget);
    expect(applyCount, 1);
    expect(resetCount, 1);
  });

  testWidgets(
      'app storage switch recovers on error, keeps previous location, and retries',
      (WidgetTester tester) async {
    var attempts = 0;

    await pumpDataStoragePage(
      tester,
      initialLocation: StorageLocation.custom,
      customPath: '/storage/previous',
      setWorkspaceStorageToApp: (_) async {
        attempts += 1;
        if (attempts == 1) {
          throw Exception('raw_internal_error_token');
        }
      },
    );

    await tester.tap(find.text('App storage'));
    await tester.pumpAndSettle();

    expect(find.text('Switching storage…'), findsNothing);
    expect(
      find.text('Current: Device storage (custom folder)'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Could not switch storage location. Your current storage was kept.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Exception:'), findsNothing);
    expect(find.textContaining('raw_internal_error_token'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Switching storage…'), findsNothing);
    expect(find.text('Current: App storage'), findsOneWidget);
  });

  testWidgets(
      'applyWorkspaceStorageChange error clears overlay and keeps previous selection',
      (WidgetTester tester) async {
    var resetCount = 0;

    await pumpDataStoragePage(
      tester,
      initialLocation: StorageLocation.custom,
      customPath: '/storage/previous',
      setWorkspaceStorageToApp: (_) async {},
      applyWorkspaceStorageChange: () async {
        throw StateError('router_reload_boom');
      },
      onResetAndRecheck: () {
        resetCount += 1;
      },
    );

    await tester.tap(find.text('App storage'));
    await tester.pumpAndSettle();

    expect(find.text('Switching storage…'), findsNothing);
    expect(
      find.text('Current: Device storage (custom folder)'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Could not switch storage location. Your current storage was kept.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('router_reload_boom'), findsNothing);
    expect(resetCount, 0);
  });

  testWidgets(
      'custom folder switch recovers on FileSystemException and retries to success',
      (WidgetTester tester) async {
    var attempts = 0;
    String? savedPath;

    await pumpDataStoragePage(
      tester,
      initialLocation: StorageLocation.app,
      showCustomFolderOption: true,
      pickDirectoryPath: () async => '/storage/emulated/0/SegundaMente',
      verifyPathWritable: (_) async => true,
      setWorkspaceStorageToCustom: (_, path) async {
        attempts += 1;
        if (attempts == 1) {
          throw const FileSystemException(
            'Permission denied',
            '/storage/emulated/0/SegundaMente',
          );
        }
        savedPath = path;
      },
    );

    await tester.tap(find.text('Device storage (custom folder)'));
    await tester.pumpAndSettle();

    expect(find.text('Switching storage…'), findsNothing);
    expect(find.text('Current: App storage'), findsOneWidget);
    expect(
      find.text(
        'Could not switch storage location. Your current storage was kept.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('FileSystemException'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(savedPath, '/storage/emulated/0/SegundaMente');
    expect(
      find.text('Current: Device storage (custom folder)'),
      findsOneWidget,
    );
    expect(find.text('/storage/emulated/0/SegundaMente'), findsWidgets);
  });

  testWidgets(
      'iCloud switch shows iCloud overlay, recovers on error, and retries to success',
      (WidgetTester tester) async {
    final firstAttempt = Completer<void>();
    var attempts = 0;

    await pumpDataStoragePage(
      tester,
      isIOS: true,
      icloudAvailable: true,
      initialLocation: StorageLocation.app,
      setWorkspaceStorageToICloud: (_) {
        attempts += 1;
        if (attempts == 1) {
          return firstAttempt.future;
        }
        return Future<void>.value();
      },
    );

    await tester.tap(find.text('Store in iCloud'));
    await tester.pump();

    expect(find.text('Switching to iCloud storage…'), findsOneWidget);

    firstAttempt.completeError(Exception('iCloud container unavailable'));
    await tester.pumpAndSettle();

    expect(find.text('Switching to iCloud storage…'), findsNothing);
    expect(find.text('Current: App storage'), findsOneWidget);
    expect(
      find.text(
        'Could not switch storage location. Your current storage was kept.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('iCloud container unavailable'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Switching to iCloud storage…'), findsNothing);
    expect(find.text('Current: Store in iCloud'), findsOneWidget);
  });

  testWidgets(
      'blocks back navigation and onboarding button while switching, then unlocks',
      (WidgetTester tester) async {
    final pendingSwitch = Completer<void>();
    Object? poppedResult;

    await pumpFromLauncher(
      tester,
      onboardingMode: true,
      isIOS: true,
      icloudAvailable: true,
      initialLocation: StorageLocation.app,
      setWorkspaceStorageToICloud: (_) => pendingSwitch.future,
      onResult: (result) => poppedResult = result,
    );

    final startButtonFinder =
        find.widgetWithText(ElevatedButton, UserStorage.l10n.startUsing);
    expect(
      tester.widget<ElevatedButton>(startButtonFinder).onPressed,
      isNotNull,
    );

    await tester.tap(find.text('Store in iCloud'));
    await tester.pump();

    expect(find.text('Switching to iCloud storage…'), findsOneWidget);

    final popScope = tester.widget<PopScope>(find.byType(PopScope));
    expect(popScope.canPop, isFalse);

    final disabledBackButtonFinder =
        find.byKey(const ValueKey('data-storage-back-button'));
    final disabledBackButton =
        tester.widget<IconButton>(disabledBackButtonFinder);
    expect(disabledBackButton.onPressed, isNull);

    expect(tester.widget<ElevatedButton>(startButtonFinder).onPressed, isNull);

    // Tapping the disabled AppBar back button must not pop.
    await tester.tap(disabledBackButtonFinder);
    await tester.pump();
    expect(find.byType(DataStoragePage), findsOneWidget);
    expect(find.text('Open data storage'), findsNothing);

    // Attempt system/programmatic back navigation while switching is active.
    await Navigator.of(
      tester.element(find.byType(DataStoragePage)),
    ).maybePop();
    await tester.pump();
    expect(find.byType(DataStoragePage), findsOneWidget);
    expect(find.text('Open data storage'), findsNothing);

    // Tapping the disabled onboarding button must not pop.
    await tester.tap(startButtonFinder);
    await tester.pump();
    expect(find.byType(DataStoragePage), findsOneWidget);
    expect(find.text('Open data storage'), findsNothing);

    // Finish switching -> controls re-enable.
    pendingSwitch.complete();
    await tester.pumpAndSettle();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
    expect(disabledBackButtonFinder, findsNothing);
    expect(
      tester.widget<ElevatedButton>(startButtonFinder).onPressed,
      isNotNull,
    );

    await tester.tap(startButtonFinder);
    await tester.pumpAndSettle();
    expect(find.text('Open data storage'), findsOneWidget);
    expect(poppedResult, isTrue);
  });

  testWidgets(
      'blocks back navigation during custom folder switch and unlocks after error',
      (WidgetTester tester) async {
    final pendingSwitch = Completer<void>();

    await pumpFromLauncher(
      tester,
      initialLocation: StorageLocation.app,
      showCustomFolderOption: true,
      pickDirectoryPath: () async => '/storage/custom',
      verifyPathWritable: (_) async => true,
      setWorkspaceStorageToCustom: (_, __) => pendingSwitch.future,
    );

    await tester.tap(find.text('Device storage (custom folder)'));
    await tester.pump();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    await Navigator.of(
      tester.element(find.byType(DataStoragePage)),
    ).maybePop();
    await tester.pump();
    expect(find.byType(DataStoragePage), findsOneWidget);
    expect(find.text('Open data storage'), findsNothing);

    pendingSwitch.completeError(const FileSystemException('Denied'));
    await tester.pumpAndSettle();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open data storage'), findsOneWidget);
  });

  testWidgets(
      'blocks back navigation and onboarding button during app storage switch',
      (WidgetTester tester) async {
    final pendingSwitch = Completer<void>();

    await pumpFromLauncher(
      tester,
      onboardingMode: true,
      initialLocation: StorageLocation.custom,
      setWorkspaceStorageToApp: (_) => pendingSwitch.future,
    );

    final startButtonFinder =
        find.widgetWithText(ElevatedButton, UserStorage.l10n.startUsing);

    await tester.tap(find.text('App storage'));
    await tester.pump();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    expect(tester.widget<ElevatedButton>(startButtonFinder).onPressed, isNull);
    await Navigator.of(
      tester.element(find.byType(DataStoragePage)),
    ).maybePop();
    await tester.pump();
    expect(find.byType(DataStoragePage), findsOneWidget);

    pendingSwitch.completeError(Exception('disk error'));
    await tester.pumpAndSettle();

    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
    expect(
      tester.widget<ElevatedButton>(startButtonFinder).onPressed,
      isNotNull,
    );
  });

  testWidgets('displays localized Portuguese error notice and retry action',
      (WidgetTester tester) async {
    await pumpDataStoragePage(
      tester,
      language: 'pt',
      initialLocation: StorageLocation.app,
      setWorkspaceStorageToApp: (_) async {
        throw Exception('internal failure');
      },
    );

    await tester.tap(find.text('Armazenamento do app'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Não foi possível alterar o local de armazenamento. Seu armazenamento atual foi mantido.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tentar novamente'), findsOneWidget);
    expect(find.textContaining('internal failure'), findsNothing);
  });
}
