import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/db/daos/card_dao.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/utils/async_pool.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;

/// Scans the user's `Facts/assets/` directory for photos, PDFs, and audios,
/// and best-effort links each file back to its timeline card.
class MediaLibraryService {
  MediaLibraryService({
    Future<String?> Function()? getAssetsDir,
    Future<List<TimelineCardModel>> Function()? loadCards,
    Future<List<CardAssetLink>> Function()? loadCardAssetLinks,
  })  : _getAssetsDir = getAssetsDir ?? _defaultGetAssetsDir,
        _loadCards = loadCards ?? _emptyCards,
        _loadCardAssetLinks = loadCardAssetLinks;

  static final Logger _logger = getLogger('MediaLibraryService');
  static const int _statConcurrency = 16;

  final Future<String?> Function() _getAssetsDir;
  final Future<List<TimelineCardModel>> Function() _loadCards;
  final Future<List<CardAssetLink>> Function()? _loadCardAssetLinks;

  static Future<String?> _defaultGetAssetsDir() async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return null;
    return FileSystemService.instance.getAssetsPath(userId);
  }

  static Future<List<TimelineCardModel>> _emptyCards() async => const [];

  /// Returns all local photos, PDFs, and audio files sorted newest-first.
  Future<List<MediaLibraryItem>> listAll() async {
    final assetsDirPath = await _getAssetsDir();
    if (assetsDirPath == null || assetsDirPath.isEmpty) return const [];

    final dir = Directory(assetsDirPath);
    if (!await dir.exists()) return const [];

    final cardByFileName = await _indexCardsByAssetName();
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
          final linkedCard = cardByFileName[candidate.fileName];
          return MediaLibraryItem(
            fileName: candidate.fileName,
            filePath: candidate.file.path,
            kind: candidate.kind,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
            cardId: linkedCard?.id,
            cardTitle: linkedCard?.title,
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

  Future<Map<String, ({String id, String? title})>>
      _indexCardsByAssetName() async {
    final map = <String, ({String id, String? title})>{};
    try {
      final loadAssetLinks = _loadCardAssetLinks;
      if (loadAssetLinks != null) {
        final links = await loadAssetLinks();
        for (final link in links) {
          for (final rawName in link.assetFileNames) {
            final name = _extractFileName(rawName);
            if (name != null && name.isNotEmpty) {
              map.putIfAbsent(
                name,
                () => (id: link.factId, title: link.title),
              );
            }
          }
        }
        return map;
      }

      final cards = await _loadCards();
      for (final card in cards) {
        final assets = card.assets;
        if (assets == null || assets.isEmpty) continue;
        for (final asset in assets) {
          final name = _extractFileName(asset.url);
          if (name != null && name.isNotEmpty) {
            map.putIfAbsent(name, () => (id: card.id, title: card.title));
          }
        }
      }
    } catch (e) {
      _logger.warning('Best-effort card indexing for media library failed: $e');
    }
    return map;
  }

  static String? _extractFileName(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('fs://')) {
      return p.basename(trimmed.substring('fs://'.length));
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }
    return p.basename(trimmed);
  }
}
