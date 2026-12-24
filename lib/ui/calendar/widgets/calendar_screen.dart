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
import 'package:memex/ui/core/widgets/back_button.dart';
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
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(
              UserStorage.l10n.calendar,
              style: HorizonteTokens.displayStyle(
                fontSize: 22,
                fontWeight: FontWeight.w500,
              ),
            ),
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: const AppBackButton(),
            centerTitle: true,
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
                child: Text(
                  UserStorage.l10n.today,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          body: Column(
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
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: _buildDayList(context, vm),
              ),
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                    fontSize: 13,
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
                  fontSize: 13,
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
                  fontSize: 13,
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                      fontSize: 13,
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
        DateFormat.yMMM(UserStorage.l10n.localeName).format(vm.focusedMonth);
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
                        color: AppColors.textTertiary,
                        fontSize: 13,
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

  // Fill strength per activity level 0..4 (see activityLevel).
  static const _levelAlpha = [0.0, 0.14, 0.26, 0.42, 0.62];

  Widget _buildDayCell(CalendarViewModel vm, DateTime date) {
    final isSelected = date.year == vm.selectedDate.year &&
        date.month == vm.selectedDate.month &&
        date.day == vm.selectedDate.day;
    final isToday = date.year == DateTime.now().year &&
        date.month == DateTime.now().month &&
        date.day == DateTime.now().day;
    final count = vm.getCardCountForDay(date);
    final level = activityLevel(count);
    final hasData = count > 0;

    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '${DateFormat.yMMMMd(UserStorage.l10n.localeName).format(date)}'
          '${hasData ? ', $count' : ''}',
      onTap: () => vm.setSelectedDate(date),
      child: GestureDetector(
        onTap: () => vm.setSelectedDate(date),
        child: Container(
          margin: const EdgeInsets.all(4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primary
                        : (hasData
                            ? AppColors.primary
                                .withValues(alpha: _levelAlpha[level])
                            : null),
                    shape: BoxShape.circle,
                    border: isToday && !isSelected
                        ? Border.all(color: AppColors.primary)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      color: isSelected
                          ? AppColors.background
                          : (hasData || date.weekday < 6
                              ? AppColors.textPrimary
                              : AppColors.textTertiary),
                      fontWeight: isSelected || isToday || hasData
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
                if (hasData)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayList(BuildContext context, CalendarViewModel vm) {
    final cards = vm.getSelectedDayCards();
    final hasMonthError = vm.monthLoadError != null;
    final hasOnThisDay = vm.onThisDayCards.isNotEmpty;
    final headerOffset = hasOnThisDay ? 1 : 0;
    final localCount =
        vm.isLoading || hasMonthError || cards.isEmpty ? 1 : cards.length;
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: headerOffset + localCount + 1,
      itemBuilder: (context, rawIndex) {
        if (hasOnThisDay && rawIndex == 0) {
          return OnThisDaySection(
            cards: vm.onThisDayCards,
            onCardTap: (card) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      TimelineCardDetailScreen(cardId: card.id),
                ),
              );
            },
          );
        }
        final index = rawIndex - headerOffset;
        if (index == localCount) {
          return GoogleAgendaSection(
            snapshot: vm.googleSnapshot,
            onConnect: vm.connectGoogle,
            onDisconnect: vm.disconnectGoogle,
          );
        }
        if (vm.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: AgentLogoLoading()),
          );
        }
        if (hasMonthError) {
          return Padding(
            key: const ValueKey('calendar_month_error_state'),
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 40,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 12),
                Text(
                  UserStorage.l10n.calendarMonthLoadError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  key: const ValueKey('calendar_month_retry_button'),
                  onPressed: () =>
                      vm.fetchMonthData(vm.focusedMonth, force: true),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  child: Text(
                    UserStorage.l10n.retry,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (cards.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                const Icon(Icons.calendar_today_outlined,
                    size: 48, color: AppColors.divider),
                const SizedBox(height: 16),
                Text(
                  UserStorage.l10n.noRecordsOnDate(
                    DateFormat.MMMd(UserStorage.l10n.localeName)
                        .format(vm.selectedDate),
                  ),
                  style: const TextStyle(color: AppColors.textTertiary),
                ),
              ],
            ),
          );
        }
        final card = cards[index];
        final time = DateTime.fromMillisecondsSinceEpoch(card.timestamp * 1000)
            .toLocal();
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: AppColors.cardBackground,
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: AppColors.divider),
            borderRadius: BorderRadius.circular(12),
          ),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      TimelineCardDetailScreen(cardId: card.id),
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, cardConstraints) {
                      final maxTagWidth = (cardConstraints.maxWidth - 18)
                          .clamp(80.0, double.infinity);
                      return Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            DateFormat('HH:mm').format(time),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          ...card.tags.map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                border: Border.all(color: AppColors.divider),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: ConstrainedBox(
                                constraints:
                                    BoxConstraints(maxWidth: maxTagWidth),
                                child: Text(
                                  tag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    card.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (card.location.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 14, color: AppColors.textTertiary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            card.location,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textTertiary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
