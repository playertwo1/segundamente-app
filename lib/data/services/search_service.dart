import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:memex/db/app_database.dart';
import 'package:memex/db/daos/search_dao.dart';
import 'package:memex/data/services/file_operation_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/global_event_bus.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/domain/models/system_event.dart';
import 'package:memex/data/services/task_handlers/fts_index_handler.dart';
import 'package:memex/utils/jieba.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/text_folding.dart';

/// Service responsible for maintaining FTS5 full-text search indexes.
///
/// Follows the observer pattern: listens to [DataChangeRecord] events on the
/// [GlobalEventBus] and incrementally updates the corresponding FTS index.
/// Also bridges [FileOperationService] file-change callbacks into the event
/// bus so that PKM file mutations are captured regardless of call-site.
///
/// Architecture:
///   FileOperationService (infra) ──callback──▶ SearchService
///       ──publish DataChangeRecord──▶ GlobalEventBus
///       ──subscribe (EventTaskSubscription)──▶ LocalTaskExecutor
///       ──▶ fts_index_handler ──▶ SearchDao (db/daos)
///
/// Usage:
///   Called once during [MemexRouter._init] after DB and event bus are ready.
class SearchService {
  SearchService._();
  static final SearchService instance = SearchService._();

  final Logger _logger = getLogger('SearchService');

  bool _initialized = false;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  /// Wire up event subscriptions and file-change callback.
  /// Safe to call multiple times; only the first call takes effect.
  ///
  /// When FTS tables were just created via DB migration (existing users
  /// upgrading to schema v10), triggers a one-time full rebuild in the
  /// background so historical data gets indexed.
  void init(String userId) {
    if (_initialized) return;
    _initialized = true;

    // Jieba segmenter loads lazily on first use and auto-releases after idle.
    // No explicit initialization needed here.

    _subscribeToDataChanges();
    _bridgeFileOperationEvents(userId);

    // Check if a post-migration FTS rebuild is needed.
    if (AppDatabase.isInitialized && AppDatabase.instance.needsFtsRebuild) {
      AppDatabase.instance.clearFtsRebuildFlag();
      _logger.info(
          'FTS tables newly created via migration — scheduling full rebuild');
      // Fire-and-forget so app startup is not blocked.
      Future(() async {
        try {
          await rebuildAll(userId);
          _logger.info('Post-migration FTS rebuild completed');
        } catch (e) {
          _logger.warning('Post-migration FTS rebuild failed: $e');
        }
      });
    }
  }

  /// Reset state on logout so the next login re-initializes.
  void reset() {
    _initialized = false;
    FileOperationService.instance.onFileChanged = null;
    JiebaSegmenter.instance.dispose();
  }

  // ---------------------------------------------------------------------------
  // Query interface (delegates to SearchDao)
  // ---------------------------------------------------------------------------

  SearchDao? get _dao =>
      AppDatabase.isInitialized ? AppDatabase.instance.searchDao : null;

  /// Optional test hook invoked after each single-pass PKM scan completes.
  @visibleForTesting
  void Function(PkmMultiPatternScanResult)? onLastPkmScanForTesting;

  /// Search PKM knowledge-base files using multiple strategies in a single
  /// background-isolate disk pass:
  ///   1. File-system exact substring match (highest relevance)
  ///   2. FTS5 index search (fast, tokenized)
  ///   3. Card FTS → fact_id association (finds PKM files linked to matching cards)
  /// Results are deduplicated by file path.
  Future<List<Map<String, dynamic>>> searchPkmFiles(
    String userId,
    String query, {
    int limit = 50,
    PkmScanCancellationToken? cancelToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || limit <= 0 || (cancelToken?.isCancelled ?? false)) {
      return [];
    }

    final fs = FileSystemService.instance;
    final pkmPath = fs.getPkmPath(userId);

    // Fetch FTS5 PKM matches and matching card fact_ids before scanning disk
    // so direct query, FTS paths, and all fact_id patterns are evaluated in a
    // single pass.
    var ftsPaths = <String>[];
    var factIds = <String>[];
    var queryWords = <String>[];
    var factIdLimit = limit;

    try {
      final dao = _dao;
      if (dao != null && !(cancelToken?.isCancelled ?? false)) {
        await JiebaSegmenter.instance.ensureLoaded();
        if (cancelToken?.isCancelled ?? false) return [];

        final foldedForWords = foldText(trimmed);
        queryWords = JiebaSegmenter.instance.isLoaded
            ? JiebaSegmenter.instance.cut(foldedForWords)
            : foldedForWords.split(' ');

        // 2a. Direct PKM FTS match
        final ftsResults = await dao.searchPkmFiles(trimmed, limit: limit);
        if (cancelToken?.isCancelled ?? false) return [];
        ftsPaths = ftsResults.map((r) => r['path'] as String).toList();

        // 2b. Card FTS → fact_id list
        factIdLimit = (limit - ftsPaths.length).clamp(0, limit);
        if (factIdLimit > 0) {
          final cardResults =
              await dao.searchCards(trimmed, limit: factIdLimit);
          if (cancelToken?.isCancelled ?? false) return [];
          if (cardResults.isNotEmpty) {
            factIds =
                cardResults.map((r) => r['fact_id'] as String).toSet().toList();
          }
        }
      }
    } catch (e) {
      _logger.warning('FTS search failed: $e');
      ftsPaths = <String>[];
      factIds = <String>[];
      queryWords = <String>[];
      factIdLimit = 0;
    }

    if (cancelToken?.isCancelled ?? false) return [];

    PkmMultiPatternScanResult scan = PkmMultiPatternScanResult.empty;
    try {
      scan = await fs.scanPkmFilesMultiPattern(
        userId,
        query: trimmed,
        queryWords: queryWords,
        ftsCandidatePaths: ftsPaths.toSet(),
        factIds: factIds,
        directLimit: limit,
        factIdLimit: factIdLimit,
        cancelToken: cancelToken,
      );
      onLastPkmScanForTesting?.call(scan);
    } catch (e) {
      _logger.warning('File grep search failed: $e');
    }

    if (scan.cancelled || (cancelToken?.isCancelled ?? false)) {
      return [];
    }

    final seenPaths = <String>{};
    final results = <Map<String, dynamic>>[];

    // Strategy 1: Direct query matches (highest relevance)
    for (final r in scan.directMatches) {
      if (results.length >= limit) break;
      final filePath = r['path'] as String;
      if (seenPaths.add(filePath)) {
        results.add(r);
      }
    }

    // Strategy 2a: FTS5 matches (in FTS rank order, pre-built during scan)
    if (results.length < limit) {
      for (final relativePath in ftsPaths) {
        if (results.length >= limit) break;
        if (!seenPaths.add(relativePath)) continue;
        final prebuilt = scan.ftsMatchesByPath[relativePath];
        if (prebuilt != null) {
          results.add(prebuilt);
        } else if (p.basename(relativePath).startsWith('.')) {
          try {
            final fallback = await _buildResultFromFile(
              pkmPath,
              relativePath,
              trimmed,
            );
            if (fallback != null) results.add(fallback);
          } catch (_) {}
        }
      }
    }

    // Strategy 2b: Card-associated fact_id matches (in fact_id priority +
    // traversal order, pre-built during scan)
    if (results.length < limit) {
      for (final item in scan.factIdMatches) {
        if (results.length >= limit) break;
        final relativePath = item['path'] as String;
        if (!seenPaths.add(relativePath)) continue;
        results.add(item);
      }
    }

    return results.take(limit).toList();
  }

  /// Search timeline cards. Returns ranked results with snippets.
  Future<List<Map<String, dynamic>>> searchCards(String query,
      {int limit = 50}) async {
    return await _dao?.searchCards(query, limit: limit) ?? [];
  }

  /// Find PKM files that reference any of the given fact_ids.
  /// Uses a single-pass file-system scan because fact_id markers contain
  /// special characters that get broken up by FTS tokenization.
  Future<List<Map<String, dynamic>>> findPkmFilesByFactIds(
    String userId,
    List<String> factIds, {
    int limit = 20,
    PkmScanCancellationToken? cancelToken,
  }) async {
    if (factIds.isEmpty || limit <= 0 || (cancelToken?.isCancelled ?? false)) {
      return [];
    }
    final fs = FileSystemService.instance;
    final scan = await fs.scanPkmFilesMultiPattern(
      userId,
      factIds: factIds,
      directLimit: 0,
      factIdLimit: limit,
      buildFactIdRawMatches: true,
      cancelToken: cancelToken,
    );
    if (scan.cancelled || (cancelToken?.isCancelled ?? false)) {
      return [];
    }
    return scan.factIdRawMatches;
  }

  /// Read the original file and build a search result map with a raw snippet,
  /// identical to what [FileSystemService.grepPkmFiles] produces.
  ///
  /// When [factIdHint] is provided (file found via card→fact_id association)
  /// and the search query cannot be located in the file content, the snippet
  /// is centred on the `<!-- fact_id: ... -->` marker instead of falling back
  /// to the file beginning.
  Future<Map<String, dynamic>?> _buildResultFromFile(
      String pkmPath, String relativePath, String query,
      [String? factIdHint]) async {
    final absPath = '$pkmPath/$relativePath';
    final file = File(absPath);
    if (!await file.exists()) return null;

    final name = relativePath.contains('/')
        ? relativePath.substring(relativePath.lastIndexOf('/') + 1)
        : relativePath;
    final foldedQuery = foldText(query.trim());
    final nameMatch =
        foldedQuery.isNotEmpty && foldText(name).contains(foldedQuery);

    String? snippet;
    final ext = p.extension(absPath).toLowerCase();
    if (['.md', '.txt', '.json', '.yaml', '.yml'].contains(ext)) {
      try {
        final content = await file.readAsString();
        final foldedContent = foldTextWithMap(content);

        // Try exact folded match first
        var matchRange = foldedContent.findFirstMatch(foldedQuery);

        // If no exact match, find the first query word that appears
        if (matchRange == null) {
          final words = JiebaSegmenter.instance.isLoaded
              ? JiebaSegmenter.instance.cut(foldedQuery)
              : foldedQuery.split(' ');
          for (final w in words) {
            final tw = foldText(w.trim());
            if (tw.isEmpty) continue;
            matchRange = foldedContent.findFirstMatch(tw);
            if (matchRange != null) break;
          }
        }

        if (matchRange != null) {
          final start = (matchRange.start - 40).clamp(0, content.length);
          final end = (matchRange.end + 60).clamp(0, content.length);
          snippet = (start > 0 ? '...' : '') +
              content.substring(start, end).replaceAll('\n', ' ') +
              (end < content.length ? '...' : '');
        } else if (factIdHint != null && content.contains(factIdHint)) {
          // File was found via card→fact_id association. Centre the snippet
          // on the fact_id marker so the user sees relevant context.
          final markerIdx = content.indexOf(factIdHint);
          final start = (markerIdx - 40).clamp(0, content.length);
          final end =
              (markerIdx + factIdHint.length + 60).clamp(0, content.length);
          snippet = (start > 0 ? '...' : '') +
              content.substring(start, end).replaceAll('\n', ' ') +
              (end < content.length ? '...' : '');
        } else if (content.isNotEmpty) {
          // No token found (index out of sync?) — show file beginning
          final end = content.length.clamp(0, 100);
          snippet = content.substring(0, end).replaceAll('\n', ' ') +
              (content.length > 100 ? '...' : '');
        }
      } catch (_) {}
    }

    return {
      'name': name,
      'path': relativePath,
      'is_directory': false,
      'snippet': snippet,
      'name_match': nameMatch,
    };
  }

  // ---------------------------------------------------------------------------
  // Full rebuild (manual trigger from debug page)
  // ---------------------------------------------------------------------------

  /// Rebuild all FTS indexes from scratch (cards + PKM files).
  Future<void> rebuildAll(String userId) async {
    await rebuildCardFtsIndex(userId);
    await rebuildPkmFtsIndex(userId);
  }

  /// Rebuild the card FTS index by scanning all card files independently.
  Future<void> rebuildCardFtsIndex(String userId) async {
    final dao = _dao;
    if (dao == null) return;
    _logger.info('Rebuilding card FTS index for user $userId');

    // Ensure jieba is loaded for tokenization during rebuild
    await JiebaSegmenter.instance.ensureLoaded();
    final fs = FileSystemService.instance;
    final cardFiles = await fs.listAllCardFiles(userId);

    final entriesByFactId = <String, CardFtsEntry>{};
    for (final cardFile in cardFiles) {
      try {
        final factId = fs.factIdFromCardPath(cardFile);
        if (factId == null) continue;

        final cardData = await fs.readCardFile(userId, factId);
        if (cardData == null || cardData.deleted == true) continue;

        // The card's `fact` field is the source text used for card search.
        entriesByFactId[factId] = CardFtsEntry(
          factId: factId,
          title: cardData.title ?? '',
          tags: cardData.tags.join(' '),
          content: cardData.fact ?? '',
          insight: cardData.insight?.text ?? '',
        );
      } catch (e) {
        _logger.warning('Error indexing card file $cardFile: $e');
      }
    }

    await dao.replaceAllCardFts(entriesByFactId.values);
    _logger.info(
        'Card FTS rebuild complete. Indexed ${entriesByFactId.length} cards.');
  }

  /// Rebuild only the PKM FTS index by scanning all PKM files.
  Future<void> rebuildPkmFtsIndex(String userId) async {
    final dao = _dao;
    if (dao == null) return;
    _logger.info('Rebuilding PKM FTS index for user $userId');

    // Ensure jieba is loaded for tokenization during rebuild
    await JiebaSegmenter.instance.ensureLoaded();
    final fs = FileSystemService.instance;
    final pkmPath = fs.getPkmPath(userId);
    final dir = Directory(pkmPath);
    if (!await dir.exists()) {
      await dao.replaceAllPkmFts(const []);
      _logger.info('PKM FTS rebuild complete. Indexed 0 files.');
      return;
    }

    List<FileSystemEntity> entities = [];
    try {
      entities = await dir.list(recursive: true, followLinks: false).toList();
    } catch (e) {
      _logger.warning('Error listing PKM directory for FTS rebuild: $e');
      return;
    }

    final entriesByPath = <String, PkmFtsEntry>{};
    for (final file in entities.whereType<File>()) {
      final name = p.basename(file.path);
      if (name.startsWith('.')) continue;
      try {
        final relativePath = p.relative(file.path, from: pkmPath);
        final ext = p.extension(file.path).toLowerCase();
        String content = '';
        if (['.md', '.txt', '.json', '.yaml', '.yml'].contains(ext)) {
          try {
            content = await file.readAsString();
          } catch (_) {}
        }
        entriesByPath[relativePath] = PkmFtsEntry(
          filePath: relativePath,
          fileName: name,
          content: content,
        );
      } catch (e) {
        _logger.warning('Error indexing PKM file ${file.path}: $e');
      }
    }

    await dao.replaceAllPkmFts(entriesByPath.values);
    _logger.info(
        'PKM FTS rebuild complete. Indexed ${entriesByPath.length} files.');
  }

  // ---------------------------------------------------------------------------
  // Event subscription (consumer side) — uses persistent task queue
  // ---------------------------------------------------------------------------

  /// Subscribe to dataChanged events via the persistent task queue.
  /// Tasks survive app restarts — if the app is killed before FTS is updated,
  /// the task will be retried on next launch.
  void _subscribeToDataChanges() {
    GlobalEventBus.instance.subscribe(
      eventType: SystemEventTypes.dataChanged,
      subscription: EventTaskSubscription(
        subscriptionId: 'fts_index_update',
        taskType: 'fts_index_update',
        priority: -1, // Lower priority than agent tasks
        maxRetries: 3,
        shouldEnqueue: (_, event) async {
          final record = event.payload as DataChangeRecord;
          return _shouldEnqueueFtsIndexUpdate(record);
        },
        payloadBuilder: (_, event) async {
          final record = event.payload as DataChangeRecord;
          return dataChangeRecordToPayload(record);
        },
      ),
    );
  }

  bool _shouldEnqueueFtsIndexUpdate(DataChangeRecord record) {
    if (record.ns == DataChangeNs.pkmFile) return true;
    if (record.ns != DataChangeNs.card) return false;

    switch (record.op) {
      case DataChangeOp.insert:
      case DataChangeOp.delete:
        return true;
      case DataChangeOp.update:
        final before = record.before;
        final after = record.after;
        if (before == null || after == null) return true;
        return _indexedCardFieldChanged(before, after);
    }
  }

  bool _indexedCardFieldChanged(
    Map<String, dynamic> before,
    Map<String, dynamic> after,
  ) {
    return _stringValue(before['title']) != _stringValue(after['title']) ||
        _stringValue(before['fact']) != _stringValue(after['fact']) ||
        _stringListValue(before['tags']) != _stringListValue(after['tags']) ||
        _insightText(before['insight']) != _insightText(after['insight']);
  }

  @visibleForTesting
  bool shouldEnqueueFtsIndexUpdateForTesting(DataChangeRecord record) {
    return _shouldEnqueueFtsIndexUpdate(record);
  }

  String _stringValue(Object? value) => value is String ? value : '';

  String _stringListValue(Object? value) {
    if (value is List) return value.whereType<String>().join(' ');
    return '';
  }

  String _insightText(Object? value) {
    if (value is Map<String, dynamic>) {
      return value['text'] as String? ?? '';
    }
    if (value is Map) {
      final text = value['text'];
      return text is String ? text : '';
    }
    return '';
  }

  // ---------------------------------------------------------------------------
  // File-change bridge (producer side)
  // ---------------------------------------------------------------------------

  /// Hook into [FileOperationService.onFileChanged] and translate file-system
  /// mutations inside the PKM directory into [DataChangeRecord] events.
  void _bridgeFileOperationEvents(String userId) {
    final pkmRoot = FileSystemService.instance.getPkmPath(userId);

    FileOperationService.instance.onFileChanged =
        (String filePath, String changeType, {String? oldFilePath}) {
      final inPkm = filePath.startsWith(pkmRoot);
      final oldInPkm = oldFilePath != null && oldFilePath.startsWith(pkmRoot);
      if (!inPkm && !oldInPkm) return;

      // Fire-and-forget publish
      Future(() async {
        try {
          await _publishPkmFileChange(
              userId, pkmRoot, filePath, changeType, oldFilePath);
        } catch (e) {
          _logger.warning('Failed to publish PKM dataChanged event: $e');
        }
      });
    };
  }

  Future<void> _publishPkmFileChange(String userId, String pkmRoot,
      String filePath, String changeType, String? oldFilePath) async {
    final bus = GlobalEventBus.instance;

    if (changeType == 'moved') {
      // A move is modeled as delete(old) + insert(new), same as oplog.
      if (oldFilePath != null && oldFilePath.startsWith(pkmRoot)) {
        await bus.publish(
          userId: userId,
          event: SystemEvent<DataChangeRecord>(
            type: SystemEventTypes.dataChanged,
            source: 'file_operation_service',
            payload: DataChangeRecord(
              op: DataChangeOp.delete,
              ns: DataChangeNs.pkmFile,
              documentKey: _pkmRelative(pkmRoot, oldFilePath),
            ),
          ),
        );
      }
      if (filePath.startsWith(pkmRoot)) {
        await bus.publish(
          userId: userId,
          event: SystemEvent<DataChangeRecord>(
            type: SystemEventTypes.dataChanged,
            source: 'file_operation_service',
            payload: DataChangeRecord(
              op: DataChangeOp.insert,
              ns: DataChangeNs.pkmFile,
              documentKey: _pkmRelative(pkmRoot, filePath),
              after: await _readPkmDocument(filePath),
            ),
          ),
        );
      }
      return;
    }

    final rel = _pkmRelative(pkmRoot, filePath);

    if (changeType == 'deleted') {
      await bus.publish(
        userId: userId,
        event: SystemEvent<DataChangeRecord>(
          type: SystemEventTypes.dataChanged,
          source: 'file_operation_service',
          payload: DataChangeRecord(
            op: DataChangeOp.delete,
            ns: DataChangeNs.pkmFile,
            documentKey: rel,
          ),
        ),
      );
    } else {
      await bus.publish(
        userId: userId,
        event: SystemEvent<DataChangeRecord>(
          type: SystemEventTypes.dataChanged,
          source: 'file_operation_service',
          payload: DataChangeRecord(
            op: changeType == 'created'
                ? DataChangeOp.insert
                : DataChangeOp.update,
            ns: DataChangeNs.pkmFile,
            documentKey: rel,
            after: await _readPkmDocument(filePath),
          ),
        ),
      );
    }
  }

  String _pkmRelative(String pkmRoot, String absPath) =>
      absPath.substring(pkmRoot.length).replaceAll(RegExp(r'^/'), '');

  Future<Map<String, dynamic>> _readPkmDocument(String absPath) async {
    final ext = p.extension(absPath).toLowerCase();
    String content = '';
    if (['.md', '.txt', '.json', '.yaml', '.yml'].contains(ext)) {
      try {
        content = await File(absPath).readAsString();
      } catch (_) {}
    }
    return {
      'file_name': p.basename(absPath),
      'absolute_path': absPath,
      'content': content,
    };
  }
}
