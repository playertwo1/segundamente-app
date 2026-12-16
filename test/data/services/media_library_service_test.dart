import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/data/services/media_library_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/db/daos/card_dao.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('listAll scans assets dir, sorts newest-first, and links via index',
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
      loadAssetIndex: () async => const {
        'doc_1.pdf': MediaAssetLink(
          factId: 'card-pdf',
          cardTitle: 'Contrato PDF',
          cardTimestamp: 1794700800,
        ),
        'img_1.png': MediaAssetLink(
          factId: 'card-photo',
          cardTitle: 'Foto da lousa',
          cardTimestamp: 1794268800,
        ),
      },
    );

    final items = await service.listAll();

    expect(
        items.map((e) => e.fileName), ['rec_1.m4a', 'doc_1.pdf', 'img_1.png']);
    expect(items[0].kind, MediaLibraryKind.audio);
    expect(items[0].cardId, isNull);
    expect(items[0].cardTitle, isNull);
    expect(items[1].kind, MediaLibraryKind.pdf);
    expect(items[1].cardId, 'card-pdf');
    expect(items[1].cardTitle, 'Contrato PDF');
    expect(items[2].kind, MediaLibraryKind.photo);
    expect(items[2].cardId, 'card-photo');
    expect(items[2].cardTitle, 'Foto da lousa');
  });

  group('SQLite MediaAssetIndex integration', () {
    late Directory tempRoot;
    late AppDatabase db;
    const userId = 'media_index_user';

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('media_index_test_');
      SharedPreferences.setMockInitialValues({'user_id': userId});
      db = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(db);
      await FileSystemService.init(tempRoot.path);
      await Directory(FileSystemService.instance.getAssetsPath(userId))
          .create(recursive: true);
      HydratedCardCache.instance.clear();
    });

    tearDown(() async {
      HydratedCardCache.instance.clear();
      await AppDatabase.closeCurrent();
      await tempRoot.delete(recursive: true);
    });

    test('indexes >500 cards without hydrating or evicting HydratedCardCache',
        () async {
      final fs = FileSystemService.instance;
      final assetsDir = fs.getAssetsPath(userId);

      // Seed an existing entry in HydratedCardCache to verify zero evictions.
      final existingCached = TimelineCardModel(
        id: '2026/12/01.md#ts_999',
        timestamp: DateTime(2026, 12, 1),
        tags: const [],
        status: 'completed',
        uiConfigs: const [],
        title: 'Cached timeline card',
      );
      HydratedCardCache.instance.put(
        userId,
        existingCached.id,
        'hash-existing',
        existingCached,
      );

      // Index 505 cards directly in SQLite (card 505 is beyond the old 500 cap).
      for (var i = 1; i <= 505; i++) {
        final factId = '2026/10/01.md#ts_$i';
        final isOldestWithPhoto = i == 505;
        final isInlineFactPhoto = i == 504;
        final cardData = CardData(
          factId: factId,
          timestamp: 1700000000 - i,
          status: 'completed',
          tags: const [],
          uiConfigs: const [],
          title: 'Journal Entry #$i',
          assets: isOldestWithPhoto
              ? const ['![image](fs://old_photo_505.jpg)']
              : const [],
          fact: isInlineFactPhoto
              ? 'Inline note with ![image](fs://inline_photo_504.png)'
              : null,
        );
        await fs.updateCardCache(userId, factId, cardData);
      }

      // Create the actual asset files plus one unlinked file.
      await File(p.join(assetsDir, 'old_photo_505.jpg')).writeAsBytes([1, 2]);
      await File(p.join(assetsDir, 'inline_photo_504.png'))
          .writeAsBytes([3, 4]);
      await File(p.join(assetsDir, 'unlinked_audio.m4a')).writeAsBytes([5, 6]);

      final items = await MediaLibraryService().listAll();

      final byName = {for (final item in items) item.fileName: item};
      expect(byName['old_photo_505.jpg']?.cardId, '2026/10/01.md#ts_505');
      expect(byName['old_photo_505.jpg']?.cardTitle, 'Journal Entry #505');
      expect(byName['inline_photo_504.png']?.cardId, '2026/10/01.md#ts_504');
      expect(byName['inline_photo_504.png']?.cardTitle, 'Journal Entry #504');
      expect(byName['unlinked_audio.m4a']?.cardId, isNull);
      expect(byName['unlinked_audio.m4a']?.cardTitle, isNull);

      // HydratedCardCache must remain completely untouched.
      expect(HydratedCardCache.instance.length, 1);
      expect(
        HydratedCardCache.instance
            .get(userId, existingCached.id, 'hash-existing'),
        same(existingCached),
      );
    });

    test(
        'deleteCard removes stale links and rebuildCardCache repopulates index',
        () async {
      final fs = FileSystemService.instance;
      final assetsDir = fs.getAssetsPath(userId);
      const factIdA = '2026/11/10.md#ts_1';
      const factIdB = '2026/11/11.md#ts_2';

      await fs.safeWriteCardFile(
        userId,
        factIdA,
        const CardData(
          factId: factIdA,
          timestamp: 1794268800,
          status: 'completed',
          tags: [],
          uiConfigs: [],
          title: 'Card A',
          assets: ['![image](fs://photo_a.jpg)'],
        ),
      );
      await fs.safeWriteCardFile(
        userId,
        factIdB,
        const CardData(
          factId: factIdB,
          timestamp: 1794355200,
          status: 'completed',
          tags: [],
          uiConfigs: [],
          title: 'Card B',
          assets: ['[pdf](fs://doc_b.pdf)'],
        ),
      );

      await File(p.join(assetsDir, 'photo_a.jpg')).writeAsBytes([1, 2]);
      await File(p.join(assetsDir, 'doc_b.pdf')).writeAsBytes([3, 4]);

      // Clear index manually, then rebuild from disk.
      await db.cardDao.clearMediaAssetIndex();
      expect(await db.cardDao.getAllMediaAssets(), isEmpty);

      await fs.rebuildCardCache(userId);

      var items = await MediaLibraryService().listAll();
      var byName = {for (final item in items) item.fileName: item};
      expect(byName['photo_a.jpg']?.cardId, factIdA);
      expect(byName['photo_a.jpg']?.cardTitle, 'Card A');
      expect(byName['doc_b.pdf']?.cardId, factIdB);
      expect(byName['doc_b.pdf']?.cardTitle, 'Card B');

      // Delete Card A and confirm its asset falls back to unlinked.
      final deleted = await fs.deleteCard(userId, factIdA);
      expect(deleted, isTrue);

      items = await MediaLibraryService().listAll();
      byName = {for (final item in items) item.fileName: item};
      expect(byName['photo_a.jpg']?.cardId, isNull);
      expect(byName['photo_a.jpg']?.cardTitle, isNull);
      expect(byName['doc_b.pdf']?.cardId, factIdB);
      expect(byName['doc_b.pdf']?.cardTitle, 'Card B');
    });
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
