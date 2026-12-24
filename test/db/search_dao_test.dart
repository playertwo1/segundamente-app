import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/db/daos/search_dao.dart';

class _RecordingQueryExecutor extends QueryExecutor {
  final QueryExecutor _inner;
  final List<String> executedStatements = [];
  int? failOnInsertNumber;
  int _insertCount = 0;

  _RecordingQueryExecutor(this._inner);

  void resetRecording({int? failOnInsert}) {
    executedStatements.clear();
    failOnInsertNumber = failOnInsert;
    _insertCount = 0;
  }

  void _recordAndMaybeFail(String statement) {
    executedStatements.add(statement);
    if (failOnInsertNumber != null &&
        statement.trimLeft().toUpperCase().startsWith('INSERT INTO')) {
      _insertCount++;
      if (_insertCount == failOnInsertNumber) {
        throw StateError('Simulated SQLite failure on insert #$_insertCount');
      }
    }
  }

  @override
  SqlDialect get dialect => _inner.dialect;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) => _inner.ensureOpen(user);

  @override
  TransactionExecutor beginTransaction() {
    return _RecordingTransactionExecutor(_inner.beginTransaction(), this);
  }

  @override
  QueryExecutor beginExclusive() => _inner.beginExclusive();

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      _inner.runBatched(statements);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) {
    _recordAndMaybeFail(statement);
    return _inner.runCustom(statement, args);
  }

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      _inner.runDelete(statement, args);

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      _inner.runInsert(statement, args);

  @override
  Future<List<Map<String, Object?>>> runSelect(
          String statement, List<Object?> args) =>
      _inner.runSelect(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      _inner.runUpdate(statement, args);

  @override
  Future<void> close() => _inner.close();
}

class _RecordingTransactionExecutor extends TransactionExecutor {
  final TransactionExecutor _inner;
  final _RecordingQueryExecutor _parent;

  _RecordingTransactionExecutor(this._inner, this._parent);

  @override
  bool get supportsNestedTransactions => _inner.supportsNestedTransactions;

  @override
  SqlDialect get dialect => _inner.dialect;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) => _inner.ensureOpen(user);

  @override
  TransactionExecutor beginTransaction() =>
      _RecordingTransactionExecutor(_inner.beginTransaction(), _parent);

  @override
  QueryExecutor beginExclusive() => _inner.beginExclusive();

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      _inner.runBatched(statements);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) {
    _parent._recordAndMaybeFail(statement);
    return _inner.runCustom(statement, args);
  }

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      _inner.runDelete(statement, args);

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      _inner.runInsert(statement, args);

  @override
  Future<List<Map<String, Object?>>> runSelect(
          String statement, List<Object?> args) =>
      _inner.runSelect(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      _inner.runUpdate(statement, args);

  @override
  Future<void> send() => _inner.send();

  @override
  Future<void> rollback() => _inner.rollback();
}

Future<int> _countRows(AppDatabase db, String table) async {
  final row =
      await db.customSelect('SELECT COUNT(*) AS cnt FROM $table').getSingle();
  return row.read<int>('cnt');
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SearchDao batched FTS5 operations', () {
    late _RecordingQueryExecutor executor;
    late AppDatabase db;
    late SearchDao dao;

    setUp(() async {
      executor = _RecordingQueryExecutor(NativeDatabase.memory());
      db = AppDatabase.forTesting(executor);
      dao = db.searchDao;
      await dao.createFtsTables();
      executor.resetRecording();
    });

    tearDown(() async {
      await db.close();
    });

    test('replaceAllCardFts matches upsertCardFts search results and counts',
        () async {
      final baselineDb = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(baselineDb.close);
      await baselineDb.searchDao.createFtsTables();

      const entries = [
        CardFtsEntry(
          factId: 'card_1',
          title: 'Flutter Architecture',
          tags: 'flutter dart',
          content: 'Riverpod and Drift power local persistence',
          insight: 'Keep transactions short',
        ),
        CardFtsEntry(
          factId: 'card_2',
          title: 'SQLite Performance',
          tags: 'sqlite fts5',
          content: 'Batch FTS5 inserts inside one WAL transaction',
          insight: 'Avoid unindexed per-row delete scans',
        ),
      ];

      for (final e in entries) {
        await baselineDb.searchDao.upsertCardFts(
          factId: e.factId,
          title: e.title,
          tags: e.tags,
          content: e.content,
          insight: e.insight,
        );
      }

      executor.resetRecording();
      await dao.replaceAllCardFts(entries);

      final baselineResults =
          await baselineDb.searchDao.searchCards('transaction');
      final batchedResults = await dao.searchCards('transaction');

      expect(batchedResults.map((r) => r['fact_id']).toList(),
          equals(baselineResults.map((r) => r['fact_id']).toList()));
      expect(await _countRows(db, 'card_fts'), equals(2));

      // Exactly 1 table-wide DELETE and 0 per-row WHERE fact_id DELETEs.
      final deletes = executor.executedStatements
          .where((s) => s.toUpperCase().startsWith('DELETE FROM CARD_FTS'))
          .toList();
      expect(deletes, equals(['DELETE FROM card_fts']));
    });

    test(
        'replaceAllCardFts deduplicates keys, clears stale rows, and rolls back',
        () async {
      await dao.replaceAllCardFts(const [
        CardFtsEntry(
          factId: 'dup_1',
          title: 'Old Title',
          tags: 'oldtag',
          content: 'obsolete payload',
          insight: '',
        ),
        CardFtsEntry(
          factId: 'dup_1',
          title: 'New Title',
          tags: 'newtag',
          content: 'fresh payload',
          insight: '',
        ),
      ]);

      expect(await _countRows(db, 'card_fts'), equals(1));
      expect(await dao.searchCards('obsolete'), isEmpty);
      final fresh = (await dao.searchCards('fresh')).single;
      expect(fresh['fact_id'], 'dup_1');
      expect(fresh['content_snippet'], contains('<b>fresh</b>'));
      expect(fresh['title_snippet'], isNot(contains('newtag')));

      // Simulate mid-transaction failure: previous index must remain intact.
      executor.resetRecording(failOnInsert: 2);
      await expectLater(
        () => dao.replaceAllCardFts(const [
          CardFtsEntry(
            factId: 'c_a',
            title: 'Alpha',
            tags: '',
            content: 'alpha body',
            insight: '',
          ),
          CardFtsEntry(
            factId: 'c_b',
            title: 'Beta',
            tags: '',
            content: 'beta body',
            insight: '',
          ),
        ]),
        throwsA(isA<StateError>()),
      );
      executor.resetRecording();

      expect(await _countRows(db, 'card_fts'), equals(1));
      expect((await dao.searchCards('fresh')).single['fact_id'], 'dup_1');
      expect(await dao.searchCards('alpha'), isEmpty);

      // Empty list clears stale rows.
      await dao.replaceAllCardFts(const []);
      expect(await _countRows(db, 'card_fts'), equals(0));
      expect(await dao.searchCards('fresh'), isEmpty);
    });

    test('replaceAllPkmFts matches upsertPkmFts, deduplicates, and rolls back',
        () async {
      await dao.replaceAllPkmFts(const [
        PkmFtsEntry(
          filePath: 'notes/a.md',
          fileName: 'a.md',
          content: 'first version',
        ),
        PkmFtsEntry(
          filePath: 'notes/a.md',
          fileName: 'a.md',
          content: 'second version quantum',
        ),
        PkmFtsEntry(
          filePath: 'notes/b.md',
          fileName: 'b.md',
          content: 'nebula guide',
        ),
      ]);

      expect(await _countRows(db, 'pkm_fts'), equals(2));
      expect(await dao.searchPkmFiles('first'), isEmpty);
      expect(
          (await dao.searchPkmFiles('quantum')).single['path'], 'notes/a.md');
      expect((await dao.searchPkmFiles('nebula')).single['path'], 'notes/b.md');

      final deletes = executor.executedStatements
          .where((s) => s.toUpperCase().startsWith('DELETE FROM PKM_FTS'))
          .toList();
      expect(deletes, equals(['DELETE FROM pkm_fts']));

      // Rollback on failure preserves existing rows.
      executor.resetRecording(failOnInsert: 2);
      await expectLater(
        () => dao.replaceAllPkmFts(const [
          PkmFtsEntry(
            filePath: 'notes/x.md',
            fileName: 'x.md',
            content: 'xray',
          ),
          PkmFtsEntry(
            filePath: 'notes/y.md',
            fileName: 'y.md',
            content: 'yankee',
          ),
        ]),
        throwsA(isA<StateError>()),
      );
      executor.resetRecording();

      expect(await _countRows(db, 'pkm_fts'), equals(2));
      expect(
          (await dao.searchPkmFiles('quantum')).single['path'], 'notes/a.md');

      // Empty list clears all PKM rows.
      await dao.replaceAllPkmFts(const []);
      expect(await _countRows(db, 'pkm_fts'), equals(0));
    });

    test(
        'replaceCharacterWorldFts scopes to characterId, deduplicates, and rolls back',
        () async {
      await dao.replaceCharacterWorldFts('char_other', const [
        CharacterWorldFtsEntry(
          entryId: 'w_other',
          keys: 'galaxy',
          comment: 'other',
          content: 'other character lore',
        ),
      ]);

      executor.resetRecording();
      await dao.replaceCharacterWorldFts('char_1', const [
        CharacterWorldFtsEntry(
          entryId: '',
          keys: 'ignored',
          comment: 'empty id',
          content: 'should be skipped',
        ),
        CharacterWorldFtsEntry(
          entryId: 'w1',
          keys: 'castle',
          comment: 'old',
          content: 'ancient ruin',
        ),
        CharacterWorldFtsEntry(
          entryId: 'w1',
          keys: 'citadel',
          comment: 'new',
          content: 'floating fortress',
        ),
      ]);

      expect(await _countRows(db, 'character_world_fts'), equals(2));
      expect(await dao.searchCharacterWorldEntries('char_1', 'ruin'), isEmpty);
      expect(
        (await dao.searchCharacterWorldEntries('char_1', 'fortress'))
            .single['id'],
        'w1',
      );
      expect(
        (await dao.searchCharacterWorldEntries('char_other', 'galaxy'))
            .single['id'],
        'w_other',
      );

      // Rollback preserves previous char_1 rows.
      executor.resetRecording(failOnInsert: 2);
      await expectLater(
        () => dao.replaceCharacterWorldFts('char_1', const [
          CharacterWorldFtsEntry(
            entryId: 'w_new_1',
            keys: 'k1',
            comment: '',
            content: 'content1',
          ),
          CharacterWorldFtsEntry(
            entryId: 'w_new_2',
            keys: 'k2',
            comment: '',
            content: 'content2',
          ),
        ]),
        throwsA(isA<StateError>()),
      );
      executor.resetRecording();

      expect(
        (await dao.searchCharacterWorldEntries('char_1', 'fortress'))
            .single['id'],
        'w1',
      );

      // Empty replacement clears only char_1.
      await dao.replaceCharacterWorldFts('char_1', const []);
      expect(await _countRows(db, 'character_world_fts'), equals(1));
      expect(
        (await dao.searchCharacterWorldEntries('char_other', 'galaxy'))
            .single['id'],
        'w_other',
      );
    });

    test('replaceCharacterTimelineFts and upsertCharacterTimelineFtsBatch',
        () async {
      await dao.upsertCharacterTimelineFtsBatch('char_1', const [
        CharacterTimelineFtsEntry(
          eventId: 'ev_arch_1',
          source: 'archived',
          scene: 'chat',
          threadId: 't1',
          ts: '2026-01-01T00:00:00Z',
          eventType: 'userChatMessage',
          content: 'archived aurora memory',
          factId: '',
        ),
        CharacterTimelineFtsEntry(
          eventId: 'ev_arch_2',
          source: 'archived',
          scene: 'chat',
          threadId: 't1',
          ts: '2026-01-02T00:00:00Z',
          eventType: 'userChatMessage',
          content: 'archived comet memory',
          factId: '',
        ),
      ]);

      await dao.replaceCharacterTimelineFts(
        'char_1',
        const [
          CharacterTimelineFtsEntry(
            eventId: 'ev_rec_1',
            source: 'recent',
            scene: 'chat',
            threadId: 't1',
            ts: '2026-01-03T00:00:00Z',
            eventType: 'userChatMessage',
            content: 'recent old text',
            factId: '',
          ),
          CharacterTimelineFtsEntry(
            eventId: 'ev_rec_1',
            source: 'recent',
            scene: 'chat',
            threadId: 't1',
            ts: '2026-01-03T00:01:00Z',
            eventType: 'userChatMessage',
            content: 'recent telescope note',
            factId: '',
          ),
        ],
        source: 'recent',
      );

      // Archived rows remain untouched; recent row is deduplicated.
      expect(await _countRows(db, 'character_timeline_fts'), equals(3));
      expect(
        (await dao.searchCharacterTimeline('char_1', 'aurora'))
            .single['event_id'],
        'ev_arch_1',
      );
      expect(
        (await dao.searchCharacterTimeline('char_1', 'telescope'))
            .single['event_id'],
        'ev_rec_1',
      );
      expect(
        await dao.searchCharacterTimeline('char_1', 'old'),
        isEmpty,
      );

      // Batch upsert updates ev_arch_1 without deleting ev_arch_2 or ev_rec_1.
      await dao.upsertCharacterTimelineFtsBatch('char_1', const [
        CharacterTimelineFtsEntry(
          eventId: 'ev_arch_1',
          source: 'archived',
          scene: 'chat',
          threadId: 't1',
          ts: '2026-01-01T00:00:00Z',
          eventType: 'userChatMessage',
          content: 'archived solstice updated',
          factId: '',
        ),
      ]);

      expect(await _countRows(db, 'character_timeline_fts'), equals(3));
      expect(
        await dao.searchCharacterTimeline('char_1', 'aurora'),
        isEmpty,
      );
      expect(
        (await dao.searchCharacterTimeline('char_1', 'solstice'))
            .single['event_id'],
        'ev_arch_1',
      );
      expect(
        (await dao.searchCharacterTimeline('char_1', 'comet'))
            .single['event_id'],
        'ev_arch_2',
      );

      // Chunked batch upsert > 500 entries succeeds without duplicate rows.
      final largeBatch = List.generate(
        650,
        (i) => CharacterTimelineFtsEntry(
          eventId: 'bulk_$i',
          source: 'archived',
          scene: 'chat',
          threadId: 't_bulk',
          ts: '2026-02-01T00:00:00Z',
          eventType: 'userChatMessage',
          content: 'bulk_token_$i archived entry',
          factId: '',
        ),
      );
      await dao.upsertCharacterTimelineFtsBatch('char_1', largeBatch);
      // Upsert again to confirm chunked DELETE removes prior keys.
      await dao.upsertCharacterTimelineFtsBatch('char_1', largeBatch);
      expect(await _countRows(db, 'character_timeline_fts'), equals(3 + 650));
      expect(
        (await dao.searchCharacterTimeline('char_1', 'bulk_token_649'))
            .single['event_id'],
        'bulk_649',
      );

      // Empty recent replacement clears recent only.
      await dao.replaceCharacterTimelineFts('char_1', const [],
          source: 'recent');
      expect(await _countRows(db, 'character_timeline_fts'), equals(2 + 650));
      expect(
        await dao.searchCharacterTimeline('char_1', 'telescope'),
        isEmpty,
      );
    });

    test('single-row upsert methods update atomically without duplicates',
        () async {
      await dao.upsertCardFts(
        factId: 'f1',
        title: 'v1',
        tags: 't',
        content: 'alpha',
        insight: '',
      );
      await dao.upsertCardFts(
        factId: 'f1',
        title: 'v2',
        tags: 't',
        content: 'omega',
        insight: '',
      );
      expect(await _countRows(db, 'card_fts'), equals(1));
      expect(await dao.searchCards('alpha'), isEmpty);
      expect((await dao.searchCards('omega')).single['fact_id'], 'f1');

      await dao.upsertPkmFts(
        filePath: 'doc.md',
        fileName: 'doc.md',
        content: 'before',
      );
      await dao.upsertPkmFts(
        filePath: 'doc.md',
        fileName: 'doc.md',
        content: 'after',
      );
      expect(await _countRows(db, 'pkm_fts'), equals(1));
      expect(await dao.searchPkmFiles('before'), isEmpty);
      expect((await dao.searchPkmFiles('after')).single['path'], 'doc.md');
    });
  });

  group('SearchDao disk-backed WAL regression', () {
    late Directory tempDir;
    late AppDatabase db;
    late SearchDao dao;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('search_dao_wal_test_');
      final dbFile = File('${tempDir.path}/fts_wal.sqlite');
      db = AppDatabase.forTesting(
        NativeDatabase(
          dbFile,
          setup: (rawDb) {
            rawDb.execute('PRAGMA journal_mode=WAL;');
            rawDb.execute('PRAGMA busy_timeout=5000;');
          },
        ),
      );
      dao = db.searchDao;
      await dao.createFtsTables();
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('rebuilds 1,500 cards and 1,500 PKM rows in WAL mode accurately',
        () async {
      const rowCount = 1500;
      final cards = List.generate(
        rowCount,
        (i) => CardFtsEntry(
          factId: 'fact_$i',
          title: 'Card Title $i',
          tags: 'tag_${i % 20}',
          content: 'Unique card marker card_needle_$i for search recall',
          insight: 'Insight note $i',
        ),
      );
      final pkmFiles = List.generate(
        rowCount,
        (i) => PkmFtsEntry(
          filePath: 'folder_${i % 10}/doc_$i.md',
          fileName: 'doc_$i.md',
          content: 'Unique PKM marker pkm_needle_$i for search recall',
        ),
      );

      await dao.replaceAllCardFts(cards);
      await dao.replaceAllPkmFts(pkmFiles);

      expect(await _countRows(db, 'card_fts'), equals(rowCount));
      expect(await _countRows(db, 'pkm_fts'), equals(rowCount));

      for (final idx in [0, 749, 1499]) {
        final cardMatches = await dao.searchCards('card_needle_$idx');
        expect(cardMatches.map((r) => r['fact_id']), contains('fact_$idx'));

        final pkmMatches = await dao.searchPkmFiles('pkm_needle_$idx');
        expect(
          pkmMatches.map((r) => r['path']),
          contains('folder_${idx % 10}/doc_$idx.md'),
        );
      }

      // Re-running with empty lists clears all rows cleanly.
      await dao.replaceAllCardFts(const []);
      await dao.replaceAllPkmFts(const []);
      expect(await _countRows(db, 'card_fts'), equals(0));
      expect(await _countRows(db, 'pkm_fts'), equals(0));
    });
  });
}
