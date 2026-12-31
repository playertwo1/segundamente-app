import 'package:flutter/foundation.dart';

import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/utils/result.dart';

const List<String> pkmParaRootPaths = [
  'Projects',
  'Areas',
  'Resources',
  'Archives',
];

const Set<String> _pkmParaRootPathSet = {
  'Projects',
  'Areas',
  'Resources',
  'Archives',
};

List<Map<String, dynamic>> additionalRootFoldersFromListing(
  Map<String, dynamic> rootListing,
) {
  final items = rootListing['items'] as List<dynamic>? ?? const [];
  final folders = <Map<String, dynamic>>[];

  for (final item in items) {
    if (item is! Map<String, dynamic>) continue;
    if (item['is_directory'] != true) continue;

    final path = (item['path'] ?? item['name'])?.toString().trim() ?? '';
    if (path.isEmpty || _pkmParaRootPathSet.contains(path)) continue;

    folders.add(Map<String, dynamic>.from(item)..['path'] = path);
  }

  folders.sort((a, b) {
    final aName = (a['name'] ?? a['path'] ?? '').toString().toLowerCase();
    final bName = (b['name'] ?? b['path'] ?? '').toString().toLowerCase();
    return aName.compareTo(bName);
  });
  return folders;
}

List<Map<String, dynamic>> rootFilesFromListing(
  Map<String, dynamic> rootListing,
) {
  final items = rootListing['items'] as List<dynamic>? ?? const [];
  final files = <Map<String, dynamic>>[];

  for (final item in items) {
    if (item is! Map<String, dynamic>) continue;
    if (item['is_directory'] == true) continue;

    final path = (item['path'] ?? item['name'])?.toString().trim() ?? '';
    if (path.isEmpty) continue;

    files.add(Map<String, dynamic>.from(item)..['path'] = path);
  }

  files.sort((a, b) {
    final aName = (a['name'] ?? a['path'] ?? '').toString().toLowerCase();
    final bName = (b['name'] ?? b['path'] ?? '').toString().toLowerCase();
    return aName.compareTo(bName);
  });
  return files;
}

/// Normalizes a PKM relative path so comparisons ignore separators and `./`.
String normalizePkmFileKey(String raw) {
  var normalized = raw.trim().replaceAll('\\', '/');
  while (normalized.startsWith('./')) {
    normalized = normalized.substring(2);
  }
  return normalized;
}

/// ViewModel for the Knowledge base page. Holds recent files, category counts.
class KnowledgeBaseViewModel extends ChangeNotifier {
  KnowledgeBaseViewModel({required MemexRouter router}) : _router = router;

  final MemexRouter _router;
  MemexRouter get router => _router;

  bool isLoading = false;
  bool _hasLoaded = false;
  bool _disposed = false;
  bool isLumenPaired = false;
  int lumenNotesCount = 0;
  List<Map<String, dynamic>> pinnedFiles = [];
  List<Map<String, dynamic>> recentFiles = [];
  List<Map<String, dynamic>> additionalRootFolders = [];
  List<Map<String, dynamic>> rootLevelFiles = [];
  List<Map<String, dynamic>> resourcesFiles = [];
  Map<String, int> categoryCounts = {};
  final Set<String> _togglingPinKeys = {};

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  bool get showLumenNotesEntry => isLumenPaired || lumenNotesCount > 0;

  int countItems(String category) => categoryCounts[category] ?? 0;

  bool isPinned(String? filePath) {
    if (filePath == null || filePath.trim().isEmpty) return false;
    final key = normalizePkmFileKey(filePath);
    return pinnedFiles.any(
      (file) => normalizePkmFileKey(file['path']?.toString() ?? '') == key,
    );
  }

  bool isPinning(String? filePath) {
    if (filePath == null || filePath.trim().isEmpty) return false;
    final key = normalizePkmFileKey(filePath);
    return key.isNotEmpty && _togglingPinKeys.contains(key);
  }

  Future<void> refreshPinnedFiles() async {
    final pinnedResult = await _router.getPinnedPkmFiles();
    pinnedResult.when(
      onOk: (p) {
        pinnedFiles = p;
        _safeNotifyListeners();
      },
      onError: (_, __) {},
    );
  }

  Future<Result<void>> togglePin(Map<String, dynamic> file) async {
    final rawPath = file['path']?.toString() ?? '';
    final key = normalizePkmFileKey(rawPath);
    if (key.isEmpty || _togglingPinKeys.contains(key)) {
      return const Ok.v();
    }

    final nextPinned = !isPinned(key);
    _togglingPinKeys.add(key);
    _safeNotifyListeners();
    try {
      final result = await _router.setPkmFilePinned(key, pinned: nextPinned);
      return result.when<Result<void>>(
        onOk: (_) {
          if (nextPinned) {
            pinnedFiles = [
              {
                ...file,
                'path': key,
                'is_directory': false,
              },
              ...pinnedFiles.where(
                (f) => normalizePkmFileKey(f['path']?.toString() ?? '') != key,
              ),
            ];
          } else {
            pinnedFiles = pinnedFiles
                .where(
                  (f) =>
                      normalizePkmFileKey(f['path']?.toString() ?? '') != key,
                )
                .toList();
          }
          return const Ok.v();
        },
        onError: (e, st) => Error<void>(e, st),
      );
    } finally {
      _togglingPinKeys.remove(key);
      _safeNotifyListeners();
    }
  }

  Future<void> ensureLoaded() async {
    if (_hasLoaded || isLoading) return;
    await fetchData();
  }

  Future<void> fetchData() async {
    isLoading = true;
    notifyListeners();
    final listResult = await _router.listPkmDirectory();
    final rootListing = listResult.when(
      onOk: (data) => data,
      onError: (_, __) => <String, dynamic>{},
    );
    additionalRootFolders = additionalRootFoldersFromListing(rootListing);
    rootLevelFiles = rootFilesFromListing(rootListing);

    final resourcesResult =
        await _router.listPkmDirectory(path: pkmParaRootPaths[2]);
    resourcesFiles = resourcesResult.when(
      onOk: rootFilesFromListing,
      onError: (_, __) => <Map<String, dynamic>>[],
    );

    final countPaths = [
      ...pkmParaRootPaths,
      ...additionalRootFolders.map((folder) => folder['path'] as String),
    ];
    final countResult = await _router.countPkmItems(countPaths);
    categoryCounts = countResult.when(
      onOk: (c) => c,
      onError: (_, __) => <String, int>{},
    );
    for (final folder in additionalRootFolders) {
      final path = folder['path'] as String;
      folder['item_count'] = categoryCounts[path] ?? 0;
    }
    final recentResult = await _router.getRecentPkmFiles();
    recentFiles = recentResult.when(
      onOk: (r) => r,
      onError: (_, __) => <Map<String, dynamic>>[],
    );
    final pinnedResult = await _router.getPinnedPkmFiles();
    pinnedFiles = pinnedResult.when(
      onOk: (p) => p,
      onError: (_, __) => <Map<String, dynamic>>[],
    );
    try {
      final pairingResult = await _router.getLumenPairingStatus();
      isLumenPaired = pairingResult.when(
        onOk: (s) => s.isPaired,
        onError: (_, __) => false,
      );
    } catch (_) {
      isLumenPaired = false;
    }
    try {
      final countResult = await _router.countLumenNotes();
      lumenNotesCount = countResult.when(
        onOk: (count) => count,
        onError: (_, __) => 0,
      );
    } catch (_) {
      lumenNotesCount = 0;
    }
    _hasLoaded = true;
    isLoading = false;
    notifyListeners();
  }
}
