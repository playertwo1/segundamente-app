import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/ui/settings/view_models/journaling_stats_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 20);

  test('loads initial 30-day snapshot and exposes hasData', () async {
    final router = _FakeStatsRouter(
      onFetch: (range) async => Ok(_buildSnapshot(range, inputs: 5, streak: 3)),
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    await vm.load();

    expect(router.requestedRanges, hasLength(1));
    expect(router.requestedRanges.single.dayCount, 30);
    expect(vm.isLoading, isFalse);
    expect(vm.hasError, isFalse);
    expect(vm.hasData, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 5);
    expect(vm.snapshot?.summary.currentStreakDays, 3);
  });

  test('selectRange reloads with 7d, 30d, and 90d windows', () async {
    final router = _FakeStatsRouter(
      onFetch: (range) async => Ok(
        _buildSnapshot(range, inputs: range.dayCount, streak: 2),
      ),
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    await vm.load();
    expect(vm.snapshot?.summary.totalInputs, 30);

    await vm.selectRange(JournalingStatsRange.days7);
    expect(vm.selectedRange, JournalingStatsRange.days7);
    expect(vm.snapshot?.summary.totalInputs, 7);

    await vm.selectRange(JournalingStatsRange.days90);
    expect(vm.selectedRange, JournalingStatsRange.days90);
    expect(vm.snapshot?.summary.totalInputs, 90);

    expect(
      router.requestedRanges.map((r) => r.dayCount),
      [30, 7, 90],
    );
  });

  test('ignores stale response when switching range while request is in flight',
      () async {
    final completers = <int, Completer<Result<UserStatsSnapshot>>>{};
    final router = _FakeStatsRouter(
      onFetch: (range) {
        final completer = Completer<Result<UserStatsSnapshot>>();
        completers[range.dayCount] = completer;
        return completer.future;
      },
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    final firstLoad = vm.load();
    final secondLoad = vm.selectRange(JournalingStatsRange.days7);

    // Complete newer 7d request first.
    completers[7]!.complete(
      Ok(_buildSnapshot(UserStatsDateRange.lastDays(7, now: fixedNow),
          inputs: 7, streak: 4)),
    );
    await secondLoad;
    expect(vm.snapshot?.summary.totalInputs, 7);

    // Complete stale 30d request afterward — must be ignored.
    completers[30]!.complete(
      Ok(_buildSnapshot(UserStatsDateRange.lastDays(30, now: fixedNow),
          inputs: 99, streak: 1)),
    );
    await firstLoad;

    expect(vm.selectedRange, JournalingStatsRange.days7);
    expect(vm.snapshot?.summary.totalInputs, 7);
    expect(vm.snapshot?.summary.currentStreakDays, 4);
  });

  test('sets hasError on failure and recovers on retry', () async {
    var shouldFail = true;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (shouldFail) {
          return Error(Exception('disk error'));
        }
        return Ok(_buildSnapshot(range, inputs: 4, streak: 2));
      },
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    await vm.load();
    expect(vm.hasError, isTrue);
    expect(vm.snapshot, isNull);
    expect(vm.loadedRange, isNull);
    expect(vm.hasSnapshotForSelectedRange, isFalse);

    shouldFail = false;
    await vm.load();
    expect(vm.hasError, isFalse);
    expect(vm.loadedRange, JournalingStatsRange.days30);
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 4);
  });

  test(
      'tracks loadedRange on range-switch failure so snapshot does not match selectedRange',
      () async {
    var fail7d = true;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (range.dayCount == 7 && fail7d) {
          return Error(Exception('read error'));
        }
        return Ok(_buildSnapshot(range, inputs: range.dayCount, streak: 3));
      },
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    await vm.load();
    expect(vm.loadedRange, JournalingStatsRange.days30);
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.hasData, isTrue);

    await vm.selectRange(JournalingStatsRange.days7);
    expect(vm.selectedRange, JournalingStatsRange.days7);
    expect(vm.loadedRange, JournalingStatsRange.days30);
    expect(vm.hasError, isTrue);
    expect(vm.hasSnapshotForSelectedRange, isFalse);
    expect(vm.hasData, isFalse);

    fail7d = false;
    await vm.load();
    expect(vm.selectedRange, JournalingStatsRange.days7);
    expect(vm.loadedRange, JournalingStatsRange.days7);
    expect(vm.hasError, isFalse);
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.hasData, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 7);
  });

  test(
      'preserves matching snapshot when same-range refresh fails and recovers on retry',
      () async {
    var shouldFail = false;
    var inputs = 30;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (shouldFail) return Error(Exception('refresh failed'));
        return Ok(_buildSnapshot(range, inputs: inputs, streak: 3));
      },
    );
    final vm = JournalingStatsViewModel(
      router: router,
      clock: () => fixedNow,
    );

    await vm.load();
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 30);

    shouldFail = true;
    await vm.load();
    expect(vm.hasError, isTrue);
    expect(vm.loadedRange, JournalingStatsRange.days30);
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 30);

    shouldFail = false;
    inputs = 35;
    await vm.load();
    expect(vm.hasError, isFalse);
    expect(vm.hasSnapshotForSelectedRange, isTrue);
    expect(vm.snapshot?.summary.totalInputs, 35);
  });
}

UserStatsSnapshot _buildSnapshot(
  UserStatsDateRange range, {
  required int inputs,
  required int streak,
}) {
  return UserStatsSnapshot(
    range: range,
    summary: UserStatsSummary(
      totalInputs: inputs,
      totalWords: inputs * 50,
      totalCards: inputs,
      totalKnowledgeUnits: 0,
      totalInsights: 0,
      totalCompletedTodos: 0,
      activeDays: streak,
      currentStreakDays: streak,
    ),
    daily: [
      UserStatsDailyPoint(
        date: range.end,
        inputs: inputs,
        words: inputs * 50,
        cards: inputs,
        knowledgeUnits: 0,
        insights: 0,
        completedTodos: 0,
      ),
    ],
    sourceBreakdown: UserStatsSourceBreakdown(
      textInputs: inputs,
      imageInputs: 0,
      audioInputs: 0,
    ),
    topTags: const [],
    dayDetails: const {},
  );
}

class _FakeStatsRouter implements MemexRouter {
  _FakeStatsRouter({required this.onFetch});

  final Future<Result<UserStatsSnapshot>> Function(UserStatsDateRange range)
      onFetch;
  final List<UserStatsDateRange> requestedRanges = [];

  @override
  Future<Result<UserStatsSnapshot>> fetchUserStatsSnapshot({
    required UserStatsDateRange range,
  }) {
    requestedRanges.add(range);
    return onFetch(range);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
