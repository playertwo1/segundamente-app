import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:memex/ui/calendar/widgets/calendar_screen.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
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

  testWidgets('month grid shades each day by activity and keeps selection',
      (tester) async {
    final initial = DateTime(2026, 11, 15);
    final counts = {4: 1, 5: 2, 6: 3, 7: 4, 8: 5, 9: 9};
    final router = _FakeRouter([
      for (final e in counts.entries)
        CalendarDay(
          timestamp:
              DateTime(2026, 11, e.key, 12).millisecondsSinceEpoch ~/ 1000,
          total: e.value,
          cards: const [],
        ),
    ]);
    final vm = CalendarViewModel(router: router, initialDate: initial);
    await vm.fetchMonthData(initial);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        child: CalendarScreen(initialDate: initial, viewModel: vm),
      ),
    );
    await tester.pump();

    BoxDecoration circle(int day) => tester
        .widgetList<Container>(find.byType(Container))
        .where((c) => c.child is Text && (c.child! as Text).data == '$day')
        .single
        .decoration! as BoxDecoration;
    Color? fill(int day) => circle(day).color;

    expect(fill(3), isNull);
    final alphas = [4, 5, 6, 8].map((d) => fill(d)!.a).toList();
    expect(alphas, [...alphas]..sort());
    expect(alphas.toSet(), hasLength(4));
    expect(fill(6)!.a, fill(7)!.a); // 3 and 4 cards share a level
    expect(fill(8)!.a, fill(9)!.a); // 5 and 9 cards share a level

    // The selected day is solid amber with dark text.
    expect(fill(15), AppColors.primary);
    final selectedText = tester.widget<Text>(find.text('15'));
    expect(selectedText.style?.color, AppColors.background);

    // Activity text no longer uses the off-palette indigo.
    final style = tester.widget<Text>(find.text('8').first).style;
    expect(style?.color, isNot(const Color(0xFF4338CA)));

    // Each day is a labelled button with its count.
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label ?? '').endsWith(', 5'),
      )),
      isSemantics(isButton: true, hasTapAction: true),
    );
    handle.dispose();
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
}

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

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.days);

  final List<CalendarDay> days;
  int fetchCount = 0;

  @override
  Future<Result<List<CalendarDay>>> fetchCalendarData(
    int startTimestamp,
    int endTimestamp,
  ) async {
    fetchCount++;
    return Ok(days);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
