import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_bottom_nav_bar.dart';
import 'package:memex/ui/horizonte/widgets/inbox_tab_screen.dart';
import 'package:memex/ui/horizonte/widgets/today_tab_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Widget wrap(
    Widget child, {
    double textScale = 1.0,
    Locale locale = const Locale('pt'),
  }) {
    return MaterialApp(
      locale: locale,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 780),
          textScaler: TextScaler.linear(textScale),
        ),
        child: child,
      ),
    );
  }

  group('TodayTabScreen', () {
    testWidgets('shows greeting, date, and dispatches shortcut callbacks', (
      tester,
    ) async {
      final calls = <String>[];
      await tester.pumpWidget(
        wrap(
          TodayTabScreen(
            now: DateTime(2026, 4, 15),
            onMenuTap: () => calls.add('menu'),
            onOpenJournal: () => calls.add('journal'),
            onOpenTasks: () => calls.add('tasks'),
            onOpenCalendar: () => calls.add('calendar'),
          ),
        ),
      );

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.navToday), findsOneWidget);
      expect(find.text(l10n.horizonteTodayGreeting), findsOneWidget);
      expect(
        find.text(
          '${l10n.todayTasksSummary(0)} ${l10n.todayEntriesSummary(0)}',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('2026'), findsOneWidget);

      final journalShortcut = find.byKey(
        const Key('horizonte_today_shortcut_journal'),
      );
      final tasksShortcut = find.byKey(
        const Key('horizonte_today_shortcut_tasks'),
      );
      final calendarShortcut = find.byKey(
        const Key('horizonte_today_shortcut_calendar'),
      );

      await tester.tap(find.byTooltip(l10n.navMenu));
      for (final shortcut in [
        tasksShortcut,
        journalShortcut,
        calendarShortcut,
      ]) {
        await tester.scrollUntilVisible(shortcut, 100);
        await tester.ensureVisible(shortcut);
        expect(tester.getSize(shortcut).height, greaterThanOrEqualTo(48));
        await tester.tap(shortcut);
      }
      await tester.pump();

      expect(calls, ['menu', 'tasks', 'journal', 'calendar']);
    });
  });

  group('InboxTabScreen', () {
    testWidgets('renders filters and switches empty state message', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const InboxTabScreen()),
      );
      expect(find.text(UserStorage.l10n.inboxEmptyAll), findsOneWidget);
      await tester.tap(find.byKey(const Key('horizonte_inbox_filter_unread')));
      await tester.pump();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.navInbox), findsOneWidget);
      expect(find.text(l10n.horizonteInboxFilterUnread), findsOneWidget);
      expect(find.text(l10n.horizonteInboxFilterPersonas), findsOneWidget);
      expect(find.text(l10n.horizonteInboxFilterPc), findsOneWidget);
      expect(find.text(l10n.horizonteInboxEmptyUnread), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('horizonte_inbox_filter_personas')),
      );
      await tester.pump();
      expect(find.text(l10n.horizonteInboxEmptyPersonas), findsOneWidget);

      await tester.tap(find.byKey(const Key('horizonte_inbox_filter_pc')));
      await tester.pump();
      expect(find.text(l10n.horizonteInboxEmptyPc), findsOneWidget);

      await tester.tap(find.byKey(const Key('horizonte_inbox_filter_unread')));
      await tester.pump();
      expect(find.text(l10n.horizonteInboxEmptyUnread), findsOneWidget);
    });

    testWidgets(
      'filters real items by category and case-insensitive query with optional trail',
      (tester) async {
        const items = [
          HorizonteInboxItem(
            id: 'u1',
            title: 'Resumo da reuniao',
            subtitle: 'Equipe de produto alinhou metas',
            category: InboxFilter.unread,
            stages: ['Gravado', 'Transcrito', 'Resumido'],
            activeStage: 1,
          ),
          HorizonteInboxItem(
            id: 'u2',
            title: 'Nota rapida',
            subtitle: 'Comprar cafe especial',
            category: InboxFilter.unread,
          ),
          HorizonteInboxItem(
            id: 'p1',
            title: 'Mentora de foco',
            subtitle: 'Revisao semanal pendente',
            category: InboxFilter.personas,
          ),
          HorizonteInboxItem(
            id: 'pc1',
            title: 'Sincronizacao do Lumen',
            subtitle: 'Arquivos do desktop prontos',
            category: InboxFilter.pc,
          ),
        ];

        await tester.pumpWidget(wrap(const InboxTabScreen(items: items)));

        // Everything first, then only the unread.
        expect(find.text('Mentora de foco'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('horizonte_inbox_filter_unread')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Resumo da reuniao'), findsOneWidget);
        expect(find.text('Nota rapida'), findsOneWidget);
        expect(find.text('Mentora de foco'), findsNothing);
        expect(find.text('Sincronizacao do Lumen'), findsNothing);
        expect(find.byType(EventTrailIndicator), findsOneWidget);

        // Filter by query (case-insensitive) matching subtitle.
        await tester.enterText(find.byType(TextField), 'CAFE');
        await tester.pumpAndSettle();
        expect(find.text('Resumo da reuniao'), findsNothing);
        expect(find.text('Nota rapida'), findsOneWidget);
        expect(find.byType(EventTrailIndicator), findsNothing);

        // Query matching title in another category falls back to empty state.
        await tester.enterText(find.byType(TextField), 'lumen');
        await tester.pumpAndSettle();
        expect(find.text('Nota rapida'), findsNothing);
        expect(
          find.text(UserStorage.l10n.horizonteInboxEmptyUnread),
          findsOneWidget,
        );

        // Switch to PC tab: same query now matches 'Sincronizacao do Lumen'.
        await tester.tap(find.byKey(const Key('horizonte_inbox_filter_pc')));
        await tester.pumpAndSettle();
        expect(find.text('Sincronizacao do Lumen'), findsOneWidget);

        // Clear query and switch to Personas tab.
        await tester.enterText(find.byType(TextField), '');
        await tester.tap(
          find.byKey(const Key('horizonte_inbox_filter_personas')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Mentora de foco'), findsOneWidget);
        expect(find.text('Sincronizacao do Lumen'), findsNothing);
      },
    );
  });

  group('HorizonteBottomNavBar', () {
    testWidgets(
      'renders 4 tabs in order, >= 48dp targets, AMOLED colors, no overflow at 320dp 200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        int? tappedIndex;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                backgroundColor: AppColors.background,
                bottomNavigationBar: HorizonteBottomNavBar(
                  currentIndex: HorizonteBottomNavBar.journalIndex,
                  onTap: (index) => tappedIndex = index,
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);

        final l10n = UserStorage.l10n;
        final todayFinder = find.byKey(const Key('horizonte_nav_today'));
        final tasksFinder = find.byKey(const Key('horizonte_nav_tasks'));
        final journalFinder = find.byKey(const Key('horizonte_nav_journal'));
        final inboxFinder = find.byKey(const Key('horizonte_nav_inbox'));

        expect(find.text(l10n.navToday), findsOneWidget);
        expect(find.text(l10n.navTasks), findsOneWidget);
        expect(find.text(l10n.navJournal), findsOneWidget);
        expect(find.text(l10n.navInbox), findsOneWidget);

        // Order check: left to right.
        expect(
          tester.getCenter(todayFinder).dx,
          lessThan(tester.getCenter(tasksFinder).dx),
        );
        expect(
          tester.getCenter(tasksFinder).dx,
          lessThan(tester.getCenter(journalFinder).dx),
        );
        expect(
          tester.getCenter(journalFinder).dx,
          lessThan(tester.getCenter(inboxFinder).dx),
        );

        // Touch target >= 48dp.
        for (final finder in [
          todayFinder,
          tasksFinder,
          journalFinder,
          inboxFinder,
        ]) {
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
        }

        // Active vs inactive label colors.
        final journalText = tester.widget<Text>(find.text(l10n.navJournal));
        final todayText = tester.widget<Text>(find.text(l10n.navToday));
        expect(journalText.style?.color, AppColors.primary);
        expect(todayText.style?.color, AppColors.textSecondary);

        await tester.tap(tasksFinder);
        await tester.pump();
        expect(tappedIndex, HorizonteBottomNavBar.tasksIndex);
      },
    );

    testWidgets('one indicator slides to the chosen tab', (tester) async {
      var index = 0;
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Scaffold(
                bottomNavigationBar:
                    HorizonteBottomNavBar(currentIndex: index, onTap: (_) {}),
              );
            },
          ),
        ),
      );
      double indicator() => tester
          .getCenter(
            find.descendant(
              of: find.byKey(const Key('horizonte_nav_indicator')),
              matching: find.byType(Container),
            ),
          )
          .dx;
      double tab(String name) =>
          tester.getCenter(find.byKey(Key('horizonte_nav_$name'))).dx;
      expect(indicator(), closeTo(tab('today'), 0.5));

      update(() => index = 3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(indicator(), greaterThan(tab('today')));
      expect(indicator(), lessThan(tab('inbox')));
      await tester.pumpAndSettle();
      expect(indicator(), closeTo(tab('inbox'), 0.5));
    });

    testWidgets('keeps the main action beside the tabs at 320dp 200%',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              bottomNavigationBar: HorizonteBottomNavBar(
                currentIndex: HorizonteBottomNavBar.todayIndex,
                onTap: (_) {},
                trailing:
                    const SizedBox(key: Key('action'), width: 72, height: 72),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final action = tester.getRect(find.byKey(const Key('action')));
      final inbox =
          tester.getRect(find.byKey(const Key('horizonte_nav_inbox')));
      expect(action.left, greaterThan(inbox.right));
      expect(action.right, lessThanOrEqualTo(320));
      expect(inbox.width, greaterThanOrEqualTo(48));
    });

    testWidgets('renders without overflow at 320dp 200% in English',
        (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              backgroundColor: AppColors.background,
              bottomNavigationBar: HorizonteBottomNavBar(
                currentIndex: HorizonteBottomNavBar.todayIndex,
                onTap: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(UserStorage.l10n.navToday), findsOneWidget);
      expect(find.text(UserStorage.l10n.navTasks), findsOneWidget);
      expect(find.text(UserStorage.l10n.navJournal), findsOneWidget);
      expect(find.text(UserStorage.l10n.navInbox), findsOneWidget);
    });
  });
}
