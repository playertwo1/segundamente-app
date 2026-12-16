import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'rebuild-user';
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('memex_card_rebuild_');
    await FileSystemService.init(tempDir.path);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> writeRawCard(
    String year,
    String month,
    String filename,
    String content,
  ) async {
    final dir = Directory(
      p.join(FileSystemService.instance.getCardsPath(userId), year, month),
    );
    await dir.create(recursive: true);
    await File(p.join(dir.path, filename)).writeAsString(content);
  }

  test(
      'rebuildCardCache produces rows identical to single-card updateCardCache',
      () async {
    final fs = FileSystemService.instance;
    final cards = [
      const CardData(
        factId: '2026/11/05.md#ts_1',
        createdAt: 1762300100,
        timestamp: 1762300000,
        status: 'completed',
        tags: ['work', 'area/alpha'],
        uiConfigs: [
          UiConfig(templateId: 'task', data: {'title': 'ship'}),
        ],
        fact: 'check https://example.com',
      ),
      const CardData(
        factId: '2026/11/05.md#ts_2',
        timestamp: 1762300200,
        status: 'completed',
        tags: ['notes'],
        uiConfigs: [],
        fact: '```dart\nvoid main() {}\n```',
      ),
    ];

    for (final card in cards) {
      await fs.safeWriteCardFile(userId, card.factId, card);
    }
    final beforeRows = await db.cardDao.getCards(limit: 50);

    await fs.rebuildCardCache(userId);
    final afterRows = await db.cardDao.getCards(limit: 50);

    expect(afterRows, hasLength(beforeRows.length));
    for (var i = 0; i < beforeRows.length; i++) {
      expect(afterRows[i].factId, beforeRows[i].factId);
      expect(afterRows[i].cardPath, beforeRows[i].cardPath);
      expect(afterRows[i].timestamp, beforeRows[i].timestamp);
      expect(afterRows[i].tags, beforeRows[i].tags);
      expect(afterRows[i].props, beforeRows[i].props);
    }
  });

  test('rebuildCardCache skips deleted, empty, and malformed card files',
      () async {
    final fs = FileSystemService.instance;

    await fs.safeWriteCardFile(
      userId,
      '2026/11/05.md#ts_1',
      const CardData(
        factId: '2026/11/05.md#ts_1',
        timestamp: 1762300001,
        status: 'completed',
        tags: ['keep'],
        uiConfigs: [],
      ),
    );
    await fs.safeWriteCardFile(
      userId,
      '2026/11/05.md#ts_2',
      const CardData(
        factId: '2026/11/05.md#ts_2',
        timestamp: 1762300002,
        status: 'completed',
        tags: ['gone'],
        uiConfigs: [],
        deleted: true,
      ),
    );
    await writeRawCard('2026', '11', '05_ts_3.yaml', '');
    await writeRawCard('2026', '11', '05_ts_4.yaml', ':\n  - [unclosed');

    await fs.rebuildCardCache(userId);

    final rows = await db.cardDao.getCards(limit: 50);
    expect(rows.map((r) => r.factId).toList(), ['2026/11/05.md#ts_1']);
  });

  test('rebuildCardCache clears stale rows when card directory is empty',
      () async {
    final fs = FileSystemService.instance;
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/10/01.md#ts_1',
        cardPath: 'Cards/2026/10/01_ts_1.yaml',
        timestamp: 1760000000,
        tags: '["stale"]',
      ),
    );
    expect(await db.cardDao.isCacheEmpty(), isFalse);

    // Ensure Cards directory exists and is empty.
    await Directory(fs.getCardsPath(userId)).create(recursive: true);

    await fs.rebuildCardCache(userId);
    expect(await db.cardDao.isCacheEmpty(), isTrue);
  });

  test('rebuildCardCache leaves existing cache intact if listing fails',
      () async {
    final fs = FileSystemService.instance;
    await db.cardDao.upsertCard(
      CardCacheCompanion.insert(
        factId: '2026/10/01.md#ts_1',
        cardPath: 'Cards/2026/10/01_ts_1.yaml',
        timestamp: 1760000000,
        tags: '["existing"]',
        props: const Value('|link|'),
      ),
    );

    // Replace Cards directory path with a regular file so Directory.list throws.
    final cardsPath = fs.getCardsPath(userId);
    await Directory(p.dirname(cardsPath)).create(recursive: true);
    await File(cardsPath).writeAsString('not a directory');

    await fs.rebuildCardCache(userId);

    final rows = await db.cardDao.getCards(limit: 50);
    expect(rows.map((r) => r.factId).toList(), ['2026/10/01.md#ts_1']);
    expect(rows.single.tags, '["existing"]');
    expect(rows.single.props, '|link|');
  });

  test('listAllCardFiles skips hidden entries and sorts descending', () async {
    final fs = FileSystemService.instance;

    await writeRawCard('2025', '12', '31_ts_2.yaml', 'timestamp: 1');
    await writeRawCard('2026', '01', '02_ts_1.yaml', 'timestamp: 2');
    await writeRawCard('2026', '01', '02_ts_10.yaml', 'timestamp: 3');
    await writeRawCard('2026', '01', '02_ts_2.yaml', 'timestamp: 4');
    await writeRawCard('2026', '01', '.02_ts_99.yaml', 'timestamp: 5');
    await writeRawCard('2026', '01', '02_ts_5.yaml.tmp', 'timestamp: 6');
    await writeRawCard('.2027', '01', '01_ts_1.yaml', 'timestamp: 7');
    await writeRawCard('2026', '.02', '01_ts_1.yaml', 'timestamp: 8');
    await writeRawCard('notes', '01', '01_ts_1.yaml', 'timestamp: 9');

    final listed = await fs.listAllCardFiles(userId);
    final factIds = listed.map(fs.factIdFromCardPath).toList();

    expect(factIds, [
      '2026/01/02.md#ts_10',
      '2026/01/02.md#ts_2',
      '2026/01/02.md#ts_1',
      '2025/12/31.md#ts_2',
    ]);
  });

  test('rebuildCardCache batches large rebuilds via isolate and honors guard',
      () async {
    final fs = FileSystemService.instance;
    const total = 48;

    for (var i = 1; i <= total; i++) {
      final day = ((i - 1) % 28 + 1).toString().padLeft(2, '0');
      await writeRawCard(
        '2026',
        '03',
        '${day}_ts_$i.yaml',
        '''
fact_id: "2026/03/$day.md#ts_$i"
created_at: ${1762400000 + i}
timestamp: ${1762400000 + i}
status: completed
tags:
  - batch
ui_configs: []
''',
      );
    }

    // Trigger two concurrent rebuilds; the second should skip via _isRebuilding.
    await Future.wait([
      fs.rebuildCardCache(userId),
      fs.rebuildCardCache(userId),
    ]);

    final rows = await db.cardDao.getCards(limit: 100);
    expect(rows, hasLength(total));
    expect(rows.first.factId, '2026/03/20.md#ts_$total');

    // Guard must be reset in finally so a subsequent rebuild succeeds.
    await db.cardDao.clearCache();
    expect(await db.cardDao.isCacheEmpty(), isTrue);
    await fs.rebuildCardCache(userId);
    expect(await db.cardDao.getCards(limit: 100), hasLength(total));
  });
}
