import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/onboarding_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/main.dart'
    show RootShell, rootNavigatorKey, rootScaffoldMessengerKey;
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/main_screen/widgets/backup_intent_handler.dart';
import 'package:memex/ui/user_setup/widgets/user_setup_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:share_handler/share_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShareHandlerPlatform extends ShareHandlerPlatform {
  final StreamController<SharedMedia> controller =
      StreamController<SharedMedia>.broadcast();

  @override
  Future<SharedMedia?> getInitialSharedMedia() async => null;

  @override
  Future<void> resetInitialSharedMedia() async {}

  @override
  Stream<SharedMedia> get sharedMediaStream => controller.stream;

  Future<void> close() => controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  // Must stay first: the hooks are wired once per process.
  testWidgets(
    'finishing the setup wires persona edits to the Lumen sync right away',
    (tester) async {
      final shareHandler = _FakeShareHandlerPlatform();
      final characters = CharacterService.instance;
      addTearDown(shareHandler.close);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.amoledTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RootShell(
            backupIntentHandlerBuilder: (onBackupFileShared) =>
                BackupIntentHandler(
              logger: Logger('RootShellTest'),
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              onBackupFileShared: onBackupFileShared,
              consumeInitialBackupPath: () async => null,
              backupPathStream: const Stream.empty(),
              shareHandler: shareHandler,
            ),
            mainScreenBuilder: (_) => const Scaffold(
              body: Center(child: Text('Main Timeline')),
            ),
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await _pumpFrames(tester);
      expect(characters.onCharacterChanged, isNull);

      tester
          .widget<UserSetupScreen>(find.byType(UserSetupScreen))
          .onUserCreated();
      await _pumpFrames(tester);

      expect(find.text('Main Timeline'), findsOneWidget);
      expect(characters.onCharacterChanged, isNotNull);
      expect(characters.onCharacterDeleted, isNotNull);
    },
  );

  testWidgets(
    'RootShell handles initial .memex intent on fresh install, restores, marks onboarding complete, and opens MainScreen',
    (tester) async {
      final shareHandler = _FakeShareHandlerPlatform();
      addTearDown(shareHandler.close);

      String? restoredPath;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: rootNavigatorKey,
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          theme: AppTheme.amoledTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RootShell(
            inspectBackup: (path) async => _sampleBackupInfo(path),
            restoreBackup: (path, {onProgress}) async {
              restoredPath = path;
              onProgress?.call(BackupProgressStage.restoringSettings);
              await UserStorage.saveUser('restored-user');
              return true;
            },
            backupIntentHandlerBuilder: (onBackupFileShared) =>
                BackupIntentHandler(
              logger: Logger('RootShellTest'),
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              onBackupFileShared: onBackupFileShared,
              consumeInitialBackupPath: () async => '/tmp/launch_backup.memex',
              backupPathStream: const Stream.empty(),
              shareHandler: shareHandler,
            ),
            mainScreenBuilder: (_) => const Scaffold(
              body: Center(child: Text('Restored Main Timeline')),
            ),
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await _pumpFrames(tester);

      // Fresh-install confirm dialog should appear on top of UserSetupScreen.
      expect(find.byType(UserSetupScreen), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.confirmRestoreFreshInstallMessage),
        findsOneWidget,
      );

      await tester.tap(find.text(UserStorage.l10n.confirm));
      await _pumpFrames(tester);

      expect(restoredPath, '/tmp/launch_backup.memex');
      expect(find.text(UserStorage.l10n.restoreComplete), findsOneWidget);

      await tester.tap(find.text(UserStorage.l10n.ok));
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await _pumpFrames(tester);

      expect(await OnboardingService.isOnboardingComplete(), isTrue);
      expect(find.text('Restored Main Timeline'), findsOneWidget);
      expect(find.byType(UserSetupScreen), findsNothing);
    },
  );

  testWidgets(
    'RootShell handles streamed .memex share intent failure on fresh install and stays on UserSetupScreen',
    (tester) async {
      final shareHandler = _FakeShareHandlerPlatform();
      addTearDown(shareHandler.close);

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: rootNavigatorKey,
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          theme: AppTheme.amoledTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RootShell(
            inspectBackup: (path) async => _sampleBackupInfo(path),
            restoreBackup: (path, {onProgress}) async {
              throw const FormatException('Damaged backup');
            },
            backupIntentHandlerBuilder: (onBackupFileShared) =>
                BackupIntentHandler(
              logger: Logger('RootShellTest'),
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              onBackupFileShared: onBackupFileShared,
              consumeInitialBackupPath: () async => null,
              backupPathStream: const Stream.empty(),
              shareHandler: shareHandler,
            ),
            mainScreenBuilder: (_) => const Scaffold(
              body: Center(child: Text('Restored Main Timeline')),
            ),
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await _pumpFrames(tester);

      expect(find.byType(UserSetupScreen), findsOneWidget);

      shareHandler.controller.add(
        SharedMedia(
          attachments: [
            SharedAttachment(
              path: '/tmp/shared_corrupt.memex',
              type: SharedAttachmentType.file,
            ),
          ],
        ),
      );
      await _pumpFrames(tester);

      expect(
        find.text(UserStorage.l10n.confirmRestoreFreshInstallMessage),
        findsOneWidget,
      );

      await tester.tap(find.text(UserStorage.l10n.confirm));
      await _pumpFrames(tester);

      expect(await OnboardingService.isOnboardingComplete(), isFalse);
      expect(find.byType(UserSetupScreen), findsOneWidget);
      expect(find.text('Restored Main Timeline'), findsNothing);
      expect(find.textContaining('Damaged backup'), findsOneWidget);
    },
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

BackupFileInfo _sampleBackupInfo(String path) {
  return BackupFileInfo(
    path: path,
    sizeBytes: 8192,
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
