import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/use_cases/persona_weekly_metrics_aggregator.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/active_assistant_focus.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/widgets/session_report_screen.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_week_strip.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/active_assistant_sheet.dart';
import 'package:memex/ui/todo/widgets/reminder_diagnosis_page.dart';
import 'package:memex/ui/todo/widgets/todo_add_button.dart';
import 'package:memex/ui/todo/widgets/todo_editor_page.dart';
import 'package:memex/ui/todo/widgets/todo_filter_widgets.dart';
import 'package:memex/ui/todo/widgets/todo_horizonte_copy.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/ui/todo/widgets/todo_quick_capture_sheet.dart';
import 'package:memex/ui/todo/widgets/todo_search_screen.dart';
import 'package:memex/ui/todo/widgets/todo_task_row.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

export 'package:memex/ui/todo/widgets/todo_editor_page.dart'
    show TodoDraft, showTodoEditorDialog;
export 'package:memex/ui/todo/widgets/todo_task_row.dart'
    show todoCompleteExit, todoReducedExit;

enum _TodoOverflowAction { reminderDiagnosis, syncNow }

class TodoScreen extends StatefulWidget {
  const TodoScreen({
    super.key,
    required this.viewModel,
    this.showAddButton = true,
    this.onMenuTap,
    this.initialTaskId,
    this.onOrbitTap,
    this.isOrbitActive = false,
    this.alarmService,
    this.metricsService,
  });

  final TodoViewModel viewModel;

  /// False where the button beside the bottom bar already adds a task.
  final bool showAddButton;

  /// Opens the menu, when this is one of the main tabs.
  final VoidCallback? onMenuTap;
  final String? initialTaskId;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;
  final TodoAlarmService? alarmService;
  final PersonaMetricsService? metricsService;

  @override
  State<TodoScreen> createState() => TodoScreenState();
}

class TodoScreenState extends State<TodoScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  TodoAlarmService get _alarmService =>
      widget.alarmService ?? TodoAlarmService.instance;
  PersonaMetricsService get _metricsService =>
      widget.metricsService ?? PersonaMetricsService.instance;
  AppLifecycleState? _lastLifecycleState;
  late final TabController _tabController;
  var _tasksReady = false;
  var _hasLoadedOnce = false;
  var _handlingLaunch = false;
  var _isAssistantSheetOpen = false;
  var _handledInitialTaskId = false;
  String? _activeEditorTaskId;

  List<DateTime> _currentWeekDays(DateTime anchor) {
    final local = TodoViewModel.localDayOnly(anchor);
    final startOffset = local.weekday - DateTime.monday;
    return [
      for (var i = 0; i < 7; i++)
        DateTime(local.year, local.month, local.day - startOffset + i),
    ];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(
      length: todoTabSections.length,
      vsync: this,
      initialIndex: _tabIndexOf(widget.viewModel.section),
    )..addListener(_onTabChanged);
    widget.viewModel.addListener(_syncTabControllerFromViewModel);
    ActiveAssistantLaunch.pending.addListener(_onNotificationLaunch);
    TodoNotificationLaunch.pendingScreenTarget.addListener(
      _onNotificationLaunch,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await widget.viewModel.load();
      if (!mounted) return;
      _tasksReady = true;
      _hasLoadedOnce = true;
      await _handleInitialTaskIdIfNeeded();
      if (!mounted) return;
      await _handlePendingNotificationLaunch(reloadFirst: false);
    });
  }

  @override
  void didUpdateWidget(covariant TodoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_syncTabControllerFromViewModel);
      widget.viewModel.addListener(_syncTabControllerFromViewModel);
      _syncTabControllerFromViewModel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.viewModel.load();
      });
    }
  }

  @override
  void dispose() {
    ActiveAssistantLaunch.pending.removeListener(_onNotificationLaunch);
    TodoNotificationLaunch.pendingScreenTarget.removeListener(
      _onNotificationLaunch,
    );
    widget.viewModel.removeListener(_syncTabControllerFromViewModel);
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onNotificationLaunch() {
    unawaited(_handlePendingNotificationLaunch(reloadFirst: _hasLoadedOnce));
  }

  TodoNotificationIntent? _takePendingLaunchIntent() {
    final direct = TodoNotificationLaunch.takeScreenTarget();
    if (direct != null) return direct;
    final legacyPayload = ActiveAssistantLaunch.take();
    if (legacyPayload == null) return null;
    return parseTodoNotificationIntent(payload: legacyPayload);
  }

  Future<void> _handleInitialTaskIdIfNeeded() async {
    final targetId = widget.initialTaskId?.trim();
    if (_handledInitialTaskId || targetId == null || targetId.isEmpty) return;
    _handledInitialTaskId = true;
    TodoItem? match;
    for (final item in widget.viewModel.allItems) {
      if (item.id == targetId && !item.isTombstoned) {
        match = item;
        break;
      }
    }
    if (match == null) {
      _showNotificationInfo(UserStorage.l10n.todoNotificationUnavailable);
      return;
    }
    if (match.done) {
      widget.viewModel.selectSection(TodoListSection.all);
    }
    if (_activeEditorTaskId == match.id) return;
    await _addOrEdit(match);
  }

  Future<void> _handlePendingNotificationLaunch({
    required bool reloadFirst,
  }) async {
    if (!_tasksReady || !mounted || _handlingLaunch) return;
    final intent = _takePendingLaunchIntent();
    if (intent == null) return;

    _handlingLaunch = true;
    try {
      if (reloadFirst) {
        await widget.viewModel.load();
        if (!mounted) return;
      }
      _hasLoadedOnce = true;

      switch (intent.kind) {
        case TodoNotificationActionKind.openAssistant:
          final focus = resolveActiveAssistantFocus(
            payload: intent.rawPayload,
            items: widget.viewModel.allItems,
            state: widget.viewModel.activeAssistantState,
          );
          if (focus.missing) {
            _showNotificationInfo(
              UserStorage.l10n.activeAssistantMissingItem,
            );
          }
          unawaited(_openAssistantSheet(focus: focus));
        case TodoNotificationActionKind.openTask:
        case TodoNotificationActionKind.editTask:
          final requestedTaskId = intent.taskId ?? '';
          final resolution = resolveTodoNotificationTask(
            taskId: requestedTaskId,
            items: widget.viewModel.allItems,
            loadError: widget.viewModel.errorMessage,
          );
          final outcome =
              PersonaWeeklyMetricsAggregator.verifyReminderTargetOpen(
            requestedTaskId: requestedTaskId,
            resolution: resolution,
            openedTaskId: resolution.item?.id,
          );
          final scheduledAt = intent.source == TodoNotificationSource.alarm &&
                  requestedTaskId.isNotEmpty
              ? await _alarmService.recordNotificationTapped(
                  taskId: requestedTaskId,
                )
              : null;
          unawaited(
            _metricsService.recordReminderTargetOpen(
              requestedTaskId: requestedTaskId,
              openedTaskId: resolution.item?.id,
              outcome: outcome,
              scheduledAt: scheduledAt,
            ),
          );
          if (!mounted) return;
          switch (resolution.status) {
            case TodoNotificationTaskStatus.loadFailed:
              return;
            case TodoNotificationTaskStatus.missing:
              _showNotificationInfo(
                UserStorage.l10n.todoNotificationUnavailable,
              );
            case TodoNotificationTaskStatus.alreadyCompleted:
              _showNotificationInfo(
                UserStorage.l10n.todoNotificationAlreadyCompleted,
              );
            case TodoNotificationTaskStatus.open:
              final item = resolution.item!;
              if (_activeEditorTaskId == item.id) return;
              if (_isAssistantSheetOpen && mounted) {
                Navigator.of(context).pop();
              }
              unawaited(_addOrEdit(item));
          }
        case TodoNotificationActionKind.completeTask:
        case TodoNotificationActionKind.snoozeAlarm:
          return;
      }
    } finally {
      _handlingLaunch = false;
      if (mounted &&
          (TodoNotificationLaunch.pendingScreenTarget.value != null ||
              ActiveAssistantLaunch.pending.value != null)) {
        _onNotificationLaunch();
      }
    }
  }

  Future<void> _openAssistantSheet({ActiveAssistantFocus? focus}) async {
    if (_isAssistantSheetOpen && mounted) {
      Navigator.of(context).pop();
    }
    _isAssistantSheetOpen = true;
    try {
      await showActiveAssistantSheet(
        context: context,
        viewModel: widget.viewModel,
        focus: focus,
        onOpenTask: _openTaskFromAssistant,
      );
    } finally {
      _isAssistantSheetOpen = false;
    }
  }

  void _showNotificationInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ToastHelper.showInfo(context, message);
  }

  Future<void> _openTaskFromAssistant(TodoItem task) async {
    if (!mounted) return;
    if (_isAssistantSheetOpen) {
      Navigator.of(context).pop();
    }
    final resolution = resolveTodoNotificationTask(
      taskId: task.id,
      items: widget.viewModel.allItems,
      loadError: widget.viewModel.errorMessage,
    );
    switch (resolution.status) {
      case TodoNotificationTaskStatus.open:
        if (_activeEditorTaskId == resolution.item!.id) return;
        await _addOrEdit(resolution.item!);
      case TodoNotificationTaskStatus.alreadyCompleted:
        ToastHelper.showInfo(
          context,
          UserStorage.l10n.todoNotificationAlreadyCompleted,
        );
      case TodoNotificationTaskStatus.missing:
        ToastHelper.showInfo(
          context,
          UserStorage.l10n.todoNotificationUnavailable,
        );
      case TodoNotificationTaskStatus.loadFailed:
        return;
    }
  }

  /// Maps logical sections (including legacy overdue/completed) onto the
  /// three Etapa 2 tabs: Hoje (0), Próximas (1), Todas (2).
  int _tabIndexOf(TodoListSection section) {
    final index = todoTabSections.indexOf(section);
    if (index >= 0) return index;
    return todoTabSections.indexOf(TodoListSection.all);
  }

  void _onTabChanged() {
    final target = todoTabSections[_tabController.index];
    if (widget.viewModel.section != target) {
      widget.viewModel.selectSection(target);
    }
  }

  void _syncTabControllerFromViewModel() {
    if (!mounted) return;
    final targetIndex = _tabIndexOf(widget.viewModel.section);
    if (_tabController.index != targetIndex) {
      _tabController.animateTo(targetIndex);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _lastLifecycleState != null &&
        _lastLifecycleState != AppLifecycleState.resumed) {
      unawaited(widget.viewModel.refreshOnResume());
    }
    _lastLifecycleState = state;
  }

  /// Opens the capture of a new task.
  Future<void> addTask() => _addOrEdit();

  Future<void> openTask(TodoItem item) => _addOrEdit(item);

  Future<void> _addOrEdit([TodoItem? item, TodoDraft? initialDraft]) async {
    if (item == null && initialDraft == null) {
      final quick = await showTodoQuickCaptureSheet(
        context: context,
        now: () => widget.viewModel.currentNow,
      );
      if (quick == null || !mounted) return;
      switch (quick) {
        case TodoQuickCaptureSaved():
          await widget.viewModel.add(
            text: quick.text,
            due: quick.due,
            priority: quick.priority,
          );
          return;
        case TodoQuickCaptureMoreOptions():
          await widget.viewModel.refreshShortcutSettings();
          if (!mounted) return;
          return _addOrEdit(
            null,
            (
              text: quick.text,
              due: quick.due,
              recurrence: null,
              priority: quick.priority,
              subtasks: const [],
              alertMinutes:
                  widget.viewModel.shortcutSettings.defaultAlertMinutes,
              attachments: const [],
              onlyThisOccurrence: false,
            ),
          );
      }
    }

    _activeEditorTaskId = item?.id;
    try {
      await widget.viewModel.refreshShortcutSettings();
      if (!mounted) return;
      final saved = await showTodoEditorDialog(
        context: context,
        item: item,
        initialDraft: initialDraft,
        settings: widget.viewModel.shortcutSettings,
        photos: widget.viewModel,
      );
      if (saved == null) return;
      if (item == null) {
        await widget.viewModel.add(
          text: saved.text,
          due: saved.due,
          recurrence: saved.recurrence,
          priority: saved.priority,
          subtasks: saved.subtasks,
          alertMinutes: saved.alertMinutes,
          attachments: saved.attachments,
        );
      } else {
        await widget.viewModel.edit(
          item,
          text: saved.text,
          due: saved.due,
          recurrence: saved.recurrence,
          clearRecurrence: saved.recurrence == null,
          onlyThisOccurrence: saved.onlyThisOccurrence,
          priority: saved.priority,
          subtasks: saved.subtasks,
          alertMinutes: saved.alertMinutes,
          attachments: saved.attachments,
        );
      }
    } finally {
      _activeEditorTaskId = null;
    }
  }

  Future<void> _remove(TodoItem item) async {
    if (!await widget.viewModel.remove(item) || !mounted) return;
    final l10n = UserStorage.l10n;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.todoDeleted),
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: l10n.todoUndo,
          onPressed: () => widget.viewModel.restore(item),
        ),
      ));
  }

  Future<void> _calendar(TodoItem item) async {
    final opened = await widget.viewModel.addToCalendar(item);
    if (!opened && mounted) {
      ToastHelper.showError(context, UserStorage.l10n.addToCalendarFailed);
    }
  }

  void _openSource(TodoItem item) {
    Navigator.of(context).push(
      SessionReportScreen.route(
        router: widget.viewModel.router,
        sessionId: item.source!.sessionId,
      ),
    );
  }

  Future<void> _openSearch() => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TodoSearchScreen(
            viewModel: widget.viewModel,
            onEdit: _addOrEdit,
            onDelete: _remove,
            onCalendar: _calendar,
            onOpenSource: _openSource,
          ),
        ),
      );

  void _openReminderDiagnosis() => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ReminderDiagnosisPage(
            items: widget.viewModel.allItems,
            syncKnown: true,
            syncFailed:
                widget.viewModel.syncStatus.state == TodoSyncBadgeState.error,
            isSynced: (id) => widget.viewModel.syncStatus.isItemSynced(id),
          ),
        ),
      );

  Future<void> _taskAction(TodoItem item, TodoTaskAction action) async {
    switch (action) {
      case TodoTaskAction.edit:
        await _addOrEdit(item);
      case TodoTaskAction.planToday:
        await widget.viewModel.togglePlannedForToday(item);
      case TodoTaskAction.delete:
        await _remove(item);
      case TodoTaskAction.calendar:
        await _calendar(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      appBar: AppBar(
        backgroundColor: HorizonteTokens.bg,
        surfaceTintColor: Colors.transparent,
        leading: widget.onMenuTap == null
            ? null
            : IconButton(
                key: const ValueKey('todo_menu'),
                tooltip: l10n.navMenu,
                onPressed: widget.onMenuTap,
                icon: const Icon(
                  Icons.menu_rounded,
                  color: HorizonteTokens.ivory,
                ),
              ),
        titleSpacing: widget.onMenuTap == null ? null : 4,
        title: Semantics(
          container: true,
          header: true,
          // Shrinks beside the actions before it is cut.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              l10n.todoTitle,
              style: HorizonteTokens.displayStyle(fontSize: 34),
            ),
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(kTextTabBarHeight),
          child: ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) {
              final overdueCount = widget.viewModel.overdueCount;
              final hasPriorityFilter =
                  widget.viewModel.hasActivePriorityFilter;
              return TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: HorizonteTokens.copper,
                labelColor: HorizonteTokens.ivory,
                unselectedLabelColor: HorizonteTokens.muted,
                dividerColor: HorizonteTokens.divider,
                tabs: [
                  for (final section in todoTabSections)
                    if (section == TodoListSection.today && overdueCount > 0)
                      Semantics(
                        container: true,
                        label: hasPriorityFilter
                            ? l10n.todoTodayTabOverdueTotalSemantics(
                                overdueCount,
                              )
                            : l10n.todoTodayTabOverdueSemantics(overdueCount),
                        excludeSemantics: true,
                        child: Tab(text: _tabLabel(l10n, section)),
                      )
                    else
                      Tab(text: _tabLabel(l10n, section)),
                ],
              );
            },
          ),
        ),
        actions: [
          if (widget.onOrbitTap != null)
            Semantics(
              container: true,
              label: widget.isOrbitActive
                  ? l10n.horizonteOrbitSyncInProgress
                  : 'Horizonte',
              button: true,
              excludeSemantics: true,
              child: InkWell(
                key: const Key('todo_horizonte_orbit_button'),
                onTap: widget.onOrbitTap,
                borderRadius: BorderRadius.circular(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: Center(
                    child: HorizonteOrbitMark(
                      isActive: widget.isOrbitActive,
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            key: const ValueKey('todo_open_search'),
            tooltip: l10n.todoSearchHint,
            icon: const Icon(Icons.search),
            onPressed: _openSearch,
          ),
          ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) => TodoPriorityFilterButton(
              key: const ValueKey('todo_priority_filter'),
              l10n: l10n,
              selected: widget.viewModel.priorityFilter,
              onSelected: widget.viewModel.setPriorityFilter,
            ),
          ),
          ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) {
              final status = widget.viewModel.syncStatus;
              return PopupMenuButton<_TodoOverflowAction>(
                key: const ValueKey('todo_more_menu'),
                tooltip: l10n.todoMoreMenuTooltip,
                icon: const Icon(Icons.more_vert),
                onSelected: (action) {
                  switch (action) {
                    case _TodoOverflowAction.reminderDiagnosis:
                      _openReminderDiagnosis();
                    case _TodoOverflowAction.syncNow:
                      unawaited(widget.viewModel.syncNow());
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: const ValueKey('todo_menu_reminder_diagnosis'),
                    value: _TodoOverflowAction.reminderDiagnosis,
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_outlined, size: 20),
                        const SizedBox(width: 12),
                        Flexible(child: Text(l10n.reminderDiagnosisTitle)),
                      ],
                    ),
                  ),
                  if (status.paired && !status.revoked)
                    PopupMenuItem(
                      key: const ValueKey('todo_menu_sync_now'),
                      value: _TodoOverflowAction.syncNow,
                      child: Row(
                        children: [
                          const Icon(Icons.sync, size: 20),
                          const SizedBox(width: 12),
                          Flexible(child: Text(l10n.todoSyncNowButton)),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) {
              final viewModel = widget.viewModel;
              if (viewModel.loading && !viewModel.hasAny) {
                return const Center(child: CircularProgressIndicator());
              }
              if (viewModel.errorMessage != null && !viewModel.hasAny) {
                return _loadError(l10n, viewModel);
              }
              final systemBanners = <Widget>[
                if (viewModel.damagedLegacyFileName case final fileName?)
                  ListTile(
                    key: const ValueKey('todo_legacy_damaged_banner'),
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text(l10n.todoLegacyFileDamaged(fileName)),
                  ),
                if (viewModel.errorMessage != null)
                  MaterialBanner(
                    key: const ValueKey('todo_error'),
                    content: Text(l10n.todoLoadFailed),
                    actions: [
                      TextButton(
                        onPressed: viewModel.load,
                        child: Text(l10n.todoRetry),
                      ),
                    ],
                  ),
                ..._systemAlertsWidgets(l10n, viewModel, context),
                if (viewModel.conflicts.isNotEmpty)
                  _conflictsBanner(l10n, viewModel, context),
              ];
              final selectedWeekDay = viewModel.selectedDayFilter ??
                  TodoViewModel.localDayOnly(viewModel.currentNow);
              final weekStrip = HorizonteWeekStrip(
                key: const ValueKey('todo_horizonte_week_strip'),
                days: _currentWeekDays(selectedWeekDay),
                selectedDate: selectedWeekDay,
                hasItemsForDay: viewModel.hasOpenItemsForDay,
                onSelectDate: viewModel.toggleDayFilter,
              );
              return Column(
                children: [
                  if (systemBanners.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            weekStrip,
                            ...systemBanners,
                          ],
                        ),
                      ),
                    )
                  else
                    weekStrip,
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        for (final section in todoTabSections)
                          _sectionBody(viewModel, l10n, section),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          if (widget.showAddButton)
            Positioned(
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 20,
              child: _addButton(l10n),
            ),
        ],
      ),
    );
  }

  /// The round + button, floating over the list's bottom right corner.
  Widget _addButton(AppLocalizations l10n) => Semantics(
        button: true,
        label: l10n.todoAdd,
        child: TodoAddButton(
          key: const ValueKey('todo_add'),
          onTap: () => _addOrEdit(),
        ),
      );

  String _tabLabel(AppLocalizations l10n, TodoListSection section) =>
      switch (section) {
        TodoListSection.all => l10n.todoTabAll,
        TodoListSection.today => l10n.todoTabToday,
        TodoListSection.upcoming => l10n.todoTabUpcoming,
        TodoListSection.overdue => l10n.todoTabOverdue,
        TodoListSection.completed => l10n.todoTabCompleted,
      };

  String _sectionTitle(AppLocalizations l10n, TodoSectionKey key) =>
      switch (key) {
        TodoSectionKey.overdue => l10n.todoTabOverdue,
        TodoSectionKey.today => l10n.todoTabToday,
        TodoSectionKey.upcoming => l10n.todoTabUpcoming,
        TodoSectionKey.undated => l10n.todoUndatedSection,
        TodoSectionKey.completed => l10n.todoTabCompleted,
      };

  String _todaySectionTitle(AppLocalizations l10n, TodoTodaySectionKey key) =>
      switch (key) {
        TodoTodaySectionKey.overdue => l10n.todoTabOverdue,
        TodoTodaySectionKey.timed => l10n.todoTodayTimedSection,
        TodoTodaySectionKey.untimed => l10n.todoTodayUntimedSection,
        TodoTodaySectionKey.undated => l10n.todoUndatedSection,
      };

  Widget _activeAssistantSummaryBar(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    BuildContext context,
  ) =>
      Material(
        color: AppColors.surface,
        child: InkWell(
          key: const ValueKey('todo_active_assistant_bar'),
          onTap: () => _openAssistantSheet(),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.divider),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.assistant_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.activeAssistantSummaryBanner(
                      viewModel.activeAssistantItemCount,
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      );

  /// Separates serious sync failures from recoverable alerts; when multiple
  /// recoverable alerts (alarm permissions + offline/pending sync) exist at the
  /// same time, groups them into a single compact surface.
  List<Widget> _systemAlertsWidgets(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    BuildContext context,
  ) {
    final alarmRow = _alarmPermissionRow(l10n, viewModel, context);
    final showSync = shouldShowTodoSyncStatus(viewModel.syncStatus);
    final syncState = viewModel.syncStatus.state;
    final syncIsSerious = showSync &&
        (syncState == TodoSyncBadgeState.error ||
            syncState == TodoSyncBadgeState.revoked);
    final syncRow = showSync ? _syncStatusBar(l10n, viewModel, context) : null;

    if (syncIsSerious) {
      return [
        if (alarmRow != null)
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            ),
            child: alarmRow,
          ),
        syncRow!,
      ];
    }

    if (alarmRow != null && syncRow != null) {
      return [
        Container(
          key: const ValueKey('todo_system_alerts_group'),
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              alarmRow,
              const Divider(height: 1, thickness: 1, color: AppColors.divider),
              syncRow,
            ],
          ),
        ),
      ];
    }

    return [
      if (alarmRow != null)
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: alarmRow,
        ),
      if (syncRow != null) syncRow,
    ];
  }

  Widget? _alarmPermissionRow(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    BuildContext context,
  ) {
    if (viewModel.alarmStatus == TodoAlarmStatus.ready ||
        viewModel.alarmStatus == TodoAlarmStatus.unsupported) {
      return null;
    }
    final message = switch (viewModel.alarmStatus) {
      TodoAlarmStatus.notificationsDenied => l10n.todoAlarmNotificationsDenied,
      TodoAlarmStatus.exactAlarmsDenied => l10n.todoAlarmExactDenied,
      TodoAlarmStatus.bothPermissionsDenied => l10n.todoAlarmBothDenied,
      TodoAlarmStatus.unavailable => l10n.todoAlarmUnavailable,
      TodoAlarmStatus.ready || TodoAlarmStatus.unsupported => null,
    };
    if (message == null) return null;
    return SizedBox(
      width: double.infinity,
      child: Padding(
        key: const ValueKey('todo_alarm_permission_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.notifications_off_outlined,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                  ),
                ),
              ],
            ),
            TextButton(
              key: const ValueKey('todo_alarm_configure'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: viewModel.configureAlarmPermissions,
              child: Text(l10n.todoAlarmConfigure),
            ),
          ],
        ),
      ),
    );
  }

  Widget _syncStatusBar(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    BuildContext context,
  ) {
    final status = viewModel.syncStatus;
    final isSyncing = status.state == TodoSyncBadgeState.syncing;
    final label = switch (status.state) {
      TodoSyncBadgeState.synced => l10n.todoSyncSynced,
      TodoSyncBadgeState.syncing => l10n.todoSyncSyncing,
      TodoSyncBadgeState.revoked => l10n.todoSyncRevoked,
      TodoSyncBadgeState.error => l10n.todoSyncError,
      TodoSyncBadgeState.offline => l10n.todoSyncOffline,
      TodoSyncBadgeState.waitingPc => () {
          final pending = status.pendingOutbox + (status.pendingPc ?? 0);
          return pending > 0
              ? l10n.todoSyncPendingChanges(pending)
              : l10n.todoSyncSavedOnDevice;
        }(),
      TodoSyncBadgeState.savedOnDevice ||
      TodoSyncBadgeState.localOnly =>
        status.pendingOutbox > 0
            ? l10n.todoSyncPendingChanges(status.pendingOutbox)
            : l10n.todoSyncSavedOnDevice,
    };
    final formattedTime = _formatLastSyncTime(context, status.lastSyncedAt);
    final lastSyncLabel =
        formattedTime != null && status.paired && !status.revoked
            ? l10n.todoSyncLastSuccess(formattedTime)
            : null;
    final iconColor = switch (status.state) {
      TodoSyncBadgeState.synced => AppColors.success,
      TodoSyncBadgeState.revoked => AppColors.danger,
      TodoSyncBadgeState.error => AppColors.warning,
      TodoSyncBadgeState.syncing => AppColors.primary,
      TodoSyncBadgeState.waitingPc ||
      TodoSyncBadgeState.savedOnDevice ||
      TodoSyncBadgeState.offline ||
      TodoSyncBadgeState.localOnly =>
        AppColors.textSecondary,
    };
    final iconData = switch (status.state) {
      TodoSyncBadgeState.synced => Icons.cloud_done_outlined,
      TodoSyncBadgeState.revoked => Icons.link_off,
      TodoSyncBadgeState.error => Icons.sync_problem_outlined,
      TodoSyncBadgeState.offline => Icons.cloud_off_outlined,
      TodoSyncBadgeState.syncing => Icons.sync,
      TodoSyncBadgeState.waitingPc ||
      TodoSyncBadgeState.savedOnDevice ||
      TodoSyncBadgeState.localOnly =>
        Icons.smartphone_outlined,
    };

    return Container(
      key: const ValueKey('todo_sync_status_bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSyncing)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(iconData, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    if (lastSyncLabel != null)
                      Text(
                        lastSyncLabel,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (status.paired && !status.revoked)
            TextButton(
              key: const ValueKey('todo_sync_now_button'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: isSyncing ? null : () => viewModel.syncNow(),
              child: Text(l10n.todoSyncNowButton),
            ),
        ],
      ),
    );
  }

  Widget _conflictsBanner(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    BuildContext context,
  ) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.45;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final conflict in viewModel.conflicts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _conflictCard(l10n, viewModel, conflict, context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _conflictCard(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    TaskTextConflict conflict,
    BuildContext context,
  ) =>
      Container(
        key: ValueKey('todo_conflict_card_${conflict.id}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.warning),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.todoConflictBannerTitle,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.todoConflictBannerSubtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _conflictOptionBox(
              label: l10n.todoConflictLocalLabel,
              value: conflict.localText,
              context: context,
            ),
            const SizedBox(height: 6),
            _conflictOptionBox(
              label: l10n.todoConflictRemoteLabel,
              value: conflict.remoteText,
              context: context,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  key: ValueKey('todo_conflict_keep_local_${conflict.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.divider),
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () => viewModel.resolveConflict(
                    conflict.id,
                    keepLocal: true,
                  ),
                  child: Text(l10n.todoConflictKeepLocal),
                ),
                FilledButton(
                  key: ValueKey('todo_conflict_use_remote_${conflict.id}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: () => viewModel.resolveConflict(
                    conflict.id,
                    keepLocal: false,
                  ),
                  child: Text(l10n.todoConflictUseRemote),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _conflictOptionBox({
    required String label,
    required String value,
    required BuildContext context,
  }) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textPrimary,
                  ),
            ),
          ],
        ),
      );

  String? _formatLastSyncTime(BuildContext context, String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(iso.trim());
    if (parsed == null) return null;
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.Hm(locale).format(parsed.toLocal());
  }

  Widget _loadError(AppLocalizations l10n, TodoViewModel viewModel) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.todoLoadFailed, key: const ValueKey('todo_error')),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('todo_retry'),
                onPressed: viewModel.load,
                child: Text(l10n.todoRetry),
              ),
            ],
          ),
        ),
      );

  Widget _sectionBody(
    TodoViewModel viewModel,
    AppLocalizations l10n,
    TodoListSection section,
  ) =>
      switch (section) {
        TodoListSection.today => _todayBody(viewModel, l10n),
        TodoListSection.upcoming => _upcomingBody(viewModel, l10n),
        TodoListSection.all ||
        TodoListSection.overdue ||
        TodoListSection.completed =>
          _allBody(viewModel, l10n),
      };

  /// Tab 1 — Hoje (execution view: Overdue, Timed, Untimed, collapsible Undated).
  Widget _todayBody(TodoViewModel viewModel, AppLocalizations l10n) {
    final groups = viewModel.todaySections;
    final priority = viewModel.priorityFilter;
    final isFiltered = priority != null || viewModel.hasActiveDayFilter;
    final filterSummary =
        isFiltered ? _todayUpcomingFilterSummary(l10n, viewModel) : null;
    final assistantBar = viewModel.activeAssistantItemCount > 0
        ? _activeAssistantSummaryBar(l10n, viewModel, context)
        : null;
    final plannedTodayCount = viewModel.plannedTodayCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plannedTodayCount > 0)
          Container(
            key: const ValueKey('todo_planned_today_summary'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: HorizonteTokens.surface,
              border: Border(
                bottom: BorderSide(color: HorizonteTokens.divider),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.wb_sunny_outlined,
                  size: 16,
                  color: HorizonteTokens.copper,
                ),
                const SizedBox(width: 8),
                Text(
                  TodoHorizonteCopy.plannedCountLabel(
                    context,
                    plannedTodayCount,
                  ),
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        if (filterSummary != null)
          _activeFilterBar(
            l10n,
            priority: priority,
            summary: filterSummary,
            onClear: viewModel.clearTodayAndUpcomingFilters,
          ),
        if (assistantBar != null) assistantBar,
        Expanded(
          child: groups.isEmpty
              ? _emptyBody(
                  viewModel,
                  l10n,
                  l10n.todoEmptyToday,
                  showAdd: true,
                  isFiltered: isFiltered,
                  filterSummary: filterSummary,
                  onClearFilter: viewModel.clearTodayAndUpcomingFilters,
                )
              : ListView(
                  key: const PageStorageKey('todo_scroll_today'),
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    KeyedSubtree(
                      key: const ValueKey('todo_section_today'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, group) in groups.indexed)
                            Column(
                              key: ValueKey(
                                'todo_today_section_${group.key.name}',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(
                                    top: index == 0 ? 0 : 12,
                                  ),
                                  child: _todaySectionHeader(
                                    viewModel,
                                    l10n,
                                    group,
                                  ),
                                ),
                                if (!viewModel.isTodaySectionCollapsed(
                                  group.key,
                                ))
                                  for (final item in group.items)
                                    _taskRow(item, l10n, viewModel),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _todaySectionHeader(
    TodoViewModel viewModel,
    AppLocalizations l10n,
    TodoTodaySectionGroup group,
  ) {
    final collapsed = viewModel.isTodaySectionCollapsed(group.key);
    final title = _todaySectionTitle(l10n, group.key);
    final count = group.items.length;
    final isOverdue = group.key == TodoTodaySectionKey.overdue;
    final isUndated = group.key == TodoTodaySectionKey.undated;
    final textTheme = Theme.of(context).textTheme;

    final headerTap = Semantics(
      container: true,
      button: true,
      expanded: !collapsed,
      label: isOverdue
          ? l10n.todoOverdueTabSemantics(count)
          : l10n.todoSectionHeaderWithCount(title, count),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('todo_today_toggle_${group.key.name}'),
        onTap: () => viewModel.toggleTodaySection(group.key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text.rich(
                    TextSpan(
                      text: title,
                      style: textTheme.labelLarge?.copyWith(
                        color: isOverdue
                            ? AppColors.primary
                            : AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      children: [
                        TextSpan(
                          text: l10n.todoSectionCountSuffix(count),
                          style: textTheme.labelLarge?.copyWith(
                            color: isOverdue
                                ? AppColors.primary
                                : AppColors.textTertiary,
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    key: isUndated
                        ? const ValueKey('todo_undated_header')
                        : null,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: collapsed ? -0.25 : 0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.expand_more,
                    size: 20,
                    color:
                        isOverdue ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!isUndated) return headerTap;

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          headerTap,
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              key: const ValueKey('todo_review_undated_button'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: viewModel.reviewUndatedInAll,
              child: Text(l10n.todoTodayReviewUndated),
            ),
          ),
        ],
      ),
    );
  }

  /// Tab 2 — Próximas (chronological date groups, starting from next date).
  Widget _upcomingBody(TodoViewModel viewModel, AppLocalizations l10n) {
    final groups = viewModel.upcomingDateGroups;
    final priority = viewModel.priorityFilter;
    final isFiltered = priority != null || viewModel.hasActiveDayFilter;
    final filterSummary =
        isFiltered ? _todayUpcomingFilterSummary(l10n, viewModel) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (filterSummary != null)
          _activeFilterBar(
            l10n,
            priority: priority,
            summary: filterSummary,
            onClear: viewModel.clearTodayAndUpcomingFilters,
          ),
        Expanded(
          child: groups.isEmpty
              ? _upcomingEmpty(
                  viewModel,
                  l10n,
                  isFiltered: isFiltered,
                  filterSummary: filterSummary,
                )
              : _upcomingList(viewModel, l10n, groups),
        ),
      ],
    );
  }

  Widget _upcomingEmpty(
    TodoViewModel viewModel,
    AppLocalizations l10n, {
    required bool isFiltered,
    String? filterSummary,
  }) {
    if (isFiltered) {
      return _emptyBody(
        viewModel,
        l10n,
        l10n.todoEmptyUpcoming,
        showAdd: false,
        isFiltered: true,
        filterSummary: filterSummary,
        onClearFilter: viewModel.clearTodayAndUpcomingFilters,
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.todoEmptyUpcoming,
              key: const ValueKey('todo_empty'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              key: const ValueKey('todo_upcoming_go_today'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
              ),
              onPressed: () => viewModel.selectSection(TodoListSection.today),
              icon: const Icon(Icons.today_outlined),
              label: Text(l10n.todoUpcomingGoToday),
            ),
          ],
        ),
      ),
    );
  }

  Widget _upcomingList(
    TodoViewModel viewModel,
    AppLocalizations l10n,
    List<TodoUpcomingDateGroup> groups,
  ) {
    final today = TodoScheduleCalculator.dateForShortcut(
      TodoDateShortcut.today,
      now: viewModel.currentNow,
    );
    final tomorrow = today.add(const Duration(days: 1));
    final hasNextWeek = groups.any((g) => g.isNextWeek);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      key: const PageStorageKey('todo_scroll_upcoming'),
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        KeyedSubtree(
          key: const ValueKey('todo_section_upcoming'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Text(
                      hasNextWeek
                          ? l10n.todoUpcomingNextWeek
                          : l10n.todoUpcomingLaterSection,
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    TextButton.icon(
                      key: const ValueKey('todo_upcoming_go_today'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: () =>
                          viewModel.selectSection(TodoListSection.today),
                      icon: const Icon(Icons.today_outlined, size: 18),
                      label: Text(l10n.todoUpcomingGoToday),
                    ),
                  ],
                ),
              ),
              for (final group in groups) ...[
                if (group.isFirstLaterGroup)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasNextWeek)
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.divider,
                          ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.todoUpcomingLaterSection,
                          key: const ValueKey('todo_upcoming_later_header'),
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  key: ValueKey('todo_upcoming_date_${group.dateKey}'),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          _upcomingDateHeaderLabel(
                            group.date,
                            today: today,
                            tomorrow: tomorrow,
                            l10n: l10n,
                          ),
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        l10n.todoSectionCountSuffix(group.items.length),
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.textTertiary,
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                for (final item in group.items) _taskRow(item, l10n, viewModel),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _upcomingDateHeaderLabel(
    DateTime date, {
    required DateTime today,
    required DateTime tomorrow,
    required AppLocalizations l10n,
  }) {
    final locale = Localizations.localeOf(context).toString();
    final shortDate = date.year == today.year
        ? DateFormat.MMMEd(locale).format(date)
        : DateFormat.yMMMEd(locale).format(date);
    if (date == tomorrow) {
      return l10n.todoUpcomingTomorrowHeader(
        l10n.todoShortcutTomorrow,
        shortDate,
      );
    }
    return shortDate;
  }

  Widget _emptyBody(
    TodoViewModel viewModel,
    AppLocalizations l10n,
    String message, {
    required bool showAdd,
    required bool isFiltered,
    String? filterSummary,
    VoidCallback? onClearFilter,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isFiltered
                  ? (filterSummary != null && filterSummary.isNotEmpty
                      ? l10n.todoFilterEmptyDetail(filterSummary)
                      : l10n.todoFilterEmpty)
                  : message,
              key: const ValueKey('todo_empty'),
              textAlign: TextAlign.center,
            ),
            if (isFiltered) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                key: const ValueKey('todo_empty_clear_filter'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: onClearFilter ?? viewModel.clearAllFilters,
                icon: const Icon(Icons.filter_list_off),
                label: Text(l10n.todoFilterClear),
              ),
            ] else if (showAdd && !viewModel.hasAny) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: _addOrEdit,
                icon: const Icon(Icons.add),
                label: Text(l10n.todoAdd),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Tab 3 — Todas (full locate & filter view: status, origin + collapsible sections).
  Widget _allBody(TodoViewModel viewModel, AppLocalizations l10n) {
    final groups = viewModel.allSections;
    final hasFilters = viewModel.hasActiveAllFilters;
    final filterSummary = _activeFilterSummary(l10n, viewModel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _allFilterRow(l10n, viewModel),
        if (hasFilters)
          _activeFilterBar(
            l10n,
            priority: viewModel.priorityFilter,
            summary: filterSummary,
            onClear: viewModel.clearAllFilters,
          ),
        Expanded(
          child: groups.isEmpty
              ? _emptyBody(
                  viewModel,
                  l10n,
                  l10n.todoEmptyAll,
                  showAdd: true,
                  isFiltered: hasFilters,
                  filterSummary: filterSummary,
                  onClearFilter: viewModel.clearAllFilters,
                )
              : ListView(
                  key: const PageStorageKey('todo_scroll_all'),
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    KeyedSubtree(
                      key: const ValueKey('todo_section_all'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, group) in groups.indexed)
                            Column(
                              key: ValueKey(
                                'todo_all_section_${group.key.name}',
                              ),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(
                                    top: index == 0 ? 0 : 12,
                                  ),
                                  child: _sectionHeader(viewModel, l10n, group),
                                ),
                                if (!viewModel.isSectionCollapsed(group.key))
                                  for (final item in group.items)
                                    _taskRow(item, l10n, viewModel),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _allFilterRow(AppLocalizations l10n, TodoViewModel viewModel) {
    return Container(
      key: const ValueKey('todo_all_filter_row'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _statusChip(
            l10n,
            viewModel,
            TodoAllStatusFilter.all,
            l10n.todoTabAll,
          ),
          _statusChip(
            l10n,
            viewModel,
            TodoAllStatusFilter.overdue,
            l10n.todoTabOverdue,
          ),
          _statusChip(
            l10n,
            viewModel,
            TodoAllStatusFilter.undated,
            l10n.todoUndatedSection,
          ),
          _statusChip(
            l10n,
            viewModel,
            TodoAllStatusFilter.completed,
            l10n.todoTabCompleted,
          ),
          if (viewModel.hasOriginSourceItems)
            _originFilterChip(l10n, viewModel),
        ],
      ),
    );
  }

  Widget _statusChip(
    AppLocalizations l10n,
    TodoViewModel viewModel,
    TodoAllStatusFilter filter,
    String label,
  ) {
    final selected = viewModel.allStatusFilter == filter;
    return ChoiceChip(
      key: ValueKey('todo_filter_status_${filter.name}'),
      label: Text(label),
      selected: selected,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (_) => viewModel.setAllStatusFilter(
        selected && filter != TodoAllStatusFilter.all
            ? TodoAllStatusFilter.all
            : filter,
      ),
    );
  }

  Widget _originFilterChip(AppLocalizations l10n, TodoViewModel viewModel) {
    final selected = viewModel.originFilter;
    final label = switch (selected) {
      TodoOriginFilter.all => l10n.todoFilterOriginLabel,
      TodoOriginFilter.fromSource =>
        '${l10n.todoFilterOriginLabel}: ${l10n.todoFilterOriginSource}',
      TodoOriginFilter.manual =>
        '${l10n.todoFilterOriginLabel}: ${l10n.todoFilterOriginManual}',
    };
    return PopupMenuButton<TodoOriginFilter>(
      key: const ValueKey('todo_origin_filter'),
      tooltip: l10n.todoFilterOriginLabel,
      onSelected: viewModel.setOriginFilter,
      itemBuilder: (_) => [
        PopupMenuItem(
          value: TodoOriginFilter.all,
          child: Text(l10n.todoFilterOriginAll),
        ),
        PopupMenuItem(
          value: TodoOriginFilter.fromSource,
          child: Text(l10n.todoFilterOriginSource),
        ),
        PopupMenuItem(
          value: TodoOriginFilter.manual,
          child: Text(l10n.todoFilterOriginManual),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Chip(
            label: Text(label),
            side: BorderSide(
              color: selected != TodoOriginFilter.all
                  ? AppColors.primary
                  : AppColors.divider,
            ),
            backgroundColor: selected != TodoOriginFilter.all
                ? AppColors.tagActiveBg
                : AppColors.surface,
            labelStyle: TextStyle(
              color: selected != TodoOriginFilter.all
                  ? AppColors.primary
                  : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  String _formatSelectedDayLabel(DateTime day, DateTime now) {
    final locale = Localizations.localeOf(context).toString();
    return day.year == now.year
        ? DateFormat.MMMEd(locale).format(day)
        : DateFormat.yMMMEd(locale).format(day);
  }

  String _todayUpcomingFilterSummary(
    AppLocalizations l10n,
    TodoViewModel viewModel,
  ) {
    final parts = <String>[
      if (viewModel.selectedDayFilter case final day?)
        _formatSelectedDayLabel(day, viewModel.currentNow),
      if (viewModel.priorityFilter case final priority?)
        todoPriorityFilterSummary(l10n, priority),
    ];
    return parts.join(l10n.todoInlineSeparator);
  }

  String _activeFilterSummary(
    AppLocalizations l10n,
    TodoViewModel viewModel,
  ) {
    final parts = <String>[];
    if (viewModel.selectedDayFilter case final day?) {
      parts.add(_formatSelectedDayLabel(day, viewModel.currentNow));
    }
    switch (viewModel.allStatusFilter) {
      case TodoAllStatusFilter.all:
        break;
      case TodoAllStatusFilter.overdue:
        parts.add(l10n.todoTabOverdue);
      case TodoAllStatusFilter.undated:
        parts.add(l10n.todoUndatedSection);
      case TodoAllStatusFilter.completed:
        parts.add(l10n.todoTabCompleted);
    }
    if (viewModel.priorityFilter case final priority?) {
      parts.add(todoPriorityFilterSummary(l10n, priority));
    }
    switch (viewModel.originFilter) {
      case TodoOriginFilter.all:
        break;
      case TodoOriginFilter.fromSource:
        parts.add(
          '${l10n.todoFilterOriginLabel}: ${l10n.todoFilterOriginSource}',
        );
      case TodoOriginFilter.manual:
        parts.add(
          '${l10n.todoFilterOriginLabel}: ${l10n.todoFilterOriginManual}',
        );
    }
    return parts.join(l10n.todoInlineSeparator);
  }

  Widget _activeFilterBar(
    AppLocalizations l10n, {
    required TodoPriority? priority,
    required String summary,
    required VoidCallback onClear,
  }) =>
      TodoActiveFilterBar(
        key: const ValueKey('todo_active_filter_bar'),
        clearButtonKey: const ValueKey('todo_clear_priority_filter'),
        l10n: l10n,
        summary: summary,
        priority: priority,
        onClear: onClear,
      );

  /// A 40 dp section header inside a 48 dp touch target.
  Widget _sectionHeader(
    TodoViewModel viewModel,
    AppLocalizations l10n,
    TodoSectionGroup group,
  ) {
    final collapsed = viewModel.isSectionCollapsed(group.key);
    final title = _sectionTitle(l10n, group.key);
    final count = group.items.length;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      expanded: !collapsed,
      label: l10n.todoSectionHeaderWithCount(title, count),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('todo_section_toggle_${group.key.name}'),
        onTap: () => viewModel.toggleSection(group.key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child: AnimatedBuilder(
                              animation: animation,
                              builder: (context, child) => Transform.translate(
                                offset: Offset(0, -4 * (1 - animation.value)),
                                child: child,
                              ),
                              child: child,
                            ),
                          ),
                          child: ExcludeSemantics(
                            key: ValueKey(count),
                            child: Text(
                              l10n.todoSectionCountSuffix(count),
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: collapsed ? -0.25 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: const ExcludeSemantics(
                      child: Icon(
                        Icons.expand_more,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskRow(
    TodoItem item,
    AppLocalizations l10n,
    TodoViewModel viewModel,
  ) =>
      TodoTaskRow(
        key: ValueKey('todo_row_${item.id}'),
        item: item,
        viewModel: viewModel,
        onEdit: () => _addOrEdit(item),
        onDone: (done) => _setDone(item, done),
        onSubtask: (subtask) => viewModel.toggleSubtask(item, subtask),
        onAction: (action) => _taskAction(item, action),
        onOpenSource: () => _openSource(item),
      );

  /// Completing animates the card and keeps it in place for its exit length;
  /// the write itself is immediate. Reopening only writes.
  Future<void> _setDone(TodoItem item, bool done) async {
    if (done && !item.done) {
      final reduced = MediaQuery.disableAnimationsOf(context);
      await widget.viewModel.completeTask(
        item,
        exitDuration: reduced ? todoReducedExit : todoCompleteExit,
      );
      if (!mounted) return;
      final nextItem = widget.viewModel.nextOccurrenceFor(item);
      final nextLabel = nextItem == null
          ? null
          : TodoHorizonteCopy.nextOccurrenceLabel(
              context,
              todoFormatScheduleDate(nextItem, context),
            );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: ValueKey('todo_completed_snackbar_${item.id}'),
            backgroundColor: HorizonteTokens.sheetBackground,
            behavior: SnackBarBehavior.floating,
            persist: false,
            duration: const Duration(seconds: 5),
            content: Row(
              children: [
                const InkCheckmark(checked: true, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        TodoHorizonteCopy.taskCompletedBanner(
                          context,
                          item.text,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: HorizonteTokens.ivory),
                      ),
                      if (nextLabel != null)
                        Text(
                          nextLabel,
                          key: ValueKey(
                            'todo_completed_next_occurrence_${item.id}',
                          ),
                          style: const TextStyle(
                            color: HorizonteTokens.copperSoft,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              key: ValueKey('todo_undo_completion_${item.id}'),
              label: TodoHorizonteCopy.undoCompletion(context),
              textColor: HorizonteTokens.copperSoft,
              onPressed: () => widget.viewModel.reopenFromDetail(item),
            ),
          ),
        );
      return;
    }
    return widget.viewModel.toggleDone(item);
  }
}
