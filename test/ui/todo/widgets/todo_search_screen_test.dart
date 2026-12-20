// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/session_report.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_filter_widgets.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/ui/todo/widgets/todo_search_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRouter implements MemexRouter {
  _FakeRouter(List<TodoItem> items) : _stored = [...items];

  final List<TodoItem> _stored;

  @override
  Future<Result<List<TodoItem>>> loadTodos({
    bool includeDeleted = false,
  }) async =>
      Ok([
        for (final item in _stored)
          if (includeDeleted || !item.isTombstoned) item,
      ]);

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(TodoShortcutSettings.defaults);

  @override
  Future<Result<TodoAlarmStatus>> todoAlarmStatus() async =>
      const Ok(TodoAlarmStatus.ready);

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<TodoAlarmStatus>> synchronizeTodoAlarms() async =>
      const Ok(TodoAlarmStatus.ready);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTodoSyncService extends TodoSyncService {
  final TodoSyncStatus _status = TodoSyncStatus(
    state: TodoSyncBadgeState.localOnly,
    paired: false,
    deviceId: '',
    pendingOutbox: 0,
  );

  @override
  Future<TodoSyncStatus> loadStatus({
    String? userId,
    FileSystemService? files,
  }) async {
    statusNotifier.value = _status;
    return _status;
  }
}

TodoItem _item(
  String id,
  String text, {
  TodoPriority priority = TodoPriority.normal,
  bool done = false,
  int minute = 0,
}) =>
    TodoItem(
      id: id,
      text: text,
      due: reportDueUnknown,
      done: done,
      priority: priority,
      createdAt: DateTime(2026, 11, 6, 0, minute).toIso8601String(),
      doneAt: done ? '2026-11-13T15:00:00.000Z' : null,
    );

void main() {
  setUp(() async {
    AppFlavor.init('global');
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  Future<TodoViewModel> pumpSearch(
    WidgetTester tester,
    List<TodoItem> items, {
    double textScale = 1.0,
    Size? surfaceSize,
  }) async {
    if (surfaceSize != null) {
      await tester.binding.setSurfaceSize(surfaceSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }

    final viewModel = TodoViewModel(
      router: _FakeRouter(items),
      syncService: _FakeTodoSyncService(),
      userIdResolver: () async => null,
      autoSyncOnLoad: false,
      now: () => DateTime(2026, 11, 13, 10),
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: TodoSearchScreen(
          viewModel: viewModel,
          onEdit: (_) async {},
          onDelete: (_) async {},
          onCalendar: (_) async {},
          onOpenSource: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    return viewModel;
  }

  testWidgets(
    'selecting a priority filter with an empty query renders matching tasks immediately',
    (tester) async {
      final l10n = UserStorage.l10n;
      await pumpSearch(tester, [
        _item('high-1', 'Review quarterly budget', priority: TodoPriority.high),
        _item(
          'high-done',
          'Send client proposal',
          priority: TodoPriority.high,
          done: true,
          minute: 1,
        ),
        _item('normal-1', 'Buy coffee beans', minute: 2),
      ]);

      expect(find.text(l10n.todoSearchStart), findsOneWidget);
      expect(find.byKey(const ValueKey('todo_search_results')), findsNothing);

      // Select High priority with an empty query.
      await tester
          .tap(find.byKey(const ValueKey('todo_search_priority_filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.todoPriorityHigh).last);
      await tester.pumpAndSettle();

      expect(find.text(l10n.todoSearchStart), findsNothing);
      expect(find.byKey(const ValueKey('todo_search_results')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('todo_search_active_filter_bar')),
        findsOneWidget,
      );
      expect(find.text(l10n.todoSearchResultsCount(2)), findsOneWidget);
      expect(find.text('Review quarterly budget'), findsOneWidget);
      expect(find.text('Send client proposal'), findsOneWidget);
      expect(find.text('Buy coffee beans'), findsNothing);

      // Clearing the priority filter with an empty query returns to prompt.
      await tester.tap(
        find.byKey(const ValueKey('todo_search_clear_priority_filter')),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.todoSearchStart), findsOneWidget);
      expect(find.byKey(const ValueKey('todo_search_results')), findsNothing);
    },
  );

  testWidgets(
    'priority filter button exposes non-color active indicator, dynamic tooltip, checkmarks, and selected semantics',
    (tester) async {
      final l10n = UserStorage.l10n;
      await pumpSearch(tester, [
        _item('urgent-1', 'Fix production outage',
            priority: TodoPriority.urgent),
      ]);

      final buttonFinder =
          find.byKey(const ValueKey('todo_search_priority_filter'));
      PopupMenuButton<String> popupButton() =>
          tester.widget<PopupMenuButton<String>>(
            find.descendant(
              of: buttonFinder,
              matching: find.byType(PopupMenuButton<String>),
            ),
          );
      Badge filterBadge() => tester.widget<Badge>(
            find.descendant(of: buttonFinder, matching: find.byType(Badge)),
          );

      // Unfiltered state: default tooltip, hidden badge, outline list icon.
      expect(popupButton().tooltip, l10n.todoPriorityFilterTitle);
      expect(filterBadge().isLabelVisible, isFalse);
      expect(
        find.descendant(
          of: buttonFinder,
          matching: find.byIcon(Icons.filter_list),
        ),
        findsOneWidget,
      );

      // Open menu: "All priorities" is selected with a checkmark and Semantics.
      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      PopupMenuItem<String> menuItemFor(String value) =>
          tester.widget<PopupMenuItem<String>>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is PopupMenuItem<String> && widget.value == value,
            ),
          );

      expect(
        (menuItemFor('all').child! as Semantics).properties.selected,
        isTrue,
      );
      for (final priority in TodoPriority.values) {
        expect(
          (menuItemFor(priority.name).child! as Semantics).properties.selected,
          isFalse,
        );
      }
      expect(
        find.descendant(
          of: find.byWidget(menuItemFor('all')),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );

      // Select Urgent priority.
      await tester
          .tap(find.text(todoPriorityLabel(l10n, TodoPriority.urgent)).last);
      await tester.pumpAndSettle();

      final expectedSummary =
          todoPriorityFilterSummary(l10n, TodoPriority.urgent);
      expect(
        popupButton().tooltip,
        '${l10n.todoPriorityFilterTitle} ($expectedSummary)',
      );
      expect(filterBadge().isLabelVisible, isTrue);
      expect(
        find.descendant(
          of: buttonFinder,
          matching: find.byIcon(Icons.filter_alt),
        ),
        findsOneWidget,
      );

      // Re-open menu: Urgent is selected with checkmark and Semantics(selected: true).
      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      expect(
        (menuItemFor('all').child! as Semantics).properties.selected,
        isFalse,
      );
      expect(
        (menuItemFor(TodoPriority.urgent.name).child! as Semantics)
            .properties
            .selected,
        isTrue,
      );
      expect(
        find.descendant(
          of: find.byWidget(menuItemFor(TodoPriority.urgent.name)),
          matching: find.byIcon(Icons.check),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byWidget(menuItemFor('all')),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'search TextField uses AppColors.surface fill and AppColors.controlBorder outline border',
    (tester) async {
      await pumpSearch(tester, [
        _item('t1', 'Check contrast'),
      ]);

      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('todo_search')),
      );
      final decoration = field.decoration!;
      expect(decoration.filled, isTrue);
      expect(decoration.fillColor, AppColors.surface);
      expect(decoration.border, isA<OutlineInputBorder>());
      expect(
        (decoration.border! as OutlineInputBorder).borderSide.color,
        AppColors.controlBorder,
      );
      expect(decoration.enabledBorder, isA<OutlineInputBorder>());
      expect(
        (decoration.enabledBorder! as OutlineInputBorder).borderSide.color,
        AppColors.controlBorder,
      );
      expect(decoration.focusedBorder, isA<OutlineInputBorder>());
      expect(
        (decoration.focusedBorder! as OutlineInputBorder).borderSide.color,
        AppColors.primary,
      );
    },
  );

  testWidgets(
    'empty search results show clear-query action button that resets the search',
    (tester) async {
      final l10n = UserStorage.l10n;
      await pumpSearch(tester, [
        _item('t1', 'Prepare slides'),
      ]);

      await tester.enterText(
        find.byKey(const ValueKey('todo_search')),
        'nonexistent',
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.todoNoResults), findsOneWidget);
      final clearQueryButton =
          find.byKey(const ValueKey('todo_search_empty_clear_query'));
      expect(clearQueryButton, findsOneWidget);

      await tester.tap(clearQueryButton);
      await tester.pumpAndSettle();

      expect(find.text(l10n.todoSearchStart), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('todo_search')),
      );
      expect(field.controller?.text, isEmpty);
    },
  );

  testWidgets(
    'result count uses Semantics(liveRegion: true) and ListView dismisses keyboard on drag',
    (tester) async {
      final l10n = UserStorage.l10n;
      await pumpSearch(tester, [
        _item('t1', 'Draft release notes', priority: TodoPriority.high),
      ]);

      await tester.enterText(
        find.byKey(const ValueKey('todo_search')),
        'release',
      );
      await tester.pumpAndSettle();

      final countTextFinder = find.text(l10n.todoSearchResultsCount(1));
      expect(countTextFinder, findsOneWidget);
      final liveRegionFinder = find.ancestor(
        of: countTextFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      );
      expect(liveRegionFinder, findsOneWidget);

      final listView = tester.widget<ListView>(
        find.byKey(const ValueKey('todo_search_results')),
      );
      expect(
        listView.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    },
  );

  testWidgets(
    'empty states remain scrollable without overflow at 200% font scale in a short viewport',
    (tester) async {
      final l10n = UserStorage.l10n;
      await pumpSearch(
        tester,
        [_item('t1', 'Review notes', priority: TodoPriority.normal)],
        textScale: 2.0,
        surfaceSize: const Size(360, 480),
      );

      // Initial empty state is inside a SingleChildScrollView and has no overflow.
      expect(
        find.ancestor(
          of: find.text(l10n.todoSearchStart),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Zero-result query empty state is scrollable without overflow.
      await tester.enterText(
        find.byKey(const ValueKey('todo_search')),
        'zzzzz',
      );
      await tester.pumpAndSettle();
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('todo_search_empty')),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('todo_search_empty_clear_query')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Priority-filtered zero-result empty state with empty query is scrollable without overflow.
      await tester.enterText(find.byKey(const ValueKey('todo_search')), '');
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('todo_search_priority_filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.todoPriorityUrgent).last);
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('todo_search_empty')),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('todo_search_empty_clear_filter')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
