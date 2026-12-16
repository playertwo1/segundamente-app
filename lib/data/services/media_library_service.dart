import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/media_library_item.dart';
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
  })  : _getAssetsDir = getAssetsDir ?? _defaultGetAssetsDir,
        _loadAssetIndex = loadAssetIndex ?? _defaultLoadAssetIndex;

  static final Logger _logger = getLogger('MediaLibraryService');

  final Future<String?> Function() _getAssetsDir;
  final Future<Map<String, MediaAssetLink>> Function() _loadAssetIndex;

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
    final items = <MediaLibraryItem>[];

    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (entity is! File) continue;
      final fileName = p.basename(entity.path);
      final kind = classifyMediaKind(fileName);
      if (kind == null) continue;

      try {
        final stat = await entity.stat();
        final link = linkByFileName[fileName];
        items.add(
          MediaLibraryItem(
            fileName: fileName,
            filePath: entity.path,
            kind: kind,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
            cardId: link?.factId,
            cardTitle: link?.cardTitle,
          ),
        );
      } catch (e) {
        _logger.warning('Failed to stat asset $fileName: $e');
      }
    }

    items.sort((a, b) {
      final cmp = b.modifiedAt.compareTo(a.modifiedAt);
      return cmp != 0 ? cmp : a.fileName.compareTo(b.fileName);
    });
    return items;
  }

  Future<Map<String, MediaAssetLink>> _loadAssetIndexSafe() async {
    try {
      return await _loadAssetIndex();
    } catch (e) {
      _logger.warning('Failed to query media asset index: $e');
      return const {};
    }
  }
}
