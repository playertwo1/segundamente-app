import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/writing_template_service.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations_ext_en.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  WritingTemplateService createService({int startId = 1}) {
    var nextId = startId;
    return WritingTemplateService(
      idGenerator: () => '${nextId++}',
      clock: () => DateTime.utc(2026, 12, 25, 10, 0),
    );
  }

  test(
      'provides localized built-in templates offline in English and Portuguese',
      () {
    final service = createService();
    final en = service.builtInTemplates(AppLocalizationsExtEn());
    final pt = service.builtInTemplates(AppLocalizationsExtPt());

    expect(en, hasLength(4));
    expect(pt, hasLength(4));
    expect(en.every((t) => t.isBuiltIn), isTrue);
    expect(pt.every((t) => t.isBuiltIn), isTrue);
    expect(
        en.map((t) => t.title),
        containsAll(<String>[
          'Morning Check-In',
          'Daily Gratitude',
          'Weekly Review',
          'Meeting Notes',
        ]));
    expect(
        pt.map((t) => t.title),
        containsAll(<String>[
          'Check-in matinal',
          'Gratidão diária',
          'Revisão semanal',
          'Notas de reunião',
        ]));
  });

  test('custom templates CRUD persists across service restarts', () async {
    final service = createService();
    var notifications = 0;
    service.addListener(() => notifications++);

    // Create
    final created = await service.createTemplate(
      title: '  1:1 Notes  ',
      body: '## Agenda\n- ',
    );
    expect(created.id, 'custom_1');
    expect(created.title, '1:1 Notes');
    expect(created.isBuiltIn, isFalse);
    expect(notifications, 1);

    // Simulate app restart with a brand new service instance.
    final restarted = createService(startId: 2);
    final loadedAfterCreate = await restarted.loadCustomTemplates();
    expect(loadedAfterCreate, hasLength(1));
    expect(loadedAfterCreate.single.title, '1:1 Notes');
    expect(loadedAfterCreate.single.body, '## Agenda\n-');

    // Update
    final updated = await restarted.updateTemplate(
      loadedAfterCreate.single.copyWith(
        title: '1:1 Check-In',
        body: '## Wins\n- \n\n## Blockers\n- ',
      ),
    );
    expect(updated.title, '1:1 Check-In');

    // Verify loadAllTemplates returns custom first, then built-in.
    final all = await restarted.loadAllTemplates(
      l10n: AppLocalizationsExtEn(),
    );
    expect(all.first.id, created.id);
    expect(all.first.title, '1:1 Check-In');
    expect(all.length, 5);

    // Delete
    await restarted.deleteTemplate(created.id);
    expect(await createService().loadCustomTemplates(), isEmpty);
  });

  test('guards against mutating or deleting built-in templates', () async {
    final service = createService();
    final builtIn = service.builtInTemplates(AppLocalizationsExtEn()).first;

    await expectLater(
      () => service.updateTemplate(builtIn.copyWith(title: 'Hacked')),
      throwsArgumentError,
    );
    await expectLater(
      () => service.deleteTemplate(builtIn.id),
      throwsArgumentError,
    );
  });

  test('recovers gracefully from corrupted stored JSON', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WritingTemplateService.storageKey: '{not valid json',
    });
    final service = createService();

    expect(await service.loadCustomTemplates(), isEmpty);
  });

  test('rejects empty title or body on create', () async {
    final service = createService();
    await expectLater(
      () => service.createTemplate(title: '   ', body: 'content'),
      throwsArgumentError,
    );
    await expectLater(
      () => service.createTemplate(title: 'Title', body: '   '),
      throwsArgumentError,
    );
  });

  group('legacy custom templates migration', () {
    test(
        'WritingTemplate.fromJson parses legacy name/content keys and rejects empty fields',
        () {
      final parsed = WritingTemplate.fromJson(<String, dynamic>{
        'id': 'legacy_1',
        'name': '  Legacy Morning  ',
        'content': '## Focus\n- ',
      });
      expect(parsed, isNotNull);
      expect(parsed!.id, 'legacy_1');
      expect(parsed.title, 'Legacy Morning');
      expect(parsed.body, '## Focus\n- ');

      // New keys take precedence over legacy keys when both exist.
      final prefersNew = WritingTemplate.fromJson(<String, dynamic>{
        'id': 'mixed_1',
        'title': 'New Title',
        'name': 'Old Name',
        'body': 'New Body',
        'content': 'Old Content',
      });
      expect(prefersNew!.title, 'New Title');
      expect(prefersNew.body, 'New Body');

      // Empty or non-string fields remain rejected.
      expect(
        WritingTemplate.fromJson(<String, dynamic>{
          'id': 'bad_1',
          'name': '   ',
          'content': 'Body',
        }),
        isNull,
      );
      expect(
        WritingTemplate.fromJson(<String, dynamic>{
          'id': 'bad_2',
          'name': 'Title',
          'content': '   ',
        }),
        isNull,
      );
      expect(
        WritingTemplate.fromJson(<String, dynamic>{
          'id': 123,
          'name': 'Title',
          'content': 'Body',
        }),
        isNull,
      );
    });

    test(
        'migrates legacy storage key entries to new key and removes legacy key',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        WritingTemplateService.legacyStorageKey:
            '[{"id":"legacy_1","name":"Retrospectiva","content":"## O que funcionou\\n- "}]',
      });
      final service = createService();

      final loaded = await service.loadCustomTemplates();
      expect(loaded, hasLength(1));
      expect(loaded.single.id, 'legacy_1');
      expect(loaded.single.title, 'Retrospectiva');
      expect(loaded.single.body, '## O que funcionou\n- ');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(WritingTemplateService.legacyStorageKey), isNull);
      expect(prefs.getString(WritingTemplateService.storageKey), isNotNull);

      // Subsequent loads read migrated templates from the new key.
      final reloaded = await createService().loadCustomTemplates();
      expect(reloaded, hasLength(1));
      expect(reloaded.single.title, 'Retrospectiva');
    });

    test(
        'merges non-duplicate legacy entries without overwriting existing new-key entries',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        WritingTemplateService.storageKey:
            '[{"id":"shared_id","title":"Versão Nova","body":"Corpo novo"}]',
        WritingTemplateService.legacyStorageKey:
            '[{"id":"shared_id","name":"Versão Antiga","content":"Corpo antigo"},'
                '{"id":"legacy_only","name":"Só Legado","content":"Texto legado"}]',
      });
      final service = createService();

      final loaded = await service.loadCustomTemplates();
      expect(loaded, hasLength(2));
      expect(loaded[0].id, 'shared_id');
      expect(loaded[0].title, 'Versão Nova');
      expect(loaded[0].body, 'Corpo novo');
      expect(loaded[1].id, 'legacy_only');
      expect(loaded[1].title, 'Só Legado');
      expect(loaded[1].body, 'Texto legado');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(WritingTemplateService.legacyStorageKey), isNull);
    });

    test(
        'handles corrupt legacy JSON without crashing and preserves new-key templates',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        WritingTemplateService.storageKey:
            '[{"id":"new_1","title":"Atual","body":"Corpo atual"}]',
        WritingTemplateService.legacyStorageKey: '{corrupt legacy json',
      });
      final service = createService();

      final loaded = await service.loadCustomTemplates();
      expect(loaded, hasLength(1));
      expect(loaded.single.id, 'new_1');
      expect(loaded.single.title, 'Atual');
    });
  });
}
