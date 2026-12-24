import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/services/settings_registry.dart';
import 'package:memex/data/services/settings_search_service.dart';
import 'package:memex/domain/models/settings_item.dart';
import 'package:memex/ui/esp32/widgets/esp32_board_page.dart';
import 'package:memex/ui/settings/widgets/journal_reminder_settings_page.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cjkPattern = RegExp(r'[\u4E00-\u9FFF\u3400-\u4DBF\uF900-\uFAFF]');

  Future<void> setLocale(String languageCode) async {
    AppFlavor.init('global');
    SharedPreferences.setMockInitialValues({'language': languageCode});
    await UserStorage.initL10n();
  }

  group('SettingsSearchService.normalizeText', () {
    test('folds precomposed Latin diacritics and lowercases text', () {
      expect(
        SettingsSearchService.normalizeText(
          'ÁÀÂÃÄÅ ÉÈÊË ÍÌÎÏ ÓÒÔÕÖ ÚÙÛÜ Ç Ñ ÝŸ',
        ),
        'aaaaaa eeee iiii ooooo uuuu c n yy',
      );
      expect(
        SettingsSearchService.normalizeText('Localização'),
        'localizacao',
      );
      expect(
        SettingsSearchService.normalizeText('Autorização'),
        'autorizacao',
      );
      expect(
        SettingsSearchService.normalizeText('Restauração'),
        'restauracao',
      );
      expect(
        SettingsSearchService.normalizeText('Transcrição'),
        'transcricao',
      );
      expect(
        SettingsSearchService.normalizeText('Semântica'),
        'semantica',
      );
      expect(
        SettingsSearchService.normalizeText('Prévia'),
        'previa',
      );
    });

    test('strips NFD combining diacritical marks', () {
      expect(
        SettingsSearchService.normalizeText('localizac\u0327a\u0303o'),
        'localizacao',
      );
      expect(
        SettingsSearchService.normalizeText('pre\u0301via'),
        'previa',
      );
    });
  });

  group('SettingsSearchService.localSearch', () {
    for (final locale in ['pt', 'en']) {
      test(
        'matches unaccented Portuguese and feature queries in $locale locale',
        () async {
          await setLocale(locale);
          final service = SettingsSearchService.instance;

          const expectedMatches = <String, String>{
            'localizacao': 'settings.location_context',
            'autorizacao': 'system_authorization',
            'restauracao': 'settings.backup_restore',
            'idioma': 'settings.language',
            'permissoes': 'system_authorization',
            'modelos': 'model_config',
            'whisper': 'settings.local_speech_to_text',
            'transcricao': 'settings.local_speech_to_text',
            'semantica': 'settings.semantic_search',
            'previa': 'settings.link_preview',
            'esp32': 'settings.esp32_board',
            'diario': 'settings.journal_reminder',
          };

          for (final entry in expectedMatches.entries) {
            final results = service.localSearch(entry.key);
            final ids = results.map((r) => r.item.id).toList();
            expect(
              ids,
              contains(entry.value),
              reason:
                  'Query "${entry.key}" in locale "$locale" should match ${entry.value} (got $ids)',
            );
          }
        },
      );
    }

    test('returns identical top match for accented and unaccented PT queries',
        () async {
      await setLocale('pt');
      final service = SettingsSearchService.instance;

      expect(
        service.localSearch('localizacao').first.item.id,
        'settings.location_context',
      );
      expect(
        service.localSearch('Localização').first.item.id,
        'settings.location_context',
      );
      expect(
        service.localSearch('  esp32  ').first.item.id,
        'settings.esp32_board',
      );
    });

    test('empty or whitespace query returns all active items', () async {
      await setLocale('pt');
      final service = SettingsSearchService.instance;
      final expectedCount = SettingsRegistry.allItems.length;

      expect(service.localSearch('').length, expectedCount);
      expect(service.localSearch('   ').length, expectedCount);
    });

    test('ranks title matches above keyword and description matches', () async {
      await setLocale('pt');
      final service = SettingsSearchService.instance;

      // "localizacao" matches settings.location_context title ("Localização")
      // with score 1.0, and system_authorization keyword ("localização") with 0.8.
      final results = service.localSearch('localizacao');
      expect(results, isNotEmpty);
      expect(results.first.item.id, 'settings.location_context');
      expect(results.first.relevanceScore, 1.0);

      for (var i = 1; i < results.length; i++) {
        expect(
          results[i - 1].relevanceScore,
          greaterThanOrEqualTo(results[i].relevanceScore),
        );
      }

      // Description-only match ("127 mb") returns score 0.5 on semantic search.
      final descResults = service.localSearch('127 mb');
      expect(descResults, isNotEmpty);
      expect(descResults.first.item.id, 'settings.semantic_search');
      expect(descResults.first.relevanceScore, 0.5);
    });
  });

  group('SettingsRegistry completeness', () {
    test('registers all 29 settings with unique IDs and zero Chinese keywords',
        () async {
      await setLocale('pt');
      final allRegistered = SettingsRegistry.itemsForEnvironment(
        isAndroid: true,
        isDev: false,
        enableMemexModelService: true,
      );

      expect(allRegistered.length, 29);

      final ids = allRegistered.map((item) => item.id).toSet();
      expect(ids.length, 29);

      for (final item in allRegistered) {
        expect(
          item.keywords,
          isNotEmpty,
          reason: '${item.id} should declare search keywords',
        );
        for (final keyword in item.keywords) {
          expect(
            keyword.trim(),
            isNotEmpty,
            reason: '${item.id} must not contain blank keywords',
          );
          expect(
            cjkPattern.hasMatch(keyword),
            isFalse,
            reason: '${item.id} contains leftover Chinese keyword "$keyword"',
          );
        }
      }
    });

    test('every registered item has matching PT and EN keywords', () async {
      await setLocale('en');
      final allRegistered = SettingsRegistry.itemsForEnvironment(
        isAndroid: true,
        isDev: false,
        enableMemexModelService: true,
      );
      final byId = <String, SettingsItem>{
        for (final item in allRegistered) item.id: item,
      };

      const bilingualProbes = <String, (String pt, String en)>{
        'system_authorization': ('permissoes', 'authorization'),
        'ai_service': ('assinatura', 'subscription'),
        'model_config': ('modelos', 'provider'),
        'experimental_lab': ('laboratorio', 'experimental'),
        'memory': ('memoria', 'memory'),
        'character_config': ('personagem', 'character'),
        'settings': ('configuracoes', 'settings'),
        'debug': ('depuracao', 'developer'),
        'debug.agent_config': ('agentes', 'agent config'),
        'chat_bubble': ('bolha', 'bubble'),
        'settings.language': ('idioma', 'language'),
        'settings.journal_reminder': ('diario', 'journal'),
        'settings.todo_shortcuts': ('tarefas', 'shortcut'),
        'settings.active_assistant': ('assistente', 'briefing'),
        'settings.persona_weekly_metrics': ('metricas', 'metrics'),
        'settings.lumen_pairing': ('pareamento', 'desktop'),
        'settings.data_import': ('importacao', 'archive'),
        'settings.early_updates': ('atualizacoes', 'prerelease'),
        'settings.show_insight': ('linha do tempo', 'timeline'),
        'settings.link_preview': ('previa', 'link preview'),
        'settings.semantic_search': ('semantica', 'semantic search'),
        'settings.local_speech_to_text': ('transcricao', 'speech to text'),
        'settings.character_comment': ('comentarios', 'character comment'),
        'settings.max_comment_characters': (
          'maximo de personagens',
          'max characters',
        ),
        'settings.data_storage': ('armazenamento', 'storage'),
        'settings.location_context': ('localizacao', 'geocoding'),
        'settings.esp32_board': ('placa', 'mqtt'),
        'settings.backup_restore': ('restauracao', 'restore'),
        'settings.privacy_policy': ('privacidade', 'privacy'),
      };

      expect(bilingualProbes.length, 29);
      for (final entry in bilingualProbes.entries) {
        final item = byId[entry.key];
        expect(item, isNotNull, reason: 'Missing item ${entry.key}');
        final normalizedKeywords =
            item!.keywords.map(SettingsSearchService.normalizeText).toList();
        final (ptProbe, enProbe) = entry.value;

        expect(
          normalizedKeywords.any((k) => k.contains(ptProbe)),
          isTrue,
          reason: '${entry.key} missing PT keyword matching "$ptProbe"',
        );
        expect(
          normalizedKeywords.any((k) => k.contains(enProbe)),
          isTrue,
          reason: '${entry.key} missing EN keyword matching "$enProbe"',
        );
      }
    });
  });

  group('Newly registered settings navigation targets', () {
    testWidgets('new settings items build their expected destination screens', (
      tester,
    ) async {
      await setLocale('pt');

      final byId = {
        for (final item in SettingsRegistry.allItems) item.id: item,
      };

      final linkPreview = byId['settings.link_preview']!;
      final semanticSearch = byId['settings.semantic_search']!;
      final localSpeech = byId['settings.local_speech_to_text']!;
      final esp32Board = byId['settings.esp32_board']!;
      final journalReminder = byId['settings.journal_reminder']!;

      expect(linkPreview.title, UserStorage.l10n.linkPreviewTitle);
      expect(linkPreview.description, UserStorage.l10n.linkPreviewDesc);

      expect(semanticSearch.title, UserStorage.l10n.semanticSearchTitle);
      expect(
        semanticSearch.description,
        UserStorage.l10n.semanticSearchDescription,
      );

      expect(localSpeech.title, UserStorage.l10n.useLocalSpeechToTextTitle);
      expect(
        localSpeech.description,
        UserStorage.l10n.useLocalSpeechToTextDesc,
      );

      expect(esp32Board.title, UserStorage.l10n.esp32BoardTitle);
      expect(esp32Board.description, UserStorage.l10n.esp32BoardSubtitle);

      expect(journalReminder.title, UserStorage.l10n.journalReminderTitle);
      expect(
        journalReminder.description,
        UserStorage.l10n.journalReminderDescription,
      );

      late Widget linkPreviewPage;
      late Widget semanticSearchPage;
      late Widget localSpeechPage;
      late Widget esp32Page;
      late Widget journalReminderPage;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              linkPreviewPage =
                  linkPreview.navigationTarget.pageBuilder(context);
              semanticSearchPage =
                  semanticSearch.navigationTarget.pageBuilder(context);
              localSpeechPage =
                  localSpeech.navigationTarget.pageBuilder(context);
              esp32Page = esp32Board.navigationTarget.pageBuilder(context);
              journalReminderPage =
                  journalReminder.navigationTarget.pageBuilder(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(linkPreviewPage, isA<SettingsPage>());
      expect(semanticSearchPage, isA<SettingsPage>());
      expect(localSpeechPage, isA<SettingsPage>());
      expect(esp32Page, isA<Esp32BoardPage>());
      expect(journalReminderPage, isA<JournalReminderSettingsPage>());
    });
  });
}
