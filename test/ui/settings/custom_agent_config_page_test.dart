import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/custom_agent_config_service.dart';
import 'package:memex/domain/models/custom_agent_config.dart';
import 'package:memex/domain/models/system_event.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/settings/widgets/custom_agent_config_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCustomAgentConfigService implements CustomAgentConfigService {
  Future<List<CustomAgentConfig>> Function(String userId)? onLoadAll;
  Future<void> Function(String userId, CustomAgentConfig config)?
      onSaveAndReload;
  Future<void> Function(String userId, String agentName)? onDeleteAndReload;
  Future<void> Function(String userId, String agentName)? onDelete;

  final List<CustomAgentConfig> configs;
  final List<String> deletedNames = [];

  _FakeCustomAgentConfigService({List<CustomAgentConfig>? initialConfigs})
      : configs = List<CustomAgentConfig>.from(initialConfigs ?? const []);

  @override
  Future<List<CustomAgentConfig>> loadAll(String userId) async {
    if (onLoadAll != null) {
      return onLoadAll!(userId);
    }
    return List<CustomAgentConfig>.from(configs);
  }

  @override
  Future<void> save(String userId, CustomAgentConfig config) async {
    configs.removeWhere((c) => c.agentName == config.agentName);
    configs.add(config);
  }

  @override
  Future<void> delete(String userId, String agentName) async {
    if (onDelete != null) {
      return onDelete!(userId, agentName);
    }
    deletedNames.add(agentName);
    configs.removeWhere((c) => c.agentName == agentName);
  }

  @override
  Future<void> registerAll(String userId) async {}

  @override
  Future<void> saveAndReload(String userId, CustomAgentConfig config) async {
    if (onSaveAndReload != null) {
      return onSaveAndReload!(userId, config);
    }
    await save(userId, config);
  }

  @override
  Future<void> deleteAndReload(String userId, String agentName) async {
    if (onDeleteAndReload != null) {
      return onDeleteAndReload!(userId, agentName);
    }
    await delete(userId, agentName);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'user_id': 'test-user',
      'language': 'en',
    });
    await UserStorage.initL10n();
  });

  Widget buildApp({required CustomAgentConfigService service}) {
    return MaterialApp(
      theme: AppTheme.amoledTheme,
      home: CustomAgentConfigPage(configService: service),
    );
  }

  CustomAgentConfig sampleAgent({
    String name = 'daily-digest',
    bool enabled = true,
  }) {
    return CustomAgentConfig(
      agentName: name,
      hostAgentType: HostAgentType.pure,
      skillDirectoryPath: '_UserSettings/skills/$name',
      workingDirectory: 'notes',
      eventType: SystemEventTypes.userInputSubmitted,
      executionMode: ExecutionMode.async_,
      enabled: enabled,
    );
  }

  testWidgets('shows loading indicator while loading and exits once resolved',
      (tester) async {
    final completer = Completer<List<CustomAgentConfig>>();
    final service = _FakeCustomAgentConfigService()
      ..onLoadAll = (_) => completer.future;

    await tester.pumpWidget(buildApp(service: service));
    await tester.pump();

    expect(find.byType(AgentLogoLoading), findsOneWidget);

    completer.complete([sampleAgent()]);
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(find.byType(AgentLogoLoading), findsNothing);
    expect(find.text('daily-digest'), findsOneWidget);
  });

  testWidgets(
      'null userId exits loading, renders inline error with Retry, and recovers',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    final service = _FakeCustomAgentConfigService(
      initialConfigs: [sampleAgent()],
    );

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.byType(AgentLogoLoading), findsNothing);
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.loadFailed), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);

    // Add button is disabled when there is no active user session.
    final addButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add),
    );
    expect(addButton.onPressed, isNull);

    // Set a valid userId and tap Retry.
    await UserStorage.saveUser('recovered-user');
    await tester.tap(find.text(l10n.retry));
    await tester.pumpAndSettle();

    expect(find.text(l10n.loadFailed), findsNothing);
    expect(find.text('daily-digest'), findsOneWidget);
  });

  testWidgets(
      'loadAll error exits loading, renders inline error with Retry, and recovers',
      (tester) async {
    var shouldFail = true;
    final service = _FakeCustomAgentConfigService(
      initialConfigs: [sampleAgent()],
    );
    service.onLoadAll = (_) async {
      if (shouldFail) {
        throw Exception('disk read error');
      }
      return List<CustomAgentConfig>.from(service.configs);
    };

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.byType(AgentLogoLoading), findsNothing);
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.loadFailed), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text(l10n.retry));
    await tester.pumpAndSettle();

    expect(find.text(l10n.loadFailed), findsNothing);
    expect(find.text('daily-digest'), findsOneWidget);
  });

  testWidgets('empty state renders CTA button that opens custom agent editor',
      (tester) async {
    final service = _FakeCustomAgentConfigService();

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.noCustomAgents), findsOneWidget);
    expect(find.text(l10n.newAgent), findsOneWidget);

    await tester.tap(find.text(l10n.newAgent));
    await tester.pumpAndSettle();

    // Editor page is open.
    expect(find.text(l10n.save), findsOneWidget);
    expect(find.text(l10n.agentName), findsOneWidget);
  });

  testWidgets(
      'delete confirmation button displays l10n.delete instead of l10n.deleted and deletes on confirm',
      (tester) async {
    final service = _FakeCustomAgentConfigService(
      initialConfigs: [sampleAgent()],
    );

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text(l10n.delete)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text(l10n.deleted)),
      findsNothing,
    );

    await tester.tap(
      find.descendant(of: dialog, matching: find.text(l10n.delete)),
    );
    await tester.pumpAndSettle();

    expect(service.deletedNames, contains('daily-digest'));
    expect(find.text(l10n.noCustomAgents), findsOneWidget);
  });

  testWidgets(
      'delete, toggle, and save failures show error SnackBar instead of unhandled exceptions',
      (tester) async {
    final service = _FakeCustomAgentConfigService(
      initialConfigs: [sampleAgent()],
    )
      ..onDeleteAndReload = (_, __) async {
        throw Exception('delete boom');
      }
      ..onSaveAndReload = (_, __) async {
        throw Exception('save boom');
      };

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;

    // 1. Toggle failure shows error SnackBar.
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.textContaining('save boom'), findsOneWidget);

    // Dismiss SnackBar before next action.
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // 2. Delete failure shows error SnackBar.
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.delete),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('delete boom'), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(Scaffold)))
        .clearSnackBars();
    await tester.pumpAndSettle();

    // 3. Editor save failure shows error SnackBar.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.agentName),
      'new-agent',
    );
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect(find.textContaining('save boom'), findsOneWidget);
  });

  testWidgets('renaming keeps the old agent when the new one is not saved',
      (tester) async {
    final service = _FakeCustomAgentConfigService(
      initialConfigs: [sampleAgent()],
    )..onSaveAndReload = (_, __) async {
        throw Exception('save boom');
      };
    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.agentName),
      'renamed-agent',
    );
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();

    expect(find.textContaining('save boom'), findsOneWidget);
    expect(service.deletedNames, isEmpty);
    expect(service.configs.single.agentName, sampleAgent().agentName);
  });

  testWidgets(
      'editor path prefix and empty dependency hint use AppColors.textTertiary instead of outline',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final service = _FakeCustomAgentConfigService();

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    await tester.tap(find.text(l10n.newAgent));
    await tester.pumpAndSettle();

    // Inspect the skill directory and working directory TextEditingControllers.
    final editableTexts =
        tester.widgetList<EditableText>(find.byType(EditableText)).toList();
    final skillEditable = editableTexts.firstWhere(
      (e) => e.controller.text.startsWith('~/_UserSettings/skills/'),
    );
    final workEditable = editableTexts.firstWhere(
      (e) => e.controller.text == '~/',
    );

    final editContext = tester.element(find.byType(Form));
    final skillSpan = skillEditable.controller.buildTextSpan(
      context: editContext,
      style: const TextStyle(color: AppColors.textPrimary),
      withComposing: false,
    );
    final workSpan = workEditable.controller.buildTextSpan(
      context: editContext,
      style: const TextStyle(color: AppColors.textPrimary),
      withComposing: false,
    );

    expect(skillSpan.children, isNotNull);
    expect(skillSpan.children!.first.style?.color, AppColors.textTertiary);
    expect(
      skillSpan.children!.first.style?.color,
      isNot(Theme.of(editContext).colorScheme.outline),
    );
    expect(workSpan.children, isNotNull);
    expect(workSpan.children!.first.style?.color, AppColors.textTertiary);
    expect(
      workSpan.children!.first.style?.color,
      isNot(Theme.of(editContext).colorScheme.outline),
    );

    // Verify empty dependency hint uses AppColors.textTertiary (>= 4.5:1 contrast).
    final dependsOnHintFinder = find.text(l10n.dependsOnHint);
    expect(dependsOnHintFinder, findsOneWidget);
    final dependsOnHintText = tester.widget<Text>(dependsOnHintFinder);
    expect(dependsOnHintText.style?.color, AppColors.textTertiary);
    expect(
      dependsOnHintText.style?.color,
      isNot(Theme.of(editContext).colorScheme.outline),
    );
  });

  testWidgets(
      'editor pops cleanly when unchanged and prompts discard confirmation when dirty',
      (tester) async {
    final service = _FakeCustomAgentConfigService();

    await tester.pumpWidget(buildApp(service: service));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;

    // 1. Open editor, make NO edits, press Back -> pops immediately without dialog.
    await tester.tap(find.text(l10n.newAgent));
    await tester.pumpAndSettle();
    expect(find.text(l10n.save), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.discardChangesTitle), findsNothing);
    expect(find.text(l10n.noCustomAgents), findsOneWidget);

    // 2. Open editor, edit a field, press Back -> discard dialog appears.
    await tester.tap(find.text(l10n.newAgent));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.agentName),
      'unsaved-agent',
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.discardChangesTitle), findsOneWidget);
    expect(find.text(l10n.discardChangesMessage), findsOneWidget);
    expect(find.text(l10n.discardButton), findsOneWidget);

    // Cancel keeps user on the editor page.
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.save), findsOneWidget);
    expect(find.text('unsaved-agent'), findsOneWidget);

    // Pressing Back again and choosing Discard pops back to list page.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.discardButton));
    await tester.pumpAndSettle();

    expect(find.text(l10n.noCustomAgents), findsOneWidget);
  });
}
