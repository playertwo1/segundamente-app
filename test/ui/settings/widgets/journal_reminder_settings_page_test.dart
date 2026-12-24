// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/settings/widgets/journal_reminder_settings_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeBackend implements JournalReminderNotificationBackend {
  _FakeBackend({this.notificationsEnabled = true});

  bool? notificationsEnabled;
  bool? requestPermissionResult = true;
  int requestCalls = 0;
  int openSettingsCalls = 0;
  final List<int> scheduledIds = [];

  @override
  Future<bool?> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool?> requestNotificationsPermission() async {
    requestCalls += 1;
    if (requestPermissionResult == true) {
      notificationsEnabled = true;
    }
    return requestPermissionResult;
  }

  @override
  Future<bool?> openAppNotificationSettings() async {
    openSettingsCalls += 1;
    return true;
  }

  @override
  Future<void> cancel({required int id}) async {
    scheduledIds.remove(id);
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
    scheduledIds.add(id);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  Future<void> pumpPage(
    WidgetTester tester,
    JournalReminderService service,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: JournalReminderSettingsPage(service: service),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  testWidgets('toggles enabled state and weekday chips with 48dp touch targets',
      (tester) async {
    final backend = _FakeBackend(notificationsEnabled: true);
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await pumpPage(tester, service);

    expect(find.byKey(const ValueKey('journal-reminder-permission-banner')),
        findsNothing);

    // Enable reminder switch
    await tester
        .tap(find.byKey(const ValueKey('journal-reminder-enable-switch')));
    await tester.pumpAndSettle();

    expect(backend.scheduledIds,
        [91001, 91002, 91003, 91004, 91005, 91006, 91007]);

    // Verify weekday chip meets 48dp minimum touch target and toggles off.
    final sunChip = find.byKey(const ValueKey('journal-reminder-day-7'));
    await tester.ensureVisible(sunChip);
    await tester.pumpAndSettle();
    final size = tester.getSize(sunChip);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    // Days sit side by side instead of taking one full row each.
    final monday =
        tester.getRect(find.byKey(const ValueKey('journal-reminder-day-1')));
    final tuesday =
        tester.getRect(find.byKey(const ValueKey('journal-reminder-day-2')));
    expect(tuesday.top, monday.top);
    expect(tuesday.left, greaterThan(monday.right));

    await tester.tap(sunChip);
    await tester.pumpAndSettle();

    expect(backend.scheduledIds, [91001, 91002, 91003, 91004, 91005, 91006]);
  });

  testWidgets(
      'shows blocked-permission banner with request and settings actions',
      (tester) async {
    final backend = _FakeBackend(notificationsEnabled: false);
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await pumpPage(tester, service);

    expect(find.byKey(const ValueKey('journal-reminder-permission-banner')),
        findsOneWidget);
    expect(find.text(UserStorage.l10n.journalReminderPermissionBlockedTitle),
        findsOneWidget);

    await tester
        .tap(find.byKey(const ValueKey('journal-reminder-open-settings')));
    await tester.pumpAndSettle();
    expect(backend.openSettingsCalls, 1);

    await tester
        .tap(find.byKey(const ValueKey('journal-reminder-request-permission')));
    await tester.pumpAndSettle();
    expect(backend.requestCalls, 1);
    expect(find.byKey(const ValueKey('journal-reminder-permission-banner')),
        findsNothing);
  });
}
