import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/use_cases/persona_weekly_metrics_aggregator.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  group('PersonaWeeklyMetricsViewModel', () {
    test('loads weekly report and exposes exact summaryMarkdown', () async {
      final now = DateTime(2026, 12, 18, 10, 0);
      final expectedReport = PersonaWeeklyMetricsAggregator.aggregate(
        userId: 'u_test',
        now: now,
        windowDays: 7,
      );
      final router = _FakeWeeklyMetricsRouter(result: Ok(expectedReport));
      final vm = PersonaWeeklyMetricsViewModel(
        router: router,
        windowDays: 7,
        nowProvider: () => now,
      );
      addTearDown(vm.dispose);

      await vm.load();

      expect(router.lastWindowDays, 7);
      expect(router.lastNow, now);
      expect(vm.isLoading, isFalse);
      expect(vm.loadFailed, isFalse);
      expect(vm.report, same(expectedReport));
      expect(vm.summaryMarkdown, expectedReport.toSummaryMarkdown());
    });

    test('sets loadFailed when router returns Error', () async {
      final router = _FakeWeeklyMetricsRouter(
        result: Error(StateError('disk error')),
      );
      final vm = PersonaWeeklyMetricsViewModel(router: router);
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.isLoading, isFalse);
      expect(vm.loadFailed, isTrue);
      expect(vm.report, isNull);
      expect(vm.summaryMarkdown, isNull);
    });
  });
}

class _FakeWeeklyMetricsRouter implements MemexRouter {
  _FakeWeeklyMetricsRouter({required this.result});

  final Result<PersonaWeeklyMetricsReport> result;
  int? lastWindowDays;
  DateTime? lastNow;

  @override
  Future<Result<PersonaWeeklyMetricsReport>> getPersonaWeeklyMetricsReport({
    DateTime? now,
    int windowDays = 7,
  }) async {
    lastNow = now;
    lastWindowDays = windowDays;
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
