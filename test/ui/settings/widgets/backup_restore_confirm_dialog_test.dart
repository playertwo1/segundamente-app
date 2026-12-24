import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/settings/widgets/backup_restore_confirm_dialog.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('renders manifest metadata and confirms restore', (tester) async {
    bool? result;
    await _pumpDialogLauncher(
      tester,
      info: _manifestBackupInfo(sizeBytes: 1536),
      onResult: (value) => result = value,
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.confirmRestore), findsOneWidget);
    expect(find.text(UserStorage.l10n.confirmRestoreMessage), findsOneWidget);
    expect(find.text(UserStorage.l10n.backupImportCreatedAt), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.backupImportSourceVersion),
      findsOneWidget,
    );
    expect(find.text('1.0.30+113'), findsOneWidget);
    expect(find.text(UserStorage.l10n.backupImportFlavor), findsOneWidget);
    expect(find.text('globalEarly'), findsOneWidget);
    expect(find.text('1.5 KB'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('backup_restore_before_after')),
      findsOneWidget,
    );

    await tester.tap(find.text(UserStorage.l10n.confirm));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('renders legacy backup details and cancels restore', (
    tester,
  ) async {
    bool? result;
    await _pumpDialogLauncher(
      tester,
      info: const BackupFileInfo(
        path: '/tmp/legacy.memex',
        sizeBytes: 1024 * 1024,
        manifest: null,
      ),
      onResult: (value) => result = value,
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.backupLegacyFormat), findsOneWidget);
    expect(find.text('1.0 MB'), findsOneWidget);
    expect(find.text(UserStorage.l10n.backupImportFlavor), findsNothing);

    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('keeps long metadata readable in a scrollable dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpDialogLauncher(
      tester,
      info: _manifestBackupInfo(
        sizeBytes: 5 * 1024 * 1024,
        flavor: 'globalEarly-channel-with-a-very-long-internal-build-label',
      ),
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(
      find.text('globalEarly-channel-with-a-very-long-internal-build-label'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('formats byte and gigabyte sizes', (tester) async {
    await _pumpDialogLauncher(
      tester,
      info: _manifestBackupInfo(sizeBytes: 900),
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    expect(find.text('900 B'), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();

    await _pumpDialogLauncher(
      tester,
      info: _manifestBackupInfo(sizeBytes: 2 * 1024 * 1024 * 1024),
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    expect(find.text('2.0 GB'), findsOneWidget);
  });

  testWidgets('renders AMOLED surface and high-contrast text tokens', (
    tester,
  ) async {
    await _pumpDialogLauncher(
      tester,
      info: _manifestBackupInfo(sizeBytes: 1536),
    );

    await tester.tap(find.text('open dialog'));
    await tester.pumpAndSettle();

    final alertDialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(alertDialog.backgroundColor, isNull);

    final dialogMaterial = tester.widget<Material>(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(Material))
          .first,
    );
    final surfaceColor = dialogMaterial.color!;
    expect(surfaceColor, AppColors.surface);

    final labelText = tester.widget<Text>(
      find.text(UserStorage.l10n.backupImportSourceVersion),
    );
    expect(labelText.style?.color, AppColors.textSecondary);
    expect(
      _contrastRatio(labelText.style!.color!, surfaceColor),
      greaterThanOrEqualTo(4.5),
    );

    final valueText = tester.widget<Text>(find.text('1.0.30+113'));
    expect(valueText.style?.color, AppColors.textPrimary);
    expect(
      _contrastRatio(valueText.style!.color!, surfaceColor),
      greaterThanOrEqualTo(4.5),
    );

    final confirmButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, UserStorage.l10n.confirm),
    );
    final confirmColor = confirmButton.style?.foregroundColor?.resolve({});
    expect(confirmColor, AppColors.danger);
    expect(
      _contrastRatio(confirmColor!, surfaceColor),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets(
    'renders fresh-install copy and amber confirm action when isFreshInstall is true',
    (tester) async {
      bool? result;
      await _pumpDialogLauncher(
        tester,
        info: _manifestBackupInfo(sizeBytes: 2048),
        isFreshInstall: true,
        onResult: (value) => result = value,
      );

      await tester.tap(find.text('open dialog'));
      await tester.pumpAndSettle();

      expect(
        find.text(UserStorage.l10n.confirmRestoreFreshInstallMessage),
        findsOneWidget,
      );
      expect(find.text(UserStorage.l10n.confirmRestoreMessage), findsNothing);
      expect(find.text('1.0.30+113'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);

      final dialogMaterial = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      );
      final surfaceColor = dialogMaterial.color!;
      final confirmButton = tester.widget<TextButton>(
        find.widgetWithText(TextButton, UserStorage.l10n.confirm),
      );
      final confirmColor = confirmButton.style?.foregroundColor?.resolve({});
      expect(confirmColor, AppColors.primary);
      expect(
        _contrastRatio(confirmColor!, surfaceColor),
        greaterThanOrEqualTo(4.5),
      );

      await tester.tap(find.text(UserStorage.l10n.confirm));
      await tester.pumpAndSettle();

      expect(result, isTrue);
    },
  );
}

Future<void> _pumpDialogLauncher(
  WidgetTester tester, {
  required BackupFileInfo info,
  bool isFreshInstall = false,
  ValueChanged<bool?>? onResult,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.amoledTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                final result = await showDialog<bool>(
                  context: context,
                  builder: (_) => BackupRestoreConfirmDialog(
                    backupInfo: info,
                    isFreshInstall: isFreshInstall,
                  ),
                );
                onResult?.call(result);
              },
              child: const Text('open dialog'),
            );
          },
        ),
      ),
    ),
  );
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
}

BackupFileInfo _manifestBackupInfo({
  int sizeBytes = 1024,
  String flavor = 'globalEarly',
}) {
  return BackupFileInfo(
    path: '/tmp/backup.memex',
    sizeBytes: sizeBytes,
    manifest: BackupManifest(
      format: 'memex.backup',
      backupSchemaVersion: BackupService.currentBackupSchemaVersion,
      createdAt: DateTime.utc(2026, 5, 15, 2, 30),
      appVersion: '1.0.30',
      buildNumber: '113',
      flavor: flavor,
      platform: 'android',
    ),
  );
}
