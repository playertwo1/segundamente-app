import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/writing_template_service.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/floating_chat/widgets/writing_templates_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{'language': 'en'});
    await UserStorage.initL10n();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{'language': 'en'});
  });

  Future<void> pumpPage(
    WidgetTester tester,
    WritingTemplateService service, {
    ValueChanged<WritingTemplate>? onSelectTemplate,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WritingTemplatesPage(
          service: service,
          onSelectTemplate: onSelectTemplate,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
  }

  testWidgets('shows built-in templates and empty custom template hint',
      (tester) async {
    final service = WritingTemplateService();
    await pumpPage(tester, service);

    expect(find.text(UserStorage.l10n.writingTemplatesTitle), findsOneWidget);
    expect(find.text(UserStorage.l10n.writingTemplatesEmptyCustom),
        findsOneWidget);
    expect(find.text(UserStorage.l10n.writingTemplateMorningCheckInTitle),
        findsOneWidget);
    expect(find.text(UserStorage.l10n.writingTemplateDailyGratitudeTitle),
        findsOneWidget);
  });

  testWidgets('supports creating, editing, and deleting a custom template',
      (tester) async {
    var nextId = 1;
    final service = WritingTemplateService(idGenerator: () => '${nextId++}');
    await pumpPage(tester, service);

    // Create
    await tester
        .tap(find.byKey(const ValueKey('writing_templates_new_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('writing_template_title_field')),
      'End-of-Day Review',
    );
    await tester.enterText(
      find.byKey(const ValueKey('writing_template_body_field')),
      '## Highlights\n- ',
    );
    await tester
        .tap(find.byKey(const ValueKey('writing_template_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('End-of-Day Review'), findsOneWidget);
    expect(
        find.text(UserStorage.l10n.writingTemplatesEmptyCustom), findsNothing);

    // Edit
    await tester.tap(
      find.byKey(const ValueKey('writing_template_edit_custom_1')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('writing_template_title_field')),
      'Evening Wrap-Up',
    );
    await tester
        .tap(find.byKey(const ValueKey('writing_template_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('Evening Wrap-Up'), findsOneWidget);
    expect(find.text('End-of-Day Review'), findsNothing);

    // Delete
    await tester.tap(
      find.byKey(const ValueKey('writing_template_delete_custom_1')),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('writing_template_confirm_delete')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Evening Wrap-Up'), findsNothing);
    expect(find.text(UserStorage.l10n.writingTemplatesEmptyCustom),
        findsOneWidget);
    expect(await service.loadCustomTemplates(), isEmpty);
  });
}
