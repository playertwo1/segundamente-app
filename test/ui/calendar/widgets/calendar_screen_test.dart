import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:memex/ui/calendar/widgets/calendar_screen.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/widgets/journaling_stats_screen.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting('pt');
  });

  test('activity levels are 0, 1, 2, 3-4 and 5+', () {
    expect(
      [0, 1, 2, 3, 4, 5, 12].map(activityLevel),
      [0, 1, 2, 3, 3, 4, 4],
    );
    expect(activityLevel(-1), 0);
  });

  testWidgets('the sun grows with the records and a dot marks an open task',
      (tester) async {
    final initial = DateTime(2026, 11, 15);
    final counts = {4: 1, 5: 2, 6: 3, 7: 4, 8: 5, 9: 9};
    final router = _FakeRouter(
      [
        for (final e in counts.entries)
          CalendarDay(
            timestamp:
                DateTime(2026, 11, e.key, 12).millisecondsSinceEpoch ~/ 1000,
            total: e.value,
            cards: const [],
          ),
      ],
      todos: [
        _todo('a', dueDate: '2026-11-08'),
        _todo('b', dueDate: '2026-11-03')
      ],
    );
    final vm = CalendarViewModel(router: router, initialDate: initial);
    await vm.fetchMonthData(initial);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: initial, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    double sun(int day) =>
        tester.getSize(find.byKey(ValueKey('calendar_sun_$day'))).width;
    expect(find.byKey(const ValueKey('calendar_sun_3')), findsNothing);
    final sizes = [4, 5, 6, 8].map(sun).toList();
    expect(sizes, [...sizes]..sort());
    expect(sizes.toSet(), hasLength(4));
    expect(sun(6), sun(7)); // 3 and 4 records share a level
    expect(sun(8), sun(9)); // 5 and 9 records share a level

    expect(find.byKey(const ValueKey('calendar_task_dot_3')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar_task_dot_8')), findsOneWidget);
    expect(find.byKey(const ValueKey('calendar_task_dot_9')), findsNothing);

    // The selected day is solid amber with dark text.
    final selected = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) => c.child is Text && (c.child! as Text).data == '15')
        .single;
    expect((selected.decoration! as BoxDecoration).color, AppColors.primary);
    expect(
      tester.widget<Text>(find.text('15')).style?.color,
      AppColors.background,
    );

    // Each day is a labelled button that says the numbers in words.
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label ?? '')
                .endsWith(', 5 registros, 1 tarefa aberta'),
      )),
      isSemantics(isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('the day lists tasks and records and says what each one is',
      (tester) async {
    final date = DateTime(2026, 8, 31);
    final router = _FakeRouter(
      [
        CalendarDay(
          timestamp: DateTime(2026, 8, 31, 12).millisecondsSinceEpoch ~/ 1000,
          total: 1,
          cards: [
            CalendarCard(
              id: 'card-1',
              timestamp:
                  DateTime(2026, 8, 31, 9, 30).millisecondsSinceEpoch ~/ 1000,
              tags: const [],
              title: 'Caminhada no parque',
              location: '',
            ),
          ],
        ),
      ],
      todos: [
        _todo('noite', dueDate: '2026-08-31', dueTime: '18:00'),
        _todo('sem hora', dueDate: '2026-08-31'),
        _todo('feita', doneAt: DateTime(2026, 8, 31, 8, 15)),
        _todo('outro dia', dueDate: '2026-09-01'),
      ],
    );
    final vm = CalendarViewModel(router: router, initialDate: date);
    await vm.fetchMonthData(date);
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: date, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    final tops = [
      for (final title in ['sem hora', 'feita', 'Caminhada no parque', 'noite'])
        tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('outro dia'), findsNothing);
    expect(find.text('18:00'), findsOneWidget);
    expect(find.text('08:15'), findsOneWidget);
    expect(find.text('Tarefa'), findsNWidgets(2));
    expect(find.text('Feita'), findsOneWidget);
    expect(find.text('Registro'), findsOneWidget);
  });

  testWidgets('a task failure keeps the records and offers a retry',
      (tester) async {
    final date = DateTime(2026, 8, 31);
    final router = _FakeRouter(const [])..todosFail = true;
    final vm = CalendarViewModel(router: router, initialDate: date);
    await vm.fetchMonthData(date);
    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: date, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    final retry = find.byKey(const ValueKey('calendar_tasks_retry_button'));
    await tester.scrollUntilVisible(
      retry,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // Not knowing the tasks is not the same as an empty day.
    expect(find.textContaining('Nada em'), findsNothing);

    router.todosFail = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.textContaining('Nada em'), findsOneWidget);
  });

  group('6-row month grid dynamic height', () {
    for (final month in [DateTime(2026, 5, 1), DateTime(2026, 8, 1)]) {
      for (final viewport in const [Size(412, 915), Size(360, 800)]) {
        testWidgets(
          'renders ${month.year}-${month.month} with days 30 and 31 visible and tappable at ${viewport.width.toInt()}x${viewport.height.toInt()}',
          (tester) async {
            await tester.binding.setSurfaceSize(viewport);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            final router = _FakeRouter(const []);
            final vm = CalendarViewModel(router: router, initialDate: month);
            await vm.fetchMonthData(month);

            await tester.pumpWidget(
              _buildTestApp(
                locale: const Locale('pt'),
                child: CalendarScreen(initialDate: month, viewModel: vm),
              ),
            );
            await tester.pumpAndSettle();

            final dividerRect = tester.getRect(find.byType(Divider).first);

            for (final day in [30, 31]) {
              final dayFinder = find.text('$day');
              expect(dayFinder, findsOneWidget);
              final dayRect = tester.getRect(dayFinder);
              expect(dayRect.top, greaterThanOrEqualTo(0));
              expect(dayRect.bottom, lessThanOrEqualTo(dividerRect.top));
              expect(dayRect.bottom, lessThanOrEqualTo(viewport.height));

              await tester.tap(dayFinder);
              await tester.pump();
              expect(vm.selectedDate, DateTime(month.year, month.month, day));
            }
          },
        );
      }
    }

    testWidgets('handles 1.5x text scaling on 6-row month without overflow',
        (tester) async {
      const viewport = Size(360, 800);
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final august = DateTime(2026, 8, 1);
      final router = _FakeRouter(const []);
      final vm = CalendarViewModel(router: router, initialDate: august);
      await vm.fetchMonthData(august);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          textScaler: const TextScaler.linear(1.5),
          child: CalendarScreen(initialDate: august, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final day31 = find.text('31');
      expect(day31, findsOneWidget);
      await tester.tap(day31);
      await tester.pump();
      expect(vm.selectedDate, DateTime(2026, 8, 31));
    });
  });

  testWidgets(
      'multi-tag and 40-character tag card wraps cleanly with zero overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final date = DateTime(2026, 8, 31);
    const longTag = 'tag_com_exatamente_quarenta_caracteres_0';
    expect(longTag.length, 40);

    final tags = [
      'saúde',
      'rotina',
      'manhã',
      'bem-estar',
      'planejamento',
      longTag,
    ];
    final card = CalendarCard(
      id: 'card-1',
      timestamp: DateTime(2026, 8, 31, 8, 30).millisecondsSinceEpoch ~/ 1000,
      tags: tags,
      title: 'Caminhada no parque',
      location: 'Parque Ibirapuera',
    );
    final router = _FakeRouter([
      CalendarDay(
        timestamp: DateTime(2026, 8, 31, 12).millisecondsSinceEpoch ~/ 1000,
        total: 1,
        cards: [card],
      ),
    ]);
    final vm = CalendarViewModel(router: router, initialDate: date);
    await vm.fetchMonthData(date);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: date, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('08:30'), findsOneWidget);
    for (final tag in tags) {
      expect(find.text(tag), findsOneWidget);
    }

    final longTagText = tester.widget<Text>(find.text(longTag));
    expect(longTagText.maxLines, 1);
    expect(longTagText.overflow, TextOverflow.ellipsis);
  });

  testWidgets(
      'previous, next, and Today buttons sync focusedMonth, selectedDate, PageView, and data fetching',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final initial = DateTime(2026, 8, 15);
    final router = _FakeRouter(const []);
    final vm = CalendarViewModel(router: router, initialDate: initial);
    await vm.fetchMonthData(initial);
    final initialFetches = router.fetchCount;

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: initial, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // Previous month: August 2026 -> July 2026
    await tester
        .tap(find.byKey(const ValueKey('calendar_previous_month_button')));
    await tester.pumpAndSettle();
    expect(vm.focusedMonth, DateTime(2026, 7));
    expect(router.fetchCount, greaterThan(initialFetches));

    // Next month: July 2026 -> August 2026 (already cached) -> September 2026
    await tester.tap(find.byKey(const ValueKey('calendar_next_month_button')));
    await tester.pumpAndSettle();
    expect(vm.focusedMonth, DateTime(2026, 8));

    await tester.tap(find.byKey(const ValueKey('calendar_next_month_button')));
    await tester.pumpAndSettle();
    expect(vm.focusedMonth, DateTime(2026, 9));

    // Today button: jumps to DateTime.now(), selects today, and loads today's month
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayMonth = DateTime(now.year, now.month);
    final fetchesBeforeToday = router.fetchCount;

    await tester.tap(find.byKey(const ValueKey('calendar_today_button')));
    await tester.pumpAndSettle();

    expect(vm.focusedMonth, todayMonth);
    expect(vm.selectedDate, today);
    final pageView = tester.widget<PageView>(find.byType(PageView));
    final expectedPage = 1000 +
        (todayMonth.year - initial.year) * 12 +
        (todayMonth.month - initial.month);
    expect(pageView.controller?.page?.round(), expectedPage);
    if (todayMonth != DateTime(2026, 7) &&
        todayMonth != DateTime(2026, 8) &&
        todayMonth != DateTime(2026, 9)) {
      expect(router.fetchCount, greaterThan(fetchesBeforeToday));
    }
  });

  testWidgets('horizontal PageView swipe still navigates between months',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final initial = DateTime(2026, 8, 15);
    final router = _FakeRouter(const []);
    final vm = CalendarViewModel(router: router, initialDate: initial);
    await vm.fetchMonthData(initial);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: initial, viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // Swipe left -> next month (September 2026)
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(vm.focusedMonth, DateTime(2026, 9));

    // Swipe right -> back to August 2026
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(vm.focusedMonth, DateTime(2026, 8));
  });

  group('header navigation accessibility and 48dp touch targets', () {
    for (final spec in const [
      (
        code: 'pt',
        prev: 'Mês anterior',
        next: 'Próximo mês',
        today: 'Hoje',
      ),
      (
        code: 'en',
        prev: 'Previous month',
        next: 'Next month',
        today: 'Today',
      ),
    ]) {
      testWidgets(
          'exposes localized semantics and >=48dp targets in ${spec.code}',
          (tester) async {
        SharedPreferences.setMockInitialValues({'language': spec.code});
        await UserStorage.initL10n();
        await initializeDateFormatting(spec.code);

        final initial = DateTime(2026, 8, 15);
        final router = _FakeRouter(const []);
        final vm = CalendarViewModel(router: router, initialDate: initial);
        await vm.fetchMonthData(initial);

        await tester.pumpWidget(
          _buildTestApp(
            locale: Locale(spec.code),
            child: CalendarScreen(initialDate: initial, viewModel: vm),
          ),
        );
        await tester.pumpAndSettle();

        final handle = tester.ensureSemantics();
        try {
          final prevFinder =
              find.byKey(const ValueKey('calendar_previous_month_button'));
          final nextFinder =
              find.byKey(const ValueKey('calendar_next_month_button'));
          final todayFinder =
              find.byKey(const ValueKey('calendar_today_button'));

          for (final finder in [prevFinder, nextFinder, todayFinder]) {
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
          }

          expect(find.bySemanticsLabel(spec.prev), findsOneWidget);
          expect(find.bySemanticsLabel(spec.next), findsOneWidget);
          expect(find.bySemanticsLabel(spec.today), findsOneWidget);
        } finally {
          handle.dispose();
        }
      });
    }
  });

  group('On This Day section', () {
    testWidgets('hides On This Day section cleanly when results are empty',
        (tester) async {
      final initial = DateTime(2026, 8, 15);
      final router = _FakeRouter(const []);
      final vm = CalendarViewModel(router: router, initialDate: initial);
      await vm.fetchMonthData(initial);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('en'),
          child: CalendarScreen(initialDate: initial, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar_on_this_day_section')),
        findsNothing,
      );
    });

    testWidgets(
        'renders horizontally scrollable On This Day strip with year-ago badges and navigates to TimelineCardDetailScreen on tap',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();
      await initializeDateFormatting('en');

      final initial = DateTime(2026, 8, 15);
      final memories = [
        OnThisDayCard(
          id: '2025/08/15.md#ts_1',
          timestamp: DateTime(2025, 8, 15, 9).millisecondsSinceEpoch ~/ 1000,
          year: 2025,
          yearsAgo: 1,
          title: 'Trail run by the lake',
          snippet: 'Cool breeze and clear skies all morning.',
        ),
        OnThisDayCard(
          id: '2024/08/15.md#ts_1',
          timestamp: DateTime(2024, 8, 15, 19).millisecondsSinceEpoch ~/ 1000,
          year: 2024,
          yearsAgo: 2,
          title: 'Dinner in Lisbon',
          snippet: 'Pastel de nata after walking through Alfama.',
        ),
      ];
      final router = _FakeRouter(const [], onThisDayCards: memories);
      final vm = CalendarViewModel(router: router, initialDate: initial);
      await vm.fetchMonthData(initial);

      await tester.pumpWidget(
        Provider<MemexRouter>.value(
          value: router,
          child: _buildTestApp(
            locale: const Locale('en'),
            child: CalendarScreen(initialDate: initial, viewModel: vm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar_on_this_day_section')),
        findsOneWidget,
      );
      expect(find.text('On this day'), findsOneWidget);
      expect(find.text('1 year ago'), findsOneWidget);
      expect(find.text('2 years ago'), findsOneWidget);
      expect(find.text('Trail run by the lake'), findsOneWidget);
      expect(
        find.text('Cool breeze and clear skies all morning.'),
        findsOneWidget,
      );

      final strip = tester.widget<SingleChildScrollView>(
        find.byKey(const ValueKey('calendar_on_this_day_strip')),
      );
      expect(strip.scrollDirection, Axis.horizontal);

      // Tapping an On This Day card navigates directly to TimelineCardDetailScreen.
      await tester.tap(
        find.byKey(const ValueKey('on_this_day_card_2025/08/15.md#ts_1')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final detailFinder = find.byType(TimelineCardDetailScreen);
      expect(detailFinder, findsOneWidget);
      final detailWidget =
          tester.widget<TimelineCardDetailScreen>(detailFinder);
      expect(detailWidget.cardId, '2025/08/15.md#ts_1');
    });

    testWidgets(
        'renders localized Portuguese labels and handles 1.5x text scale without overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final initial = DateTime(2026, 8, 15);
      final memories = [
        OnThisDayCard(
          id: '2025/08/15.md#ts_1',
          timestamp: DateTime(2025, 8, 15, 9).millisecondsSinceEpoch ~/ 1000,
          year: 2025,
          yearsAgo: 1,
          title: 'Corrida matinal no parque',
          snippet: 'Dia ensolarado com ótimo ritmo.',
        ),
      ];
      final router = _FakeRouter(const [], onThisDayCards: memories);
      final vm = CalendarViewModel(router: router, initialDate: initial);
      await vm.fetchMonthData(initial);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          textScaler: const TextScaler.linear(1.5),
          child: CalendarScreen(initialDate: initial, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // The day scrolls with the month instead of being squeezed under it.
      await _scrollToDay(tester, find.text('Neste dia'));
      expect(tester.takeException(), isNull);
      expect(find.text('Há 1 ano'), findsOneWidget);
      expect(find.text('Corrida matinal no parque'), findsOneWidget);
    });
  });

  group('Journaling streak summary strip', () {
    testWidgets(
        'shows streak and active days this month and opens JournalingStatsScreen on tap',
        (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final range = UserStatsDateRange(
        start: today.subtract(const Duration(days: 29)),
        end: today,
      );
      final snapshot = UserStatsSnapshot(
        range: range,
        summary: const UserStatsSummary(
          totalInputs: 10,
          totalWords: 1200,
          totalCards: 10,
          totalKnowledgeUnits: 0,
          totalInsights: 0,
          totalCompletedTodos: 0,
          activeDays: 4,
          currentStreakDays: 3,
        ),
        daily: [
          for (var i = 0; i < 4; i++)
            UserStatsDailyPoint(
              date: DateTime(
                  today.year, today.month, (today.day - i).clamp(1, today.day)),
              inputs: 2,
              words: 300,
              cards: 2,
              knowledgeUnits: 0,
              insights: 0,
              completedTodos: 0,
            ),
        ],
        sourceBreakdown: const UserStatsSourceBreakdown(
          textInputs: 8,
          imageInputs: 2,
          audioInputs: 0,
        ),
        topTags: const [UserStatsTopTag(label: 'foco', count: 3)],
        dayDetails: const {},
      );

      final router = _FakeRouter(const [], statsSnapshot: snapshot);
      final vm = CalendarViewModel(router: router, initialDate: today);
      await vm.fetchMonthData(today);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          child: CalendarScreen(initialDate: today, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      final stripFinder =
          find.byKey(const ValueKey('calendar_streak_summary_strip'));
      expect(stripFinder, findsOneWidget);
      expect(find.textContaining('Sequência de 3 dias'), findsOneWidget);
      expect(find.textContaining('4 dias ativos neste mês'), findsOneWidget);

      await tester.tap(stripFinder);
      await tester.pumpAndSettle();

      expect(find.byType(JournalingStatsScreen), findsOneWidget);
      expect(find.text('Estatísticas do diário'), findsOneWidget);
    });

    testWidgets(
        'shows compact loading state while stats are in flight and does not show empty summary',
        (tester) async {
      final today = DateTime(2026, 8, 15);
      final statsCompleter = Completer<Result<UserStatsSnapshot>>();
      final router = _FakeRouter(
        const [],
        userStatsHandler: (_) => statsCompleter.future,
      );
      final vm = CalendarViewModel(router: router, initialDate: today);
      await vm.fetchMonthData(today);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          child: CalendarScreen(initialDate: today, viewModel: vm),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey('calendar_streak_summary_strip')),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.calendarStatsLoading),
        findsOneWidget,
      );
      expect(
        find.text(UserStorage.l10n.calendarStatsEmptySummary),
        findsNothing,
      );

      final range = UserStatsDateRange(
        start: today.subtract(const Duration(days: 29)),
        end: today,
      );
      statsCompleter.complete(Ok(UserStatsSnapshot.empty(range)));
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(
        find.text(UserStorage.l10n.calendarStatsEmptySummary),
        findsOneWidget,
      );
    });

    testWidgets(
        'shows retryable error state when stats fail, keeps month navigation working, and recovers on retry',
        (tester) async {
      final today = DateTime(2026, 8, 15);
      var shouldFail = true;
      final range = UserStatsDateRange(
        start: today.subtract(const Duration(days: 29)),
        end: today,
      );
      final recoveredSnapshot = UserStatsSnapshot(
        range: range,
        summary: const UserStatsSummary(
          totalInputs: 6,
          totalWords: 900,
          totalCards: 6,
          totalKnowledgeUnits: 0,
          totalInsights: 0,
          totalCompletedTodos: 0,
          activeDays: 5,
          currentStreakDays: 4,
        ),
        daily: [
          for (var i = 0; i < 5; i++)
            UserStatsDailyPoint(
              date: DateTime(today.year, today.month, today.day - i),
              inputs: 1,
              words: 180,
              cards: 1,
              knowledgeUnits: 0,
              insights: 0,
              completedTodos: 0,
            ),
        ],
        sourceBreakdown: const UserStatsSourceBreakdown(
          textInputs: 6,
          imageInputs: 0,
          audioInputs: 0,
        ),
        topTags: const [],
        dayDetails: const {},
      );

      final router = _FakeRouter(
        const [],
        userStatsHandler: (_) async => shouldFail
            ? Error(Exception('stats read failed'))
            : Ok(recoveredSnapshot),
      );
      final vm = CalendarViewModel(router: router, initialDate: today);
      await vm.fetchMonthData(today);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          child: CalendarScreen(initialDate: today, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar_streak_summary_strip')),
        findsOneWidget,
      );
      expect(
        find.text(UserStorage.l10n.calendarStatsLoadError),
        findsOneWidget,
      );
      expect(
        find.text(UserStorage.l10n.calendarStatsEmptySummary),
        findsNothing,
      );

      final retryFinder =
          find.byKey(const ValueKey('calendar_stats_retry_button'));
      expect(retryFinder, findsOneWidget);
      final retrySize = tester.getSize(retryFinder);
      expect(retrySize.width, greaterThanOrEqualTo(48));
      expect(retrySize.height, greaterThanOrEqualTo(48));

      // Month grid navigation must remain usable when stats fail.
      await tester
          .tap(find.byKey(const ValueKey('calendar_next_month_button')));
      await tester.pumpAndSettle();
      expect(vm.focusedMonth, DateTime(2026, 9));

      // Retrying clears the error and renders loaded streak stats.
      shouldFail = false;
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      expect(
        find.text(UserStorage.l10n.calendarStatsLoadError),
        findsNothing,
      );
      expect(find.textContaining('Sequência de 4 dias'), findsOneWidget);
      expect(find.textContaining('5 dias ativos neste mês'), findsOneWidget);
    });
  });

  group('Month load error state and retry', () {
    testWidgets(
        'shows localized error state with >=48dp Retry button instead of noRecordsOnDate and recovers on retry',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final initial = DateTime(2026, 8, 15);
      var shouldFail = true;
      final recoveredCard = CalendarCard(
        id: 'card-1',
        timestamp: DateTime(2026, 8, 15, 9, 30).millisecondsSinceEpoch ~/ 1000,
        tags: const ['rotina'],
        title: 'Café da manhã tranquilo',
        location: '',
      );
      final router = _FakeRouter(
        const [],
        calendarDataHandler: (_, __) async {
          if (shouldFail) {
            return Error(Exception('storage unavailable'));
          }
          return Ok([
            CalendarDay(
              timestamp:
                  DateTime(2026, 8, 15, 12).millisecondsSinceEpoch ~/ 1000,
              total: 1,
              cards: [recoveredCard],
            ),
          ]);
        },
      );
      final vm = CalendarViewModel(router: router, initialDate: initial);
      await vm.fetchMonthData(initial);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('pt'),
          child: CalendarScreen(initialDate: initial, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar_month_error_state')),
        findsOneWidget,
      );
      expect(
        find.text(UserStorage.l10n.calendarMonthLoadError),
        findsOneWidget,
      );
      expect(
        find.text(
          UserStorage.l10n.calendarNothingOnDate('15 de ago.'),
        ),
        findsNothing,
      );

      final retryFinder =
          find.byKey(const ValueKey('calendar_month_retry_button'));
      expect(retryFinder, findsOneWidget);
      final retrySize = tester.getSize(retryFinder);
      expect(retrySize.width, greaterThanOrEqualTo(48));
      expect(retrySize.height, greaterThanOrEqualTo(48));

      shouldFail = false;
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('calendar_month_error_state')),
        findsNothing,
      );
      expect(find.text('Café da manhã tranquilo'), findsOneWidget);
    });

    testWidgets(
        'renders English stats and month error states at 1.5x text scale on 360x800 without overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();
      await initializeDateFormatting('en');

      final initial = DateTime(2026, 8, 15);
      final router = _FakeRouter(
        const [],
        calendarDataHandler: (_, __) async =>
            Error(Exception('calendar failed')),
        userStatsHandler: (_) async => Error(Exception('stats failed')),
      );
      final vm = CalendarViewModel(router: router, initialDate: initial);
      await vm.fetchMonthData(initial);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('en'),
          textScaler: const TextScaler.linear(1.5),
          child: CalendarScreen(initialDate: initial, viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't load journaling stats"), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await _scrollToDay(
        tester,
        find.text("Couldn't load entries for this month."),
      );
      expect(
        find.byKey(const ValueKey('calendar_month_retry_button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

Future<void> _scrollToDay(WidgetTester tester, Finder target) =>
    tester.scrollUntilVisible(
      target,
      150,
      scrollable: find.byType(Scrollable).first,
    );

Widget _buildTestApp({
  required Locale locale,
  required Widget child,
  TextScaler? textScaler,
}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      ...AppLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    builder: (context, widget) {
      if (textScaler == null) return widget!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: widget!,
      );
    },
    home: child,
  );
}

TodoItem _todo(
  String text, {
  String? dueDate,
  String? dueTime,
  DateTime? doneAt,
}) =>
    TodoItem(
      id: text,
      text: text,
      due: '',
      dueDate: dueDate,
      dueTime: dueTime,
      done: doneAt != null,
      createdAt: '2026-08-01T00:00:00Z',
      doneAt: doneAt?.toUtc().toIso8601String(),
    );

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(
    this.days, {
    this.onThisDayCards = const [],
    this.statsSnapshot,
    this.calendarDataHandler,
    this.userStatsHandler,
    this.todos = const [],
  });

  final List<TodoItem> todos;
  bool todosFail = false;

  @override
  Future<Result<List<TodoItem>>> loadTodos({
    bool includeDeleted = false,
  }) async =>
      todosFail ? Error(Exception('todo failed')) : Ok(todos);

  final List<CalendarDay> days;
  final List<OnThisDayCard> onThisDayCards;
  final UserStatsSnapshot? statsSnapshot;
  final Future<Result<List<CalendarDay>>> Function(
    int startTimestamp,
    int endTimestamp,
  )? calendarDataHandler;
  final Future<Result<UserStatsSnapshot>> Function(
    UserStatsDateRange range,
  )? userStatsHandler;
  int fetchCount = 0;

  @override
  Future<Result<List<CalendarDay>>> fetchCalendarData(
    int startTimestamp,
    int endTimestamp,
  ) async {
    fetchCount++;
    final handler = calendarDataHandler;
    if (handler != null) {
      return handler(startTimestamp, endTimestamp);
    }
    return Ok(days);
  }

  @override
  Future<Result<List<OnThisDayCard>>> fetchOnThisDayCards(
    int month,
    int day,
    int currentYear,
  ) async {
    return Ok(onThisDayCards);
  }

  @override
  Future<Result<UserStatsSnapshot>> fetchUserStatsSnapshot({
    required UserStatsDateRange range,
  }) async {
    final handler = userStatsHandler;
    if (handler != null) {
      return handler(range);
    }
    return Ok(statsSnapshot ?? UserStatsSnapshot.empty(range));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
