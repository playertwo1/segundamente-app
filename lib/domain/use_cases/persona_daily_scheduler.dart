/// Pure scheduling and local fallback helpers for daily persona messages.
class PersonaDailyScheduler {
  const PersonaDailyScheduler._();

  static const Duration minimumWorkDelay = Duration(minutes: 1);

  /// Formats [localNow] as `YYYY-MM-DD` in local calendar coordinates.
  static String formatLocalDateKey(DateTime localNow) {
    final year = localNow.year.toString().padLeft(4, '0');
    final month = localNow.month.toString().padLeft(2, '0');
    final day = localNow.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Stable deduplication key per profile and local calendar day.
  static String profileDateKey(String userId, DateTime localNow) {
    return '$userId:${formatLocalDateKey(localNow)}';
  }

  /// Stable episode/turn ID used for idempotent history writes.
  static String episodeId(String userId, DateTime localNow) {
    return 'daily_persona:${profileDateKey(userId, localNow)}';
  }

  /// Target local [DateTime] for [localNow]'s calendar day.
  static DateTime scheduledDateTimeForDate(
    DateTime localNow,
    int hour,
    int minute,
  ) {
    return DateTime(
      localNow.year,
      localNow.month,
      localNow.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
  }

  /// Whether today's local scheduled time has arrived or passed.
  static bool isDueToday(DateTime localNow, int hour, int minute) {
    final target = scheduledDateTimeForDate(localNow, hour, minute);
    return !localNow.isBefore(target);
  }

  /// Computes the delay until the next scheduled evaluation.
  ///
  /// Never schedules past-day backlog; if today is already due or handled,
  /// targets tomorrow at `(hour, minute)`.
  static Duration nextTriggerDelay(
    DateTime localNow,
    int hour,
    int minute, {
    required bool alreadyHandledToday,
  }) {
    final todayTarget = scheduledDateTimeForDate(localNow, hour, minute);
    final nextTarget = (!alreadyHandledToday && localNow.isBefore(todayTarget))
        ? todayTarget
        : DateTime(
            localNow.year,
            localNow.month,
            localNow.day + 1,
            hour.clamp(0, 23),
            minute.clamp(0, 59),
          );
    final delta = nextTarget.difference(localNow);
    return delta < minimumWorkDelay ? minimumWorkDelay : delta;
  }

  /// Brief local greeting used when no context is eligible, AI fails, or
  /// network/companion services are unavailable. Contains no invented reason.
  static String localFallbackGreeting({
    required String characterName,
    required String languageCode,
  }) {
    final trimmedName = characterName.trim();
    final isPortuguese = languageCode.toLowerCase().startsWith('pt');
    if (isPortuguese) {
      return trimmedName.isEmpty
          ? 'Oi! Tem alguma ideia que você quer guardar hoje?'
          : 'Oi, aqui é $trimmedName. Tem alguma ideia que você quer guardar hoje?';
    }
    return trimmedName.isEmpty
        ? 'Hi! Is there any idea you want to save today?'
        : 'Hi, this is $trimmedName. Is there any idea you want to save today?';
  }
}
