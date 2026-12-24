import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/native_action_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/calendar_slot.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/complete_todo_task.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';

/// Screens the Todo list can show. [overdue] and [completed] are kept as
/// logical projections / filters inside [all] and [today].
enum TodoListSection { all, today, upcoming, overdue, completed }

/// The tabs of the Todo screen, in display order (Etapa 2: Hoje, Próximas, Todas).
const todoTabSections = [
  TodoListSection.today,
  TodoListSection.upcoming,
  TodoListSection.all,
];

/// Sections of the [TodoListSection.today] tab, in display order.
enum TodoTodaySectionKey { overdue, timed, untimed, undated }

class TodoTodaySectionGroup {
  const TodoTodaySectionGroup({required this.key, required this.items});

  final TodoTodaySectionKey key;
  final List<TodoItem> items;
}

/// Date group of the [TodoListSection.upcoming] tab, sorted chronologically.
class TodoUpcomingDateGroup {
  const TodoUpcomingDateGroup({
    required this.dateKey,
    required this.date,
    required this.isNextWeek,
    required this.isFirstLaterGroup,
    required this.items,
  });

  final String dateKey;
  final DateTime date;
  final bool isNextWeek;
  final bool isFirstLaterGroup;
  final List<TodoItem> items;
}

/// Sections of the [TodoListSection.all] tab, in display order.
enum TodoSectionKey { overdue, today, upcoming, undated, completed }

class TodoSectionGroup {
  const TodoSectionGroup({required this.key, required this.items});

  final TodoSectionKey key;
  final List<TodoItem> items;
}

enum TodoAllStatusFilter { all, overdue, undated, completed }

enum TodoOriginFilter { all, fromSource, manual }

enum TodoTaskState { noDate, today, upcoming, overdue, completed }

class TodoViewModel extends ChangeNotifier {
  static final _logger = getLogger('TodoViewModel');

  TodoViewModel({
    required MemexRouter router,
    Future<bool> Function({
      required String title,
      required DateTime start,
      required DateTime end,
      String? description,
      bool allDay,
    })? openCalendar,
    DateTime Function()? now,
    TodoSyncService? syncService,
    Future<String?> Function()? userIdResolver,
    bool autoSyncOnLoad = true,
    ActiveAssistantService? activeAssistantService,
    ActiveAssistantNotifier? assistantNotifier,
    Future<String?> Function(ImageSource source)? pickPhoto,
  })  : _router = router,
        _now = now ?? DateTime.now,
        _openCalendar = openCalendar ?? NativeActionService.openCalendarInsert,
        _syncService = syncService ?? TodoSyncService.instance,
        _userIdResolver = userIdResolver ?? UserStorage.getUserId,
        _autoSyncOnLoad = autoSyncOnLoad,
        _activeAssistantService =
            activeAssistantService ?? ActiveAssistantService.instance,
        _assistantNotifier =
            assistantNotifier ?? ActiveAssistantNotifier.instance,
        _pickPhoto = pickPhoto ?? _systemPickPhoto {
    _completeTodoTask = CompleteTodoTask(
      router: _router,
      cancelNotice: _assistantNotifier.cancelTaskNotice,
    );
    _syncService.statusNotifier.addListener(_onSyncStatusChanged);
    TodoNotificationLaunch.mutationRevision
        .addListener(_onNotificationMutation);
  }

  final MemexRouter _router;
  MemexRouter get router => _router;
  final DateTime Function() _now;
  final Future<bool> Function({
    required String title,
    required DateTime start,
    required DateTime end,
    String? description,
    bool allDay,
  }) _openCalendar;
  final TodoSyncService _syncService;
  final Future<String?> Function() _userIdResolver;
  final bool _autoSyncOnLoad;
  final ActiveAssistantService _activeAssistantService;
  final ActiveAssistantNotifier _assistantNotifier;
  late final CompleteTodoTask _completeTodoTask;
  ActiveAssistantService get activeAssistantService => _activeAssistantService;
  final Future<String?> Function(ImageSource source) _pickPhoto;
  final Set<TodoSectionKey> _collapsedSections = {};
  final Set<TodoTodaySectionKey> _collapsedTodaySections = {};
  final Map<String, String?> _plannedDayOverrides = {};

  /// Tasks completed from a card whose exit animation is still running. Each
  /// keeps the state it had before completion, so it stays in that section
  /// until its timer ends. The value is that state.
  final Map<String, TodoTaskState> _completing = {};
  final Map<String, Timer> _exitTimers = {};

  /// Ids of tasks that appeared in the last reload after the first load. Cards
  /// of these ids animate in when built. Several rows can show one task (the
  /// all tab and its own tab), so this is read, not consumed.
  Set<String> _entering = {};
  Set<String> _knownIds = {};
  bool _baselineLoaded = false;

  List<TodoItem> _all = const [];
  TodoShortcutSettings shortcutSettings = TodoShortcutSettings.defaults;
  ActiveAssistantState activeAssistantState =
      ActiveAssistantState(settings: ActiveAssistantSettings.defaults);
  TodoListSection section = TodoListSection.today;
  TodoPriority? priorityFilter;
  DateTime? selectedDayFilter;
  TodoAllStatusFilter allStatusFilter = TodoAllStatusFilter.all;
  TodoOriginFilter originFilter = TodoOriginFilter.all;
  bool loading = false;
  String? errorMessage;
  TodoAlarmStatus alarmStatus = TodoAlarmStatus.unsupported;
  String? damagedLegacyFileName;
  TodoSyncStatus syncStatus = TodoSyncStatus(
    state: TodoSyncBadgeState.localOnly,
    paired: false,
    deviceId: '',
    pendingOutbox: 0,
  );
  bool _disposed = false;
  int _reloadSeq = 0;

  List<TaskTextConflict> get conflicts => syncStatus.conflicts;

  bool isItemSynced(TodoItem item) => syncStatus.isItemSynced(item.id);

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _exitTimers.values) {
      timer.cancel();
    }
    _exitTimers.clear();
    _syncService.statusNotifier.removeListener(_onSyncStatusChanged);
    TodoNotificationLaunch.mutationRevision.removeListener(
      _onNotificationMutation,
    );
    super.dispose();
  }

  void _onNotificationMutation() {
    if (_disposed) return;
    unawaited(load());
  }

  static DateTime localDayOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String formatDayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  DateTime get currentNow => _now();

  String? get selectedDayKey =>
      selectedDayFilter == null ? null : formatDayKey(selectedDayFilter!);

  bool get hasActiveDayFilter => selectedDayFilter != null;

  String? effectivePlannedDay(TodoItem item) =>
      _plannedDayOverrides.containsKey(item.id)
          ? _plannedDayOverrides[item.id]
          : item.plannedDay;

  bool isPlannedForDay(TodoItem item, DateTime day) =>
      effectivePlannedDay(item) == formatDayKey(day);

  bool isPlannedForToday(TodoItem item) => isPlannedForDay(item, _now());

  int get plannedTodayCount {
    final todayKey = formatDayKey(_now());
    return _all
        .where(
          (item) =>
              !_showsAsDone(item) &&
              !item.isTombstoned &&
              effectivePlannedDay(item) == todayKey,
        )
        .length;
  }

  /// Plans or unplans [item] for a local calendar [day] (02-02).
  ///
  /// Strictly separated from [TodoItem.due], [TodoItem.dueDate],
  /// [TodoItem.dueTime], and [TodoItem.alertMinutes]: planning never mutates
  /// the task's deadline or reminder.
  Future<void> planForDay(TodoItem item, DateTime? day) async {
    final nextKey = day == null ? null : formatDayKey(localDayOnly(day));
    if (effectivePlannedDay(item) == nextKey) return;
    // Shown at once; the stored value takes over after the reload.
    _plannedDayOverrides[item.id] = nextKey;
    notifyListeners();
    await _change(_router.setTodoPlannedDay(id: item.id, day: nextKey));
    if (_plannedDayOverrides[item.id] != nextKey) return;
    _plannedDayOverrides.remove(item.id);
    if (!_disposed) notifyListeners();
  }

  /// Toggles whether [item] is included in today's plan (02-02) without
  /// changing its deadline or reminder.
  Future<void> togglePlannedForToday(TodoItem item) =>
      planForDay(item, isPlannedForToday(item) ? null : _now());

  bool hasOpenItemsForDay(DateTime day) {
    final key = formatDayKey(day);
    return _all.any(
      (item) =>
          !_showsAsDone(item) &&
          !item.isTombstoned &&
          (item.dueDate == key || effectivePlannedDay(item) == key),
    );
  }

  List<TodoItem> get allItems => List.unmodifiable(_all);

  List<TodoItem> get items => itemsFor(section);

  /// Open count of all overdue tasks across priorities.
  int get overdueCount => [
        for (final item in _all)
          if (!_showsAsDone(item) &&
              placementStateFor(item) == TodoTaskState.overdue)
            item,
      ].length;

  /// True when at least one task carries a report/note origin.
  bool get hasOriginSourceItems =>
      _all.any((item) => !item.isTombstoned && item.source != null);

  bool get hasActivePriorityFilter => priorityFilter != null;

  bool get hasActiveAllFilters =>
      allStatusFilter != TodoAllStatusFilter.all ||
      priorityFilter != null ||
      originFilter != TodoOriginFilter.all ||
      selectedDayFilter != null;

  /// True while a card completed from the list is still on screen.
  bool isCompleting(TodoItem item) => _completing.containsKey(item.id);

  /// A task shows as done in the completed tab and the done look, except one
  /// still playing its completion animation, which stays where it was.
  bool _showsAsDone(TodoItem item) => item.done && !isCompleting(item);

  /// The state that decides the section of a task. A completing task keeps
  /// the state it had before it was completed.
  TodoTaskState placementStateFor(TodoItem item) =>
      _completing[item.id] ?? stateFor(item);

  /// True for a task that appeared in the last reload, after the first load.
  bool isEntering(String id) => _entering.contains(id);

  bool _matchesPriorityFilter(TodoItem item) =>
      priorityFilter == null || item.priority == priorityFilter;

  bool _matchesDayFilter(TodoItem item) {
    final key = selectedDayKey;
    if (key == null) return true;
    return effectivePlannedDay(item) == key || item.dueDate == key;
  }

  List<TodoItem> itemsFor(TodoListSection section) {
    final applyAllFilters = section == TodoListSection.all;
    final hasDayFilter = selectedDayKey != null;
    final items = [
      for (final item in _all)
        if ((section == TodoListSection.all ||
                (section == TodoListSection.completed
                    ? _showsAsDone(item)
                    : !_showsAsDone(item) &&
                        !item.isTombstoned &&
                        (hasDayFilter
                            ? (placementStateFor(item) ==
                                        TodoTaskState.overdue &&
                                    section == TodoListSection.today) ||
                                (placementStateFor(item) !=
                                        TodoTaskState.overdue &&
                                    _matchesDayFilter(item))
                            : _belongsToSection(item, section)))) &&
            (applyAllFilters
                ? _matchesAllFilters(item)
                : _matchesPriorityFilter(item)))
          item,
    ];
    return _sortForSection(
      items,
      section == TodoListSection.all ? null : section,
    );
  }

  bool _matchesAllFilters(TodoItem item) {
    if (!_matchesPriorityFilter(item)) {
      return false;
    }
    switch (originFilter) {
      case TodoOriginFilter.all:
        break;
      case TodoOriginFilter.fromSource:
        if (item.source == null) return false;
      case TodoOriginFilter.manual:
        if (item.source != null) return false;
    }
    final isOverdue =
        !_showsAsDone(item) && placementStateFor(item) == TodoTaskState.overdue;
    // Never hide overdue tasks behind the day filter.
    if (!isOverdue && !_matchesDayFilter(item)) {
      return false;
    }
    switch (allStatusFilter) {
      case TodoAllStatusFilter.all:
        return true;
      case TodoAllStatusFilter.overdue:
        return isOverdue;
      case TodoAllStatusFilter.undated:
        return !_showsAsDone(item) &&
            placementStateFor(item) == TodoTaskState.noDate;
      case TodoAllStatusFilter.completed:
        return _showsAsDone(item);
    }
  }

  /// Sections of the [TodoListSection.today] execution tab:
  /// overdue (when present), timed today, untimed today, and collapsible undated
  /// at the end. When [selectedDayFilter] is active, overdue tasks stay visible
  /// while non-overdue tasks are filtered by local [plannedDay] or [dueDate].
  List<TodoTodaySectionGroup> get todaySections {
    final overdue = <TodoItem>[];
    final timed = <TodoItem>[];
    final untimed = <TodoItem>[];
    final undated = <TodoItem>[];
    final hasDayFilter = selectedDayKey != null;
    for (final item in _all) {
      if (_showsAsDone(item) ||
          item.isTombstoned ||
          !_matchesPriorityFilter(item)) {
        continue;
      }
      final state = placementStateFor(item);
      if (state == TodoTaskState.overdue) {
        overdue.add(item);
        continue;
      }
      if (hasDayFilter) {
        if (!_matchesDayFilter(item)) continue;
        if (item.dueTime != null) {
          timed.add(item);
        } else {
          untimed.add(item);
        }
        continue;
      }
      switch (state) {
        case TodoTaskState.overdue:
          break;
        case TodoTaskState.today:
          if (item.dueTime != null) {
            timed.add(item);
          } else {
            untimed.add(item);
          }
        case TodoTaskState.noDate:
          undated.add(item);
        case TodoTaskState.upcoming:
        case TodoTaskState.completed:
          break;
      }
    }
    final groups = [
      TodoTodaySectionGroup(
        key: TodoTodaySectionKey.overdue,
        items: _sortForSection(overdue, null),
      ),
      TodoTodaySectionGroup(
        key: TodoTodaySectionKey.timed,
        items: _sortForSection(timed, null),
      ),
      TodoTodaySectionGroup(
        key: TodoTodaySectionKey.untimed,
        items: _sortForSection(untimed, null),
      ),
      TodoTodaySectionGroup(
        key: TodoTodaySectionKey.undated,
        items: _sortForSection(undated, null),
      ),
    ];
    return [
      for (final group in groups)
        if (group.items.isNotEmpty) group,
    ];
  }

  bool isTodaySectionCollapsed(TodoTodaySectionKey key) =>
      _collapsedTodaySections.contains(key);

  void toggleTodaySection(TodoTodaySectionKey key) {
    if (!_collapsedTodaySections.remove(key)) _collapsedTodaySections.add(key);
    notifyListeners();
  }

  /// Chronological date groups for the [TodoListSection.upcoming] tab, starting
  /// with the next scheduled date and marking the boundary after the next 7 days.
  /// When [selectedDayFilter] is active, groups open non-overdue tasks matching
  /// local [plannedDay] or [dueDate] under the selected day.
  List<TodoUpcomingDateGroup> get upcomingDateGroups {
    final dayKey = selectedDayKey;
    final upcomingItems = _sortForSection([
      for (final item in _all)
        if (!_showsAsDone(item) &&
            !item.isTombstoned &&
            _matchesPriorityFilter(item) &&
            (dayKey == null
                ? placementStateFor(item) == TodoTaskState.upcoming &&
                    item.dueDate != null
                : placementStateFor(item) != TodoTaskState.overdue &&
                    _matchesDayFilter(item)))
          item,
    ], null);
    if (upcomingItems.isEmpty) return const [];

    final today = TodoScheduleCalculator.dateForShortcut(
      TodoDateShortcut.today,
      now: _now(),
    );
    final nextWeekEnd = today.add(const Duration(days: 7));
    final byDate = <String, List<TodoItem>>{};
    for (final item in upcomingItems) {
      final groupKey = dayKey ?? item.dueDate!;
      byDate.putIfAbsent(groupKey, () => []).add(item);
    }

    var markedFirstLater = false;
    final groups = <TodoUpcomingDateGroup>[];
    for (final entry in byDate.entries) {
      final parsed = _parseIsoDateOnly(entry.key);
      if (parsed == null) continue;
      final isNextWeek = !parsed.isAfter(nextWeekEnd);
      var isFirstLater = false;
      if (!isNextWeek && !markedFirstLater) {
        isFirstLater = true;
        markedFirstLater = true;
      }
      groups.add(
        TodoUpcomingDateGroup(
          dateKey: entry.key,
          date: parsed,
          isNextWeek: isNextWeek,
          isFirstLaterGroup: isFirstLater,
          items: entry.value,
        ),
      );
    }
    return groups;
  }

  /// The sections of the [TodoListSection.all] tab, in order. Empty sections
  /// are left out. Respects active filters on the Todas tab.
  List<TodoSectionGroup> get allSections {
    final keys = switch (allStatusFilter) {
      TodoAllStatusFilter.all => TodoSectionKey.values,
      TodoAllStatusFilter.overdue => const [TodoSectionKey.overdue],
      TodoAllStatusFilter.undated => const [TodoSectionKey.undated],
      TodoAllStatusFilter.completed => const [TodoSectionKey.completed],
    };
    final groups = [
      for (final key in keys)
        TodoSectionGroup(key: key, items: _sectionItems(key)),
    ];
    return [
      for (final group in groups)
        if (group.items.isNotEmpty) group,
    ];
  }

  bool isSectionCollapsed(TodoSectionKey key) =>
      _collapsedSections.contains(key);

  /// Open or close a section of the all tab. Kept in memory only.
  void toggleSection(TodoSectionKey key) {
    if (!_collapsedSections.remove(key)) _collapsedSections.add(key);
    notifyListeners();
  }

  List<TodoItem> _sectionItems(TodoSectionKey key) {
    final items = [
      for (final item in _all)
        if (_inSection(item, key) && _matchesAllFilters(item)) item,
    ];
    return _sortForSection(
      items,
      key == TodoSectionKey.completed ? TodoListSection.completed : null,
    );
  }

  bool _inSection(TodoItem item, TodoSectionKey key) {
    if (key == TodoSectionKey.completed) return _showsAsDone(item);
    if (_showsAsDone(item)) return false;
    final state = placementStateFor(item);
    return switch (key) {
      TodoSectionKey.overdue => state == TodoTaskState.overdue,
      TodoSectionKey.today => state == TodoTaskState.today,
      TodoSectionKey.upcoming => state == TodoTaskState.upcoming,
      TodoSectionKey.undated => state == TodoTaskState.noDate,
      TodoSectionKey.completed => false,
    };
  }

  /// Searches across all open and completed tasks, respecting [priorityFilter].
  /// Status and origin filters from the All tab do not restrict global search.
  List<TodoItem> searchResults(String query) => _sortForSection([
        for (final item in searchTodos(_all, query))
          if (_matchesPriorityFilter(item)) item,
      ], null);

  List<TodoItem> get undatedTodayItems => [
        for (final item in itemsFor(TodoListSection.today))
          if (stateFor(item) == TodoTaskState.noDate) item,
      ];

  TodoTaskState stateFor(TodoItem item) {
    if (item.done) return TodoTaskState.completed;
    return switch (TodoScheduleCalculator.statusFor(
      dueDate: item.dueDate,
      dueTime: item.dueTime,
      now: _now(),
      timeZone: item.timeZone,
    )) {
      TodoDateStatus.noDate => TodoTaskState.noDate,
      TodoDateStatus.today => TodoTaskState.today,
      TodoDateStatus.upcoming => TodoTaskState.upcoming,
      TodoDateStatus.overdue => TodoTaskState.overdue,
    };
  }

  TodoItem? nextOccurrenceFor(TodoItem item) {
    final seriesId = item.seriesId;
    if (seriesId == null) return null;
    for (final candidate in _all) {
      if (candidate.seriesId == seriesId &&
          !candidate.done &&
          !candidate.isTombstoned) {
        return candidate;
      }
    }
    return null;
  }

  bool get hasAny => _all.isNotEmpty;

  void selectSection(TodoListSection value) {
    section = value;
    // A card not built yet must not animate later, when its tab opens.
    _entering = {};
    notifyListeners();
  }

  void setPriorityFilter(TodoPriority? value) {
    priorityFilter = value;
    notifyListeners();
  }

  /// Toggles the local calendar day filter. Tapping the active day again
  /// clears the filter and returns to the full list.
  void toggleDayFilter(DateTime day) {
    final normalized = localDayOnly(day);
    final current = selectedDayFilter;
    if (current != null &&
        current.year == normalized.year &&
        current.month == normalized.month &&
        current.day == normalized.day) {
      selectedDayFilter = null;
    } else {
      selectedDayFilter = normalized;
    }
    notifyListeners();
  }

  void selectDayFilter(DateTime? day) {
    selectedDayFilter = day == null ? null : localDayOnly(day);
    notifyListeners();
  }

  void clearDayFilter() {
    if (selectedDayFilter == null) return;
    selectedDayFilter = null;
    notifyListeners();
  }

  void clearTodayAndUpcomingFilters() {
    priorityFilter = null;
    selectedDayFilter = null;
    notifyListeners();
  }

  void setAllStatusFilter(TodoAllStatusFilter value) {
    allStatusFilter = value;
    notifyListeners();
  }

  void setOriginFilter(TodoOriginFilter value) {
    originFilter = value;
    notifyListeners();
  }

  void clearAllFilters() {
    allStatusFilter = TodoAllStatusFilter.all;
    priorityFilter = null;
    originFilter = TodoOriginFilter.all;
    selectedDayFilter = null;
    notifyListeners();
  }

  void reviewUndatedInAll() {
    allStatusFilter = TodoAllStatusFilter.undated;
    priorityFilter = null;
    originFilter = TodoOriginFilter.all;
    selectedDayFilter = null;
    selectSection(TodoListSection.all);
  }

  Future<void> load() async {
    if (_disposed) return;
    loading = true;
    errorMessage = null;
    notifyListeners();
    await _reloadLocalData();
    if (_disposed) return;
    loading = false;
    notifyListeners();
    await _loadSyncStatus(triggerAutoSync: _autoSyncOnLoad);
  }

  Future<void> syncNow({String reason = 'manual'}) async {
    if (_disposed) return;
    try {
      final userId = await _resolveUserId();
      final status = await _syncService.loadStatus(userId: userId);
      if (_disposed) return;
      _applySyncStatus(status);
      if (!status.paired || (reason != 'manual' && status.revoked)) {
        return;
      }
      await _runSyncNow(userId: userId, reason: reason);
    } catch (e, st) {
      // Keep local tasks and last known sync status if sync fails unexpectedly.
      _logger.warning('Todo sync ($reason) failed in view model', e, st);
    }
  }

  Future<void> refreshOnResume() async {
    if (_disposed) return;
    await _reloadLocalData();
    if (_disposed) return;
    await syncNow(reason: 'resume');
  }

  Future<void> resolveConflict(
    String conflictId, {
    required bool keepLocal,
  }) async {
    if (_disposed) return;
    try {
      final userId = await _resolveUserId();
      if (userId == null || userId.isEmpty) {
        return;
      }
      final status = await _syncService.resolveConflict(
        userId: userId,
        conflictId: conflictId,
        keepLocal: keepLocal,
      );
      if (_disposed) return;
      _applySyncStatus(status);
      await _reloadItems();
    } catch (e, st) {
      _logger.warning('Todo conflict resolution failed in view model', e, st);
      await _reloadItems();
    }
  }

  /// Replaces the list and records which tasks are new since the last load.
  /// The first load is the baseline, so opening the screen does not animate.
  void _setItems(List<TodoItem> value) {
    final ids = {for (final item in value) item.id};
    if (_baselineLoaded) _entering = ids.difference(_knownIds);
    _knownIds = ids;
    _baselineLoaded = true;
    _all = value;
  }

  Future<void> _reloadLocalData() async {
    (await _router.loadTodos()).when(
      onOk: _setItems,
      onError: (error, _) => errorMessage = '$error',
    );
    if (_disposed) return;
    (await _router.todoDamagedLegacyFileName()).when(
      onOk: (value) => damagedLegacyFileName = value,
      onError: (_, __) => damagedLegacyFileName = null,
    );
    if (_disposed) return;
    await refreshAlarmStatus();
    if (_disposed) return;
    await refreshShortcutSettings();
    if (_disposed) return;
    await refreshActiveAssistantState();
  }

  Future<void> _reloadItems() async {
    if (_disposed) return;
    final reqId = ++_reloadSeq;
    (await _router.loadTodos()).when(
      onOk: (value) {
        if (!_disposed && reqId == _reloadSeq) {
          _setItems(value);
        }
      },
      onError: (error, _) {
        if (!_disposed && reqId == _reloadSeq) {
          errorMessage = '$error';
        }
      },
    );
    if (_disposed || reqId != _reloadSeq) return;
    notifyListeners();
  }

  Future<void> _loadSyncStatus({required bool triggerAutoSync}) async {
    if (_disposed) return;
    try {
      final userId = await _resolveUserId();
      final status = await _syncService.loadStatus(userId: userId);
      if (_disposed) return;
      _applySyncStatus(status);
      if (triggerAutoSync && status.paired && !status.revoked) {
        unawaited(_runSyncNow(userId: userId, reason: 'screen_open'));
      }
    } catch (e, st) {
      // Keep safe localOnly fallback when platform bindings are unavailable.
      _logger.warning('Todo sync status load failed in view model', e, st);
    }
  }

  Future<void> _runSyncNow({
    required String? userId,
    required String reason,
  }) async {
    if (_disposed) return;
    try {
      final status = await _syncService.syncNow(
        userId: userId,
        reason: reason,
      );
      if (_disposed) return;
      _applySyncStatus(status);
      await _reloadItems();
    } catch (e, st) {
      // Keep local tasks and last known sync status if sync fails unexpectedly.
      _logger.warning('Todo sync ($reason) failed in view model', e, st);
    }
  }

  Future<String?> _resolveUserId() async {
    try {
      return await _userIdResolver();
    } catch (e, st) {
      _logger.warning('Todo user id resolution failed', e, st);
      return null;
    }
  }

  void _applySyncStatus(TodoSyncStatus status) {
    if (_disposed || identical(syncStatus, status)) return;
    syncStatus = status;
    notifyListeners();
  }

  void _onSyncStatusChanged() {
    if (_disposed) return;
    final next = _syncService.statusNotifier.value;
    if (next == null) return;
    final previous = syncStatus;
    syncStatus = next;
    notifyListeners();
    if (_shouldReloadItemsAfterTransition(previous, next)) {
      unawaited(_reloadItems());
    }
  }

  bool _shouldReloadItemsAfterTransition(
    TodoSyncStatus previous,
    TodoSyncStatus next,
  ) {
    if (previous.state == TodoSyncBadgeState.syncing &&
        next.state != TodoSyncBadgeState.syncing) {
      return true;
    }
    if (previous.state != TodoSyncBadgeState.synced &&
        next.state == TodoSyncBadgeState.synced) {
      return true;
    }
    if (previous.lastSyncedAt != next.lastSyncedAt) {
      return true;
    }
    if (!_sameConflicts(previous.conflicts, next.conflicts)) {
      return true;
    }
    return false;
  }

  bool _sameConflicts(List<TaskTextConflict> a, List<TaskTextConflict> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final ca = a[i];
      final cb = b[i];
      if (ca.id != cb.id ||
          ca.entityId != cb.entityId ||
          ca.field != cb.field ||
          ca.localText != cb.localText ||
          ca.remoteText != cb.remoteText ||
          ca.conflictState != cb.conflictState) {
        return false;
      }
    }
    return true;
  }

  Future<void> refreshAlarmStatus() async {
    (await _router.todoAlarmStatus()).when(
      onOk: (value) => alarmStatus = value,
      onError: (_, __) => alarmStatus = TodoAlarmStatus.unavailable,
    );
    if (_disposed) return;
    if (alarmStatus == TodoAlarmStatus.ready ||
        alarmStatus == TodoAlarmStatus.exactAlarmsDenied) {
      (await _router.synchronizeTodoAlarms()).when(
        onOk: (value) => alarmStatus = value,
        onError: (_, __) => alarmStatus = TodoAlarmStatus.unavailable,
      );
    }
    if (_disposed) return;
    notifyListeners();
  }

  Future<void> configureAlarmPermissions() async {
    (await _router.requestTodoAlarmPermissions()).when(
      onOk: (value) => alarmStatus = value,
      onError: (_, __) => alarmStatus = TodoAlarmStatus.unavailable,
    );
    if (_disposed) return;
    if (alarmStatus == TodoAlarmStatus.ready ||
        alarmStatus == TodoAlarmStatus.exactAlarmsDenied) {
      (await _router.synchronizeTodoAlarms()).when(
        onOk: (value) => alarmStatus = value,
        onError: (_, __) => alarmStatus = TodoAlarmStatus.unavailable,
      );
    }
    if (_disposed) return;
    notifyListeners();
  }

  Future<void> refreshShortcutSettings() async {
    (await _router.loadTodoShortcutSettings()).when(
      onOk: (value) => shortcutSettings = value,
      onError: (error, _) => errorMessage ??= '$error',
    );
    if (_disposed) return;
    notifyListeners();
  }

  Future<void> refreshActiveAssistantState() async {
    if (_disposed) return;
    try {
      final state = await _activeAssistantService.buildState(_all, now: _now());
      if (_disposed) return;
      activeAssistantState = state;
      notifyListeners();
      unawaited(_assistantNotifier.publish(state, now: _now()));
    } catch (e, st) {
      _logger.warning('Failed to refresh active assistant state', e, st);
    }
  }

  int get activeAssistantItemCount =>
      (activeAssistantState.briefing != null ? 1 : 0) +
      activeAssistantState.stalledNudges.length +
      activeAssistantState.personaSuggestions.length;

  Future<void> dismissDailyBriefing(DailyBriefing briefing) async {
    if (_disposed) return;
    try {
      await _activeAssistantService.dismissBriefing(briefing);
      await refreshActiveAssistantState();
    } catch (e, st) {
      _logger.warning('Failed to dismiss daily briefing in view model', e, st);
    }
  }

  Future<void> dismissPersonaSuggestion(String suggestionId) async {
    if (_disposed) return;
    try {
      await _activeAssistantService.dismissPersonaSuggestion(suggestionId);
      await refreshActiveAssistantState();
    } catch (e, st) {
      _logger.warning(
        'Failed to dismiss persona suggestion in view model',
        e,
        st,
      );
    }
  }

  Future<void> recordPersonaSuggestionAccepted(
    String suggestionOrProposalId,
  ) async {
    if (_disposed) return;
    try {
      await _activeAssistantService
          .recordPersonaSuggestionAccepted(suggestionOrProposalId);
      await refreshActiveAssistantState();
    } catch (e, st) {
      _logger.warning(
        'Failed to record persona suggestion acceptance in view model',
        e,
        st,
      );
    }
  }

  Future<void> silenceActiveAssistantFor(Duration duration) async {
    if (_disposed) return;
    try {
      await _activeAssistantService.silenceFor(duration, now: _now());
      await refreshActiveAssistantState();
    } catch (e, st) {
      _logger.warning(
          'Failed to silence active assistant in view model', e, st);
    }
  }

  Future<void> snoozeStalledTaskNudge(
    String taskId, {
    Duration duration = const Duration(days: 3),
  }) async {
    if (_disposed) return;
    try {
      await _activeAssistantService.snoozeStalledTask(
        taskId,
        duration: duration,
        now: _now(),
      );
      await refreshActiveAssistantState();
    } catch (e, st) {
      _logger.warning(
        'Failed to snooze stalled task nudge in view model',
        e,
        st,
      );
    }
  }

  Future<void> scheduleStalledTaskForToday(TodoItem item) async {
    final today = TodoScheduleCalculator.dateForShortcut(
      TodoDateShortcut.today,
      now: _now(),
      timeZone: item.timeZone,
    );
    final dateStr = '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final due = item.dueTime != null ? '$dateStr ${item.dueTime}' : dateStr;

    try {
      await _activeAssistantService.clearStalledSnooze(item.id);
    } catch (e, st) {
      _logger.warning('Failed to clear stalled snooze in view model', e, st);
    }
    await _change(_router.editTodo(
      id: item.id,
      text: item.text,
      due: due,
      dueDate: dateStr,
      dueTime: item.dueTime,
      recurrence: item.recurrence,
      priority: item.priority,
      subtasks: item.subtasks,
      alertMinutes: item.alertMinutes,
      timeZone: item.timeZone,
    ));
    await refreshActiveAssistantState();
  }

  Future<void> add({
    required String text,
    required String due,
    TodoRecurrence? recurrence,
    TodoPriority priority = TodoPriority.normal,
    List<TodoSubtask> subtasks = const [],
    int? alertMinutes,
    List<String> attachments = const [],
  }) async {
    await _change(_router.addTodo(
      text: text,
      due: due,
      recurrence: recurrence,
      priority: priority,
      subtasks: subtasks,
      alertMinutes: alertMinutes ?? shortcutSettings.defaultAlertMinutes,
      attachments: attachments,
    ));
  }

  Future<void> edit(TodoItem item,
      {required String text,
      required String due,
      TodoRecurrence? recurrence,
      bool clearRecurrence = false,
      TodoPriority? priority,
      List<TodoSubtask>? subtasks,
      int? alertMinutes,
      List<String>? attachments,
      bool onlyThisOccurrence = false}) async {
    if (onlyThisOccurrence &&
        !await _change(_router.separateTodoOccurrence(item.id))) {
      return;
    }
    await _change(_router.editTodo(
      id: item.id,
      text: text,
      due: due,
      recurrence: onlyThisOccurrence ? null : recurrence,
      clearRecurrence: onlyThisOccurrence || clearRecurrence,
      priority: priority,
      subtasks: subtasks,
      alertMinutes: alertMinutes,
      attachments: attachments,
    ));
  }

  /// Lets the user pick one photo; returns its local path, or null on cancel.
  /// Nothing is copied into the workspace until the task is saved.
  Future<String?> pickPhoto(ImageSource source) => _pickPhoto(source);

  /// Copies picked photos into the workspace; returns their `fs://` references
  /// in the same order. Throws when a photo cannot be copied.
  Future<List<String>> storePhotos(List<String> sourcePaths) async {
    if (sourcePaths.isEmpty) return const [];
    return (await _router.storeTodoPhotos(sourcePaths)).valueOrThrow;
  }

  /// Local file of a saved photo, or null when it cannot be resolved.
  Future<String?> photoPath(String reference) async {
    final result = await _router.todoAttachmentPath(reference);
    return result.isOk ? result.valueOrThrow : null;
  }

  Future<void> toggleDone(TodoItem item) async {
    if (!item.done) {
      await _applyCompleteResult(await _completeTodoTask.markDone(item));
      return;
    }
    await _change(_router.setTodoDone(id: item.id, done: false));
  }

  /// Explicitly completes [item] from the shared task detail/editor using
  /// [CompleteTodoTask] and reloads the list.
  Future<CompleteTodoResult> completeFromDetail(TodoItem item) async {
    final result = await _completeTodoTask.markDone(item);
    await _applyCompleteResult(result);
    return result;
  }

  /// Reopens a completed [item] from the shared task detail/editor.
  Future<bool> reopenFromDetail(TodoItem item) =>
      _change(_router.setTodoDone(id: item.id, done: false));

  /// Completes [item] from its card. The write happens at once; the card keeps
  /// its section for [exitDuration] so its animation can finish. A second call
  /// for the same task while it is completing does nothing.
  Future<void> completeTask(
    TodoItem item, {
    required Duration exitDuration,
  }) async {
    if (_disposed || item.done || isCompleting(item)) return;
    _completing[item.id] = stateFor(item);
    _exitTimers[item.id] = Timer(exitDuration, () {
      _exitTimers.remove(item.id);
      _completing.remove(item.id);
      if (!_disposed) notifyListeners();
    });
    await _applyCompleteResult(await _completeTodoTask.markDone(item));
  }

  /// Explicitly completes the task matching [id] using the shared completion
  /// use case (e.g. from a notification action).
  Future<CompleteTodoResult> completeTaskById(String id) async {
    final result = await _completeTodoTask.completeById(id);
    if (result.succeeded ||
        result.status == CompleteTodoStatus.alreadyCompleted) {
      await load();
    } else if (result.error != null && !_disposed) {
      errorMessage = '${result.error}';
      notifyListeners();
    }
    return result;
  }

  Future<void> _applyCompleteResult(CompleteTodoResult result) async {
    await load();
    if (_disposed) return;
    if (result.error != null) {
      errorMessage = '${result.error}';
      notifyListeners();
    }
  }

  Future<void> toggleSubtask(TodoItem item, TodoSubtask subtask) async {
    await _change(_router.editTodo(
      id: item.id,
      text: item.text,
      due: item.due,
      subtasks: [
        for (final current in item.subtasks)
          if (current.id == subtask.id)
            current.copyWith(done: !current.done)
          else
            current,
      ],
    ));
  }

  Future<bool> remove(TodoItem item) {
    return _change(_router.removeTodo(item.id));
  }

  Future<bool> restore(TodoItem item) {
    return _change(_router.restoreTodo(item.id));
  }

  /// Opens the calendar app's new-event screen with this item. The user
  /// saves it there; nothing is written from here.
  Future<bool> addToCalendar(TodoItem item) async {
    final slot = calendarSlotFor(item.due);
    if (slot == null) return false;
    return _openCalendar(
      title: item.text,
      start: slot.start,
      end: slot.end,
      description: item.source?.excerpt,
      allDay: slot.allDay,
    );
  }

  Future<bool> _change<T>(Future<Result<T>> action) async {
    var succeeded = false;
    Object? actionError;
    (await action).when(
      onOk: (_) => succeeded = true,
      onError: (error, _) => actionError = error,
    );
    await load();
    if (_disposed) return succeeded;
    if (actionError != null) {
      errorMessage = '$actionError';
      notifyListeners();
    }
    return succeeded;
  }

  bool _belongsToSection(TodoItem item, TodoListSection section) {
    final state = placementStateFor(item);
    return switch (section) {
      TodoListSection.all => true,
      TodoListSection.today => state == TodoTaskState.today ||
          state == TodoTaskState.overdue ||
          state == TodoTaskState.noDate,
      TodoListSection.upcoming => state == TodoTaskState.upcoming,
      TodoListSection.overdue => state == TodoTaskState.overdue,
      TodoListSection.completed => false,
    };
  }

  List<TodoItem> _sortForSection(
    List<TodoItem> items,
    TodoListSection? section,
  ) {
    final sorted = [...items];
    sorted.sort((a, b) {
      final aDone = _showsAsDone(a);
      final bDone = _showsAsDone(b);
      if (aDone != bDone) return aDone ? 1 : -1;
      if (section == TodoListSection.completed) {
        final aDate = DateTime.tryParse(a.doneAt ?? '');
        final bDate = DateTime.tryParse(b.doneAt ?? '');
        if (aDate != null && bDate != null) return bDate.compareTo(aDate);
      }
      final dateOrder =
          (a.dueDate ?? '9999-99-99').compareTo(b.dueDate ?? '9999-99-99');
      if (dateOrder != 0) return dateOrder;
      final timeOrder = (a.dueTime ?? '99:99').compareTo(b.dueTime ?? '99:99');
      if (timeOrder != 0) return timeOrder;
      return a.createdAt.compareTo(b.createdAt);
    });
    return sorted;
  }
}

DateTime? _parseIsoDateOnly(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  return date.year == year && date.month == month && date.day == day
      ? date
      : null;
}

/// Camera or gallery through the system picker, downscaled like the capture flow.
Future<String?> _systemPickPhoto(ImageSource source) async =>
    (await ImagePicker().pickImage(source: source, imageQuality: 85))?.path;
