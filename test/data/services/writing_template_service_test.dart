import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/writing_template_service.dart';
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
}
