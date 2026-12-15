import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:memex/utils/text_folding.dart';
import 'package:path/path.dart' as p;

/// Supported text extensions scanned for PKM content search.
const Set<String> pkmSearchTextExtensions = {
  '.md',
  '.txt',
  '.json',
  '.yaml',
  '.yml',
};

/// Cooperative cancellation token for in-flight PKM directory scans.
///
/// Calling [cancel] marks the token as cancelled and notifies all registered
/// listeners so active background isolate scans abort immediately.
class PkmScanCancellationToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final listeners = List<void Function()>.from(_listeners);
    _listeners.clear();
    for (final listener in listeners) {
      try {
        listener();
      } catch (_) {}
    }
  }

  void addListener(void Function() listener) {
    if (_cancelled) {
      listener();
      return;
    }
    _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }
}

/// Output of a single-pass multi-pattern PKM directory scan.
class PkmMultiPatternScanResult {
  const PkmMultiPatternScanResult({
    required this.directMatches,
    required this.ftsMatchesByPath,
    required this.factIdMatches,
    required this.factIdRawMatches,
    required this.directoryTraversals,
    required this.filesRead,
    required this.cancelled,
    this.errorMessage,
  });

  static const empty = PkmMultiPatternScanResult(
    directMatches: [],
    ftsMatchesByPath: {},
    factIdMatches: [],
    factIdRawMatches: [],
    directoryTraversals: 0,
    filesRead: 0,
    cancelled: false,
  );

  static const cancelledEmpty = PkmMultiPatternScanResult(
    directMatches: [],
    ftsMatchesByPath: {},
    factIdMatches: [],
    factIdRawMatches: [],
    directoryTraversals: 0,
    filesRead: 0,
    cancelled: true,
  );

  /// Strategy 1: direct query matches in `grepPkmFiles` map format.
  final List<Map<String, dynamic>> directMatches;

  /// Strategy 2a: pre-built result maps for FTS candidate paths, keyed by
  /// relative path.
  final Map<String, Map<String, dynamic>> ftsMatchesByPath;

  /// Strategy 2b: card-associated matches in `factIds` priority + traversal
  /// order, pre-built with `query` / `queryWords` / `factIdHint` snippets.
  final List<Map<String, dynamic>> factIdMatches;

  /// Raw `fact_id` matches in `grepPkmFiles(fid)` format (for
  /// `findPkmFilesByFactIds`).
  final List<Map<String, dynamic>> factIdRawMatches;

  /// Number of recursive directory traversals executed (at most 1).
  final int directoryTraversals;

  /// Number of PKM text files read from disk (at most 1 per text file).
  final int filesRead;

  /// Whether the scan was aborted via [PkmScanCancellationToken].
  final bool cancelled;

  /// Optional non-fatal directory listing error message for caller logging.
  final String? errorMessage;
}

class _PkmScanRequest {
  const _PkmScanRequest({
    required this.replyPort,
    required this.pkmPath,
    required this.query,
    required this.queryWords,
    required this.ftsCandidatePaths,
    required this.factIds,
    required this.directLimit,
    required this.factIdLimit,
    required this.buildFactIdRawMatches,
  });

  final SendPort replyPort;
  final String pkmPath;
  final String? query;
  final List<String> queryWords;
  final Set<String> ftsCandidatePaths;
  final List<String> factIds;
  final int directLimit;
  final int factIdLimit;
  final bool buildFactIdRawMatches;
}

/// Single-pass multi-pattern PKM directory scanner running off the UI isolate.
class PkmFileScanner {
  const PkmFileScanner._();

  /// Scans [pkmPath] in a background isolate with cooperative cancellation.
  ///
  /// Lists the directory at most once, skips dotfiles, reads each text file at
  /// most once, evaluates [query], [ftsCandidatePaths], and [factIds] in
  /// memory, and builds snippets during the same file read.
  static Future<PkmMultiPatternScanResult> scanPkmDirectory({
    required String pkmPath,
    String? query,
    List<String> queryWords = const [],
    Set<String> ftsCandidatePaths = const {},
    List<String> factIds = const [],
    int directLimit = 50,
    int factIdLimit = 50,
    bool buildFactIdRawMatches = false,
    PkmScanCancellationToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      return PkmMultiPatternScanResult.cancelledEmpty;
    }

    final hasDirectQuery = query != null && query.trim().isNotEmpty;
    if (!hasDirectQuery && ftsCandidatePaths.isEmpty && factIds.isEmpty) {
      return PkmMultiPatternScanResult.empty;
    }

    final replyPort = ReceivePort();
    final errorPort = ReceivePort();
    final completer = Completer<PkmMultiPatternScanResult>();
    Isolate? workerIsolate;
    bool cleanedUp = false;

    late final void Function() cancelListener;

    void cleanup() {
      if (cleanedUp) return;
      cleanedUp = true;
      cancelToken?.removeListener(cancelListener);
      replyPort.close();
      errorPort.close();
    }

    cancelListener = () {
      workerIsolate?.kill(priority: Isolate.immediate);
      workerIsolate = null;
      cleanup();
      if (!completer.isCompleted) {
        completer.complete(PkmMultiPatternScanResult.cancelledEmpty);
      }
    };

    cancelToken?.addListener(cancelListener);

    replyPort.listen((dynamic message) {
      cleanup();
      if (completer.isCompleted) return;
      if (message is PkmMultiPatternScanResult) {
        completer.complete(message);
      } else {
        completer.complete(PkmMultiPatternScanResult.empty);
      }
    });

    errorPort.listen((dynamic errorAndStack) {
      cleanup();
      if (completer.isCompleted) return;
      if (errorAndStack is List && errorAndStack.isNotEmpty) {
        completer.completeError(
          StateError('PKM scan isolate failed: ${errorAndStack.first}'),
        );
      } else {
        completer.completeError(StateError('PKM scan isolate failed'));
      }
    });

    try {
      final spawned = await Isolate.spawn<_PkmScanRequest>(
        _pkmScanIsolateEntry,
        _PkmScanRequest(
          replyPort: replyPort.sendPort,
          pkmPath: pkmPath,
          query: query,
          queryWords: List<String>.from(queryWords),
          ftsCandidatePaths: Set<String>.from(ftsCandidatePaths),
          factIds: List<String>.from(factIds),
          directLimit: directLimit,
          factIdLimit: factIdLimit,
          buildFactIdRawMatches: buildFactIdRawMatches,
        ),
        onError: errorPort.sendPort,
        errorsAreFatal: true,
      );

      if (cancelToken?.isCancelled ?? false) {
        spawned.kill(priority: Isolate.immediate);
        cleanup();
        if (!completer.isCompleted) {
          completer.complete(PkmMultiPatternScanResult.cancelledEmpty);
        }
        return PkmMultiPatternScanResult.cancelledEmpty;
      }

      workerIsolate = spawned;
    } catch (e, st) {
      cleanup();
      if (!completer.isCompleted) {
        completer.completeError(e, st);
      }
    }

    return completer.future;
  }

  /// Synchronous single-pass directory scan executed inside the worker isolate
  /// (and callable directly in unit tests).
  static PkmMultiPatternScanResult scanPkmDirectorySync({
    required String pkmPath,
    String? query,
    List<String> queryWords = const [],
    Set<String> ftsCandidatePaths = const {},
    List<String> factIds = const [],
    int directLimit = 50,
    int factIdLimit = 50,
    bool buildFactIdRawMatches = false,
    bool Function()? isCancelled,
  }) {
    if (isCancelled?.call() ?? false) {
      return PkmMultiPatternScanResult.cancelledEmpty;
    }

    final rawQuery = query ?? '';
    final trimmedQuery = rawQuery.trim();
    final hasDirectQuery = trimmedQuery.isNotEmpty;
    if (!hasDirectQuery && ftsCandidatePaths.isEmpty && factIds.isEmpty) {
      return PkmMultiPatternScanResult.empty;
    }

    final dir = Directory(pkmPath);
    if (!dir.existsSync()) {
      return PkmMultiPatternScanResult.empty;
    }

    List<FileSystemEntity> entities;
    try {
      entities = dir.listSync(recursive: true, followLinks: false);
    } catch (e) {
      return PkmMultiPatternScanResult(
        directMatches: const [],
        ftsMatchesByPath: const {},
        factIdMatches: const [],
        factIdRawMatches: const [],
        directoryTraversals: 1,
        filesRead: 0,
        cancelled: false,
        errorMessage: e.toString(),
      );
    }

    if (isCancelled?.call() ?? false) {
      return const PkmMultiPatternScanResult(
        directMatches: [],
        ftsMatchesByPath: {},
        factIdMatches: [],
        factIdRawMatches: [],
        directoryTraversals: 1,
        filesRead: 0,
        cancelled: true,
      );
    }

    final foldedQuery = foldText(trimmedQuery);
    final hasFoldedDirectQuery = hasDirectQuery && foldedQuery.isNotEmpty;
    final foldedQueryWords = queryWords
        .map((w) => foldText(w.trim()))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);
    final foldedFactIds =
        factIds.map((id) => foldText(id.trim())).toList(growable: false);

    final directMatches = <Map<String, dynamic>>[];
    final ftsMatchesByPath = <String, Map<String, dynamic>>{};
    final factIdBuckets = List<List<Map<String, dynamic>>>.generate(
      factIds.length,
      (_) => <Map<String, dynamic>>[],
      growable: false,
    );
    final factIdRawBuckets = buildFactIdRawMatches
        ? List<List<Map<String, dynamic>>>.generate(
            factIds.length,
            (_) => <Map<String, dynamic>>[],
            growable: false,
          )
        : null;

    int filesRead = 0;

    for (final entity in entities) {
      if (isCancelled?.call() ?? false) {
        return PkmMultiPatternScanResult(
          directMatches: const [],
          ftsMatchesByPath: const {},
          factIdMatches: const [],
          factIdRawMatches: const [],
          directoryTraversals: 1,
          filesRead: filesRead,
          cancelled: true,
        );
      }

      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;

      if (hasFoldedDirectQuery && directMatches.length >= directLimit) {
        break;
      }

      final relativePath = p.relative(entity.path, from: pkmPath);
      final foldedName = foldText(name);
      final ext = p.extension(entity.path).toLowerCase();
      final isTextFile = pkmSearchTextExtensions.contains(ext);

      String? content;
      FoldedText? foldedContent;
      if (isTextFile) {
        try {
          content = entity.readAsStringSync();
          filesRead++;
          foldedContent = foldTextWithMap(content);
        } catch (_) {}
      }

      bool isDirectMatch = false;
      if (hasFoldedDirectQuery) {
        final nameMatch = foldedName.contains(foldedQuery);
        final contentRange = foldedContent?.findFirstMatch(foldedQuery);
        final contentMatch = contentRange != null;
        if (nameMatch || contentMatch) {
          isDirectMatch = true;
          final snippet = contentMatch
              ? _buildCenteredSnippet(
                  content!,
                  contentRange.start,
                  contentRange.end - contentRange.start,
                )
              : null;
          directMatches.add({
            'name': name,
            'path': relativePath,
            'is_directory': false,
            'snippet': snippet,
            'name_match': nameMatch,
          });
          if (directMatches.length >= directLimit) {
            break;
          }
        }
      }

      String? matchedFactId;
      if (factIds.isNotEmpty && factIdLimit > 0) {
        for (int i = 0; i < factIds.length; i++) {
          final fid = factIds[i];
          final foldedFid = foldedFactIds[i];
          if (foldedFid.isEmpty) continue;
          final fidNameMatch = foldedName.contains(foldedFid);
          final fidRange = foldedContent?.findFirstMatch(foldedFid);
          if (fidNameMatch || fidRange != null) {
            matchedFactId = fid;
            if (buildFactIdRawMatches &&
                factIdRawBuckets![i].length < factIdLimit) {
              final fidSnippet = fidRange != null
                  ? _buildCenteredSnippet(
                      content!,
                      fidRange.start,
                      fidRange.end - fidRange.start,
                    )
                  : null;
              factIdRawBuckets[i].add({
                'name': name,
                'path': relativePath,
                'is_directory': false,
                'snippet': fidSnippet,
                'name_match': fidNameMatch,
              });
            }
            if (hasDirectQuery && factIdBuckets[i].length < factIdLimit) {
              factIdBuckets[i].add(
                buildResultFromContent(
                  name: name,
                  relativePath: relativePath,
                  query: trimmedQuery,
                  foldedQuery: foldedQuery,
                  foldedQueryWords: foldedQueryWords,
                  content: content,
                  foldedContent: foldedContent,
                  factIdHint: fid,
                ),
              );
            }
            // A file can only ever be emitted for its first matching fact_id
            // (matching findPkmFilesByFactIds's deduplication semantics).
            break;
          }
        }
        if (!hasDirectQuery &&
            ftsCandidatePaths.isEmpty &&
            buildFactIdRawMatches &&
            factIdRawBuckets!.isNotEmpty &&
            factIdRawBuckets[0].length >= factIdLimit) {
          break;
        }
      }

      if (!isDirectMatch && ftsCandidatePaths.contains(relativePath)) {
        ftsMatchesByPath[relativePath] = buildResultFromContent(
          name: name,
          relativePath: relativePath,
          query: trimmedQuery,
          foldedQuery: foldedQuery,
          foldedQueryWords: foldedQueryWords,
          content: content,
          foldedContent: foldedContent,
          factIdHint: matchedFactId,
        );
      }
    }

    final factIdMatches = <Map<String, dynamic>>[];
    if (hasDirectQuery && factIdLimit > 0) {
      for (final bucket in factIdBuckets) {
        for (final item in bucket) {
          if (factIdMatches.length >= factIdLimit) break;
          factIdMatches.add(item);
        }
        if (factIdMatches.length >= factIdLimit) break;
      }
    }

    final factIdRawMatches = <Map<String, dynamic>>[];
    if (buildFactIdRawMatches && factIdLimit > 0) {
      for (final bucket in factIdRawBuckets!) {
        for (final item in bucket) {
          if (factIdRawMatches.length >= factIdLimit) break;
          factIdRawMatches.add(item);
        }
        if (factIdRawMatches.length >= factIdLimit) break;
      }
    }

    return PkmMultiPatternScanResult(
      directMatches: directMatches,
      ftsMatchesByPath: ftsMatchesByPath,
      factIdMatches: factIdMatches,
      factIdRawMatches: factIdRawMatches,
      directoryTraversals: 1,
      filesRead: filesRead,
      cancelled: false,
    );
  }

  /// Builds a search result map from already-loaded file content, matching
  /// `SearchService._buildResultFromFile` formatting exactly.
  static Map<String, dynamic> buildResultFromContent({
    required String name,
    required String relativePath,
    required String query,
    required String foldedQuery,
    required List<String> foldedQueryWords,
    required String? content,
    required FoldedText? foldedContent,
    String? factIdHint,
  }) {
    final nameMatch =
        foldedQuery.isNotEmpty && foldText(name).contains(foldedQuery);
    String? snippet;

    if (content != null && foldedContent != null) {
      var matchRange = foldedContent.findFirstMatch(foldedQuery);

      if (matchRange == null) {
        for (final word in foldedQueryWords) {
          if (word.isEmpty) continue;
          matchRange = foldedContent.findFirstMatch(word);
          if (matchRange != null) break;
        }
      }

      if (matchRange != null) {
        snippet = _buildCenteredSnippet(
          content,
          matchRange.start,
          matchRange.end - matchRange.start,
        );
      } else if (factIdHint != null && content.contains(factIdHint)) {
        final markerIdx = content.indexOf(factIdHint);
        snippet = _buildCenteredSnippet(content, markerIdx, factIdHint.length);
      } else if (content.isNotEmpty) {
        final end = content.length.clamp(0, 100);
        snippet = content.substring(0, end).replaceAll('\n', ' ') +
            (content.length > 100 ? '...' : '');
      }
    }

    return {
      'name': name,
      'path': relativePath,
      'is_directory': false,
      'snippet': snippet,
      'name_match': nameMatch,
    };
  }

  static String _buildCenteredSnippet(
      String content, int idx, int matchLength) {
    final start = (idx - 40).clamp(0, content.length);
    final end = (idx + matchLength + 60).clamp(0, content.length);
    return (start > 0 ? '...' : '') +
        content.substring(start, end).replaceAll('\n', ' ') +
        (end < content.length ? '...' : '');
  }
}

void _pkmScanIsolateEntry(_PkmScanRequest request) {
  final result = PkmFileScanner.scanPkmDirectorySync(
    pkmPath: request.pkmPath,
    query: request.query,
    queryWords: request.queryWords,
    ftsCandidatePaths: request.ftsCandidatePaths,
    factIds: request.factIds,
    directLimit: request.directLimit,
    factIdLimit: request.factIdLimit,
    buildFactIdRawMatches: request.buildFactIdRawMatches,
  );
  request.replyPort.send(result);
}
