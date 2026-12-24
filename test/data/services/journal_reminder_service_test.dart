import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/app_action_service.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/main.dart' show handleNotificationResponseForTesting;
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _ScheduledCall {
  const _ScheduledCall({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.matchDateTimeComponents,
    required this.payload,
  });

  final int id;
  final String title;
  final String body;
  final tz.TZDateTime scheduledDate;
  final DateTimeComponents matchDateTimeComponents;
  final String payload;
}

class _FakeJournalReminderBackend
    implements JournalReminderNotificationBackend {
  bool? notificationsEnabled = true;
  bool? requestPermissionResult = true;
  bool openSettingsCalled = false;
  final List<int> cancelledIds = [];
  final List<_ScheduledCall> scheduledCalls = [];

  @override
  Future<bool?> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool?> requestNotificationsPermission() async =>
      requestPermissionResult;

  @override
  Future<bool?> openAppNotificationSettings() async {
    openSettingsCalled = true;
    return true;
  }

  @override
  Future<void> cancel({required int id}) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required DateTimeComponents matchDateTimeComponents,
    required String payload,
  }) async {
    scheduledCalls.add(
      _ScheduledCall(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    AppActionService.instance.resetConsumed();
    AppActionService.instance.consumeIfPending();
  });

  group('JournalReminderService', () {
    test(
        'schedules one weekly notification per enabled weekday with deep-link payload',
        () async {
      final backend = _FakeJournalReminderBackend();
      final service = JournalReminderService.forTesting(
        backend: backend,
        now: () => DateTime(2026, 5, 18, 10, 0), // Monday
      );

      const settings = JournalReminderSettings(
        enabled: true,
        hour: 21,
        minute: 15,
        weekdays: {1, 3, 5},
        customPrompt: 'Reflect on one highlight today.',
      );

      await service.saveAndSync(settings);

      // Always cancels all 7 weekday IDs before rescheduling.
      expect(backend.cancelledIds,
          [91001, 91002, 91003, 91004, 91005, 91006, 91007]);

      // Schedules only Mon (1), Wed (3), Fri (5).
      expect(backend.scheduledCalls.map((c) => c.id).toList(),
          [91001, 91003, 91005]);
      for (final call in backend.scheduledCalls) {
        expect(call.title,
            UserStorage.l10n.journalReminderDefaultNotificationTitle);
        expect(call.body, 'Reflect on one highlight today.');
        expect(
            call.matchDateTimeComponents, DateTimeComponents.dayOfWeekAndTime);
        expect(call.payload, JournalReminderService.payloadNewEntry);
        expect(call.scheduledDate.hour, 21);
        expect(call.scheduledDate.minute, 15);
      }

      // Persisted settings round-trip cleanly.
      final loaded = await service.loadSettings();
      expect(loaded, equals(settings));
    });

    test('fires at the chosen time and weekday in the app time zone', () async {
      final backend = _FakeJournalReminderBackend();
      final service = JournalReminderService.forTesting(
        backend: backend,
        // Monday 22:30 in Sao Paulo, already Tuesday in UTC.
        now: () => DateTime.utc(2026, 5, 19, 1, 30),
      );

      await service.saveAndSync(
        const JournalReminderSettings(
          enabled: true,
          hour: 23,
          minute: 0,
          weekdays: {1, 2},
        ),
      );

      expect(
        backend.scheduledCalls.map((c) => c.scheduledDate.toUtc()).toList(),
        [DateTime.utc(2026, 5, 19, 2), DateTime.utc(2026, 5, 20, 2)],
      );
      expect(
        backend.scheduledCalls.map((c) => c.scheduledDate.location.name),
        everyElement('America/Sao_Paulo'),
      );
    });

    test(
        'uses localized default body when custom prompt is blank and cancels all when disabled',
        () async {
      final backend = _FakeJournalReminderBackend();
      final service = JournalReminderService.forTesting(
        backend: backend,
        now: () => DateTime(2026, 5, 18, 10, 0),
      );

      await service.saveAndSync(
        const JournalReminderSettings(
          enabled: true,
          hour: 20,
          minute: 0,
          weekdays: {2},
          customPrompt: '   ',
        ),
      );
      expect(backend.scheduledCalls.length, 1);
      expect(
        backend.scheduledCalls.first.body,
        UserStorage.l10n.journalReminderDefaultNotificationBody,
      );

      backend.cancelledIds.clear();
      backend.scheduledCalls.clear();

      await service.saveAndSync(
        const JournalReminderSettings(
          enabled: false,
          hour: 20,
          minute: 0,
          weekdays: {2},
        ),
      );
      expect(backend.cancelledIds,
          [91001, 91002, 91003, 91004, 91005, 91006, 91007]);
      expect(backend.scheduledCalls, isEmpty);
    });

    test(
        'notification tap payload routes to quickNoteAction composer deep-link',
        () async {
      await handleNotificationResponseForTesting(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          payload: JournalReminderService.payloadNewEntry,
        ),
      );

      expect(
        AppActionService.instance.consumeIfPending(),
        AppActionService.quickNoteAction,
      );
    });
  });
}
