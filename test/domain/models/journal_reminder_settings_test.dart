import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';

void main() {
  group('JournalReminderSettings', () {
    test('defaults to disabled at 21:00 every day with empty custom prompt',
        () {
      const settings = JournalReminderSettings();
      expect(settings.enabled, isFalse);
      expect(settings.hour, 21);
      expect(settings.minute, 0);
      expect(settings.normalizedWeekdays, [1, 2, 3, 4, 5, 6, 7]);
      expect(settings.customPrompt, isEmpty);
    });

    test('round-trips through JSON string preserving all fields', () {
      const original = JournalReminderSettings(
        enabled: true,
        hour: 8,
        minute: 30,
        weekdays: {1, 3, 5},
        customPrompt: 'What gave you energy today?',
      );

      final encoded = original.toJsonString();
      final decoded = JournalReminderSettings.fromJsonString(encoded);

      expect(decoded, equals(original));
      expect(decoded.enabled, isTrue);
      expect(decoded.hour, 8);
      expect(decoded.minute, 30);
      expect(decoded.normalizedWeekdays, [1, 3, 5]);
      expect(decoded.customPrompt, 'What gave you energy today?');
    });

    test('clamps out-of-range hour/minute and filters invalid weekdays', () {
      final decoded = JournalReminderSettings.fromJson({
        'enabled': true,
        'hour': 99,
        'minute': -5,
        'weekdays': [0, 1, 7, 8, 'bad'],
        'customPrompt': 'Hello',
      });

      expect(decoded.hour, 23);
      expect(decoded.minute, 0);
      expect(decoded.normalizedWeekdays, [1, 7]);
    });

    test('falls back to defaults on null, empty, or corrupted JSON', () {
      expect(
        JournalReminderSettings.fromJsonString(null),
        const JournalReminderSettings(),
      );
      expect(
        JournalReminderSettings.fromJsonString(''),
        const JournalReminderSettings(),
      );
      expect(
        JournalReminderSettings.fromJsonString('{corrupted json'),
        const JournalReminderSettings(),
      );
    });
  });
}
