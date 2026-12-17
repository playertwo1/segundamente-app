import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/jsonl_file_store.dart';
import 'package:path/path.dart' as p;

void main() {
  group('JsonlFileStore.readPageBefore', () {
    late Directory tempDir;
    late JsonlFileStore store;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'memex_jsonl_file_store_test_',
      );
      store = JsonlFileStore(loggerName: 'JsonlFileStoreTest');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('paginates backwards with exact cursor continuity down to offset 0',
        () async {
      final file = File(p.join(tempDir.path, 'pages.jsonl'));
      final expected = [
        for (var i = 0; i < 25; i++) {'id': i, 'text': 'row-$i-${'a' * 120}'},
      ];
      await store.append(file, expected);

      final collectedPages = <List<Map<String, dynamic>>>[];
      int? cursor;
      while (true) {
        final page = await store.readPageBefore(
          file,
          limit: 7,
          beforeOffset: cursor,
        );
        expect(page.rows, isNotEmpty);
        collectedPages.add(page.rows);
        if (page.olderOffset == null) break;
        cursor = page.olderOffset;
      }

      // 25 rows / 7 per page => 4 pages: [7, 7, 7, 4] from newest to oldest.
      expect(collectedPages.map((page) => page.length).toList(), [7, 7, 7, 4]);
      final reconstructed = [
        for (final page in collectedPages.reversed) ...page,
      ];
      expect(reconstructed, expected);
    });

    test('reads multi-chunk lines larger than 64 KiB at offset 0 and mid-file',
        () async {
      final file = File(p.join(tempDir.path, 'large_lines.jsonl'));
      final row0 = {'id': 0, 'payload': 'A' * 140000};
      final row1 = {'id': 1, 'payload': 'B' * 150000};
      final row2 = {'id': 2, 'payload': 'small-tail'};
      await store.append(file, [row0, row1, row2]);

      final page3 = await store.readPageBefore(file, limit: 1);
      expect(page3.rows, [row2]);
      expect(page3.olderOffset, isNotNull);

      final page2 = await store.readPageBefore(
        file,
        limit: 1,
        beforeOffset: page3.olderOffset,
      );
      expect(page2.rows, [row1]);
      expect(page2.olderOffset, isNotNull);

      final page1 = await store.readPageBefore(
        file,
        limit: 1,
        beforeOffset: page2.olderOffset,
      );
      expect(page1.rows, [row0]);
      expect(page1.olderOffset, isNull);
    });

    test('decodes multi-byte UTF-8 characters split across 64 KiB boundaries',
        () async {
      final file = File(p.join(tempDir.path, 'utf8_boundary.jsonl'));
      const chunkSize = JsonlFileStore.backwardReadChunkSize;

      // Craft a line whose 4-byte emoji (🚀) and 3-byte CJK (中) straddle
      // the backward chunk boundary (fileLength - chunkSize).
      final prefixRow = {'id': 0, 'text': 'prefix'};
      final prefixBytes = utf8.encode('${jsonEncode(prefixRow)}\n');

      const lineHead = '{"id":1,"text":"';
      const marker = '🚀中';
      const lineTail = '"}\n';

      // Place `marker` so that the backward chunk boundary lands 2 bytes inside `🚀`.
      // Distance from start of `marker` to EOF must be chunkSize + 2,
      // putting 2 bytes of `🚀` in the older chunk and 2 bytes in the newer chunk.
      final padAfterMarkerLen =
          chunkSize + 2 - utf8.encode(marker).length - lineTail.length;
      final padAfterMarker = 'z' * padAfterMarkerLen;
      final padBeforeMarker = 'p' * 500;
      final targetText = '$padBeforeMarker$marker$padAfterMarker';
      final targetRow = {'id': 1, 'text': targetText};
      final targetBytes = utf8.encode('${jsonEncode(targetRow)}\n');

      // Verify our test actually splits `🚀` across the chunk boundary.
      final totalLen = prefixBytes.length + targetBytes.length;
      final boundary = totalLen - chunkSize;
      final markerStartInFile =
          prefixBytes.length + lineHead.length + padBeforeMarker.length;
      expect(boundary, greaterThan(markerStartInFile));
      expect(boundary, lessThan(markerStartInFile + 4));

      await file.writeAsBytes([...prefixBytes, ...targetBytes], flush: true);

      final page1 = await store.readPageBefore(file, limit: 1);
      expect(page1.rows, [targetRow]);
      expect(page1.olderOffset, prefixBytes.length);

      final page0 = await store.readPageBefore(
        file,
        limit: 1,
        beforeOffset: page1.olderOffset,
      );
      expect(page0.rows, [prefixRow]);
      expect(page0.olderOffset, isNull);
    });

    test(
        'skips malformed JSON, invalid UTF-8, non-object rows, and blank lines',
        () async {
      final file = File(p.join(tempDir.path, 'malformed.jsonl'));
      final bytes = <int>[
        ...utf8.encode('{"id":1}\n'),
        ...utf8.encode('\n'),
        ...utf8.encode('{not valid json\n'),
        ...utf8.encode('[1, 2, 3]\n'),
        ...utf8.encode('"just a string"\n'),
        0xFF, 0xFE, 0x80, 0x0A, // invalid UTF-8 line
        ...utf8.encode('{"id":2}\n'),
        ...utf8.encode('   \n'),
        ...utf8.encode('{"id":3}\n'),
      ];
      await file.writeAsBytes(bytes, flush: true);

      final page1 = await store.readPageBefore(file, limit: 2);
      expect(page1.rows, [
        {'id': 2},
        {'id': 3},
      ]);
      expect(page1.olderOffset, isNotNull);

      final page0 = await store.readPageBefore(
        file,
        limit: 2,
        beforeOffset: page1.olderOffset,
      );
      expect(page0.rows, [
        {'id': 1},
      ]);
      expect(page0.olderOffset, isNull);
    });

    test('ignores unterminated trailing row at EOF including >64 KiB tail',
        () async {
      final file = File(p.join(tempDir.path, 'unterminated_tail.jsonl'));
      final bytes = <int>[
        ...utf8.encode('{"id":1}\n{"id":2}\n'),
        ...utf8.encode('{"id":3,"partial":"${'x' * 70000}'),
      ];
      await file.writeAsBytes(bytes, flush: true);

      final page = await store.readPageBefore(file, limit: 5);
      expect(page.rows, [
        {'id': 1},
        {'id': 2},
      ]);
      expect(page.olderOffset, isNull);
    });

    test('handles missing file, empty file, and boundary limits/offsets',
        () async {
      final missing = File(p.join(tempDir.path, 'missing.jsonl'));
      expect((await store.readPageBefore(missing, limit: 5)).rows, isEmpty);

      final empty = File(p.join(tempDir.path, 'empty.jsonl'));
      await empty.writeAsBytes(const [], flush: true);
      expect((await store.readPageBefore(empty, limit: 5)).rows, isEmpty);

      final file = File(p.join(tempDir.path, 'single.jsonl'));
      await store.append(file, [
        {'id': 1},
      ]);
      expect((await store.readPageBefore(file, limit: 0)).rows, isEmpty);
      expect(
        (await store.readPageBefore(file, limit: 5, beforeOffset: 0)).rows,
        isEmpty,
      );
      final clamped = await store.readPageBefore(
        file,
        limit: 5,
        beforeOffset: 999999,
      );
      expect(clamped.rows, [
        {'id': 1},
      ]);
      expect(clamped.olderOffset, isNull);
    });
  });
}
