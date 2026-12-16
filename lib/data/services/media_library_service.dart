import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/db/daos/card_dao.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/utils/async_pool.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;

/// Metadata linking a local media asset filename to its owning journal card.
class MediaAssetLink {
  const MediaAssetLink({
    required this.factId,
    this.cardTitle,
    this.cardTimestamp,
  });

  final String factId;
  final String? cardTitle;
  final int? cardTimestamp;
}

/// Scans the user's `Facts/assets/` directory for photos, PDFs, and audios,
/// and links each file back to its timeline card via the SQLite media index.
class MediaLibraryService {
  MediaLibraryService({
    Future<String?> Function()? getAssetsDir,
    Future<Map<String, MediaAssetLink>> Function()? loadAssetIndex,
    Future<List<CardAssetLink>> Function()? loadCardAssetLinks,
    Future<List<TimelineCardModel>> Function()? loadCards,
  })  : _getAssetsDir = getAssetsDir ?? _defaultGetAssetsDir,
        _loadAssetIndex = loadAssetIndex,
        _loadCardAssetLinks = loadCardAssetLinks,
        _loadCards = loadCards;

  static final Logger _logger = getLogger('MediaLibraryService');
  static const int _statConcurrency = 16;

  final Future<String?> Function() _getAssetsDir;
  final Future<Map<String, MediaAssetLink>> Function()? _loadAssetIndex;
  final Future<List<CardAssetLink>> Function()? _loadCardAssetLinks;
  final Future<List<TimelineCardModel>> Function()? _loadCards;

  static Future<String?> _defaultGetAssetsDir() async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return null;
    return FileSystemService.instance.getAssetsPath(userId);
  }

  static Future<Map<String, MediaAssetLink>> _defaultLoadAssetIndex() async {
    if (!AppDatabase.isInitialized) return const {};
    final db = AppDatabase.instance;
    if (await db.cardDao.isCacheEmpty()) {
      final userId = await UserStorage.getUserId();
      if (userId != null && userId.isNotEmpty) {
        await FileSystemService.instance.rebuildCardCache(userId);
      }
    }
    final rows = await db.cardDao.getAllMediaAssets();
    return {
      for (final row in rows)
        row.fileName: MediaAssetLink(
          factId: row.factId,
          cardTitle: row.cardTitle,
          cardTimestamp: row.cardTimestamp,
        ),
    };
  }

  /// Returns all local photos, PDFs, and audio files sorted newest-first.
  Future<List<MediaLibraryItem>> listAll() async {
    final assetsDirPath = await _getAssetsDir();
    if (assetsDirPath == null || assetsDirPath.isEmpty) return const [];

    final dir = Directory(assetsDirPath);
    if (!await dir.exists()) return const [];

    final linkByFileName = await _loadAssetIndexSafe();
    final candidates =
        <({File file, String fileName, MediaLibraryKind kind})>[];

    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (entity is! File) continue;
      final fileName = p.basename(entity.path);
      final kind = classifyMediaKind(fileName);
      if (kind == null) continue;
      candidates.add((file: entity, fileName: fileName, kind: kind));
    }

    final results = await mapWithLimit(
      candidates,
      (candidate) async {
        try {
          final stat = await candidate.file.stat();
          final link = linkByFileName[candidate.fileName];
          return MediaLibraryItem(
            fileName: candidate.fileName,
            filePath: candidate.file.path,
            kind: candidate.kind,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
            cardId: link?.factId,
            cardTitle: link?.cardTitle,
          );
        } catch (e) {
          _logger.warning('Failed to stat asset ${candidate.fileName}: $e');
          return null;
        }
      },
      limit: _statConcurrency,
    );

    final items = results.whereType<MediaLibraryItem>().toList();
    items.sort((a, b) {
      final cmp = b.modifiedAt.compareTo(a.modifiedAt);
      return cmp != 0 ? cmp : a.fileName.compareTo(b.fileName);
    });
    return items;
  }

  Future<Map<String, MediaAssetLink>> _loadAssetIndexSafe() async {
    try {
      final loadAssetIndex = _loadAssetIndex;
      if (loadAssetIndex != null) {
        return await loadAssetIndex();
      }

      final loadAssetLinks = _loadCardAssetLinks;
      if (loadAssetLinks != null) {
        final map = <String, MediaAssetLink>{};
        final links = await loadAssetLinks();
        for (final link in links) {
          for (final rawName in link.assetFileNames) {
            final name = _extractFileName(rawName);
            if (name != null && name.isNotEmpty) {
              map.putIfAbsent(
                name,
                () => MediaAssetLink(
                  factId: link.factId,
                  cardTitle: link.title,
                ),
              );
            }
          }
        }
        return map;
      }

      final loadCards = _loadCards;
      if (loadCards != null) {
        final map = <String, MediaAssetLink>{};
        final cards = await loadCards();
        for (final card in cards) {
          final assets = card.assets;
          if (assets == null || assets.isEmpty) continue;
          for (final asset in assets) {
            final name = _extractFileName(asset.url);
            if (name != null && name.isNotEmpty) {
              map.putIfAbsent(
                name,
                () => MediaAssetLink(factId: card.id, cardTitle: card.title),
              );
            }
          }
        }
        return map;
      }

      return await _defaultLoadAssetIndex();
    } catch (e) {
      _logger.warning('Failed to query media asset index: $e');
      return const {};
    }
  }

  static String? _extractFileName(String urlOrPath) {
    final trimmed = urlOrPath.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    final rawPath = (uri != null && uri.path.isNotEmpty) ? uri.path : trimmed;
    final base = p.basename(rawPath);
    return base.isEmpty ? null : base;
  }
}
