import 'dart:convert';

import 'package:drift/drift.dart';
import '../app_database.dart';
import '../tables.dart';
import 'package:memex/domain/models/card_props.dart';

part 'card_dao.g.dart';

/// Lightweight card metadata used to link local media assets to their cards.
class CardAssetLink {
  const CardAssetLink({
    required this.factId,
    required this.title,
    required this.assetFileNames,
  });

  final String factId;
  final String? title;
  final List<String> assetFileNames;
}

@DriftAccessor(tables: [CardCache, MediaAssetIndex])
class CardDao extends DatabaseAccessor<AppDatabase> with _$CardDaoMixin {
  CardDao(super.db);

  /// Check if the cache is empty
  Future<bool> isCacheEmpty() async {
    // Use limit(1) to check existence without scanning the full table
    final query = selectOnly(cardCache)
      ..addColumns([cardCache.factId])
      ..limit(1);
    final result = await query.get();
    return result.isEmpty;
  }

  /// Clear the entire cache
  Future<void> clearCache() async {
    await delete(cardCache).go();
  }

  /// Insert or update a card in the cache
  Future<void> upsertCard(CardCacheCompanion card) async {
    await into(cardCache).insertOnConflictUpdate(card);
  }

  /// Atomically replace all cached cards (and optionally the media asset index)
  /// in a single transaction
  Future<void> replaceAllCards(
    List<CardCacheCompanion> cards, {
    List<MediaAssetIndexCompanion>? mediaAssets,
  }) async {
    await transaction(() async {
      await delete(cardCache).go();
      if (cards.isNotEmpty) {
        await batch((b) {
          b.insertAllOnConflictUpdate(cardCache, cards);
        });
      }
      if (mediaAssets != null) {
        await delete(mediaAssetIndex).go();
        if (mediaAssets.isNotEmpty) {
          await batch((b) {
            b.insertAll(
              mediaAssetIndex,
              mediaAssets,
              mode: InsertMode.insertOrReplace,
            );
          });
        }
      }
    });
  }

  /// Delete a card from cache by factId
  Future<void> deleteCard(String factId) async {
    await (delete(cardCache)..where((tbl) => tbl.factId.equals(factId))).go();
  }

  /// Replace all indexed media asset rows for [factId].
  Future<void> replaceMediaAssetsForCard({
    required String factId,
    required String? cardTitle,
    required int cardTimestamp,
    required Iterable<String> fileNames,
  }) async {
    final normalizedTitle =
        (cardTitle ?? '').trim().isEmpty ? null : cardTitle!.trim();
    final uniqueNames = <String>{
      for (final name in fileNames)
        if (name.trim().isNotEmpty) name.trim(),
    };

    await transaction(() async {
      await (delete(mediaAssetIndex)..where((tbl) => tbl.factId.equals(factId)))
          .go();
      if (uniqueNames.isEmpty) return;
      await batch((b) {
        b.insertAll(
          mediaAssetIndex,
          [
            for (final fileName in uniqueNames)
              MediaAssetIndexCompanion.insert(
                fileName: fileName,
                factId: factId,
                cardTitle: Value(normalizedTitle),
                cardTimestamp: cardTimestamp,
              ),
          ],
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }

  /// Delete all indexed media asset rows owned by [factId].
  Future<void> deleteMediaAssetsForCard(String factId) async {
    await (delete(mediaAssetIndex)..where((tbl) => tbl.factId.equals(factId)))
        .go();
  }

  /// Clear all rows from the media asset index.
  Future<void> clearMediaAssetIndex() async {
    await delete(mediaAssetIndex).go();
  }

  /// Fetch all indexed media asset links.
  Future<List<MediaAssetIndexData>> getAllMediaAssets() {
    return select(mediaAssetIndex).get();
  }

  /// Tag list of every cached card, one entry per card.
  Future<List<List<String>>> getAllTagLists() async {
    final query = selectOnly(cardCache)..addColumns([cardCache.tags]);
    final rows = await query.get();
    return [
      for (final row in rows) _decodeStringList(row.read(cardCache.tags)),
    ];
  }

  /// Cached cards that reference at least one asset, ordered newest-first.
  Future<List<CardAssetLink>> getAssetCardLinks() async {
    final query = selectOnly(cardCache)
      ..addColumns([cardCache.factId, cardCache.title, cardCache.assets])
      ..where(cardCache.assets.equals('[]').not())
      ..orderBy([
        OrderingTerm(expression: cardCache.timestamp, mode: OrderingMode.desc),
        OrderingTerm(expression: cardCache.factId, mode: OrderingMode.desc),
      ]);
    final rows = await query.get();
    return [
      for (final row in rows)
        CardAssetLink(
          factId: row.read(cardCache.factId)!,
          title: row.read(cardCache.title),
          assetFileNames: _decodeStringList(row.read(cardCache.assets)),
        ),
    ];
  }

  /// Query cards with filters and pagination
  Future<List<CardCacheData>> getCards({
    int page = 1,
    int limit = 20,
    List<String>? tags,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool favoritesOnly = false,
  }) async {
    final query = select(cardCache);

    if (favoritesOnly) {
      query.where((tbl) => tbl.props.like('%|$propFavorite|%'));
    }

    // Date Filters
    if (dateFrom != null) {
      final fromTs = DateTime(dateFrom.year, dateFrom.month, dateFrom.day)
              .millisecondsSinceEpoch ~/
          1000;
      query.where((tbl) => tbl.timestamp.isBiggerOrEqualValue(fromTs));
    }
    if (dateTo != null) {
      // End of dateTo day
      final toDate = DateTime(dateTo.year, dateTo.month, dateTo.day)
          .add(const Duration(days: 1))
          .subtract(const Duration(seconds: 1));
      final toTs = toDate.millisecondsSinceEpoch ~/ 1000;
      query.where((tbl) => tbl.timestamp.isSmallerOrEqualValue(toTs));
    }

    // Tag filters (JSON list string, LIKE). Several tags combine with AND:
    // the card needs every one. A parent tag also matches the tags under it:
    // area -> area/projeto. A tag with the property prefix asks for a derived
    // property (see card_props.dart) instead of a tag.
    if (tags != null) {
      for (final t in tags) {
        final prop = propOfTag(t);
        final one = prop != null
            ? cardCache.props.like('%|$prop|%')
            : cardCache.tags
                    .like('%"${_likeLiteral(t)}"%', escapeChar: _likeEscape) |
                cardCache.tags
                    .like('%"${_likeLiteral(t)}/%', escapeChar: _likeEscape);
        query.where((tbl) => one);
      }
    }

    // Sorting: Timestamp DESC, then FactId DESC
    query.orderBy([
      (t) => OrderingTerm(expression: t.timestamp, mode: OrderingMode.desc),
      (t) => OrderingTerm(expression: t.factId, mode: OrderingMode.desc)
    ]);

    // Pagination
    final offset = (page - 1) * limit;
    query.limit(limit, offset: offset);

    return await query.get();
  }
}

List<String> _decodeStringList(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded.map((e) => e.toString()).toList();
  } on FormatException {
    // A malformed row degrades to an empty list instead of breaking the query.
  }
  return const [];
}

/// [text] with the LIKE wildcards escaped, so `obra_1` does not match `obra21`.
String _likeLiteral(String text) => text
    .replaceAll(_likeEscape, '$_likeEscape$_likeEscape')
    .replaceAll('%', '$_likeEscape%')
    .replaceAll('_', '${_likeEscape}_');

const _likeEscape = '\\';
