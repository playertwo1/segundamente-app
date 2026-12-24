import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/file_logger_service.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/settings/widgets/log_viewer_page.dart';
import 'package:memex/utils/user_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

class _FakePathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProviderPlatform(this.rootPath);

  final String rootPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => rootPath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late PathProviderPlatform originalPathProvider;

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    tempDir = await Directory.systemTemp.createTemp('log_viewer_contrast_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);

    await FileLoggerService.instance.initialize();

    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final logFile = File('${tempDir.path}/logs/app_$today.log');
    await logFile.writeAsString(
      [
        '[$today 10:00:00.000] INFO : Routine startup message',
        '[$today 10:00:01.000] WARNING: Slow network response',
        '[$today 10:00:02.000] SEVERE: Unhandled sync failure',
      ].join('\n'),
    );
  });

  tearDown(() async {
    await FileLoggerService.instance.dispose();
    PathProviderPlatform.instance = originalPathProvider;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
      'renders high-contrast log lines, dropdown, and search input under AMOLED theme',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        home: const LogViewerPage(),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.textContaining('Routine startup message').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.byType(DropdownButton<File>), findsOneWidget);

    final infoLine = tester.widget<Text>(
      find.textContaining('Routine startup message'),
    );
    expect(infoLine.style?.color, AppColors.textPrimary);
    expect(
      _contrastRatio(infoLine.style!.color!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );

    final warningLine = tester.widget<Text>(
      find.textContaining('Slow network response'),
    );
    expect(warningLine.style?.color, AppColors.warning);
    expect(
      _contrastRatio(warningLine.style!.color!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );

    final severeLine = tester.widget<Text>(
      find.textContaining('Unhandled sync failure'),
    );
    expect(severeLine.style?.color, AppColors.danger);
    expect(
      _contrastRatio(severeLine.style!.color!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );

    final fileDropdown = tester.widget<DropdownButton<File>>(
      find.byType(DropdownButton<File>),
    );
    expect(fileDropdown.dropdownColor, AppColors.surface);
    expect(fileDropdown.style?.color, AppColors.textPrimary);
    expect(
      _contrastRatio(fileDropdown.style!.color!, fileDropdown.dropdownColor!),
      greaterThanOrEqualTo(4.5),
    );

    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();

    final searchField = tester.widget<TextField>(find.byType(TextField));
    expect(searchField.style?.color, AppColors.textPrimary);
    expect(
      _contrastRatio(searchField.style!.color!, AppColors.background),
      greaterThanOrEqualTo(4.5),
    );

    expect(
      find.byKey(const ValueKey('log_viewer_privacy_curtain')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('log_viewer_privacy_toggle')));
    await tester.pump();
    final maskedOpacity = tester.widget<AnimatedOpacity>(
      find.byKey(const ValueKey('privacy_curtain_opacity')),
    );
    expect(maskedOpacity.opacity, 1.0);
  });
}
