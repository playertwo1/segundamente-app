import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/data/services/media_library_service.dart';
import 'package:memex/db/daos/card_dao.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:path/path.dart' as p;

void main() {
  tearDown(() => HydratedCardCache.instance.clear());

  test('classifyMediaKind maps photo, pdf, audio and ignores others', () {
    expect(classifyMediaKind('a.jpg'), MediaLibraryKind.photo);
    expect(classifyMediaKind('b.PNG'), MediaLibraryKind.photo);
    expect(classifyMediaKind('c.pdf'), MediaLibraryKind.pdf);
    expect(classifyMediaKind('d.m4a'), MediaLibraryKind.audio);
    expect(classifyMediaKind('e.mp3'), MediaLibraryKind.audio);
    expect(classifyMediaKind('notes.md'), isNull);
    expect(classifyMediaKind('temp.tmp'), isNull);
  });

  test('listAll scans assets dir, sorts newest-first, and links cards',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('media_lib_test_');
    addTearDown(() => tempDir.delete(recursive: true));

    final photoFile = File(p.join(tempDir.path, 'img_1.png'));
    final pdfFile = File(p.join(tempDir.path, 'doc_1.pdf'));
    final audioFile = File(p.join(tempDir.path, 'rec_1.m4a'));
    final ignoredFile = File(p.join(tempDir.path, 'ignored.txt'));

    await photoFile.writeAsBytes([1, 2, 3]);
    await pdfFile.writeAsBytes([4, 5, 6, 7]);
    await audioFile.writeAsBytes([8, 9]);
    await ignoredFile.writeAsString('ignore');

    await photoFile.setLastModified(DateTime(2026, 11, 10));
    await pdfFile.setLastModified(DateTime(2026, 11, 15));
    await audioFile.setLastModified(DateTime(2026, 11, 20));

    final service = MediaLibraryService(
      getAssetsDir: () async => tempDir.path,
      loadCards: () async => [
        TimelineCardModel(
          id: 'card-pdf',
          timestamp: DateTime(2026, 11, 15),
          tags: const [],
          status: 'completed',
          uiConfigs: const [],
          title: 'Contrato PDF',
          assets: [AssetData(type: 'pdf', url: 'fs://doc_1.pdf')],
        ),
        TimelineCardModel(
          id: 'card-photo',
          timestamp: DateTime(2026, 11, 10),
          tags: const [],
          status: 'completed',
          uiConfigs: const [],
          title: 'Foto da lousa',
          assets: [
            AssetData(type: 'img', url: 'http://localhost/assets/img_1.png'),
          ],
        ),
      ],
    );

    final items = await service.listAll();

    expect(
        items.map((e) => e.fileName), ['rec_1.m4a', 'doc_1.pdf', 'img_1.png']);
    expect(items[0].kind, MediaLibraryKind.audio);
    expect(items[0].cardId, isNull);
    expect(items[1].kind, MediaLibraryKind.pdf);
    expect(items[1].cardId, 'card-pdf');
    expect(items[1].cardTitle, 'Contrato PDF');
    expect(items[2].kind, MediaLibraryKind.photo);
    expect(items[2].cardId, 'card-photo');
  });

  test(
      'listAll uses loadCardAssetLinks with parallel stat sorting, newest-card-wins deduplication, and zero HydratedCardCache writes',
      () async {
    HydratedCardCache.instance.clear();
    final tempDir = await Directory.systemTemp.createTemp('media_lib_links_');
    addTearDown(() => tempDir.delete(recursive: true));

    // Create 24 files (>16 concurrency limit) including equal-mtime ties.
    final baseTime = DateTime(2026, 11, 1, 12, 0, 0);
    for (var i = 0; i < 22; i++) {
      final name = 'photo_${i.toString().padLeft(2, '0')}.png';
      final file = File(p.join(tempDir.path, name));
      await file.writeAsBytes([i]);
      await file.setLastModified(baseTime.add(Duration(seconds: i)));
    }
    final tieB = File(p.join(tempDir.path, 'tie_b.pdf'));
    final tieA = File(p.join(tempDir.path, 'tie_a.pdf'));
    await tieB.writeAsBytes([1, 2]);
    await tieA.writeAsBytes([1, 2, 3]);
    final tieTime = baseTime.add(const Duration(seconds: 100));
    await tieB.setLastModified(tieTime);
    await tieA.setLastModified(tieTime);

    var legacyLoadCardsCalled = false;
    final service = MediaLibraryService(
      getAssetsDir: () async => tempDir.path,
      loadCards: () async {
        legacyLoadCardsCalled = true;
        return const [];
      },
      loadCardAssetLinks: () async => const [
        CardAssetLink(
          factId: '2026/11/02.md#ts_2',
          title: 'Newest card',
          assetFileNames: ['tie_a.pdf', 'photo_21.png'],
        ),
        CardAssetLink(
          factId: '2026/11/01.md#ts_1',
          title: 'Older card',
          assetFileNames: ['tie_a.pdf', 'photo_00.png'],
        ),
      ],
    );

    final items = await service.listAll();

    expect(legacyLoadCardsCalled, isFalse);
    expect(HydratedCardCache.instance.length, 0);
    expect(items, hasLength(24));

    // Equal timestamps tie-break alphabetically by fileName.
    expect(items[0].fileName, 'tie_a.pdf');
    expect(items[1].fileName, 'tie_b.pdf');
    // Remaining files sorted newest-first.
    expect(items[2].fileName, 'photo_21.png');
    expect(items.last.fileName, 'photo_00.png');

    // Newest card wins when multiple cards reference the same filename.
    expect(items[0].cardId, '2026/11/02.md#ts_2');
    expect(items[0].cardTitle, 'Newest card');
    expect(items[2].cardId, '2026/11/02.md#ts_2');
    expect(items[2].cardTitle, 'Newest card');
    expect(items.last.cardId, '2026/11/01.md#ts_1');
    expect(items.last.cardTitle, 'Older card');
  });
}
