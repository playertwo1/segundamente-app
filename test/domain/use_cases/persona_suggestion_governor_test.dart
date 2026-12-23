import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/use_cases/persona_suggestion_governor.dart';

void main() {
  group('PersonaSuggestionGovernor', () {
    // 2026-11-16 15:00 UTC = 2026-11-16 12:00 America/Sao_Paulo (UTC-3)
    final now = DateTime.utc(2026, 11, 16, 15, 0);

    test('allows suggestion when within cap and spacing', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 2,
        quietHoursEnabled: false,
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: [
          // 3 hours ago today
          now.subtract(const Duration(hours: 3)),
        ],
      );
      expect(allowed, isTrue);
    });

    test('rejects suggestion when minSpacing (2h default) is not met', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 5,
        quietHoursEnabled: false,
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: [
          // 1 hour ago today
          now.subtract(const Duration(hours: 1)),
        ],
      );
      expect(allowed, isFalse);
    });

    test('rejects suggestion when daily cap is reached', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 2,
        quietHoursEnabled: false,
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: [
          // Both occurred today, well spaced
          now.subtract(const Duration(hours: 6)),
          now.subtract(const Duration(hours: 3)),
        ],
      );
      expect(allowed, isFalse);
    });

    test(
        'counts all suggestions toward daily cap regardless of dismissed state',
        () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 2,
        quietHoursEnabled: false,
      );
      // Even if these timestamps came from dismissed suggestions, governor counts them
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: [
          now.subtract(const Duration(hours: 5)),
          now.subtract(const Duration(hours: 2, minutes: 30)),
        ],
      );
      expect(allowed, isFalse);
    });

    test('ignores suggestions from previous days for daily cap', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        maxPersonaSuggestionsPerDay: 2,
        quietHoursEnabled: false,
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: [
          // Yesterday in Sao Paulo
          now.subtract(const Duration(days: 1)),
          now.subtract(const Duration(days: 1, hours: 2)),
          now.subtract(const Duration(days: 2)),
        ],
      );
      expect(allowed, isTrue);
    });

    test('returns false when personaSuggestionsEnabled is false', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: false,
        quietHoursEnabled: false,
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: const [],
      );
      expect(allowed, isFalse);
    });

    test('returns false during quiet hours crossing midnight', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        quietHoursEnabled: true,
        quietHoursStartMinutes: 1320, // 22:00
        quietHoursEndMinutes: 480, // 08:00
      );
      // 23:00 local time = 02:00 UTC next day
      final nightTime = DateTime.utc(2026, 11, 17, 2, 0);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: nightTime,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // 06:00 local time = 09:00 UTC
      final earlyMorning = DateTime.utc(2026, 11, 17, 9, 0);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: earlyMorning,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // 14:00 local time = 17:00 UTC
      final daytime = DateTime.utc(2026, 11, 17, 17, 0);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: daytime,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isTrue,
      );
    });

    test('returns false during default quiet hours 00:00–08:00', () {
      final settings = ActiveAssistantSettings.defaults;
      expect(settings.quietHoursStartMinutes, 0);
      expect(settings.quietHoursEndMinutes, 480);

      bool allowedAt(DateTime utc) => PersonaSuggestionGovernor.canSuggestNow(
            now: utc,
            settings: settings,
            recentSuggestionTimestamps: const [],
          );
      // Local time is UTC-3.
      expect(allowedAt(DateTime.utc(2026, 11, 17, 2, 59)), isTrue); // 23:59
      expect(allowedAt(DateTime.utc(2026, 11, 17, 3, 0)), isFalse); // 00:00
      expect(allowedAt(DateTime.utc(2026, 11, 17, 10, 59)), isFalse); // 07:59
      expect(allowedAt(DateTime.utc(2026, 11, 17, 11, 0)), isTrue); // 08:00
    });

    test('returns false during quiet hours that cross midnight', () {
      final settings = ActiveAssistantSettings.defaults
          .copyWith(quietHoursStartMinutes: 1260);

      // 20:59 local time = 23:59 UTC (just before quiet hours)
      final beforeQuiet = DateTime.utc(2026, 11, 16, 23, 59);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: beforeQuiet,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isTrue,
      );

      // 21:00 local time = 00:00 UTC next day (start of quiet hours)
      final startQuiet = DateTime.utc(2026, 11, 17, 0, 0);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: startQuiet,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // 07:59 local time = 10:59 UTC (still in quiet hours)
      final endMinusOne = DateTime.utc(2026, 11, 17, 10, 59);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: endMinusOne,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      // 08:00 local time = 11:00 UTC (end of quiet hours)
      final endQuiet = DateTime.utc(2026, 11, 17, 11, 0);
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: endQuiet,
          settings: settings,
          recentSuggestionTimestamps: const [],
        ),
        isTrue,
      );
    });

    test('returns false when silencedUntilIso is in the future', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        quietHoursEnabled: false,
        silencedUntilIso: now.add(const Duration(hours: 2)).toIso8601String(),
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: const [],
      );
      expect(allowed, isFalse);
    });

    test('returns true when silencedUntilIso is in the past', () {
      final settings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        quietHoursEnabled: false,
        silencedUntilIso:
            now.subtract(const Duration(hours: 2)).toIso8601String(),
      );
      final allowed = PersonaSuggestionGovernor.canSuggestNow(
        now: now,
        settings: settings,
        recentSuggestionTimestamps: const [],
      );
      expect(allowed, isTrue);
    });

    test(
        'returns false during 7-day dismissal pause and true after 7 days', () {
      final pausedSettings = ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        quietHoursEnabled: false,
        consecutiveDismissals: 2,
        lastDismissedAtIso:
            now.subtract(const Duration(days: 6, hours: 23)).toIso8601String(),
      );
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: now,
          settings: pausedSettings,
          recentSuggestionTimestamps: const [],
        ),
        isFalse,
      );

      final resumedSettings = pausedSettings.copyWith(
        lastDismissedAtIso:
            now.subtract(const Duration(days: 7)).toIso8601String(),
      );
      expect(
        PersonaSuggestionGovernor.canSuggestNow(
          now: now,
          settings: resumedSettings,
          recentSuggestionTimestamps: const [],
        ),
        isTrue,
      );
    });

    test('roundtrips dismissal fields through JSON and supports clearLastDismissedAt', () {
      final dismissedAt = now.subtract(const Duration(days: 2)).toIso8601String();
      final original = ActiveAssistantSettings(
        consecutiveDismissals: 3,
        lastDismissedAtIso: dismissedAt,
      );

      final json = original.toJson();
      expect(json['consecutive_dismissals'], 3);
      expect(json['last_dismissed_at_iso'], dismissedAt);

      final restored = ActiveAssistantSettings.fromJson(json);
      expect(restored, equals(original));
      expect(restored.consecutiveDismissals, 3);
      expect(restored.lastDismissedAtIso, dismissedAt);

      final cleared = restored.copyWith(clearLastDismissedAt: true);
      expect(cleared.consecutiveDismissals, 3);
      expect(cleared.lastDismissedAtIso, isNull);
    });

    group('isPausedByDismissals', () {
      test('does not pause with fewer than 2 consecutive dismissals', () {
        expect(
          PersonaSuggestionGovernor.isPausedByDismissals(
            consecutiveDismissals: 1,
            lastDismissedAt: now.subtract(const Duration(hours: 1)),
            now: now,
          ),
          isFalse,
        );
      });

      test('pauses for 7 days after 2 consecutive dismissals', () {
        final dismissedAt = now.subtract(const Duration(days: 6, hours: 23));
        expect(
          PersonaSuggestionGovernor.isPausedByDismissals(
            consecutiveDismissals: 2,
            lastDismissedAt: dismissedAt,
            now: now,
          ),
          isTrue,
        );
      });

      test('does not pause when lastDismissedAt is null', () {
        expect(
          PersonaSuggestionGovernor.isPausedByDismissals(
            consecutiveDismissals: 2,
            lastDismissedAt: null,
            now: now,
          ),
          isFalse,
        );
      });

      test('allows again once 7 days have passed', () {
        final dismissedAt = now.subtract(const Duration(days: 7));
        expect(
          PersonaSuggestionGovernor.isPausedByDismissals(
            consecutiveDismissals: 2,
            lastDismissedAt: dismissedAt,
            now: now,
          ),
          isFalse,
        );
      });
    });

    group('nextConsecutiveDismissals', () {
      test('returns 1 when there are no prior dismissals', () {
        expect(
          PersonaSuggestionGovernor.nextConsecutiveDismissals(
            currentConsecutiveDismissals: 0,
            lastDismissedAt: null,
            now: now,
          ),
          1,
        );
      });

      test('returns 1 when lastDismissedAt is null even if count is positive',
          () {
        expect(
          PersonaSuggestionGovernor.nextConsecutiveDismissals(
            currentConsecutiveDismissals: 2,
            lastDismissedAt: null,
            now: now,
          ),
          1,
        );
      });

      test('increments count within the 7-day window', () {
        expect(
          PersonaSuggestionGovernor.nextConsecutiveDismissals(
            currentConsecutiveDismissals: 1,
            lastDismissedAt: now.subtract(const Duration(days: 6, hours: 23)),
            now: now,
          ),
          2,
        );
      });

      test('resets to 1 once 7 days have passed since last dismissal', () {
        expect(
          PersonaSuggestionGovernor.nextConsecutiveDismissals(
            currentConsecutiveDismissals: 2,
            lastDismissedAt: now.subtract(const Duration(days: 7)),
            now: now,
          ),
          1,
        );
      });
    });
  });
}
