import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/data/services/search_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/utils/jieba.dart';
import 'package:path/path.dart' as p;

/// Reference implementation of the legacy multi-scan `searchPkmFiles` flow
/// used to verify exact equivalence (paths, ordering, `name_match`, snippets).
Future<List<Map<String, dynamic>>> _baselineSearchPkmFiles(
  String pkmPath,
  String query, {
  int limit = 50,
}) async {
  final trimmed = query.trim();
  if (trimmed.isEmpty) return [];

  Future<List<Map<String, dynamic>>> legacyGrep(
    String q, {
    int grepLimit = 50,
  }) async {
    final dir = Directory(pkmPath);
    if (!await dir.exists() || q.trim().isEmpty) return [];
    final lowerQuery = q.trim().toLowerCase();
    final results = <Map<String, dynamic>>[];
    final entities =
        await dir.list(recursive: true, followLinks: false).toList();
    final files = entities.whereType<File>().where((f) {
      return !p.basename(f.path).startsWith('.');
    }).toList();

    for (final file in files) {
      if (results.length >= grepLimit) break;
      final name = p.basename(file.path);
      final relativePath = p.relative(file.path, from: pkmPath);
      final nameMatch = name.toLowerCase().contains(lowerQuery);
      String? snippet;
      var contentMatch = false;
      final ext = p.extension(file.path).toLowerCase();
      if (const ['.md', '.txt', '.json', '.yaml', '.yml'].contains(ext)) {
        try {
          final content = await file.readAsString();
          final lowerContent = content.toLowerCase();
          final idx = lowerContent.indexOf(lowerQuery);
          if (idx >= 0) {
            contentMatch = true;
            final start = (idx - 40).clamp(0, content.length);
            final end = (idx + q.length + 60).clamp(0, content.length);
            snippet = (start > 0 ? '...' : '') +
                content.substring(start, end).replaceAll('\n', ' ') +
                (end < content.length ? '...' : '');
          }
        } catch (_) {}
      }
      if (nameMatch || contentMatch) {
        results.add({
          'name': name,
          'path': relativePath,
          'is_directory': false,
          'snippet': snippet,
          'name_match': nameMatch,
        });
      }
    }
    return results;
  }

  Future<Map<String, dynamic>?> legacyBuildResult(
    String relativePath,
    String q, [
    String? factIdHint,
  ]) async {
    final absPath = '$pkmPath/$relativePath';
    final file = File(absPath);
    if (!await file.exists()) return null;

    final name = relativePath.contains('/')
        ? relativePath.substring(relativePath.lastIndexOf('/') + 1)
        : relativePath;
    final nameMatch = name.toLowerCase().contains(q.toLowerCase());
    String? snippet;
    final ext = p.extension(absPath).toLowerCase();
    if (const ['.md', '.txt', '.json', '.yaml', '.yml'].contains(ext)) {
      final content = await file.readAsString();
      final lowerContent = content.toLowerCase();
      final lowerQuery = q.toLowerCase();
      var idx = lowerContent.indexOf(lowerQuery);
      if (idx < 0) {
        final words = JiebaSegmenter.instance.isLoaded
            ? JiebaSegmenter.instance.cut(q)
            : q.split(' ');
        for (final w in words) {
          final tw = w.trim().toLowerCase();
          if (tw.isEmpty) continue;
          idx = lowerContent.indexOf(tw);
          if (idx >= 0) break;
        }
      }
      if (idx >= 0) {
        final start = (idx - 40).clamp(0, content.length);
        final end = (idx + q.length + 60).clamp(0, content.length);
        snippet = (start > 0 ? '...' : '') +
            content.substring(start, end).replaceAll('\n', ' ') +
            (end < content.length ? '...' : '');
      } else if (factIdHint != null && content.contains(factIdHint)) {
        final markerIdx = content.indexOf(factIdHint);
        final start = (markerIdx - 40).clamp(0, content.length);
        final end =
            (markerIdx + factIdHint.length + 60).clamp(0, content.length);
        snippet = (start > 0 ? '...' : '') +
            content.substring(start, end).replaceAll('\n', ' ') +
            (end < content.length ? '...' : '');
      } else if (content.isNotEmpty) {
        final end = content.length.clamp(0, 100);
        snippet = content.substring(0, end).replaceAll('\n', ' ') +
            (content.length > 100 ? '...' : '');
      }
    }
    return {
      'name': name,
      'path': relativePath,
      'is_directory': false,
      'snippet': snippet,
      'name_match': nameMatch,
    };
  }

  final seenPaths = <String>{};
  final results = <Map<String, dynamic>>[];

  for (final r in await legacyGrep(trimmed, grepLimit: limit)) {
    final filePath = r['path'] as String;
    if (seenPaths.add(filePath)) results.add(r);
  }

  if (results.length < limit && AppDatabase.isInitialized) {
    final dao = AppDatabase.instance.searchDao;
    final candidatePaths = <String>[];
    final factIdHintForPath = <String, String>{};

    final ftsResults = await dao.searchPkmFiles(trimmed, limit: limit);
    for (final r in ftsResults) {
      candidatePaths.add(r['path'] as String);
    }

    if (candidatePaths.length < limit) {
      final remaining = limit - candidatePaths.length;
      final cardResults = await dao.searchCards(trimmed, limit: remaining);
      if (cardResults.isNotEmpty) {
        final factIds =
            cardResults.map((r) => r['fact_id'] as String).toSet().toList();
        final associatedSeen = <String>{};
        final associated = <Map<String, dynamic>>[];
        for (final fid in factIds) {
          if (associated.length >= remaining) break;
          final matches =
              await legacyGrep(fid, grepLimit: remaining - associated.length);
          for (final m in matches) {
            final mp = m['path'] as String;
            if (associatedSeen.add(mp)) associated.add(m);
          }
        }
        for (final f in associated) {
          final filePath = f['path'] as String;
          candidatePaths.add(filePath);
          factIdHintForPath[filePath] ??= factIds.firstWhere(
            (id) => (f['snippet'] as String? ?? '').contains(id),
            orElse: () => factIds.first,
          );
        }
      }
    }

    for (final relativePath in candidatePaths) {
      if (results.length >= limit) break;
      if (!seenPaths.add(relativePath)) continue;
      final result = await legacyBuildResult(
        relativePath,
        trimmed,
        factIdHintForPath[relativePath],
      );
      if (result != null) results.add(result);
    }
  }

  return results.take(limit).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'pkm-single-pass-test-user';
  late Directory tempDir;
  late String pkmPath;

  Future<void> writePkmFile(String relativePath, String content) async {
    final file = File(p.join(pkmPath, relativePath));
    await file.create(recursive: true);
    await file.writeAsString(content);
  }

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_pkm_scan_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });
    await FileSystemService.init(tempDir.path);
    pkmPath = FileSystemService.instance.getPkmPath(userId);
    await Directory(pkmPath).create(recursive: true);
    await AppDatabase.init(userId);
  });

  tearDown(() async {
    SearchService.instance.onLastPkmScanForTesting = null;
    if (AppDatabase.isInitialized) {
      await AppDatabase.instance.close();
    }
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'matches legacy multi-scan results exactly across direct, FTS, and fact_id hits',
      () async {
    // 1. Direct filename + content match
    await writePkmFile(
      'Projects/alpha_rocket.md',
      'Planning notes for alpha rocket launch.\nSecond line with details.',
    );
    // 2. Direct filename-only match (binary/non-text file)
    await writePkmFile(
      'Assets/alpha_rocket_diagram.png',
      'binary placeholder',
    );
    // 3. FTS multi-word match (words separated, no exact phrase "alpha rocket")
    await writePkmFile(
      'Resources/propulsion.txt',
      'The alpha booster stage connects to the main rocket engine assembly.',
    );
    // 4. Card-associated fact_id match WITHOUT the query words in the file
    await writePkmFile(
      'Areas/mission_log.md',
      'Weekly telemetry review\n<!-- fact_id: 2026/05/01.md#ts_101 -->\nAll nominal.',
    );
    // 5. Second card-associated fact_id match (tests fact_id ordering)
    await writePkmFile(
      'Areas/aa_earlier_file.yaml',
      'entry: linked\nref: 2026/05/02.md#ts_202\nstatus: ok',
    );
    // 6. Dotfile that must be ignored
    await writePkmFile(
      'Projects/.hidden_alpha_rocket.md',
      'alpha rocket secret should be skipped',
    );
    // 7. Unrelated file
    await writePkmFile(
      'Archives/gardening.md',
      'Tomatoes and basil need sunlight.',
    );

    // Populate FTS tables
    final dao = AppDatabase.instance.searchDao;
    await SearchService.instance.rebuildPkmFtsIndex(userId);
    await dao.upsertCardFts(
      factId: '2026/05/01.md#ts_101',
      title: 'Alpha rocket telemetry',
      tags: 'space',
      content: 'Checked alpha rocket telemetry readings',
      insight: '',
    );
    await dao.upsertCardFts(
      factId: '2026/05/02.md#ts_202',
      title: 'Alpha rocket checklist',
      tags: 'space',
      content: 'Final alpha rocket checklist',
      insight: '',
    );

    final baseline = await _baselineSearchPkmFiles(pkmPath, 'alpha rocket');
    final actual =
        await SearchService.instance.searchPkmFiles(userId, 'alpha rocket');

    expect(actual, equals(baseline));

    // Verify ordering: direct matches -> FTS matches -> card-associated matches
    final paths = actual.map((r) => r['path'] as String).toList();
    expect(paths.contains('Projects/.hidden_alpha_rocket.md'), isFalse);
    expect(paths.contains('Projects/alpha_rocket.md'), isTrue);
    expect(paths.contains('Assets/alpha_rocket_diagram.png'), isTrue);
    expect(paths.contains('Resources/propulsion.txt'), isTrue);
    expect(paths.contains('Areas/mission_log.md'), isTrue);
    expect(paths.contains('Areas/aa_earlier_file.yaml'), isTrue);

    // Direct hits must precede FTS hit, which must precede fact_id hits
    final directIdx = paths.indexOf('Projects/alpha_rocket.md');
    final ftsIdx = paths.indexOf('Resources/propulsion.txt');
    final factIdx = paths.indexOf('Areas/mission_log.md');
    expect(directIdx, lessThan(ftsIdx));
    expect(ftsIdx, lessThan(factIdx));

    // Verify snippet for card-associated file centers on fact_id marker
    final missionEntry =
        actual.firstWhere((r) => r['path'] == 'Areas/mission_log.md');
    expect(missionEntry['name_match'], isFalse);
    expect(missionEntry['snippet'], contains('2026/05/01.md#ts_101'));
  });

  test(
      'performs at most 1 directory traversal and 1 file read per PKM text file with 50 matched cards',
      () async {
    final dao = AppDatabase.instance.searchDao;
    const totalFiles = 80;
    const matchedCards = 50;

    for (var i = 0; i < totalFiles; i++) {
      final hasCard = i < matchedCards;
      final factId = '2026/06/01.md#ts_$i';
      await writePkmFile(
        'Notes/note_${i.toString().padLeft(3, '0')}.md',
        hasCard
            ? 'Unrelated body text\n<!-- fact_id: $factId -->\nEnd of note $i.'
            : 'Ordinary note number $i without special markers.',
      );
      if (hasCard) {
        await dao.upsertCardFts(
          factId: factId,
          title: 'Quantum benchmark card $i',
          tags: 'quantum',
          content: 'Quantum physics discussion $i',
          insight: '',
        );
      }
    }

    PkmMultiPatternScanResult? recordedScan;
    SearchService.instance.onLastPkmScanForTesting = (scan) {
      recordedScan = scan;
    };

    final results = await SearchService.instance.searchPkmFiles(
      userId,
      'quantum',
      limit: 50,
    );

    expect(results, hasLength(50));
    expect(recordedScan, isNotNull);
    expect(recordedScan!.directoryTraversals, 1);
    expect(recordedScan!.filesRead, lessThanOrEqualTo(totalFiles));
    expect(recordedScan!.cancelled, isFalse);
  });

  test('cooperative cancellation aborts remaining file reads early', () async {
    for (var i = 0; i < 40; i++) {
      await writePkmFile('Notes/file_$i.md', 'content $i without target');
    }

    // 1. Pre-cancelled token performs 0 traversals and 0 reads.
    final preCancelled = PkmScanCancellationToken()..cancel();
    PkmMultiPatternScanResult? preScan;
    SearchService.instance.onLastPkmScanForTesting = (scan) {
      preScan = scan;
    };
    final preResults = await SearchService.instance.searchPkmFiles(
      userId,
      'target',
      cancelToken: preCancelled,
    );
    expect(preResults, isEmpty);
    expect(preScan, isNull); // Aborted before even starting scan.

    // 2. Synchronous scanner stops reading remaining files when cancelled mid-scan.
    var checkCount = 0;
    final midCancel = PkmFileScanner.scanPkmDirectorySync(
      pkmPath: pkmPath,
      query: 'target',
      isCancelled: () {
        checkCount++;
        return checkCount > 5;
      },
    );
    expect(midCancel.cancelled, isTrue);
    expect(midCancel.filesRead, lessThan(40));
  });

  test(
      'preserves backward-compatible FileSystemService.grepPkmFiles and SearchService.findPkmFilesByFactIds',
      () async {
    await writePkmFile(
      'Projects/compat.md',
      'Legacy caller test\n<!-- fact_id: 2026/07/01.md#ts_7 -->',
    );
    await writePkmFile(
      'Projects/other.md',
      'Other file\n<!-- fact_id: 2026/07/01.md#ts_8 -->',
    );

    final grepResults = await FileSystemService.instance.grepPkmFiles(
      userId,
      'Legacy caller',
      limit: 10,
    );
    expect(grepResults, hasLength(1));
    expect(grepResults.first['path'], 'Projects/compat.md');
    expect(grepResults.first['snippet'], contains('Legacy caller'));

    final factResults = await SearchService.instance.findPkmFilesByFactIds(
      userId,
      ['2026/07/01.md#ts_8', '2026/07/01.md#ts_7'],
      limit: 10,
    );
    expect(
      factResults.map((r) => r['path']).toList(),
      ['Projects/other.md', 'Projects/compat.md'],
    );
  });

  test(
      'matches accented Portuguese PKM filenames and NFC/NFD contents regardless of query accents',
      () async {
    await writePkmFile(
      'Areas/Saúde/Consulta_Médica.md',
      'Resumo da consulta médica com Maria.\nExame entregue em PDF na clínica.',
    );
    await writePkmFile(
      'Areas/Saúde/Laudo_NFD.md',
      '${'A' * 60} Acompanhamento me\u0301dico da localizac\u0327a\u0303o ${'B' * 60}',
    );

    await SearchService.instance.rebuildPkmFtsIndex(userId);

    // Unaccented query matches accented filename & NFC content
    final unaccentedHits =
        await SearchService.instance.searchPkmFiles(userId, 'medica');
    final unaccentedPaths =
        unaccentedHits.map((r) => r['path'] as String).toList();
    expect(unaccentedPaths, contains('Areas/Saúde/Consulta_Médica.md'));
    final consulta = unaccentedHits
        .firstWhere((r) => r['path'] == 'Areas/Saúde/Consulta_Médica.md');
    expect(consulta['name_match'], isTrue);
    expect(consulta['snippet'], contains('médica'));

    // Accented query matches NFD content with valid snippet bounds
    final nfdHits =
        await SearchService.instance.searchPkmFiles(userId, 'localização');
    final nfdPaths = nfdHits.map((r) => r['path'] as String).toList();
    expect(nfdPaths, contains('Areas/Saúde/Laudo_NFD.md'));
    final laudo =
        nfdHits.firstWhere((r) => r['path'] == 'Areas/Saúde/Laudo_NFD.md');
    expect(laudo['snippet'], contains('localizac\u0327a\u0303o'));

    // Capitalized acronym query matches via direct + FTS
    final pdfHits = await SearchService.instance.searchPkmFiles(userId, 'PDF');
    expect(
      pdfHits.map((r) => r['path']),
      contains('Areas/Saúde/Consulta_Médica.md'),
    );
  });
}
