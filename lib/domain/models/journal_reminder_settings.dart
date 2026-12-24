import 'dart:convert';

/// Immutable user preferences for scheduled daily journaling reminders.
///
/// Pure Dart model (no Flutter/platform imports) stored in SharedPreferences.
class JournalReminderSettings {
  static const int defaultHour = 21;
  static const int defaultMinute = 0;
  static const Set<int> allWeekdays = {1, 2, 3, 4, 5, 6, 7};

  const JournalReminderSettings({
    this.enabled = false,
    this.hour = defaultHour,
    this.minute = defaultMinute,
    this.weekdays = allWeekdays,
    this.customPrompt = '',
  });

  final bool enabled;

  /// Local hour in 24-hour format (0..23).
  final int hour;

  /// Local minute (0..59).
  final int minute;

  /// ISO-8601 weekday numbers (1 = Monday .. 7 = Sunday).
  final Set<int> weekdays;

  /// Optional user-defined prompt shown as the notification body.
  final String customPrompt;

  /// Returns sorted, valid weekday numbers in 1..7.
  List<int> get normalizedWeekdays {
    final valid = weekdays.where((d) => d >= 1 && d <= 7).toList()..sort();
    return valid;
  }

  JournalReminderSettings copyWith({
    bool? enabled,
    int? hour,
    int? minute,
    Set<int>? weekdays,
    String? customPrompt,
  }) {
    return JournalReminderSettings(
      enabled: enabled ?? this.enabled,
      hour: (hour ?? this.hour).clamp(0, 23),
      minute: (minute ?? this.minute).clamp(0, 59),
      weekdays: weekdays != null
          ? Set<int>.unmodifiable(weekdays.where((d) => d >= 1 && d <= 7))
          : this.weekdays,
      customPrompt: customPrompt ?? this.customPrompt,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour.clamp(0, 23),
        'minute': minute.clamp(0, 59),
        'weekdays': normalizedWeekdays,
        'customPrompt': customPrompt,
      };

  String toJsonString() => jsonEncode(toJson());

  factory JournalReminderSettings.fromJson(Map<String, dynamic> json) {
    final rawEnabled = json['enabled'];
    final rawHour = json['hour'];
    final rawMinute = json['minute'];
    final rawWeekdays = json['weekdays'];
    final rawPrompt = json['customPrompt'];

    final parsedWeekdays = <int>{};
    if (rawWeekdays is List) {
      for (final item in rawWeekdays) {
        if (item is int && item >= 1 && item <= 7) {
          parsedWeekdays.add(item);
        }
      }
    }

    return JournalReminderSettings(
      enabled: rawEnabled is bool ? rawEnabled : false,
      hour: rawHour is int ? rawHour.clamp(0, 23) : defaultHour,
      minute: rawMinute is int ? rawMinute.clamp(0, 59) : defaultMinute,
      weekdays: parsedWeekdays.isEmpty && rawWeekdays is! List
          ? allWeekdays
          : Set<int>.unmodifiable(parsedWeekdays),
      customPrompt: rawPrompt is String ? rawPrompt : '',
    );
  }

  static JournalReminderSettings fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const JournalReminderSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return JournalReminderSettings.fromJson(decoded);
      }
    } catch (_) {
      // Fall back to defaults on corrupted stored JSON.
    }
    return const JournalReminderSettings();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! JournalReminderSettings) return false;
    final aDays = normalizedWeekdays;
    final bDays = other.normalizedWeekdays;
    if (aDays.length != bDays.length) return false;
    for (var i = 0; i < aDays.length; i++) {
      if (aDays[i] != bDays[i]) return false;
    }
    return enabled == other.enabled &&
        hour == other.hour &&
        minute == other.minute &&
        customPrompt == other.customPrompt;
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        hour,
        minute,
        Object.hashAll(normalizedWeekdays),
        customPrompt,
      );
}
