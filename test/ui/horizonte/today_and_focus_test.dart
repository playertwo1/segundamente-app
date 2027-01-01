import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/view_models/focus_viewmodel.dart';
import 'package:memex/ui/horizonte/widgets/focus_screen.dart';
import 'package:memex/ui/horizonte/widgets/today_tab_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  group('Hoje', () {
    Future<void> pump(WidgetTester tester, {double textScale = 1}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: TodayTabScreen(
              now: DateTime(2026, 5, 12, 9),
              onOpenJournal: () {},
              onOpenTasks: () {},
              onOpenCalendar: () {},
              onOpenChat: () {},
              entriesToday: 2,
              tasks: const [
                TodayTask(title: 'Enviar a ata', meta: '11/05'),
                TodayTask(title: 'Comprar café', meta: '17:30', hour: 17.5),
                TodayTask(title: 'Reservar a sala', meta: '14:00', hour: 14),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('says the day in one sentence', (tester) async {
      await pump(tester);
      expect(
        find.text('Faltam 3 tarefas hoje. 2 registros guardados.'),
        findsOneWidget,
      );
      expect(find.text('Enviar a ata'), findsOneWidget);
    });

    testWidgets('dragging the sun shows what comes after that hour',
        (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      // 18 hours fit the width: a third of it is about 6 hours.
      await tester.drag(
        find.byKey(const Key('horizonte_last_light_banner')),
        const Offset(150, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Comprar café'), findsOneWidget);
      expect(find.text('Enviar a ata'), findsNothing);

      await tester.tap(find.text(l10n.todayBackToNow));
      await tester.pumpAndSettle();
      expect(find.text('Enviar a ata'), findsOneWidget);
      expect(find.text(l10n.todayBackToNow), findsNothing);
    });

    testWidgets('says when nothing comes after the hour', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('horizonte_last_light_banner')));
      await tester.pump();
      tester
          .widget<Slider>(find.byKey(const Key('horizonte_last_light_slider')))
          .onChanged!(22);
      await tester.pumpAndSettle();
      expect(find.text(UserStorage.l10n.todayNothingAfter), findsOneWidget);
      expect(
          find.byKey(const Key('horizonte_today_focus_toggle')), findsNothing);
    });

    testWidgets('fits large text and has labeled 48dp targets', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, textScale: 2);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  group('Foco', () {
    late DateTime now;
    late FocusViewModel viewModel;
    var completed = 0;

    Future<void> pump(WidgetTester tester) async {
      completed = 0;
      now = DateTime(2026, 5, 12, 9);
      viewModel = FocusViewModel(now: () => now);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: FocusScreen(
              title: 'Revisar a pauta',
              viewModel: viewModel,
              onComplete: () async => completed++,
            ),
          ),
        ),
      );
    }

    Future<void> wait(WidgetTester tester, Duration time) async {
      now = now.add(time);
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('counts by the clock, pauses and resumes', (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      expect(find.text('25:00'), findsOneWidget);
      // The app may have been in the background for most of this.
      await wait(tester, const Duration(minutes: 10));
      expect(find.text('15:00'), findsOneWidget);

      await tester.tap(find.text(l10n.focusPause));
      await wait(tester, const Duration(minutes: 5));
      expect(find.text('15:00'), findsOneWidget);
      await tester.tap(find.text(l10n.focusResume));
      await wait(tester, const Duration(minutes: 1));
      expect(find.text('14:00'), findsOneWidget);
      viewModel.dispose();
    });

    testWidgets('says when the time is over and can go on', (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      await wait(tester, const Duration(hours: 1));
      expect(find.text(l10n.focusOver), findsOneWidget);
      expect(viewModel.isRunning, isFalse);
      expect(completed, 0);

      await tester.tap(find.text(l10n.focusMore));
      await tester.pump();
      expect(find.text('05:00'), findsOneWidget);
      viewModel.dispose();
    });

    testWidgets('completes the task only when asked, and leaves',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                FocusScreen.route(
                  title: 'Revisar a pauta',
                  onComplete: () async => completed++,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      completed = 0;
      final l10n = UserStorage.l10n;
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(l10n.focusExit));
      await tester.pumpAndSettle();
      expect(completed, 0);

      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(l10n.focusDone));
      await tester.pumpAndSettle();
      expect(completed, 1);
      expect(find.byType(FocusScreen), findsNothing);
    });

    testWidgets('switches duration presets and restarts countdown',
        (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;

      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('focus_preset_25')))
            .selected,
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('focus_preset_15')));
      await tester.pump();
      expect(find.text('15:00'), findsOneWidget);
      expect(viewModel.isRunning, isTrue);
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const ValueKey('focus_preset_15')))
            .selected,
        isTrue,
      );

      await tester.tap(find.text(l10n.focusPause));
      await tester.pump();
      expect(viewModel.isRunning, isFalse);

      await tester.tap(find.byKey(const ValueKey('focus_preset_45')));
      await tester.pump();
      expect(find.text('45:00'), findsOneWidget);
      expect(viewModel.isRunning, isTrue);

      await wait(tester, const Duration(minutes: 2));
      expect(find.text('43:00'), findsOneWidget);
      viewModel.dispose();
    });

    testWidgets('adjusts remaining time +/-5 min during active and paused runs',
        (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;

      await tester.tap(find.byKey(const ValueKey('focus_adjust_plus_5')));
      await tester.pump();
      expect(find.text('30:00'), findsOneWidget);
      expect(viewModel.isRunning, isTrue);

      await tester.tap(find.byKey(const ValueKey('focus_adjust_minus_5')));
      await tester.pump();
      expect(find.text('25:00'), findsOneWidget);
      expect(viewModel.isRunning, isTrue);

      await tester.tap(find.text(l10n.focusPause));
      await tester.pump();
      expect(viewModel.isRunning, isFalse);

      await tester.tap(find.byKey(const ValueKey('focus_adjust_minus_5')));
      await tester.pump();
      expect(find.text('20:00'), findsOneWidget);
      expect(viewModel.isRunning, isFalse);

      await tester.tap(find.byKey(const ValueKey('focus_adjust_plus_5')));
      await tester.pump();
      expect(find.text('25:00'), findsOneWidget);
      expect(viewModel.isRunning, isFalse);
      viewModel.dispose();
    });

    testWidgets('disables -5 min at or below 5 minutes remaining',
        (tester) async {
      await pump(tester);
      final minusFinder = find.byKey(const ValueKey('focus_adjust_minus_5'));

      expect(tester.widget<OutlinedButton>(minusFinder).onPressed, isNotNull);

      await wait(tester, const Duration(minutes: 20));
      expect(find.text('05:00'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(minusFinder).onPressed, isNull);

      await wait(tester, const Duration(minutes: 10));
      expect(viewModel.isOver, isTrue);
      expect(tester.widget<OutlinedButton>(minusFinder).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('focus_adjust_plus_5')));
      await tester.pump();
      expect(find.text('05:00'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(minusFinder).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('focus_adjust_plus_5')));
      await tester.pump();
      expect(find.text('10:00'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(minusFinder).onPressed, isNotNull);
      viewModel.dispose();
    });

    testWidgets('fits large text and has labeled 48dp targets', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final handle = tester.ensureSemantics();
      now = DateTime(2026, 5, 12, 9);
      viewModel = FocusViewModel(now: () => now);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(2),
            ),
            child: FocusScreen(
              title: 'Revisar a pauta',
              viewModel: viewModel,
              onComplete: () async => completed++,
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
      viewModel.dispose();
    });
  });

  group('FocusViewModel', () {
    test('setDuration resets total and remaining and restarts clock', () {
      var now = DateTime(2026, 5, 12, 9);
      final vm = FocusViewModel(now: () => now);

      now = now.add(const Duration(minutes: 10));
      vm.pause();
      expect(vm.isRunning, isFalse);
      expect(vm.remaining, const Duration(minutes: 15));

      vm.setDuration(const Duration(minutes: 45));
      expect(vm.isRunning, isTrue);
      expect(vm.total, const Duration(minutes: 45));
      expect(vm.remaining, const Duration(minutes: 45));

      // Non-positive durations are ignored.
      vm.setDuration(Duration.zero);
      vm.setDuration(const Duration(minutes: -5));
      expect(vm.total, const Duration(minutes: 45));

      vm.dispose();
    });

    test('adjust updates total on extend and clamps negative deltas to floor',
        () {
      var now = DateTime(2026, 5, 12, 9);
      final vm = FocusViewModel(
        length: const Duration(minutes: 15),
        now: () => now,
      );

      vm.adjust(const Duration(minutes: 5));
      expect(vm.remaining, const Duration(minutes: 20));
      expect(vm.total, const Duration(minutes: 20));
      expect(vm.isRunning, isTrue);

      now = now.add(const Duration(minutes: 17));
      expect(vm.remaining, const Duration(minutes: 3));

      // Subtracting 5 minutes with 3 minutes left clamps to 1 minute.
      vm.adjust(const Duration(minutes: -5));
      expect(vm.remaining, FocusViewModel.minRemaining);
      expect(vm.isOver, isFalse);
      expect(vm.isRunning, isTrue);

      // Subtracting when already below 1 minute does not increase time or end.
      now = now.add(const Duration(seconds: 30));
      expect(vm.remaining, const Duration(seconds: 30));
      vm.adjust(const Duration(minutes: -5));
      expect(vm.remaining, const Duration(seconds: 30));
      expect(vm.isOver, isFalse);

      // Subtracting when expired is a no-op.
      now = now.add(const Duration(minutes: 2));
      vm.pause();
      expect(vm.isOver, isTrue);
      vm.adjust(const Duration(minutes: -5));
      expect(vm.remaining, Duration.zero);
      expect(vm.isOver, isTrue);

      vm.dispose();
    });
  });
}
