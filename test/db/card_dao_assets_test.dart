import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/db/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  test('getAssetCardLinks filters empty assets and orders newest-first',
      () async {
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_1',
        cardPath: 'Cards/2026/05/01_ts_1.yaml',
        timestamp: 1000,
        tags: '[]',
        title: const Value('No assets'),
      ),
    );
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_2',
        cardPath: 'Cards/2026/05/01_ts_2.yaml',
        timestamp: 2000,
        tags: '[]',
        title: const Value('Older card'),
        assets: const Value('["photo_a.jpg"]'),
      ),
    );
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_3',
        cardPath: 'Cards/2026/05/01_ts_3.yaml',
        timestamp: 3000,
        tags: '[]',
        title: const Value('Tie A'),
        assets: const Value('["doc_1.pdf"]'),
      ),
    );
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_4',
        cardPath: 'Cards/2026/05/01_ts_4.yaml',
        timestamp: 3000,
        tags: '[]',
        title: const Value('Tie B'),
        assets: const Value('["doc_1.pdf","audio_1.m4a"]'),
      ),
    );

    final links = await db.cardDao.getAssetCardLinks();

    expect(
      links.map((e) => e.factId),
      [
        '2026/05/01.md#ts_4',
        '2026/05/01.md#ts_3',
        '2026/05/01.md#ts_2',
      ],
    );
    expect(links.first.title, 'Tie B');
    expect(links.first.assetFileNames, ['doc_1.pdf', 'audio_1.m4a']);
    expect(links.last.title, 'Older card');
    expect(links.last.assetFileNames, ['photo_a.jpg']);
  });

  test('getAssetCardLinks degrades malformed JSON without failing', () async {
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_1',
        cardPath: 'Cards/2026/05/01_ts_1.yaml',
        timestamp: 1000,
        tags: '[]',
        title: const Value('Broken JSON'),
        assets: const Value('not-valid-json'),
      ),
    );
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/05/01.md#ts_2',
        cardPath: 'Cards/2026/05/01_ts_2.yaml',
        timestamp: 2000,
        tags: '[]',
        title: const Value('Valid'),
        assets: const Value('["ok.png"]'),
      ),
    );

    final links = await db.cardDao.getAssetCardLinks();

    expect(links, hasLength(2));
    expect(links[0].factId, '2026/05/01.md#ts_2');
    expect(links[0].assetFileNames, ['ok.png']);
    expect(links[1].factId, '2026/05/01.md#ts_1');
    expect(links[1].assetFileNames, isEmpty);
  });

  test('getAssetCardLinks returns more than 500 asset-linked cards', () async {
    const total = 550;
    for (var i = 1; i <= total; i++) {
      await db.cardDao.upsertCard(
        CardCacheCompanion.insert(
          factId: '2026/05/01.md#ts_$i',
          cardPath: 'Cards/2026/05/01_ts_$i.yaml',
          timestamp: 1000 + i,
          tags: '[]',
          title: Value('Card $i'),
          assets: Value('["img_$i.png"]'),
        ),
      );
    }

    final links = await db.cardDao.getAssetCardLinks();

    expect(links, hasLength(total));
    expect(links.first.factId, '2026/05/01.md#ts_$total');
    expect(links.last.factId, '2026/05/01.md#ts_1');
  });
}
