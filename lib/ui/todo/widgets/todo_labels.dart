import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_priority_style.dart';

/// Due date and time of a task that is not done, as shown on its card. Null when
/// the task has no date. Today shows only the time.
String? todoDueLabel(
  AppLocalizations l10n,
  TodoItem item,
  TodoTaskState state,
  BuildContext context,
) {
  if (state == TodoTaskState.noDate) return null;
  final time = item.dueTime;
  if (state == TodoTaskState.today) {
    return time ?? l10n.todoStatusToday;
  }
  final date = todoFormatScheduleDate(item, context);
  return time == null ? date : '$date · $time';
}

/// Short summary of a repeat rule, shared by the list card and the editor.
String todoRepeatSummary(
  AppLocalizations l10n,
  BuildContext context,
  TodoRecurrence? recurrence,
) =>
    switch (recurrence?.frequency) {
      null => l10n.todoRepeatNone,
      TodoRepeatFrequency.daily => l10n.todoRepeatSummaryDaily,
      TodoRepeatFrequency.weekly when recurrence!.weekdays.length == 1 =>
        l10n.todoRepeatSummaryWeeklyOne(
          todoWeekdayName(context, recurrence.weekdays.first, short: false),
        ),
      TodoRepeatFrequency.weekly => l10n.todoRepeatSummaryWeekly([
          for (final day in ([...recurrence!.weekdays]..sort()))
            todoWeekdayName(context, day, short: true),
        ].join(', ')),
      TodoRepeatFrequency.monthly => l10n.todoRepeatSummaryMonthly,
    };

/// Weekday name for 1 (Monday) to 7 (Sunday).
String todoWeekdayName(
  BuildContext context,
  int weekday, {
  required bool short,
}) {
  final locale = Localizations.localeOf(context).toString();
  final date = DateTime.utc(2026, 1, 5 + weekday - 1);
  return short
      ? DateFormat.E(locale).format(date)
      : DateFormat.EEEE(locale).format(date);
}

String todoShortWeekday(BuildContext context, int weekday) =>
    todoWeekdayName(context, weekday, short: true);

/// Label for an early alert in minutes; shared by the editor row and its page.
String todoAlertLabel(AppLocalizations l10n, int minutes) => switch (minutes) {
      0 => l10n.todoAlertNone,
      60 => l10n.todoAlertOneHourBefore,
      1440 => l10n.todoAlertOneDayBefore,
      _ when minutes > 60 && minutes % 60 == 0 =>
        l10n.todoAlertHoursBefore(minutes ~/ 60),
      _ => l10n.todoShortcutsAlertBefore(minutes),
    };

String todoTaskStateLabel(AppLocalizations l10n, TodoTaskState state) =>
    switch (state) {
      TodoTaskState.noDate => l10n.todoStatusNoDate,
      TodoTaskState.today => l10n.todoStatusToday,
      TodoTaskState.upcoming => l10n.todoStatusUpcoming,
      TodoTaskState.overdue => l10n.todoStatusOverdue,
      TodoTaskState.completed => l10n.todoStatusCompleted,
    };

String todoStatusAndDate(
  TodoItem item,
  TodoViewModel viewModel,
  AppLocalizations l10n,
  BuildContext context,
) {
  final state = viewModel.stateFor(item);
  final label = todoTaskStateLabel(l10n, state);
  DateTime? date;
  if (item.done && item.doneAt != null) {
    final instant = DateTime.tryParse(item.doneAt!);
    if (instant != null) {
      date = TodoScheduleCalculator.dateTimeInTimeZone(instant, item.timeZone);
    }
  }
  date ??= DateTime.tryParse(item.dueDate ?? '');
  if (item.done) date ??= DateTime.tryParse(item.createdAt);
  final dateLabel = date == null
      ? null
      : DateFormat.yMMMd(Localizations.localeOf(context).toString())
          .format(date);
  if (dateLabel == null) return label;
  final time = item.done ? null : item.dueTime;
  return '$label · $dateLabel${time == null ? '' : ' · $time'}';
}

String todoFormatScheduleDate(TodoItem item, BuildContext context) {
  final date = DateTime.tryParse(item.dueDate ?? '');
  if (date == null) return item.due;
  return DateFormat.yMMMd(Localizations.localeOf(context).toString())
      .format(date);
}

String todoPriorityLabel(AppLocalizations l10n, TodoPriority priority) =>
    switch (priority) {
      TodoPriority.low => l10n.todoPriorityLow,
      TodoPriority.normal => l10n.todoPriorityNormal,
      TodoPriority.high => l10n.todoPriorityHigh,
      TodoPriority.urgent => l10n.todoPriorityUrgent,
    };

/// Colour never stands alone: every use also shows the priority label.
Color todoPriorityColor(TodoPriority priority) =>
    TodoPriorityStyle.of(priority).color;

/// Computes the next local calendar date for [recurrence] after [anchor]
/// for explicit UI previews (02-03). Never mutates the underlying series.
DateTime? todoPreviewNextOccurrence(
  DateTime anchor,
  TodoRecurrence? recurrence,
) {
  if (recurrence == null) return null;
  final base = DateTime(anchor.year, anchor.month, anchor.day);
  return switch (recurrence.frequency) {
    TodoRepeatFrequency.daily => base.add(const Duration(days: 1)),
    TodoRepeatFrequency.weekly => () {
        if (recurrence.weekdays.isEmpty) {
          return base.add(const Duration(days: 7));
        }
        for (var offset = 1; offset <= 7; offset++) {
          final candidate = base.add(Duration(days: offset));
          if (recurrence.weekdays.contains(candidate.weekday)) {
            return candidate;
          }
        }
        return base.add(const Duration(days: 7));
      }(),
    TodoRepeatFrequency.monthly => () {
        final targetDay = recurrence.dayOfMonth ?? base.day;
        final nextMonth = base.month == 12 ? 1 : base.month + 1;
        final nextYear = base.month == 12 ? base.year + 1 : base.year;
        final daysInNextMonth = DateTime(nextYear, nextMonth + 1, 0).day;
        final day = targetDay.clamp(1, daysInNextMonth);
        return DateTime(nextYear, nextMonth, day);
      }(),
  };
}
