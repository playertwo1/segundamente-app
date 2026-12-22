import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  test('fetchOnThisDay loads asynchronously without blocking month loading',
      () async {
    final completer = Completer<Result<List<OnThisDayCard>>>();
    final router = _StubRouter(
      onThisDayHandler: (month, day, currentYear) => completer.future,
    );
    final vm = CalendarViewModel(
      router: router,
      initialDate: DateTime(2026, 8, 15),
    );

    final future = vm.fetchOnThisDay(referenceDate: DateTime(2026, 8, 15));
    expect(vm.isLoading, isFalse);
    expect(vm.isLoadingOnThisDay, isTrue);

    final card = OnThisDayCard(
      id: '2025/08/15.md#ts_1',
      timestamp: DateTime(2025, 8, 15, 10).millisecondsSinceEpoch ~/ 1000,
      year: 2025,
      yearsAgo: 1,
      title: 'Last year memory',
    );
    completer.complete(Ok([card]));
    await future;

    expect(vm.isLoadingOnThisDay, isFalse);
    expect(vm.isLoading, isFalse);
    expect(vm.onThisDayCards, hasLength(1));
    expect(vm.onThisDayCards.single.id, '2025/08/15.md#ts_1');
    expect(router.lastMonth, 8);
    expect(router.lastDay, 15);
    expect(router.lastYear, 2026);
  });

  test('fetchOnThisDay clears cards quietly on error', () async {
    final router = _StubRouter(
      onThisDayHandler: (_, __, ___) async => Error(Exception('boom')),
    );
    final vm = CalendarViewModel(
      router: router,
      initialDate: DateTime(2026, 8, 15),
    );

    await vm.fetchOnThisDay(referenceDate: DateTime(2026, 8, 15));

    expect(vm.isLoadingOnThisDay, isFalse);
    expect(vm.onThisDayCards, isEmpty);
  });

  test(
      'fetchMonthData scopes monthLoadError per focused month and clears on retry',
      () async {
    var failAugust = true;
    final augustCard = CalendarCard(
      id: 'card-aug-15',
      timestamp: DateTime(2026, 8, 15, 9).millisecondsSinceEpoch ~/ 1000,
      tags: const ['journal'],
      title: 'Recovered entry',
      location: '',
    );
    final router = _StubRouter(
      calendarHandler: (startTimestamp, _) async {
        final month =
            DateTime.fromMillisecondsSinceEpoch(startTimestamp * 1000).month;
        if (month == 8 && failAugust) {
          return Error(Exception('disk read failed'));
        }
        if (month == 8) {
          return Ok([
            CalendarDay(
              timestamp:
                  DateTime(2026, 8, 15, 12).millisecondsSinceEpoch ~/ 1000,
              total: 1,
              cards: [augustCard],
            ),
          ]);
        }
        return const Ok([]);
      },
    );
    final vm = CalendarViewModel(
      router: router,
      initialDate: DateTime(2026, 8, 15),
    );

    await vm.fetchMonthData(DateTime(2026, 8));
    expect(vm.isLoading, isFalse);
    expect(vm.monthLoadError, isNotNull);
    expect(vm.monthLoadError, contains('disk read failed'));
    expect(vm.monthDataCache.containsKey('2026-08'), isFalse);

    // Switching to another month scopes monthLoadError to the newly focused month.
    vm.setFocusedMonth(DateTime(2026, 9));
    expect(vm.monthLoadError, isNull);
    expect(vm.monthLoadErrorFor(DateTime(2026, 8)), isNotNull);

    await vm.fetchMonthData(DateTime(2026, 9));
    expect(vm.monthLoadError, isNull);
    expect(vm.monthDataCache.containsKey('2026-09'), isTrue);

    // Returning to August exposes its recorded error until retried.
    vm.setFocusedMonth(DateTime(2026, 8));
    vm.setSelectedDate(DateTime(2026, 8, 15));
    expect(vm.monthLoadError, isNotNull);

    // Retrying with force: true clears the error and populates the month cache.
    failAugust = false;
    await vm.fetchMonthData(DateTime(2026, 8), force: true);
    expect(vm.isLoading, isFalse);
    expect(vm.monthLoadError, isNull);
    expect(vm.getSelectedDayCards(), hasLength(1));
    expect(vm.getSelectedDayCards().single.title, 'Recovered entry');
  });

  test('fetchMonthData with force: true bypasses monthDataCache', () async {
    var calls = 0;
    final router = _StubRouter(
      calendarHandler: (_, __) async {
        calls++;
        return const Ok([]);
      },
    );
    final vm = CalendarViewModel(
      router: router,
      initialDate: DateTime(2026, 8, 15),
    );

    await vm.fetchMonthData(DateTime(2026, 8));
    expect(calls, 1);

    await vm.fetchMonthData(DateTime(2026, 8));
    expect(calls, 1);

    await vm.fetchMonthData(DateTime(2026, 8), force: true);
    expect(calls, 2);
  });

  test(
      'fetchJournalingStats notifies on loading start, sets error on failure, and clears on retry',
      () async {
    final firstCompleter = Completer<Result<UserStatsSnapshot>>();
    final secondCompleter = Completer<Result<UserStatsSnapshot>>();
    var callCount = 0;

    final router = _StubRouter(
      statsHandler: (_) {
        callCount++;
        return callCount == 1 ? firstCompleter.future : secondCompleter.future;
      },
    );
    final vm = CalendarViewModel(
      router: router,
      initialDate: DateTime(2026, 8, 15),
    );

    final loadingSnapshots = <bool>[];
    final errorSnapshots = <String?>[];
    vm.addListener(() {
      loadingSnapshots.add(vm.isLoadingJournalingStats);
      errorSnapshots.add(vm.journalingStatsError);
    });

    final firstFuture =
        vm.fetchJournalingStats(referenceDate: DateTime(2026, 8, 15));
    expect(vm.isLoadingJournalingStats, isTrue);
    expect(vm.journalingStatsError, isNull);
    expect(loadingSnapshots, [true]);
    expect(errorSnapshots, [null]);

    firstCompleter.complete(Error(Exception('stats unavailable')));
    await firstFuture;

    expect(vm.isLoadingJournalingStats, isFalse);
    expect(vm.journalingStatsError, contains('stats unavailable'));
    expect(vm.journalingStats, isNull);

    // Retry clears error immediately and notifies listeners before awaiting.
    final secondFuture =
        vm.fetchJournalingStats(referenceDate: DateTime(2026, 8, 15));
    expect(vm.isLoadingJournalingStats, isTrue);
    expect(vm.journalingStatsError, isNull);

    final range = UserStatsDateRange(
      start: DateTime(2026, 7, 17),
      end: DateTime(2026, 8, 15),
    );
    secondCompleter.complete(
      Ok(
        UserStatsSnapshot(
          range: range,
          summary: const UserStatsSummary(
            totalInputs: 4,
            totalWords: 500,
            totalCards: 4,
            totalKnowledgeUnits: 0,
            totalInsights: 0,
            totalCompletedTodos: 0,
            activeDays: 4,
            currentStreakDays: 4,
          ),
          daily: const [],
          sourceBreakdown: const UserStatsSourceBreakdown(
            textInputs: 4,
            imageInputs: 0,
            audioInputs: 0,
          ),
          topTags: const [],
          dayDetails: const {},
        ),
      ),
    );
    await secondFuture;

    expect(vm.isLoadingJournalingStats, isFalse);
    expect(vm.journalingStatsError, isNull);
    expect(vm.currentStreakDays, 4);
  });
}

class _StubRouter implements MemexRouter {
  _StubRouter({
    this.onThisDayHandler,
    this.calendarHandler,
    this.statsHandler,
  });

  final Future<Result<List<OnThisDayCard>>> Function(
    int month,
    int day,
    int currentYear,
  )? onThisDayHandler;

  final Future<Result<List<CalendarDay>>> Function(
    int startTimestamp,
    int endTimestamp,
  )? calendarHandler;

  final Future<Result<UserStatsSnapshot>> Function(
    UserStatsDateRange range,
  )? statsHandler;

  int? lastMonth;
  int? lastDay;
  int? lastYear;

  @override
  Future<Result<List<OnThisDayCard>>> fetchOnThisDayCards(
    int month,
    int day,
    int currentYear,
  ) {
    lastMonth = month;
    lastDay = day;
    lastYear = currentYear;
    final handler = onThisDayHandler;
    if (handler != null) {
      return handler(month, day, currentYear);
    }
    return Future.value(const Ok([]));
  }

  @override
  Future<Result<List<CalendarDay>>> fetchCalendarData(
    int startTimestamp,
    int endTimestamp,
  ) {
    final handler = calendarHandler;
    if (handler != null) {
      return handler(startTimestamp, endTimestamp);
    }
    return Future.value(const Ok([]));
  }

  @override
  Future<Result<UserStatsSnapshot>> fetchUserStatsSnapshot({
    required UserStatsDateRange range,
  }) {
    final handler = statsHandler;
    if (handler != null) {
      return handler(range);
    }
    return Future.value(Ok(UserStatsSnapshot.empty(range)));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
