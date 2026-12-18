import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/utils/result.dart';

/// ViewModel for loading and exposing the privacy-safe 7-day persona metrics
/// baseline report.
class PersonaWeeklyMetricsViewModel extends ChangeNotifier {
  PersonaWeeklyMetricsViewModel({
    required MemexRouter router,
    this.windowDays = 7,
    DateTime Function()? nowProvider,
  })  : _router = router,
        _nowProvider = nowProvider;

  final MemexRouter _router;
  final int windowDays;
  final DateTime Function()? _nowProvider;

  PersonaWeeklyMetricsReport? report;
  bool isLoading = false;
  bool loadFailed = false;
  bool _disposed = false;

  String? get summaryMarkdown => report?.toSummaryMarkdown();

  Future<void> load() async {
    isLoading = true;
    loadFailed = false;
    _notify();

    final result = await _router.getPersonaWeeklyMetricsReport(
      now: _nowProvider?.call(),
      windowDays: windowDays,
    );

    result.when(
      onOk: (value) {
        report = value;
        loadFailed = false;
      },
      onError: (_, __) {
        loadFailed = true;
      },
    );

    isLoading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
