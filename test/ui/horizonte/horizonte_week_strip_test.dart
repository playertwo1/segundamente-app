import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_week_strip.dart';

void main() {
  final weekDays = List<DateTime>.generate(
    7,
    (index) => DateTime(2026, 5, 11 + index),
  );

  Key dayKey(DateTime day) =>
      Key('horizonte_week_day_${day.year}_${day.month}_${day.day}');

  Key dotKey(DateTime day) =>
      Key('horizonte_week_dot_${day.year}_${day.month}_${day.day}');

  Widget buildHarness({
    required DateTime selectedDate,
    required ValueChanged<DateTime> onSelectDate,
    bool Function(DateTime)? hasItemsForDay,
    bool disableAnimations = false,
    double width = 390,
    double textScale = 1.0,
    Locale locale = const Locale('pt'),
  }) {
    return MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 844),
          disableAnimations: disableAnimations,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Center(
            child: SizedBox(
              width: width,
              child: HorizonteWeekStrip(
                days: weekDays,
                selectedDate: selectedDate,
                onSelectDate: onSelectDate,
                hasItemsForDay: hasItemsForDay,
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('HorizonteWeekStrip', () {
    testWidgets('renders 7 days, copper pill on selected day and selects tap', (
      tester,
    ) async {
      DateTime selected = weekDays[1]; // Tuesday 12
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return buildHarness(
              selectedDate: selected,
              onSelectDate: (day) => setState(() => selected = day),
            );
          },
        ),
      );

      for (final day in weekDays) {
        expect(find.byKey(dayKey(day)), findsOneWidget);
        expect(find.text('${day.day}'), findsOneWidget);
      }

      // Selected day has copper pill and black text.
      final selectedText = tester.widget<Text>(find.text('12'));
      expect(selectedText.style?.color, AppColors.onPrimary);

      final pill = find.byKey(const Key('horizonte_week_pill'));
      final pillDecoration =
          tester.widget<DecoratedBox>(pill).decoration as BoxDecoration;
      expect(pillDecoration.color, AppColors.primary);
      double pillX() => tester.getCenter(pill).dx;
      double dayX(int index) =>
          tester.getCenter(find.byKey(dayKey(weekDays[index]))).dx;
      expect(pillX(), closeTo(dayX(1), 0.5));

      // Unselected day has ivory text.
      final unselectedText = tester.widget<Text>(find.text('13'));
      expect(unselectedText.style?.color, AppColors.textPrimary);

      // Tap another day and verify selection moves smoothly.
      await tester.tap(find.byKey(dayKey(weekDays[3]))); // 14
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      // The same pill slides across.
      expect(pillX(), greaterThan(dayX(1) + 1));
      expect(pillX(), lessThan(dayX(3) - 1));
      await tester.pumpAndSettle();
      expect(pillX(), closeTo(dayX(3), 0.5));

      expect(selected, weekDays[3]);
      final newlySelectedText = tester.widget<Text>(find.text('14'));
      expect(newlySelectedText.style?.color, AppColors.onPrimary);
      final oldSelectedText = tester.widget<Text>(find.text('12'));
      expect(oldSelectedText.style?.color, AppColors.textPrimary);
    });

    testWidgets('shows copper dot only for days with items', (tester) async {
      final daysWithTasks = {11, 13, 15};
      await tester.pumpWidget(
        buildHarness(
          selectedDate: weekDays[1],
          onSelectDate: (_) {},
          hasItemsForDay: (day) => daysWithTasks.contains(day.day),
        ),
      );

      for (final day in weekDays) {
        if (daysWithTasks.contains(day.day)) {
          expect(find.byKey(dotKey(day)), findsOneWidget);
          final dot = tester.widget<AnimatedContainer>(find.byKey(dotKey(day)));
          final decoration = dot.decoration as BoxDecoration;
          expect(decoration.color, AppColors.primary);
        } else {
          expect(find.byKey(dotKey(day)), findsNothing);
        }
      }
    });

    testWidgets('ensures touch targets >= 48dp height and semantics', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          buildHarness(
            selectedDate: weekDays[1],
            onSelectDate: (_) {},
            hasItemsForDay: (day) => day.day == 11,
          ),
        );

        for (final day in weekDays) {
          final size = tester.getSize(find.byKey(dayKey(day)));
          expect(size.height, greaterThanOrEqualTo(48));
        }

        final selectedSemantics = tester.getSemantics(
          find.byKey(dayKey(weekDays[1])),
        );
        expect(selectedSemantics.flagsCollection.isSelected, Tristate.isTrue);
        expect(selectedSemantics.flagsCollection.isButton, isTrue);
        expect(selectedSemantics.label, contains('12'));

        final withTasksSemantics = tester.getSemantics(
          find.byKey(dayKey(weekDays[0])),
        );
        expect(withTasksSemantics.label, contains('com tarefas'));
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets(
      'switches selection cleanly without overflow at 320dp and reduced motion',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        DateTime selected = weekDays[0];
        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return buildHarness(
                selectedDate: selected,
                onSelectDate: (day) => setState(() => selected = day),
                hasItemsForDay: (day) => day.day.isOdd,
                disableAnimations: true,
                width: 320,
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);

        for (final day in [weekDays[1], weekDays[6], weekDays[3]]) {
          await tester.tap(find.byKey(dayKey(day)));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(selected, day);
          expect(
            tester.getCenter(find.byKey(const Key('horizonte_week_pill'))).dx,
            closeTo(tester.getCenter(find.byKey(dayKey(day))).dx, 0.5),
          );
        }

        // Verify animation duration collapses to zero when disableAnimations=true.
        final animated = tester.widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byKey(dayKey(weekDays[3])),
            matching: find.byType(AnimatedContainer),
          ),
        );
        for (final container in animated) {
          expect(container.duration, Duration.zero);
        }
      },
    );
  });
}
