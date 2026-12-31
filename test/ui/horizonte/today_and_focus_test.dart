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
  });
}
