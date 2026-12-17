import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/settings/widgets/skills_management_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('skills_mgmt_test_');
    await FileSystemService.init(tempDir.path);
    SharedPreferences.setMockInitialValues({
      'user_id': 'skills-user',
      'language': 'en',
    });
    await UserStorage.initL10n();
  });

  tearDown(() async {
    await LocalAssetServer.stopServer();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String skillsRootPath([String userId = 'skills-user']) {
    return p.join(
      FileSystemService.instance.getUserSettingsPath(userId),
      'skills',
    );
  }

  Widget buildApp({Widget? home}) {
    return MaterialApp(
      theme: AppTheme.amoledTheme,
      home: home ?? const SkillsManagementPage(),
    );
  }

  /// Yields to real dart:io async operations (Directory/File I/O) before
  /// pumping frames, since testWidgets runs in a fake-async zone.
  Future<void> pumpIo(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (i >= 3 && find.byType(AgentLogoLoading).evaluate().isEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  testWidgets('shows error with Retry on null userId and recovers on retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    expect(find.byType(AgentLogoLoading), findsNothing);
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.skillsUserNotFound), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);

    // Workspace-mutating actions stay disabled until a user session is active.
    final newFolderButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.create_new_folder_outlined),
    );
    expect(newFolderButton.onPressed, isNull);

    // Provide a valid userId and tap Retry.
    await tester.runAsync(() => UserStorage.saveUser('recovered-user'));
    await tester.tap(find.text(l10n.retry));
    await pumpIo(tester);

    expect(find.text(l10n.skillsUserNotFound), findsNothing);
    expect(find.text(l10n.skillsManagementEmpty), findsOneWidget);
    expect(find.text('/'), findsOneWidget);
  });

  testWidgets('empty state uses EditorialStateView and AppColors breadcrumb',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.skillsManagementEmpty), findsOneWidget);

    final breadcrumbContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('/'),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = breadcrumbContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.surface);
    final border = decoration.border! as Border;
    expect(border.top.color, AppColors.divider);
    expect(border.bottom.color, AppColors.divider);
  });

  testWidgets(
      'directory read failure shows EditorialStateView with Retry instead of empty state',
      (tester) async {
    final root = Directory(skillsRootPath());
    final subDir = Directory(p.join(root.path, 'broken-folder'));
    await tester.runAsync(() => subDir.create(recursive: true));

    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    // Remove the subdirectory before entering it so Directory.list() throws.
    await tester.runAsync(() => subDir.delete(recursive: true));

    await tester.tap(find.text('broken-folder'));
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.skillsDirectoryLoadFailed), findsOneWidget);
    expect(find.text(l10n.skillsManagementEmpty), findsNothing);
    expect(find.text(l10n.retry), findsOneWidget);

    // Restore the folder with a skill file and tap Retry.
    await tester.runAsync(() async {
      await subDir.create(recursive: true);
      await File(p.join(subDir.path, 'notes.md')).writeAsString('hello');
    });

    await tester.tap(find.text(l10n.retry));
    await pumpIo(tester);

    expect(find.text(l10n.skillsDirectoryLoadFailed), findsNothing);
    expect(find.text('notes.md'), findsOneWidget);
  });

  testWidgets('system Back steps up one subdirectory and only exits at root',
      (tester) async {
    final root = Directory(skillsRootPath());
    final nested = Directory(p.join(root.path, 'custom-skills', 'weather'));
    await tester.runAsync(() => nested.create(recursive: true));

    await tester.pumpWidget(
      buildApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SkillsManagementPage(),
                  ),
                );
              },
              child: const Text('Open Skills'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Skills'));
    await pumpIo(tester);
    expect(find.byType(SkillsManagementPage), findsOneWidget);
    expect(find.text('/'), findsOneWidget);

    // Enter /custom-skills.
    await tester.tap(find.text('custom-skills'));
    await pumpIo(tester);
    expect(find.text('/custom-skills'), findsOneWidget);
    expect(find.byType(AppBackButton), findsOneWidget);

    // System Back inside subdirectory returns to root instead of popping page.
    await tester.binding.handlePopRoute();
    await pumpIo(tester);
    expect(find.byType(SkillsManagementPage), findsOneWidget);
    expect(find.text('/'), findsOneWidget);

    // System Back at root exits SkillsManagementPage.
    await tester.binding.handlePopRoute();
    await pumpIo(tester);
    expect(find.byType(SkillsManagementPage), findsNothing);
    expect(find.text('Open Skills'), findsOneWidget);
  });

  testWidgets(
      'all three dialog helpers dispose TextEditingController instances',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    var createdControllers = 0;
    var disposedControllers = 0;
    void listener(ObjectEvent event) {
      if (event.object is TextEditingController) {
        if (event is ObjectCreated) {
          createdControllers++;
        } else if (event is ObjectDisposed) {
          disposedControllers++;
        }
      }
    }

    FlutterMemoryAllocations.instance.addListener(listener);
    addTearDown(() {
      FlutterMemoryAllocations.instance.removeListener(listener);
    });

    // 1. New Folder dialog: create folder.
    await tester.tap(find.byTooltip(l10n.newFolder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'my-folder');
    await tester.tap(find.text(l10n.confirm));
    await pumpIo(tester);
    expect(find.text('my-folder'), findsOneWidget);

    // 2. New File dialog: cancel.
    await tester.tap(find.byTooltip(l10n.newFile));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();

    // 3. Download dialog: cancel.
    await tester.tap(find.byTooltip(l10n.downloadSkill));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();

    expect(createdControllers, 3);
    expect(disposedControllers, 3);
  });

  testWidgets(
      'editor shows Unsaved label, gates Save, and confirms discard on Back',
      (tester) async {
    final root = Directory(skillsRootPath());
    final subDir = Directory(p.join(root.path, 'custom-skills'));
    final skillFile = File(p.join(subDir.path, 'weather_skill.md'));
    await tester.runAsync(() async {
      await subDir.create(recursive: true);
      await skillFile.writeAsString('# Weather Skill\nOriginal');
    });

    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    await tester.tap(find.text('custom-skills'));
    await pumpIo(tester);
    await tester.tap(find.text('weather_skill.md'));
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    expect(find.text('weather_skill.md'), findsOneWidget);
    expect(find.text('/custom-skills/weather_skill.md'), findsOneWidget);
    expect(find.text(l10n.skillsUnsavedLabel), findsNothing);

    // Save is disabled before edits.
    TextButton saveButton() => tester.widget<TextButton>(
          find.widgetWithText(TextButton, l10n.save),
        );
    expect(saveButton().onPressed, isNull);

    // Edit content -> Unsaved label appears and Save is enabled.
    await tester.enterText(find.byType(TextField), '# Weather Skill\nEdited');
    await tester.pumpAndSettle();
    expect(find.text(l10n.skillsUnsavedLabel), findsOneWidget);
    expect(saveButton().onPressed, isNotNull);

    // Tapping AppBar Back shows discard dialog; Cancel keeps editor open.
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.discardChangesTitle), findsOneWidget);
    expect(find.text(l10n.discardChangesMessage), findsOneWidget);
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text('weather_skill.md'), findsOneWidget);
    expect(find.text(l10n.skillsUnsavedLabel), findsOneWidget);

    // System Back shows discard dialog; Discard exits without overwriting file.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l10n.discardChangesTitle), findsOneWidget);
    await tester.tap(find.text(l10n.discardButton));
    await tester.pumpAndSettle();
    expect(find.text('/custom-skills'), findsOneWidget);
    expect(
      await tester.runAsync(() => skillFile.readAsString()),
      '# Weather Skill\nOriginal',
    );

    // Re-open, edit, and Save -> persists, clears Unsaved, disables Save, and Back exits cleanly.
    await tester.tap(find.text('weather_skill.md'));
    await pumpIo(tester);
    await tester.enterText(find.byType(TextField), '# Weather Skill\nSaved');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l10n.save));
    await pumpIo(tester);

    expect(
      await tester.runAsync(() => skillFile.readAsString()),
      '# Weather Skill\nSaved',
    );
    expect(find.text(l10n.skillsUnsavedLabel), findsNothing);
    expect(saveButton().onPressed, isNull);

    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.discardChangesTitle), findsNothing);
    expect(find.text('/custom-skills'), findsOneWidget);
  });

  testWidgets(
      'editor shows EditorialStateView on read error, locks Save, and recovers on Retry',
      (tester) async {
    final root = Directory(skillsRootPath());
    final badFile = File(p.join(root.path, 'corrupt.md'));
    final originalBytes = <int>[0xFF, 0xFE, 0x00, 0x01];
    await tester.runAsync(() async {
      await root.create(recursive: true);
      await badFile.writeAsBytes(originalBytes);
    });

    await tester.pumpWidget(buildApp());
    await pumpIo(tester);

    await tester.tap(find.text('corrupt.md'));
    await pumpIo(tester);

    final l10n = UserStorage.l10n;
    expect(find.byType(EditorialStateView), findsOneWidget);
    expect(find.text(l10n.skillsFileLoadFailed), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    final saveButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, l10n.save),
    );
    expect(saveButton.onPressed, isNull);
    expect(
      await tester.runAsync(() => badFile.readAsBytes()),
      originalBytes,
    );

    // Fix the file on disk and tap Retry.
    await tester.runAsync(() => badFile.writeAsString('# Recovered Skill'));
    await tester.tap(find.text(l10n.retry));
    await pumpIo(tester);

    expect(find.byType(EditorialStateView), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('# Recovered Skill'), findsOneWidget);
  });
}
