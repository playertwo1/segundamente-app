import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';

/// Enforces frequency limits and quiet hours for persona-initiated task suggestions.
class PersonaSuggestionGovernor {
  const PersonaSuggestionGovernor._();

  static const Duration defaultDismissalPauseDuration = Duration(days: 7);

  static bool canSuggestNow({
    required DateTime now,
    required ActiveAssistantSettings settings,
    required List<DateTime> recentSuggestionTimestamps,
    Duration minSpacing = const Duration(hours: 2),
    String timeZone = todoTimeZone,
  }) {
    if (!settings.personaSuggestionsEnabled ||
        settings.isSilencedAt(now, timeZone: timeZone) ||
        isPausedByDismissals(
          consecutiveDismissals: settings.consecutiveDismissals,
          lastDismissedAt: DateTime.tryParse(settings.lastDismissedAtIso ?? ''),
          now: now,
        )) {
      return false;
    }

    final localNow = TodoScheduleCalculator.dateTimeInTimeZone(now, timeZone);
    var todayCount = 0;

    for (final t in recentSuggestionTimestamps) {
      final localT = TodoScheduleCalculator.dateTimeInTimeZone(t, timeZone);
      final isSameLocalDate = localT.year == localNow.year &&
          localT.month == localNow.month &&
          localT.day == localNow.day;

      if (isSameLocalDate) {
        todayCount++;
        if (!now.isBefore(t) && now.difference(t) < minSpacing) {
          return false;
        }
      }
    }

    if (todayCount >= settings.maxPersonaSuggestionsPerDay) {
      return false;
    }

    return true;
  }

  /// Returns true when suggestions are paused due to consecutive dismissals.
  static bool isPausedByDismissals({
    required int consecutiveDismissals,
    DateTime? lastDismissedAt,
    required DateTime now,
    Duration pauseDuration = defaultDismissalPauseDuration,
  }) {
    if (consecutiveDismissals < 2 || lastDismissedAt == null) {
      return false;
    }
    return now.isBefore(lastDismissedAt.add(pauseDuration));
  }

  /// Returns the updated consecutive dismissal count for a dismissal at [now].
  /// Resets to 1 when there is no prior dismissal timestamp or when the
  /// previous [pauseDuration] window has already elapsed.
  static int nextConsecutiveDismissals({
    required int currentConsecutiveDismissals,
    DateTime? lastDismissedAt,
    required DateTime now,
    Duration pauseDuration = defaultDismissalPauseDuration,
  }) {
    if (currentConsecutiveDismissals <= 0 ||
        lastDismissedAt == null ||
        !now.isBefore(lastDismissedAt.add(pauseDuration))) {
      return 1;
    }
    return currentConsecutiveDismissals + 1;
  }
}
