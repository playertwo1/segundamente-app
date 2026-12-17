import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Source scope filter for Global Search.
enum SearchSourceScope {
  all,
  timeline,
  knowledge,
}

/// Relative date window presets for Global Search.
enum SearchDatePreset {
  last7Days,
  last30Days,
  thisYear,
}

/// Search across timeline cards and knowledge files (reference 16), with a
/// short list of recent searches kept on the device and inline session filters.
class GlobalSearchViewModel extends ChangeNotifier {
  GlobalSearchViewModel({
    required MemexRouter router,
    this.debounce = const Duration(milliseconds: 350),
    DateTime Function()? nowProvider,
  })  : _router = router,
        _nowProvider = nowProvider ?? DateTime.now;

  static const _keyRecent = 'global_search_recent';
  static const maxRecent = 8;

  final MemexRouter _router;
  final Duration debounce;
  final DateTime Function() _nowProvider;
  final _log = getLogger('GlobalSearchViewModel');

  String query = '';
  List<String> recents = const [];
  List<TimelineCardModel> _rawCards = const [];
  List<Map<String, dynamic>> _rawFiles = const [];
  List<TimelineCardModel> cards = const [];
  List<Map<String, dynamic>> files = const [];
  List<TagModel> availableTags = const [];
  bool searching = false;
  bool searched = false;

  SearchSourceScope sourceScope = SearchSourceScope.all;
  SearchDatePreset? datePreset;
  bool hasPhoto = false;
  bool hasAudio = false;
  final Set<String> _selectedTags = <String>{};

  Timer? _timer;
  int _token = 0;
  PkmScanCancellationToken? _scanToken;
  bool _disposed = false;

  void _cancelActiveScan() {
    _scanToken?.cancel();
    _scanToken = null;
  }

  bool get hasQuery => query.trim().isNotEmpty;
  int get resultCount => cards.length + files.length;
  int get unfilteredResultCount => _rawCards.length + _rawFiles.length;
  bool get noResults => searched && !searching && resultCount == 0;
  Set<String> get selectedTags => Set<String>.unmodifiable(_selectedTags);

  bool get hasCardOnlyFilters =>
      hasPhoto || hasAudio || datePreset != null || _selectedTags.isNotEmpty;

  int get activeFilterCount =>
      (sourceScope != SearchSourceScope.all ? 1 : 0) +
      (datePreset != null ? 1 : 0) +
      (hasPhoto ? 1 : 0) +
      (hasAudio ? 1 : 0) +
      _selectedTags.length;

  bool get hasActiveFilters => activeFilterCount > 0;

  bool isTagSelected(String tagName) {
    final normalized = tagName.trim().toLowerCase();
    return _selectedTags.any((t) => t.trim().toLowerCase() == normalized);
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    recents = prefs.getStringList(_keyRecent) ?? const [];
    _notify();
    await _loadAvailableTags();
  }

  Future<void> _loadAvailableTags() async {
    try {
      final result = await _router.fetchTags();
      if (_disposed) return;
      if (result.isOk) {
        final seen = <String>{};
        final deduped = <TagModel>[];
        for (final tag in result.valueOrThrow) {
          final name = tag.name.trim();
          if (name.isEmpty) continue;
          if (seen.add(name.toLowerCase())) {
            deduped.add(tag);
          }
        }
        deduped.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        availableTags = List<TagModel>.unmodifiable(deduped);
        _notify();
      }
    } catch (e, st) {
      _log.warning('Failed to load workspace tag catalog', e, st);
    }
  }

  void setSourceScope(SearchSourceScope scope) {
    if (sourceScope == scope) return;
    sourceScope = scope;
    _applyFilters();
    _notify();
  }

  void toggleDatePreset(SearchDatePreset preset) {
    datePreset = datePreset == preset ? null : preset;
    _applyFilters();
    _notify();
  }

  void toggleHasPhoto() {
    hasPhoto = !hasPhoto;
    _applyFilters();
    _notify();
  }

  void toggleHasAudio() {
    hasAudio = !hasAudio;
    _applyFilters();
    _notify();
  }

  void toggleTag(String tagName) {
    final trimmed = tagName.trim();
    if (trimmed.isEmpty) return;
    final normalized = trimmed.toLowerCase();
    final existing = _selectedTags.cast<String?>().firstWhere(
          (t) => t != null && t.trim().toLowerCase() == normalized,
          orElse: () => null,
        );
    if (existing != null) {
      _selectedTags.remove(existing);
    } else {
      _selectedTags.add(trimmed);
    }
    _applyFilters();
    _notify();
  }

  void clearTags() {
    if (_selectedTags.isEmpty) return;
    _selectedTags.clear();
    _applyFilters();
    _notify();
  }

  void clearFilters() {
    if (!hasActiveFilters) return;
    sourceScope = SearchSourceScope.all;
    datePreset = null;
    hasPhoto = false;
    hasAudio = false;
    _selectedTags.clear();
    _applyFilters();
    _notify();
  }

  void _applyFilters() {
    if (sourceScope == SearchSourceScope.knowledge) {
      cards = const [];
    } else {
      final now = _nowProvider().toLocal();
      final selectedTagsNormalized =
          _selectedTags.map((t) => t.trim().toLowerCase()).toSet();
      cards = List<TimelineCardModel>.unmodifiable(
        _rawCards.where((card) {
          if (hasPhoto && !(card.assets?.any((a) => a.isImage) ?? false)) {
            return false;
          }
          if (hasAudio && !(card.assets?.any((a) => a.isAudio) ?? false)) {
            return false;
          }
          if (datePreset != null && !_matchesDatePreset(card.timestamp, now)) {
            return false;
          }
          if (selectedTagsNormalized.isNotEmpty) {
            final cardTags =
                card.tags.map((t) => t.trim().toLowerCase()).toSet();
            if (!selectedTagsNormalized.every(cardTags.contains)) {
              return false;
            }
          }
          return true;
        }),
      );
    }

    if (sourceScope == SearchSourceScope.timeline || hasCardOnlyFilters) {
      files = const [];
    } else {
      files = List<Map<String, dynamic>>.unmodifiable(_rawFiles);
    }
  }

  bool _matchesDatePreset(DateTime timestamp, DateTime now) {
    final localTs = timestamp.toLocal();
    return switch (datePreset) {
      SearchDatePreset.last7Days =>
        !localTs.isBefore(now.subtract(const Duration(days: 7))),
      SearchDatePreset.last30Days =>
        !localTs.isBefore(now.subtract(const Duration(days: 30))),
      SearchDatePreset.thisYear => localTs.year == now.year,
      null => true,
    };
  }

  void onQueryChanged(String value) {
    query = value;
    _timer?.cancel();
    _cancelActiveScan();
    if (!hasQuery) {
      _token++;
      _rawCards = const [];
      _rawFiles = const [];
      cards = const [];
      files = const [];
      searching = false;
      searched = false;
      _notify();
      return;
    }
    _timer = Timer(debounce, () => search(value.trim()));
    _notify();
  }

  Future<void> search(String q) async {
    final token = ++_token;
    _cancelActiveScan();
    final scanToken = PkmScanCancellationToken();
    _scanToken = scanToken;
    searching = true;
    _notify();
    try {
      final cardsRequest = _router.searchCards(q);
      final filesRequest = _router.searchPkmFiles(q, cancelToken: scanToken);
      final cardsResult = await cardsRequest;
      final filesResult = await filesRequest;
      if (token != _token || scanToken.isCancelled) {
        return; // a newer query took over
      }
      _rawCards = cardsResult.isOk ? cardsResult.valueOrThrow : const [];
      _rawFiles = filesResult.isOk ? filesResult.valueOrThrow : const [];
      _applyFilters();
      searched = true;
    } catch (e, st) {
      _log.warning('Search failed', e, st);
      if (token != _token || scanToken.isCancelled) return;
      _rawCards = const [];
      _rawFiles = const [];
      cards = const [];
      files = const [];
      searched = true;
    } finally {
      if (identical(_scanToken, scanToken)) {
        _scanToken = null;
      }
      if (token == _token) {
        searching = false;
        _notify();
      }
    }
  }

  /// Runs the query now (keyboard "search" or a recent item) and remembers it.
  Future<void> submit(String value) async {
    final q = value.trim();
    if (q.isEmpty) return;
    _timer?.cancel();
    _cancelActiveScan();
    query = q;
    await remember(q);
    await search(q);
  }

  Future<void> remember(String value) async {
    final q = value.trim();
    if (q.isEmpty) return;
    final next = [q, ...recents.where((r) => r != q)].take(maxRecent).toList();
    recents = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyRecent, next);
    _notify();
  }

  Future<void> clearRecents() async {
    recents = const [];
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyRecent);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _cancelActiveScan();
    super.dispose();
  }
}
