// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/onboarding_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/user_setup/widgets/user_setup_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets(
    'renders Restore Backup secondary action below Continue with >=48dp targets',
    (tester) async {
      await _pumpUserSetup(tester);

      final continueButton = find.widgetWithText(
        ElevatedButton,
        UserStorage.l10n.startUsing,
      );
      final restoreButton = find.text(UserStorage.l10n.restoreBackup);
      final orDivider = find.text(UserStorage.l10n.orDivider);
      final hintText = find.text(UserStorage.l10n.restoreBackupOnboardingHint);

      expect(continueButton, findsOneWidget);
      expect(restoreButton, findsOneWidget);
      expect(orDivider, findsOneWidget);
      expect(hintText, findsOneWidget);

      final continueRect = tester.getRect(continueButton);
      final restoreButtonFinder = find.ancestor(
        of: restoreButton,
        matching: find.byType(OutlinedButton),
      );
      final restoreRect = tester.getRect(restoreButtonFinder);

      expect(continueRect.height, greaterThanOrEqualTo(48));
      expect(restoreRect.height, greaterThanOrEqualTo(48));
      expect(restoreRect.top, greaterThan(continueRect.bottom));

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.background);
    },
  );

  testWidgets(
    'tapping Restore Backup picks file, confirms fresh-install dialog, restores, marks onboarding complete, and resets root shell',
    (tester) async {
      String? inspectedPath;
      String? restoredPath;
      var rootResetCount = 0;

      await _pumpUserSetup(
        tester,
        pickBackupFile: () async => '/tmp/my_journal.memex',
        inspectBackup: (path) async {
          inspectedPath = path;
          return _sampleBackupInfo(path);
        },
        restoreBackup: (path, {onProgress}) async {
          restoredPath = path;
          onProgress?.call(BackupProgressStage.restoringSettings);
          onProgress?.call(BackupProgressStage.restoringWorkspace);
          return true;
        },
        onResetRootShell: () => rootResetCount++,
      );

      final restoreFinder = find.text(UserStorage.l10n.restoreBackup);
      await tester.ensureVisible(restoreFinder);
      await tester.tap(restoreFinder);
      await _pumpFrames(tester);

      expect(inspectedPath, '/tmp/my_journal.memex');
      expect(
        find.text(UserStorage.l10n.confirmRestoreFreshInstallMessage),
        findsOneWidget,
      );
      expect(find.text('1.0.30+113'), findsOneWidget);

      await tester.tap(find.text(UserStorage.l10n.confirm));
      await _pumpFrames(tester);

      expect(restoredPath, '/tmp/my_journal.memex');
      expect(find.text(UserStorage.l10n.restoreComplete), findsOneWidget);

      await tester.tap(find.text(UserStorage.l10n.ok));
      await _pumpFrames(tester);

      expect(await OnboardingService.isOnboardingComplete(), isTrue);
      expect(rootResetCount, 1);
    },
  );

  testWidgets(
    'rejects invalid file extension and keeps UserSetupScreen usable',
    (tester) async {
      var inspected = false;
      await _pumpUserSetup(
        tester,
        pickBackupFile: () async => '/tmp/notes.txt',
        inspectBackup: (_) async {
          inspected = true;
          return _sampleBackupInfo('/tmp/notes.txt');
        },
      );

      final restoreFinder = find.text(UserStorage.l10n.restoreBackup);
      await tester.ensureVisible(restoreFinder);
      await tester.tap(restoreFinder);
      await _pumpFrames(tester);

      expect(inspected, isFalse);
      expect(find.text(UserStorage.l10n.invalidBackupFile), findsOneWidget);
      expect(find.text(UserStorage.l10n.restoreBackup), findsOneWidget);
      expect(await OnboardingService.isOnboardingComplete(), isFalse);
    },
  );

  testWidgets(
    'failed restore shows error and leaves UserSetupScreen usable without completing onboarding',
    (tester) async {
      var rootResetCount = 0;
      await _pumpUserSetup(
        tester,
        pickBackupFile: () async => '/tmp/corrupt.memex',
        inspectBackup: (path) async => _sampleBackupInfo(path),
        restoreBackup: (_, {onProgress}) async {
          throw const FormatException('Corrupt archive');
        },
        onResetRootShell: () => rootResetCount++,
      );

      final restoreFinder = find.text(UserStorage.l10n.restoreBackup);
      await tester.ensureVisible(restoreFinder);
      await tester.tap(restoreFinder);
      await _pumpFrames(tester);

      await tester.tap(find.text(UserStorage.l10n.confirm));
      await _pumpFrames(tester);

      expect(rootResetCount, 0);
      expect(await OnboardingService.isOnboardingComplete(), isFalse);
      expect(find.text(UserStorage.l10n.restoreBackup), findsOneWidget);
      expect(find.textContaining('Corrupt archive'), findsOneWidget);
    },
  );

  testWidgets(
    'keyboard done action submits with skipAiSetup: true just like Continue button',
    (tester) async {
      await _pumpUserSetup(tester);

      await tester.enterText(find.byType(TextFormField), 'alex_test');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await _pumpFrames(tester);

      expect(await UserStorage.getUserId(), 'alex_test');
      expect(find.text('AI Service Setup'), findsNothing);
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _pumpUserSetup(
  WidgetTester tester, {
  Future<String?> Function()? pickBackupFile,
  Future<BackupFileInfo> Function(String path)? inspectBackup,
  Future<bool> Function(String path, {BackupProgressCallback? onProgress})?
      restoreBackup,
  VoidCallback? onResetRootShell,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.amoledTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: UserSetupScreen(
        onUserCreated: () {},
        pickBackupFile: pickBackupFile,
        inspectBackup: inspectBackup,
        restoreBackup: restoreBackup,
        onResetRootShell: onResetRootShell,
      ),
    ),
  );
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await _pumpFrames(tester);
}

BackupFileInfo _sampleBackupInfo(String path) {
  return BackupFileInfo(
    path: path,
    sizeBytes: 4096,
    manifest: BackupManifest(
      format: 'memex.backup',
      backupSchemaVersion: BackupService.currentBackupSchemaVersion,
      createdAt: DateTime.utc(2026, 6, 1, 10, 0),
      appVersion: '1.0.30',
      buildNumber: '113',
      flavor: 'global',
      platform: 'android',
    ),
  );
}
