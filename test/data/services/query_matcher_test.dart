import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/search/query_matcher.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/utils/text_folding.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('text_folding', () {
    test('folds NFC Portuguese diacritics, uppercase ASCII, and ligatures', () {
      expect(foldText('Maria'), 'maria');
      expect(foldText('PDF'), 'pdf');
      expect(foldText('Médico'), 'medico');
      expect(foldText('Localização'), 'localizacao');
      expect(foldText('Cœur & Æther'), 'coeur & aether');
    });

    test('maps NFD combining marks and expands match end across trailing marks',
        () {
      const nfd = 'Pre\u0301via da localizac\u0327a\u0303o';
      final folded = foldTextWithMap(nfd);
      expect(folded.folded, 'previa da localizacao');

      final preRange = folded.findFirstMatch('pre');
      expect(preRange, isNotNull);
      expect(nfd.substring(preRange!.start, preRange.end), 'Pre\u0301');

      final locRange = folded.findFirstMatch('localizacao');
      expect(locRange, isNotNull);
      expect(
        nfd.substring(locRange!.start, locRange.end),
        'localizac\u0327a\u0303o',
      );
    });

    test('maps expanding ligatures without throwing RangeError', () {
      const text = 'Cœur aberto em æther';
      final folded = foldTextWithMap(text);
      expect(folded.folded, 'coeur aberto em aether');

      final coeur = folded.findFirstMatch('coeur');
      expect(coeur, isNotNull);
      expect(text.substring(coeur!.start, coeur.end), 'Cœur');

      final partial = folded.findFirstMatch('oe');
      expect(partial, isNotNull);
      expect(text.substring(partial!.start, partial.end), 'œ');

      final aether = folded.findFirstMatch('aether');
      expect(aether, isNotNull);
      expect(text.substring(aether!.start, aether.end), 'æther');
    });
  });

  group('QueryMatcher.tokenizeForFtsQuery', () {
    test('preserves capitalized words and uppercase acronyms', () async {
      expect(await QueryMatcher.tokenizeForFtsQuery('Maria'), '"maria"*');
      expect(await QueryMatcher.tokenizeForFtsQuery('PDF'), '"pdf"*');
      expect(
        await QueryMatcher.tokenizeForFtsQuery('Maria PDF'),
        '"maria"* OR "pdf"*',
      );
    });

    test('folds accented Portuguese words (NFC and NFD) without splitting',
        () async {
      expect(await QueryMatcher.tokenizeForFtsQuery('médico'), '"medico"*');
      expect(await QueryMatcher.tokenizeForFtsQuery('MÉDICO'), '"medico"*');
      expect(
        await QueryMatcher.tokenizeForFtsQuery('localização'),
        '"localizacao"*',
      );
      expect(
        await QueryMatcher.tokenizeForFtsQuery('me\u0301dico'),
        '"medico"*',
      );
      expect(
        await QueryMatcher.tokenizeForFtsQuery('consulta médica'),
        '"consulta"* OR "medica"*',
      );
    });

    test('returns empty string for empty or punctuation-only queries',
        () async {
      expect(await QueryMatcher.tokenizeForFtsQuery(''), '');
      expect(await QueryMatcher.tokenizeForFtsQuery('   '), '');
      expect(await QueryMatcher.tokenizeForFtsQuery('...!!!???'), '');
      expect(await QueryMatcher.tokenizeForFtsQuery('\u0301\u0303'), '');
    });

    test('handles mixed CJK and accented/uppercase Portuguese queries',
        () async {
      final result = await QueryMatcher.tokenizeForFtsQuery('中文 médico PDF');
      expect(result, contains('中文'));
      expect(result, contains('"medico"*'));
      expect(result, contains('"pdf"*'));
    });
  });

  group('QueryMatcher.terms and match', () {
    test('keeps accented Portuguese words intact in terms', () async {
      expect(
        await QueryMatcher.terms('Consulta Médica de Orçamento'),
        ['consulta', 'medica', 'de', 'orcamento'],
      );
      expect(
        await QueryMatcher.terms('me\u0301dico PDF'),
        ['medico', 'pdf'],
      );
    });

    test('matches accented text regardless of query accents and maps offsets',
        () async {
      const nfdText =
          'Anotac\u0327o\u0303es sobre consulta me\u0301dica com Maria em PDF.';
      final m = await QueryMatcher.match('consulta medica', nfdText);
      expect(m.matched, isTrue);
      expect(m.indexes, isNotEmpty);
      for (final idx in m.indexes) {
        expect(idx, inInclusiveRange(0, nfdText.length));
      }

      final excerpt = QueryMatcher.snippet(
        content: nfdText,
        matchIndexes: m.indexes,
        maxChars: 30,
        contextRadius: 10,
      );
      expect(excerpt, contains('me\u0301dica'));
    });

    test('handles ligatures in match and snippet safely', () async {
      final padded = '${'x' * 50}Cœur de Lion${'y' * 50}';
      final m = await QueryMatcher.match('coeur', padded);
      expect(m.matched, isTrue);
      expect(m.indexes.first, 50);

      final excerpt = QueryMatcher.snippet(
        content: padded,
        matchIndexes: m.indexes,
        maxChars: 40,
        contextRadius: 10,
      );
      expect(excerpt, contains('Cœur'));
    });
  });

  group('SearchDao FTS5 Portuguese integration', () {
    const pathProviderChannel =
        MethodChannel('plugins.flutter.io/path_provider');
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('memex_qm_fts_test_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, (call) async {
        return tempDir.path;
      });
      await AppDatabase.init('qm-fts-test-user');
    });

    tearDown(() async {
      if (AppDatabase.isInitialized) {
        await AppDatabase.instance.close();
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('matches cards for capitalized, acronym, and accented queries',
        () async {
      final dao = AppDatabase.instance.searchDao;
      await dao.upsertCardFts(
        factId: '2026/05/10.md#ts_1',
        title: 'Consulta médica com Maria',
        tags: 'saúde',
        content: 'Recebi o laudo em PDF sobre a localização da clínica.',
        insight: '',
      );

      for (final query in [
        'Maria',
        'PDF',
        'médico',
        'medica',
        'médica',
        'localização',
        'localizacao',
        'clínica',
        'clinica',
      ]) {
        final hits = await dao.searchCards(query);
        if (query == 'médico') {
          // "médico" does not match "médica" (different ending), verifying exact prefix behavior.
          expect(hits, isEmpty,
              reason: 'Query "$query" should not match médica');
        } else {
          expect(
            hits.map((h) => h['fact_id']),
            contains('2026/05/10.md#ts_1'),
            reason: 'Query "$query" should match the indexed Portuguese card',
          );
        }
      }
    });
  });
}
