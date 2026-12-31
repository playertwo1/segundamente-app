import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_logger_service.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/memex_cloud_service.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/widgets/log_viewer_page.dart';
import 'package:memex/ui/settings/widgets/memex_auth_section.dart';
import 'package:memex/ui/settings/widgets/model_config_edit_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('memex_contrast_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      switch (call.method) {
        case 'getApplicationDocumentsDirectory':
          return tempDir.path;
        default:
          return null;
      }
    });

    await UserStorage.initL10n();
    await MemexCloudService.instance.logout();
  });

  tearDown(() async {
    await LocalAssetServer.stopServer();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
      'ModelConfigEditPage uses amber save icon and dark capability chips',
      (tester) async {
    // Phone height: the large title takes one more line than the old bar.
    tester.view.physicalSize = const Size(2400, 2300);
    addTearDown(tester.view.reset);
    const config = LLMConfig(
      key: 'openai-main',
      type: LLMConfig.typeChatCompletion,
      modelId: 'gpt-4o-mini',
      apiKey: 'sk-test-key',
      baseUrl: 'https://api.openai.com/v1',
    );
    await tester.runAsync(() async {
      await UserStorage.saveLLMConfigs([config]);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const ModelConfigEditPage(config: config),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Selected capability chip (Text) uses dark warm surface with amber border.
    final textChipContainer = tester.widget<AnimatedContainer>(
      find.ancestor(
        of: find.text(UserStorage.l10n.testTypeText),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final selectedDecoration = textChipContainer.decoration! as BoxDecoration;
    expect(selectedDecoration.color, AppColors.iconBgLight);
    expect((selectedDecoration.border! as Border).top.color, AppColors.primary);

    // Unselected capability chip (Streaming) uses dark AMOLED surface, not white.
    final streamingChipContainer = tester.widget<AnimatedContainer>(
      find.ancestor(
        of: find.text(UserStorage.l10n.testTypeStreaming),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final unselectedDecoration =
        streamingChipContainer.decoration! as BoxDecoration;
    expect(unselectedDecoration.color, AppColors.surface);
    expect(unselectedDecoration.color, isNot(Colors.white));

    // Editing a field highlights the AppBar save icon in amber (not blue).
    final baseUrlField = find.widgetWithText(
      TextFormField,
      'https://api.openai.com/v1',
    );
    await tester.enterText(baseUrlField, 'https://api.openai.com/v2');
    await tester.pump();

    final saveIcon = tester.widget<Icon>(find.byIcon(Icons.save));
    expect(saveIcon.color, AppColors.primary);
    expect(saveIcon.color, isNot(Colors.blue.shade700));

    // Dispose widget tree cleanly to stop repeating save animation.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'LogViewerPage renders search, file selector, and log levels with AMOLED contrast',
      (tester) async {
    await tester.runAsync(() async {
      await FileLoggerService.instance.initialize();
      final logsDir = Directory('${tempDir.path}/logs');
      await logsDir.create(recursive: true);
      final logFile = File('${logsDir.path}/app_2026-12-13.log');
      await logFile.writeAsString(
        '[2026-12-13 10:00:00.000] INFO : Standard diagnostic message\n'
        '[2026-12-13 10:00:01.000] WARNING: Slow model response\n'
        '[2026-12-13 10:00:02.000] SEVERE: Connection failed\n',
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const LogViewerPage(),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
    }

    // File selector dropdown uses ivory text on dark surface.
    final fileDropdown =
        tester.widget<DropdownButton<File>>(find.byType(DropdownButton<File>));
    expect(fileDropdown.style?.color, AppColors.textPrimary);
    expect(fileDropdown.dropdownColor, AppColors.surface);

    // Log lines render with high-contrast semantic/ivory colors.
    final infoText = tester.widget<Text>(
      find.text('[2026-12-13 10:00:00.000] INFO : Standard diagnostic message'),
    );
    expect(infoText.style?.color, AppColors.textPrimary);

    final warnText = tester.widget<Text>(
      find.text('[2026-12-13 10:00:01.000] WARNING: Slow model response'),
    );
    expect(warnText.style?.color, AppColors.warning);

    final severeText = tester.widget<Text>(
      find.text('[2026-12-13 10:00:02.000] SEVERE: Connection failed'),
    );
    expect(severeText.style?.color, AppColors.danger);

    // Opening search shows a TextField with ivory text.
    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    final searchField = tester.widget<TextField>(find.byType(TextField));
    expect(searchField.style?.color, AppColors.textPrimary);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'MemexAuthSection renders account summary, low balance notice, and pricing sheet on dark AMOLED surfaces',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'memex_cloud_auth_token': 'test-token',
      'memex_cloud_user_id': 42,
      'memex_cloud_username': 'amoled_tester',
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: MemexAuthSection(),
          ),
        ),
      ),
    );

    // Initial loading skeleton uses dark surface instead of light grey.
    final skeletonContainers = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) => c.decoration is BoxDecoration)
        .map((c) => (c.decoration! as BoxDecoration).color)
        .whereType<Color>()
        .toList();
    expect(skeletonContainers, contains(AppColors.surface));
    expect(skeletonContainers, isNot(contains(const Color(0xFFEDEDF2))));

    // Finish async init (HTTP returns non-200 in test env, so balance is 0).
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text('amoled_tester'), findsOneWidget);

    // Account summary card uses dark AppColors.surface.
    final summaryContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('amoled_tester'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (summaryContainer.decoration! as BoxDecoration).color,
      AppColors.surface,
    );

    // Low balance notice uses dark warningSurface and warningBorder.
    final lowBalanceContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text(UserStorage.l10n.memexTopUp),
            matching: find.byType(Container),
          )
          .first,
    );
    final lowBalanceDec = lowBalanceContainer.decoration! as BoxDecoration;
    expect(lowBalanceDec.color, AppColors.warningSurface);
    expect(
        (lowBalanceDec.border! as Border).top.color, AppColors.warningBorder);

    // Open pricing bottom sheet and verify dark sheet + amber selected plan tile.
    await tester.tap(find.text(UserStorage.l10n.memexTopUpButton));
    await tester.pumpAndSettle();

    final sheetContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text(UserStorage.l10n.memexTopUpChooseAmount),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (sheetContainer.decoration! as BoxDecoration).color,
      AppColors.surface,
    );

    // Default selected plan ($5) uses amber accent on dark iconBgLight surface.
    final selectedPlanMaterial = tester.widget<Material>(
      find
          .ancestor(
            of: find.text('\$5'),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(selectedPlanMaterial.color, AppColors.iconBgLight);

    // Unselected plan ($20) uses dark AMOLED background instead of white.
    final unselectedPlanMaterial = tester.widget<Material>(
      find
          .ancestor(
            of: find.text('\$20'),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(unselectedPlanMaterial.color, AppColors.background);
    expect(unselectedPlanMaterial.color, isNot(Colors.white));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
