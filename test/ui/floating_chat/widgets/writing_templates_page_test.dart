import 'dart:async';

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
  Completer<void>? createCompleter;
  Completer<void>? updateCompleter;

  @override
  Future<WritingTemplate> createTemplate({
    required String title,
    required String body,
  }) async {
    if (createCompleter != null) {
      await createCompleter!.future;
    }
    if (failCreate) {
      throw StateError('create storage error');
    }
    return super.createTemplate(title: title, body: body);
  }

  @override
  Future<WritingTemplate> updateTemplate(WritingTemplate template) async {
    if (updateCompleter != null) {
      await updateCompleter!.future;
    }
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
      'preserves draft with live-region inline error on create/update failure, allows one-tap retry, and shows banner on delete failure',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var nextId = 1;
      final service = _ControllableWritingTemplateService(
        idGenerator: () => '${nextId++}',
      )..failCreate = true;
      await pumpPage(tester, service);

      final titleFieldFinder =
          find.byKey(const ValueKey('writing_template_title_field'));
      final bodyFieldFinder =
          find.byKey(const ValueKey('writing_template_body_field'));
      final saveButtonFinder =
          find.byKey(const ValueKey('writing_template_save_button'));
      final inlineSaveErrorFinder =
          find.byKey(const ValueKey('writing_template_save_error'));
      final errorBannerFinder =
          find.byKey(const ValueKey('writing_templates_error_banner'));

      // Failed create keeps dialog open with draft intact and shows inline error
      await tester
          .tap(find.byKey(const ValueKey('writing_templates_new_button')));
      await tester.pumpAndSettle();
      await tester.enterText(titleFieldFinder, 'Daily Note');
      await tester.enterText(bodyFieldFinder, '## Plan\n- ');
      await tester.tap(saveButtonFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(errorBannerFinder, findsNothing);
      expect(inlineSaveErrorFinder, findsOneWidget);
      expect(find.textContaining('create storage error'), findsOneWidget);
      expect(
        tester.getSemantics(inlineSaveErrorFinder),
        matchesSemantics(isLiveRegion: true),
      );
      expect(
        tester.widget<TextField>(titleFieldFinder).controller!.text,
        'Daily Note',
      );
      expect(
        tester.widget<TextField>(bodyFieldFinder).controller!.text,
        '## Plan\n- ',
      );

      // One-tap retry create succeeds without retyping and closes dialog
      service.failCreate = false;
      await tester.tap(saveButtonFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(inlineSaveErrorFinder, findsNothing);
      expect(find.text('Daily Note'), findsOneWidget);

      // Failed update keeps dialog open with edited draft intact and shows inline error
      service.failUpdate = true;
      await tester.tap(
        find.byKey(const ValueKey('writing_template_edit_custom_1')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(titleFieldFinder, 'Updated Note');
      await tester.tap(saveButtonFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(inlineSaveErrorFinder, findsOneWidget);
      expect(find.textContaining('update storage error'), findsOneWidget);
      expect(
        tester.widget<TextField>(titleFieldFinder).controller!.text,
        'Updated Note',
      );

      // Editing clears the inline error and retry succeeds
      service.failUpdate = false;
      await tester.enterText(titleFieldFinder, 'Updated Note v2');
      await tester.pumpAndSettle();
      expect(inlineSaveErrorFinder, findsNothing);

      await tester.tap(saveButtonFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Updated Note v2'), findsOneWidget);

      // Failed delete still surfaces live-region page banner and clears on dismiss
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

      await tester.tap(
        find.byKey(const ValueKey('writing_templates_error_dismiss')),
      );
      await tester.pumpAndSettle();
      expect(errorBannerFinder, findsNothing);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'disables controls, shows loading indicator, and blocks dismissal while save is in progress',
      (tester) async {
    var nextId = 1;
    final completer = Completer<void>();
    final service = _ControllableWritingTemplateService(
      idGenerator: () => '${nextId++}',
    )..createCompleter = completer;
    await pumpPage(tester, service);

    await tester
        .tap(find.byKey(const ValueKey('writing_templates_new_button')));
    await tester.pumpAndSettle();

    final titleFieldFinder =
        find.byKey(const ValueKey('writing_template_title_field'));
    final bodyFieldFinder =
        find.byKey(const ValueKey('writing_template_body_field'));
    final cancelButtonFinder =
        find.byKey(const ValueKey('writing_template_cancel_button'));
    final saveButtonFinder =
        find.byKey(const ValueKey('writing_template_save_button'));
    final progressFinder =
        find.byKey(const ValueKey('writing_template_save_progress'));

    await tester.enterText(titleFieldFinder, 'Slow Template');
    await tester.enterText(bodyFieldFinder, 'Body line');
    await tester.tap(saveButtonFinder);
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(progressFinder, findsOneWidget);
    expect(tester.widget<TextField>(titleFieldFinder).enabled, isFalse);
    expect(tester.widget<TextField>(bodyFieldFinder).enabled, isFalse);
    expect(tester.widget<TextButton>(cancelButtonFinder).onPressed, isNull);
    expect(tester.widget<FilledButton>(saveButtonFinder).onPressed, isNull);

    // Backdrop tap and system back do not dismiss or open discard dialog while saving
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.writingTemplateDiscardConfirmTitle),
      findsNothing,
    );

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.writingTemplateDiscardConfirmTitle),
      findsNothing,
    );

    // Completing save closes dialog and updates list
    completer.complete();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Slow Template'), findsOneWidget);
  });

  testWidgets(
      'dismissing unmodified editor closes immediately on Cancel, backdrop tap, and system back',
      (tester) async {
    var nextId = 1;
    final service = WritingTemplateService(idGenerator: () => '${nextId++}');
    await service.createTemplate(title: 'Saved Template', body: 'Saved body');
    await pumpPage(tester, service);

    final l10n = UserStorage.l10n;

    // 1. Cancel on unmodified new template
    await tester
        .tap(find.byKey(const ValueKey('writing_templates_new_button')));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey('writing_template_cancel_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);

    // 2. Backdrop tap on unmodified new template
    await tester
        .tap(find.byKey(const ValueKey('writing_templates_new_button')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);

    // 3. System back on unmodified existing template
    await tester.tap(
      find.byKey(const ValueKey('writing_template_edit_custom_1')),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);

    // 4. Editing then reverting back to initial value closes immediately
    await tester.tap(
      find.byKey(const ValueKey('writing_template_edit_custom_1')),
    );
    await tester.pumpAndSettle();
    final titleFieldFinder =
        find.byKey(const ValueKey('writing_template_title_field'));
    await tester.enterText(titleFieldFinder, 'Changed');
    await tester.pumpAndSettle();
    await tester.enterText(titleFieldFinder, 'Saved Template');
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey('writing_template_cancel_button')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);
  });

  testWidgets(
      'prompts discard confirmation on Cancel, backdrop tap, and system back when editor has unsaved edits',
      (tester) async {
    final service = WritingTemplateService();
    await pumpPage(tester, service);

    final l10n = UserStorage.l10n;
    final titleFieldFinder =
        find.byKey(const ValueKey('writing_template_title_field'));
    final bodyFieldFinder =
        find.byKey(const ValueKey('writing_template_body_field'));
    final keepButtonFinder =
        find.byKey(const ValueKey('writing_template_discard_keep'));
    final discardButtonFinder =
        find.byKey(const ValueKey('writing_template_discard_confirm'));

    await tester
        .tap(find.byKey(const ValueKey('writing_templates_new_button')));
    await tester.pumpAndSettle();
    await tester.enterText(titleFieldFinder, 'Unsaved Title');
    await tester.enterText(bodyFieldFinder, 'Unsaved Body');
    await tester.pumpAndSettle();

    // 1. Cancel prompts discard confirmation; choosing Cancel keeps draft
    await tester
        .tap(find.byKey(const ValueKey('writing_template_cancel_button')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsOneWidget);
    expect(
      find.text(l10n.writingTemplateDiscardConfirmMessage),
      findsOneWidget,
    );

    await tester.tap(keepButtonFinder);
    await tester.pumpAndSettle();
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);
    expect(
      tester.widget<TextField>(titleFieldFinder).controller!.text,
      'Unsaved Title',
    );
    expect(
      tester.widget<TextField>(bodyFieldFinder).controller!.text,
      'Unsaved Body',
    );

    // 2. Backdrop tap prompts discard confirmation; choosing Cancel keeps draft
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsOneWidget);

    await tester.tap(keepButtonFinder);
    await tester.pumpAndSettle();
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsNothing);
    expect(
      tester.widget<TextField>(titleFieldFinder).controller!.text,
      'Unsaved Title',
    );

    // 3. System back prompts discard confirmation; choosing Discard closes editor
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(l10n.writingTemplateDiscardConfirmTitle), findsOneWidget);

    await tester.tap(discardButtonFinder);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(await service.loadCustomTemplates(), isEmpty);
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
