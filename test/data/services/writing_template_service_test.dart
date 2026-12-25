import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/writing_template_service.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('applyWritingTemplate', () {
    test('inserts directly when existing text is empty or whitespace', () {
      expect(
        applyWritingTemplate(
          existingText: '',
          templateContent: '## Morning\n- Focus:',
          mode: WritingTemplateApplyMode.append,
        ),
        '## Morning\n- Focus:',
      );
      expect(
        applyWritingTemplate(
          existingText: '   \n  ',
          templateContent: '## Morning\n- Focus:',
          mode: WritingTemplateApplyMode.append,
        ),
        '## Morning\n- Focus:',
      );
    });

    test('replaces non-empty text in replace mode', () {
      expect(
        applyWritingTemplate(
          existingText: 'Existing draft',
          templateContent: '## Gratitude\n1. ',
          mode: WritingTemplateApplyMode.replace,
        ),
        '## Gratitude\n1. ',
      );
    });

    test(
        'appends below non-empty text with blank line separator in append mode',
        () {
      expect(
        applyWritingTemplate(
          existingText: 'Existing draft  \n',
          templateContent: '## Gratitude\n1. ',
          mode: WritingTemplateApplyMode.append,
        ),
        'Existing draft\n\n## Gratitude\n1. ',
      );
    });
  });

  group('WritingTemplateService', () {
    test('returns localized built-in templates offline in EN and PT', () async {
      final service = WritingTemplateService();
      final enL10n = await AppLocalizations.delegate.load(const Locale('en'));
      final ptL10n = await AppLocalizations.delegate.load(const Locale('pt'));

      final enTemplates = service.builtInTemplates(enL10n);
      final ptTemplates = service.builtInTemplates(ptL10n);

      expect(enTemplates, hasLength(4));
      expect(ptTemplates, hasLength(4));
      expect(enTemplates.every((t) => t.isBuiltIn), isTrue);
      expect(
        enTemplates.map((t) => t.name),
        containsAll(<String>[
          'Morning Check-In',
          'Daily Gratitude',
          'Weekly Review',
          'Meeting Notes',
        ]),
      );
      expect(
        ptTemplates.map((t) => t.name),
        containsAll(<String>[
          'Check-in matinal',
          'Gratidão diária',
          'Revisão semanal',
          'Notas de reunião',
        ]),
      );
    });

    test('creates, updates, deletes, and persists custom templates locally',
        () async {
      final service1 = WritingTemplateService();

      final created = await service1.createCustomTemplate(
        name: '1:1 Notes',
        content: '## 1:1\n- Wins:\n- Blockers:',
      );
      expect(created.isBuiltIn, isFalse);
      expect(created.name, '1:1 Notes');

      // New service instance simulates app restart reading SharedPreferences.
      final service2 = WritingTemplateService();
      final loaded = await service2.loadCustomTemplates();
      expect(loaded, <WritingTemplate>[created]);

      final updated = await service2.updateCustomTemplate(
        created.copyWith(
          name: 'Weekly 1:1',
          content: '## Weekly 1:1\n- Follow-ups:',
        ),
      );
      expect(updated.name, 'Weekly 1:1');

      final afterUpdate = await WritingTemplateService().loadCustomTemplates();
      expect(afterUpdate, <WritingTemplate>[updated]);

      await service2.deleteCustomTemplate(created.id);
      final afterDelete = await WritingTemplateService().loadCustomTemplates();
      expect(afterDelete, isEmpty);
    });

    test('rejects empty name/content and editing built-in templates', () async {
      final service = WritingTemplateService();
      await expectLater(
        service.createCustomTemplate(name: '   ', content: 'Body'),
        throwsArgumentError,
      );
      await expectLater(
        service.createCustomTemplate(name: 'Title', content: '   '),
        throwsArgumentError,
      );
      await expectLater(
        service.updateCustomTemplate(
          const WritingTemplate(
            id: 'built_in_morning_check_in',
            name: 'Morning',
            content: 'Body',
            isBuiltIn: true,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('gracefully ignores malformed JSON in SharedPreferences', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        WritingTemplateService.storageKey: '{not valid json',
      });
      final service = WritingTemplateService();
      expect(await service.loadCustomTemplates(), isEmpty);
    });
  });
}
