import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/calendar_model.dart';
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
}

class _StubRouter implements MemexRouter {
  _StubRouter({required this.onThisDayHandler});

  final Future<Result<List<OnThisDayCard>>> Function(
    int month,
    int day,
    int currentYear,
  ) onThisDayHandler;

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
    return onThisDayHandler(month, day, currentYear);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
