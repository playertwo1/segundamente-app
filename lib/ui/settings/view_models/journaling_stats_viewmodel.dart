import 'package:flutter/foundation.dart';

import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/utils/result.dart';

/// Selectable time windows for the Journaling Stats screen.
enum JournalingStatsRange {
  days7(7),
  days30(30),
  days90(90);

  const JournalingStatsRange(this.days);

  final int days;
}

/// ViewModel for [JournalingStatsScreen].
///
/// Loads [UserStatsSnapshot] asynchronously via [MemexRouter] (which runs
/// [UserStatsService] on a background isolate) and guards against out-of-order
/// responses when switching date ranges.
class JournalingStatsViewModel extends ChangeNotifier {
  JournalingStatsViewModel({
    required MemexRouter router,
    JournalingStatsRange initialRange = JournalingStatsRange.days30,
    DateTime Function()? clock,
  })  : _router = router,
        _selectedRange = initialRange,
        _clock = clock ?? DateTime.now;

  final MemexRouter _router;
  final DateTime Function() _clock;
  int _loadGeneration = 0;

  JournalingStatsRange _selectedRange;
  JournalingStatsRange? _loadedRange;
  UserStatsSnapshot? _snapshot;
  bool _isLoading = false;
  bool _hasError = false;

  JournalingStatsRange get selectedRange => _selectedRange;
  JournalingStatsRange? get loadedRange => _loadedRange;
  UserStatsSnapshot? get snapshot => _snapshot;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  bool get hasSnapshotForSelectedRange =>
      _snapshot != null && _loadedRange == _selectedRange;

  bool get hasData {
    if (!hasSnapshotForSelectedRange) return false;
    final current = _snapshot;
    if (current == null) return false;
    return current.summary.totalInputs > 0 || current.summary.activeDays > 0;
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final requestedRange = _selectedRange;
    _isLoading = true;
    _hasError = false;
    notifyListeners();

    final range = UserStatsDateRange.lastDays(
      requestedRange.days,
      now: _clock(),
    );
    final result = await _router.fetchUserStatsSnapshot(range: range);
    if (generation != _loadGeneration) return;

    result.when(
      onOk: (data) {
        _snapshot = data;
        _loadedRange = requestedRange;
        _hasError = false;
      },
      onError: (_, __) {
        _hasError = true;
      },
    );
    _isLoading = false;
    notifyListeners();
  }

  Future<void> selectRange(JournalingStatsRange range) async {
    if (_selectedRange == range && hasSnapshotForSelectedRange && !_hasError) {
      return;
    }
    _selectedRange = range;
    await load();
  }
}
