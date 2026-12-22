import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/character_history_acquaintance_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/character_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('browses existing moments and schedules acquaintance only once',
      () async {
    final root = await Directory.systemTemp.createTemp('character_history_');
    final fileSystem = FileSystemService.detached(dataRoot: root.path);
    final workspace = CharacterWorkspaceService(fileSystem: fileSystem);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(db: db);
    final service = CharacterHistoryAcquaintanceService.forTesting(
      fileSystem: fileSystem,
      workspaceService: workspace,
      taskExecutor: executor,
    );
    final character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她对平常生活里的小事很好奇。',
      enabled: true,
    );
    addTearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });

    for (final entry in [
      (
        id: '2026/07/13.md#ts_1',
        timestamp: 1783951200,
        title: '不想长大',
        fact: '小朋友说现在每天都玩不够。',
      ),
      (
        id: '2025/02/02.md#ts_1',
        timestamp: 1738483200,
        title: '回家',
        fact: '一家人一起回家吃饭。',
      ),
    ]) {
      await fileSystem.writeYamlFile(
        fileSystem.getCardPath('user-1', entry.id),
        CardData(
          factId: entry.id,
          timestamp: entry.timestamp,
          status: 'completed',
          tags: const ['日常'],
          uiConfigs: const [],
          title: entry.title,
          fact: entry.fact,
        ).toJson(),
      );
    }

    final page = await service.browseMoments(
      userId: 'user-1',
      page: 1,
      pageSize: 1,
    );
    expect(page.total, 2);
    expect(page.hasMore, isTrue);
    expect(page.moments.single.factId, '2026/07/13.md#ts_1');

    final search = await service.searchMoments(
      userId: 'user-1',
      query: '回家',
    );
    expect(search.single.factId, '2025/02/02.md#ts_1');

    expect(
      await service.ensureScheduled(userId: 'user-1', character: character),
      isTrue,
    );
    expect(
      await service.ensureScheduled(userId: 'user-1', character: character),
      isFalse,
    );
    expect(await db.select(db.tasks).get(), hasLength(1));
  });

  group('searchMoments indexed vs fallback parity', () {
    Future<void> writeCard(
      FileSystemService fileSystem,
      AppDatabase? db, {
      required String userId,
      required String factId,
      required int timestamp,
      String? title,
      String? fact,
      String? insightSummary,
      List<String> tags = const [],
      String? address,
      bool deleted = false,
      bool indexInFts = true,
    }) async {
      final card = CardData(
        factId: factId,
        timestamp: timestamp,
        status: 'completed',
        tags: tags,
        uiConfigs: const [],
        title: title,
        fact: fact,
        insight: insightSummary != null
            ? CardInsight(text: '', summary: insightSummary)
            : null,
        address: address,
        deleted: deleted,
      );
      await fileSystem.writeYamlFile(
        fileSystem.getCardPath(userId, factId),
        card.toJson(),
      );
      if (db != null && indexInFts) {
        await db.searchDao.upsertCardFts(
          factId: factId,
          title: title ?? '',
          tags: tags.join(' '),
          content: fact ?? '',
          insight: insightSummary ?? '',
        );
      }
    }

    test(
        'returns identical results and respects limit for title, content, tag, and address queries',
        () async {
      final root =
          await Directory.systemTemp.createTemp('character_history_parity_');
      final fileSystem = FileSystemService.detached(dataRoot: root.path);
      final workspace = CharacterWorkspaceService(fileSystem: fileSystem);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final indexedService = CharacterHistoryAcquaintanceService.forTesting(
        fileSystem: fileSystem,
        workspaceService: workspace,
        taskExecutor: executor,
        searchDao: db.searchDao,
      );
      final fallbackService = CharacterHistoryAcquaintanceService.forTesting(
        fileSystem: fileSystem,
        workspaceService: workspace,
        taskExecutor: executor,
      );
      addTearDown(() async {
        await db.close();
        await root.delete(recursive: true);
      });

      const userId = 'user-parity';
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2026/07/10.md#ts_1',
        timestamp: 1783641600,
        title: 'Morning Espresso Walk',
        fact: 'Picked up a double shot near the park.',
        tags: const ['coffee', 'routine'],
        address: 'Avenida Paulista',
      );
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2026/07/11.md#ts_1',
        timestamp: 1783728000,
        title: 'Quiet Afternoon',
        fact: 'Read a book about espresso roasting techniques.',
        tags: const ['reading'],
        address: 'Rua Augusta',
      );
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2026/07/12.md#ts_1',
        timestamp: 1783814400,
        title: 'Insight Only Note',
        fact: '',
        insightSummary: 'Reflections on deepfocus habits.',
        tags: const ['reflection', 'coffee'],
        address: 'Pinheiros Station',
      );
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2026/07/13.md#ts_1',
        timestamp: 1783900800,
        title: 'Deleted Espresso Card',
        fact: 'This espresso card was deleted.',
        tags: const ['coffee'],
        address: 'Avenida Paulista',
        deleted: true,
      );

      // Title query
      final titleIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'Morning Espresso',
      );
      final titleFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'Morning Espresso',
      );
      expect(
        titleIndexed.map((m) => m.factId).toSet(),
        equals(titleFallback.map((m) => m.factId).toSet()),
      );
      expect(titleIndexed.map((m) => m.factId), ['2026/07/10.md#ts_1']);

      // Content (fact) query with limit < total matches
      final contentIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'espresso',
        limit: 1,
      );
      final contentFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'espresso',
        limit: 1,
      );
      expect(contentIndexed, hasLength(1));
      expect(contentFallback, hasLength(1));

      final contentAllIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'espresso',
        limit: 10,
      );
      final contentAllFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'espresso',
        limit: 10,
      );
      expect(
        contentAllIndexed.map((m) => m.factId).toSet(),
        equals(contentAllFallback.map((m) => m.factId).toSet()),
      );
      // Deleted card must be excluded in both paths.
      expect(
        contentAllIndexed.map((m) => m.factId).toSet(),
        equals({'2026/07/10.md#ts_1', '2026/07/11.md#ts_1'}),
      );

      // Insight summary content query
      final insightIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'deepfocus',
      );
      final insightFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'deepfocus',
      );
      expect(
        insightIndexed.map((m) => m.factId),
        equals(insightFallback.map((m) => m.factId)),
      );
      expect(insightIndexed.single.factId, '2026/07/12.md#ts_1');

      // Tag query
      final tagIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'coffee',
      );
      final tagFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'coffee',
      );
      expect(
        tagIndexed.map((m) => m.factId).toSet(),
        equals(tagFallback.map((m) => m.factId).toSet()),
      );
      expect(
        tagIndexed.map((m) => m.factId).toSet(),
        equals({'2026/07/10.md#ts_1', '2026/07/12.md#ts_1'}),
      );

      // Address-only query (not indexed in card_fts -> resolved via isolate fallback)
      final addressIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'Pinheiros Station',
      );
      final addressFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'Pinheiros Station',
      );
      expect(
        addressIndexed.map((m) => m.factId),
        equals(addressFallback.map((m) => m.factId)),
      );
      expect(addressIndexed.single.factId, '2026/07/12.md#ts_1');

      // Mid-word substring query (FTS5 unicode61 misses -> isolate fallback preserves 100% recall)
      final substringIndexed = await indexedService.searchMoments(
        userId: userId,
        query: 'spresso',
      );
      final substringFallback = await fallbackService.searchMoments(
        userId: userId,
        query: 'spresso',
      );
      expect(
        substringIndexed.map((m) => m.factId).toSet(),
        equals(substringFallback.map((m) => m.factId).toSet()),
      );
      expect(
        substringIndexed.map((m) => m.factId).toSet(),
        equals({'2026/07/10.md#ts_1', '2026/07/11.md#ts_1'}),
      );
    });

    test(
        'short-circuits disk scan when card_fts yields limit verified matches and merges partial recall without duplicates',
        () async {
      final root =
          await Directory.systemTemp.createTemp('character_history_fts_');
      final fileSystem = FileSystemService.detached(dataRoot: root.path);
      final workspace = CharacterWorkspaceService(fileSystem: fileSystem);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final indexedService = CharacterHistoryAcquaintanceService.forTesting(
        fileSystem: fileSystem,
        workspaceService: workspace,
        taskExecutor: executor,
        searchDao: db.searchDao,
      );
      addTearDown(() async {
        await db.close();
        await root.delete(recursive: true);
      });

      const userId = 'user-fts';
      // Older card indexed in card_fts.
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2025/01/01.md#ts_1',
        timestamp: 1735689600,
        title: 'Lantern Festival',
        fact: 'Watched lanterns float over the river.',
        indexInFts: true,
      );
      // Newer card matching only by address (not indexed in card_fts).
      await writeCard(
        fileSystem,
        db,
        userId: userId,
        factId: '2026/08/01.md#ts_1',
        timestamp: 1785542400,
        title: 'Evening Stroll',
        fact: 'Walked downtown after dinner.',
        address: 'Lantern Square',
        indexInFts: false,
      );
      // Stale card_fts entry whose file does not exist on disk.
      await db.searchDao.upsertCardFts(
        factId: '2026/09/01.md#ts_99',
        title: 'Lantern Ghost',
        tags: '',
        content: 'Deleted file still in FTS.',
        insight: '',
      );
      // Malformed fact_id in card_fts must not crash getCardPath.
      await db.searchDao.upsertCardFts(
        factId: 'malformed-fact-id',
        title: 'Lantern Broken',
        tags: '',
        content: 'Bad id.',
        insight: '',
      );

      // With limit=1, FTS returns the indexed card, verifies it, and returns immediately.
      final limited = await indexedService.searchMoments(
        userId: userId,
        query: 'lantern',
        limit: 1,
      );
      expect(limited.map((m) => m.factId), ['2025/01/01.md#ts_1']);

      // With limit=5, FTS yields 1 verified match (< limit) so fallback runs
      // and adds the address-only card without duplicating the FTS match.
      final merged = await indexedService.searchMoments(
        userId: userId,
        query: 'lantern',
        limit: 5,
      );
      expect(
        merged.map((m) => m.factId),
        ['2025/01/01.md#ts_1', '2026/08/01.md#ts_1'],
      );
    });

    test('falls back cleanly when SearchDao throws', () async {
      final root =
          await Directory.systemTemp.createTemp('character_history_err_');
      final fileSystem = FileSystemService.detached(dataRoot: root.path);
      final workspace = CharacterWorkspaceService(fileSystem: fileSystem);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final service = CharacterHistoryAcquaintanceService.forTesting(
        fileSystem: fileSystem,
        workspaceService: workspace,
        taskExecutor: executor,
        searchDao: db.searchDao,
      );
      addTearDown(() async {
        await root.delete(recursive: true);
      });

      const userId = 'user-err';
      await writeCard(
        fileSystem,
        null,
        userId: userId,
        factId: '2026/05/01.md#ts_1',
        timestamp: 1777593600,
        title: 'Resilient Search',
        fact: 'Still found even if SQLite is closed.',
      );

      // Closing the DB forces SearchDao.searchCards to throw.
      await db.close();

      final results = await service.searchMoments(
        userId: userId,
        query: 'resilient',
      );
      expect(results.map((m) => m.factId), ['2026/05/01.md#ts_1']);
    });

    test('browseMoments batches page reads across more than 16 cards',
        () async {
      final root =
          await Directory.systemTemp.createTemp('character_history_browse_');
      final fileSystem = FileSystemService.detached(dataRoot: root.path);
      final workspace = CharacterWorkspaceService(fileSystem: fileSystem);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final service = CharacterHistoryAcquaintanceService.forTesting(
        fileSystem: fileSystem,
        workspaceService: workspace,
        taskExecutor: executor,
      );
      addTearDown(() async {
        await db.close();
        await root.delete(recursive: true);
      });

      const userId = 'user-browse';
      for (var day = 1; day <= 22; day++) {
        final dd = day.toString().padLeft(2, '0');
        await writeCard(
          fileSystem,
          null,
          userId: userId,
          factId: '2026/03/$dd.md#ts_1',
          timestamp: 1772323200 + day * 86400,
          title: 'Day $dd',
          fact: day == 20 ? '' : 'Moment on day $dd',
          deleted: day == 21,
        );
      }

      final page1 = await service.browseMoments(
        userId: userId,
        page: 1,
        pageSize: 20,
      );
      expect(page1.total, 22);
      expect(page1.hasMore, isTrue);
      // 20 cards on page 1 minus day 21 (deleted) and day 20 (empty content) = 18.
      expect(page1.moments, hasLength(18));
      expect(page1.moments.first.factId, '2026/03/22.md#ts_1');
      expect(page1.moments.last.factId, '2026/03/03.md#ts_1');

      final page2 = await service.browseMoments(
        userId: userId,
        page: 2,
        pageSize: 20,
      );
      expect(page2.total, 22);
      expect(page2.hasMore, isFalse);
      expect(
        page2.moments.map((m) => m.factId),
        ['2026/03/02.md#ts_1', '2026/03/01.md#ts_1'],
      );
    });
  });
}
