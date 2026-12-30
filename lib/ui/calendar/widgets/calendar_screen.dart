import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:memex/ui/calendar/widgets/google_agenda_section.dart';
import 'package:memex/ui/calendar/widgets/on_this_day_section.dart';
import 'package:memex/ui/settings/view_models/journaling_stats_viewmodel.dart';
import 'package:memex/ui/settings/widgets/journaling_stats_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';

/// Calendar screen. Receives [viewModel] from parent (Compass-style).
class CalendarScreen extends StatefulWidget {
  final DateTime initialDate;
  final CalendarViewModel viewModel;

  const CalendarScreen({
    super.key,
    required this.initialDate,
    required this.viewModel,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const int _initialPage = 1000;
  static const double _gridHorizontalPadding = 16;
  static const double _gridBottomPadding = 8;
  static const double _minRowHeight = 48;

  late PageController _pageController;
  int? _programmaticTargetPage;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _initialPage);
    widget.viewModel.refreshGoogle();
    widget.viewModel.fetchOnThisDay();
    widget.viewModel.fetchJournalingStats();
    widget.viewModel.fetchTasks();
  }

  void _openJournalingStats() {
    if (GoRouter.maybeOf(context) != null) {
      context.push(AppRoutes.journalingStats);
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => JournalingStatsScreen(
            viewModel: JournalingStatsViewModel(
              router: widget.viewModel.router,
            ),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int _pageForMonth(DateTime month) {
    final monthDiff = (month.year - widget.initialDate.year) * 12 +
        (month.month - widget.initialDate.month);
    return _initialPage + monthDiff;
  }

  int _monthRowCount(DateTime month) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final firstDayWeekday = DateTime(month.year, month.month, 1).weekday;
    final firstDayIndex = firstDayWeekday == 7 ? 0 : firstDayWeekday;
    final totalSlots = daysInMonth + firstDayIndex;
    return (totalSlots / 7).ceil();
  }

  double _computeRowHeight(double maxWidth, TextScaler textScaler) {
    final innerWidth =
        (maxWidth - (_gridHorizontalPadding * 2)).clamp(0.0, double.infinity);
    final cellWidth = innerWidth / 7;
    final widthBasedHeight = (cellWidth / 0.85).clamp(_minRowHeight, 64.0);
    final scaledTextHeight = textScaler.scale(52.0).clamp(_minRowHeight, 76.0);
    return math.max(
        _minRowHeight, math.max(widthBasedHeight, scaledTextHeight));
  }

  void _stepMonth(int delta) {
    final vm = widget.viewModel;
    final targetMonth = DateTime(
      vm.focusedMonth.year,
      vm.focusedMonth.month + delta,
    );
    final targetPage = _pageForMonth(targetMonth);
    vm.setFocusedMonth(targetMonth);
    vm.fetchMonthData(targetMonth);

    if (_pageController.hasClients) {
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      _programmaticTargetPage = targetPage;
      if (disableAnimations) {
        _pageController.jumpToPage(targetPage);
        _programmaticTargetPage = null;
      } else {
        _pageController
            .animateToPage(
          targetPage,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
        )
            .whenComplete(() {
          if (_programmaticTargetPage == targetPage) {
            _programmaticTargetPage = null;
          }
        });
      }
    }
  }

  void _goToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayMonth = DateTime(today.year, today.month);
    final vm = widget.viewModel;
    final targetPage = _pageForMonth(todayMonth);

    vm.setFocusedMonth(todayMonth);
    vm.setSelectedDate(today);
    vm.fetchMonthData(todayMonth);

    if (_pageController.hasClients) {
      final exactPage = _pageController.page ?? _initialPage.toDouble();
      final currentPage = exactPage.round();
      if (exactPage != targetPage.toDouble() ||
          _programmaticTargetPage != null) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        _programmaticTargetPage = targetPage;
        if (!disableAnimations && (targetPage - currentPage).abs() == 1) {
          _pageController
              .animateToPage(
            targetPage,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
          )
              .whenComplete(() {
            if (_programmaticTargetPage == targetPage) {
              _programmaticTargetPage = null;
            }
          });
        } else {
          _pageController.jumpToPage(targetPage);
          _programmaticTargetPage = null;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final textScaler = MediaQuery.textScalerOf(context);
        final focusedRows = _monthRowCount(vm.focusedMonth);
        final day = _buildDay(context, vm);
        return EditorialScaffold(
          title: UserStorage.l10n.agendaTitle,
          actions: [
            TextButton(
              key: const ValueKey('calendar_today_button'),
              onPressed: _goToToday,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Text(UserStorage.l10n.today),
            ),
          ],
          // One scroll for the month and the day: on a short screen the list
          // is not squeezed under a six-row month.
          body: ListView(
            children: [
              _buildStreakSummaryStrip(vm),
              _buildMonthBar(vm),
              _buildCalendarHeader(),
              LayoutBuilder(
                builder: (context, constraints) {
                  final rowHeight =
                      _computeRowHeight(constraints.maxWidth, textScaler);
                  final gridHeight =
                      focusedRows * rowHeight + _gridBottomPadding;
                  return AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    height: gridHeight,
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (int pageIndex) {
                        if (_programmaticTargetPage != null) {
                          if (pageIndex == _programmaticTargetPage) {
                            _programmaticTargetPage = null;
                          }
                          return;
                        }
                        final monthDiff = pageIndex - _initialPage;
                        final newMonth = DateTime(widget.initialDate.year,
                            widget.initialDate.month + monthDiff);
                        vm.setFocusedMonth(newMonth);
                        vm.fetchMonthData(newMonth);
                      },
                      itemBuilder: (context, index) {
                        final monthDiff = index - _initialPage;
                        final month = DateTime(widget.initialDate.year,
                            widget.initialDate.month + monthDiff);
                        return _buildMonthGrid(context, vm, month, rowHeight);
                      },
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  UserStorage.l10n.calendarLegend,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.35,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.divider),
              ...day,
            ],
          ),
        );
      },
    );
  }

  Widget _buildStreakSummaryStrip(CalendarViewModel vm) {
    final l10n = UserStorage.l10n;
    if (vm.isLoadingJournalingStats) {
      return Semantics(
        label: l10n.calendarStatsLoading,
        child: Container(
          key: const ValueKey('calendar_streak_summary_strip'),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.divider, width: 0.5),
            ),
          ),
          child: Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.calendarStatsLoading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (vm.journalingStatsError != null) {
      return Container(
        key: const ValueKey('calendar_streak_summary_strip'),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.only(left: 16, right: 8),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.divider, width: 0.5),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline,
              size: 18,
              color: AppColors.danger,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.calendarStatsLoadError,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            TextButton(
              key: const ValueKey('calendar_stats_retry_button'),
              onPressed: () => vm.fetchJournalingStats(),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: Text(
                l10n.retry,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final streakDays = vm.currentStreakDays;
    final activeMonthDays = vm.activeDaysThisMonth;
    final hasActivity = streakDays > 0 || activeMonthDays > 0;
    final summaryText = hasActivity
        ? '${l10n.calendarStatsStreakLabel(streakDays)} · ${l10n.calendarStatsActiveMonthLabel(activeMonthDays)}'
        : l10n.calendarStatsEmptySummary;

    return Semantics(
      button: true,
      label: '$summaryText. ${l10n.calendarStatsOpenTooltip}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('calendar_streak_summary_strip'),
          onTap: _openJournalingStats,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.divider, width: 0.5),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bar_chart_outlined,
                  size: 18,
                  color:
                      hasActivity ? AppColors.primary : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    summaryText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          hasActivity ? FontWeight.w500 : FontWeight.w400,
                      color: hasActivity
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthBar(CalendarViewModel vm) {
    final monthLabel =
        DateFormat.yMMMM(UserStorage.l10n.localeName).format(vm.focusedMonth);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('calendar_previous_month_button'),
            onPressed: () => _stepMonth(-1),
            tooltip: UserStorage.l10n.calendarPreviousMonth,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.chevron_left,
              color: AppColors.textSecondary,
              semanticLabel: UserStorage.l10n.calendarPreviousMonth,
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                monthLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HorizonteTokens.displayStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('calendar_next_month_button'),
            onPressed: () => _stepMonth(1),
            tooltip: UserStorage.l10n.calendarNextMonth,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
              semanticLabel: UserStorage.l10n.calendarNextMonth,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarHeader() {
    final days = [
      UserStorage.l10n.calendarShortSun,
      UserStorage.l10n.calendarShortMon,
      UserStorage.l10n.calendarShortTue,
      UserStorage.l10n.calendarShortWed,
      UserStorage.l10n.calendarShortThu,
      UserStorage.l10n.calendarShortFri,
      UserStorage.l10n.calendarShortSat,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _gridHorizontalPadding,
        vertical: 8,
      ),
      child: Row(
        children: days
            .map(
              (e) => Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      e,
                      maxLines: 1,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildMonthGrid(BuildContext context, CalendarViewModel vm,
      DateTime month, double rowHeight) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final firstDayWeekday = DateTime(month.year, month.month, 1).weekday;
    final firstDayIndex = firstDayWeekday == 7 ? 0 : firstDayWeekday;
    final totalSlots = daysInMonth + firstDayIndex;

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        _gridHorizontalPadding,
        0,
        _gridHorizontalPadding,
        _gridBottomPadding,
      ),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: rowHeight,
      ),
      itemCount: totalSlots,
      itemBuilder: (context, index) {
        if (index < firstDayIndex) {
          return const SizedBox.shrink();
        }
        final day = index - firstDayIndex + 1;
        final date = DateTime(month.year, month.month, day);
        return _buildDayCell(vm, date);
      },
    );
  }

  // Diameter of the sun per activity level 0..4 (see activityLevel).
  static const _sunSize = [0.0, 5.0, 8.0, 11.0, 14.0];

  Widget _buildDayCell(CalendarViewModel vm, DateTime date) {
    final l10n = UserStorage.l10n;
    final isSelected = DateUtils.isSameDay(date, vm.selectedDate);
    final isToday = DateUtils.isSameDay(date, DateTime.now());
    final count = vm.getCardCountForDay(date);
    final openTasks = vm.openTaskCountForDay(date);
    final sun = _sunSize[activityLevel(count)];

    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: [
        DateFormat.yMMMMd(l10n.localeName).format(date),
        if (count > 0) l10n.calendarDayRecords(count),
        if (openTasks > 0) l10n.calendarDayOpenTasks(openTasks),
      ].join(', '),
      onTap: () => vm.setSelectedDate(date),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => vm.setSelectedDate(date),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : null,
                    shape: BoxShape.circle,
                    border: isToday && !isSelected
                        ? Border.all(color: AppColors.primary)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 15,
                      color: isSelected
                          ? AppColors.background
                          : (date.weekday < 6 || count > 0
                              ? AppColors.textPrimary
                              : AppColors.textSecondary),
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
                SizedBox(
                  height: 16,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (count > 0)
                        Container(
                          key: ValueKey('calendar_sun_${date.day}'),
                          width: sun,
                          height: sun,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      if (count > 0 && openTasks > 0) const SizedBox(width: 4),
                      if (openTasks > 0)
                        Container(
                          key: ValueKey('calendar_task_dot_${date.day}'),
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: AppColors.textPrimary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openTasks() async {
    await context.push(AppRoutes.todo);
    if (mounted) unawaited(widget.viewModel.fetchTasks());
  }

  void _openRecord(String id) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => TimelineCardDetailScreen(cardId: id),
      ),
    );
  }

  /// What the selected day holds. Every line says in words what it is.
  List<Widget> _buildDay(BuildContext context, CalendarViewModel vm) {
    final l10n = UserStorage.l10n;
    final hasMonthError = vm.monthLoadError != null;
    final entries = vm.getSelectedDayEntries();
    return [
      if (vm.onThisDayCards.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: OnThisDaySection(
            cards: vm.onThisDayCards,
            onCardTap: (card) => _openRecord(card.id),
          ),
        ),
      EditorialSectionLabel(
        DateFormat.MMMMEEEEd(l10n.localeName).format(vm.selectedDate),
      ),
      if (vm.isLoading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: AgentLogoLoading()),
        )
      else if (hasMonthError)
        _buildLoadError(
          key: const ValueKey('calendar_month_error_state'),
          retryKey: const ValueKey('calendar_month_retry_button'),
          message: l10n.calendarMonthLoadError,
          onRetry: () => vm.fetchMonthData(vm.focusedMonth, force: true),
        ),
      if (vm.tasksLoadFailed)
        _buildLoadError(
          key: const ValueKey('calendar_tasks_error_state'),
          retryKey: const ValueKey('calendar_tasks_retry_button'),
          message: l10n.calendarTasksLoadError,
          onRetry: vm.fetchTasks,
        ),
      if (entries.isNotEmpty)
        for (final entry in entries) _buildEntry(entry)
      else if (!vm.isLoading && !hasMonthError && !vm.tasksLoadFailed)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Text(
            l10n.calendarNothingOnDate(
              DateFormat.MMMd(l10n.localeName).format(vm.selectedDate),
            ),
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      GoogleAgendaSection(
        snapshot: vm.googleSnapshot,
        onConnect: vm.connectGoogle,
        onDisconnect: vm.disconnectGoogle,
      ),
      const SizedBox(height: 24),
    ];
  }

  Widget _buildLoadError({
    required Key key,
    required Key retryKey,
    required String message,
    required VoidCallback onRetry,
  }) {
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            key: retryKey,
            onPressed: onRetry,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(UserStorage.l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildEntry(CalendarDayEntry entry) {
    final l10n = UserStorage.l10n;
    final task = entry.task;
    final card = entry.card;
    final done = task?.done ?? false;
    final kind = task == null
        ? l10n.calendarKindRecord
        : done
            ? l10n.calendarKindTaskDone
            : l10n.calendarKindTask;
    final time = entry.time;
    const metaStyle = TextStyle(
      fontSize: 14,
      height: 1.35,
      color: AppColors.textSecondary,
    );
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('calendar_entry_${task?.id ?? card!.id}'),
        onTap: task != null ? _openTasks : () => _openRecord(card!.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    time == null
                        ? ''
                        : DateFormat('HH:mm')
                            .format(DateTime(2000, 1, 1, 0, time)),
                    style: metaStyle,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task?.text ?? card!.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: done
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 10,
                      children: [
                        Text(kind, style: metaStyle),
                        if (card != null && card.location.isNotEmpty)
                          Text(
                            card.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle,
                          ),
                        for (final tag in card?.tags ?? const <String>[])
                          Text(
                            tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: metaStyle.copyWith(
                              color: HorizonteTokens.copperSoft,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
