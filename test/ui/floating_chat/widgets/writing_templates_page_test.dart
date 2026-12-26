import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/writing_template_service.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/floating_chat/widgets/writing_templates_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ControllableWritingTemplateService extends WritingTemplateService {
  _ControllableWritingTemplateService({super.idGenerator});

  bool failCreate = false;
  bool failUpdate = false;
  bool failDelete = false;

  @override
  Future<WritingTemplate> createTemplate({
    required String title,
    required String body,
  }) async {
    if (failCreate) {
      throw StateError('create storage error');
    }
    return super.createTemplate(title: title, body: body);
  }

  @override
  Future<WritingTemplate> updateTemplate(WritingTemplate template) async {
    if (failUpdate) {
      throw StateError('update storage error');
    }
    return super.updateTemplate(template);
  }

  @override
  Future<void> deleteTemplate(String id) async {
    if (failDelete) {
      throw StateError('delete storage error');
    }
    return super.deleteTemplate(id);
  }
}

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

  testWidgets(
      'surfaces live-region error feedback when create, update, or delete fails and clears on dismiss or retry',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var nextId = 1;
      final service = _ControllableWritingTemplateService(
        idGenerator: () => '${nextId++}',
      )..failCreate = true;
      await pumpPage(tester, service);

      // Failed create
      await tester
          .tap(find.byKey(const ValueKey('writing_templates_new_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_title_field')),
        'Daily Note',
      );
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_body_field')),
        '## Plan\n- ',
      );
      await tester
          .tap(find.byKey(const ValueKey('writing_template_save_button')));
      await tester.pumpAndSettle();

      final errorBannerFinder =
          find.byKey(const ValueKey('writing_templates_error_banner'));
      expect(errorBannerFinder, findsOneWidget);
      expect(find.textContaining('create storage error'), findsOneWidget);
      expect(
        tester.getSemantics(errorBannerFinder),
        matchesSemantics(isLiveRegion: true),
      );

      // Retry create succeeds and clears stale error banner
      service.failCreate = false;
      await tester
          .tap(find.byKey(const ValueKey('writing_templates_new_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_title_field')),
        'Daily Note',
      );
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_body_field')),
        '## Plan\n- ',
      );
      await tester
          .tap(find.byKey(const ValueKey('writing_template_save_button')));
      await tester.pumpAndSettle();

      expect(errorBannerFinder, findsNothing);
      expect(find.text('Daily Note'), findsOneWidget);

      // Failed update
      service.failUpdate = true;
      await tester.tap(
        find.byKey(const ValueKey('writing_template_edit_custom_1')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_title_field')),
        'Updated Note',
      );
      await tester
          .tap(find.byKey(const ValueKey('writing_template_save_button')));
      await tester.pumpAndSettle();

      expect(errorBannerFinder, findsOneWidget);
      expect(find.textContaining('update storage error'), findsOneWidget);

      // Dismiss clears banner
      await tester.tap(
        find.byKey(const ValueKey('writing_templates_error_dismiss')),
      );
      await tester.pumpAndSettle();
      expect(errorBannerFinder, findsNothing);

      // Failed delete
      service.failDelete = true;
      await tester.tap(
        find.byKey(const ValueKey('writing_template_delete_custom_1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('writing_template_confirm_delete')),
      );
      await tester.pumpAndSettle();

      expect(errorBannerFinder, findsOneWidget);
      expect(find.textContaining('delete storage error'), findsOneWidget);
      expect(
        tester.getSemantics(errorBannerFinder),
        matchesSemantics(isLiveRegion: true),
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'editor validation error uses liveRegion semantics and clears when editing title or body',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final service = WritingTemplateService();
      await pumpPage(tester, service);

      await tester
          .tap(find.byKey(const ValueKey('writing_templates_new_button')));
      await tester.pumpAndSettle();

      final validationFinder =
          find.byKey(const ValueKey('writing_template_validation_error'));

      // Submit empty -> validation error shown with liveRegion
      await tester
          .tap(find.byKey(const ValueKey('writing_template_save_button')));
      await tester.pumpAndSettle();

      expect(validationFinder, findsOneWidget);
      expect(
        find.text(UserStorage.l10n.writingTemplateValidationEmpty),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(validationFinder),
        matchesSemantics(isLiveRegion: true),
      );

      // Editing title clears validation error
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_title_field')),
        'Draft title',
      );
      await tester.pumpAndSettle();
      expect(validationFinder, findsNothing);

      // Submit with empty body -> validation error shown again
      await tester
          .tap(find.byKey(const ValueKey('writing_template_save_button')));
      await tester.pumpAndSettle();
      expect(validationFinder, findsOneWidget);

      // Editing body clears validation error
      await tester.enterText(
        find.byKey(const ValueKey('writing_template_body_field')),
        'Draft body',
      );
      await tester.pumpAndSettle();
      expect(validationFinder, findsNothing);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('exposes header semantics on page title and section headers',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final service = WritingTemplateService();
      await pumpPage(tester, service);

      final l10n = UserStorage.l10n;
      expect(
        tester.getSemantics(find.text(l10n.writingTemplatesTitle)),
        matchesSemantics(isHeader: true, label: l10n.writingTemplatesTitle),
      );
      expect(
        tester.getSemantics(find.text(l10n.writingTemplatesCustomSection)),
        matchesSemantics(
          isHeader: true,
          label: l10n.writingTemplatesCustomSection,
        ),
      );
      expect(
        tester.getSemantics(find.text(l10n.writingTemplatesBuiltInSection)),
        matchesSemantics(
          isHeader: true,
          label: l10n.writingTemplatesBuiltInSection,
        ),
      );
    } finally {
      semantics.dispose();
    }
  });
}
