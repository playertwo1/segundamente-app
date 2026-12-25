// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/settings/widgets/journal_reminder_settings_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeBackend implements JournalReminderNotificationBackend {
  _FakeBackend({
    this.notificationsEnabled = true,
    this.throwOnSync = false,
  });

  bool? notificationsEnabled;
  bool? requestPermissionResult = true;
  bool throwOnSync;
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
    if (throwOnSync) {
      throw StateError('sync failed');
    }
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
    if (throwOnSync) {
      throw StateError('sync failed');
    }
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

  testWidgets('shows inline retry UI on load error and recovers on tap',
      (tester) async {
    final backend = _FakeBackend(notificationsEnabled: true);
    var loadAttempts = 0;
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
      getPrefs: () async {
        loadAttempts += 1;
        if (loadAttempts == 1) {
          throw StateError('prefs unavailable');
        }
        return SharedPreferences.getInstance();
      },
    );

    await pumpPage(tester, service);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const ValueKey('journal-reminder-load-error')),
        findsOneWidget);
    expect(
        find.text(UserStorage.l10n.journalReminderLoadError), findsOneWidget);
    final retryButton =
        find.byKey(const ValueKey('journal-reminder-retry-button'));
    expect(retryButton, findsOneWidget);
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));

    await tester.tap(retryButton);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journal-reminder-load-error')),
        findsNothing);
    expect(find.byKey(const ValueKey('journal-reminder-enable-switch')),
        findsOneWidget);
  });

  testWidgets(
      'rolls back toggle, time, weekday, and custom prompt when saveAndSync fails',
      (tester) async {
    const initial = JournalReminderSettings(
      enabled: false,
      hour: 21,
      minute: 0,
      weekdays: {1, 2, 3},
      customPrompt: 'Initial prompt',
    );
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      JournalReminderService.storageKey: initial.toJsonString(),
    });
    await UserStorage.initL10n();

    final backend = _FakeBackend(
      notificationsEnabled: true,
      throwOnSync: true,
    );
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await pumpPage(tester, service);

    // 1. Toggle failure rolls back switch state.
    final switchFinder =
        find.byKey(const ValueKey('journal-reminder-enable-switch'));
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
    expect(find.text(UserStorage.l10n.journalReminderScheduleError),
        findsOneWidget);
    ScaffoldMessenger.of(tester.element(switchFinder)).clearSnackBars();
    await tester.pumpAndSettle();

    // 2. Time change failure rolls back displayed time.
    await tester.tap(find.byKey(const ValueKey('journal-reminder-time-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    final timeInputs = find.byType(TextFormField);
    await tester.enterText(timeInputs.at(0), '8');
    await tester.enterText(timeInputs.at(1), '30');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('9:00 PM'), findsOneWidget);
    expect(find.text('8:30 AM'), findsNothing);
    expect(find.text(UserStorage.l10n.journalReminderScheduleError),
        findsOneWidget);
    ScaffoldMessenger.of(tester.element(switchFinder)).clearSnackBars();
    await tester.pumpAndSettle();

    // 3. Weekday toggle failure rolls back chip selection.
    final monChip = find.byKey(const ValueKey('journal-reminder-day-1'));
    await tester.ensureVisible(monChip);
    await tester.pumpAndSettle();
    await tester.tap(monChip);
    await tester.pumpAndSettle();
    final monSemantics = tester.widget<Semantics>(
      find.ancestor(of: monChip, matching: find.byType(Semantics)).first,
    );
    expect(monSemantics.properties.selected, isTrue);
    expect(find.text(UserStorage.l10n.journalReminderScheduleError),
        findsOneWidget);
    ScaffoldMessenger.of(tester.element(switchFinder)).clearSnackBars();
    await tester.pumpAndSettle();

    // 4. Custom prompt failure rolls back TextField text.
    final promptField =
        find.byKey(const ValueKey('journal-reminder-prompt-field'));
    await tester.ensureVisible(promptField);
    await tester.pumpAndSettle();
    await tester.enterText(promptField, 'Unsaved replacement');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(promptField).controller?.text,
      'Initial prompt',
    );
    expect(find.text(UserStorage.l10n.journalReminderScheduleError),
        findsOneWidget);
  });

  testWidgets(
      'refreshes permission on AppLifecycleState.resumed and re-syncs schedule',
      (tester) async {
    const initial = JournalReminderSettings(
      enabled: true,
      hour: 21,
      minute: 0,
      weekdays: {1, 3, 5},
    );
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      JournalReminderService.storageKey: initial.toJsonString(),
    });
    await UserStorage.initL10n();

    final backend = _FakeBackend(notificationsEnabled: false);
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await pumpPage(tester, service);

    expect(find.byKey(const ValueKey('journal-reminder-permission-banner')),
        findsOneWidget);
    expect(backend.scheduledIds, isEmpty);

    // Simulate user enabling notifications in system settings and returning.
    backend.notificationsEnabled = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journal-reminder-permission-banner')),
        findsNothing);
    expect(backend.scheduledIds, [91001, 91003, 91005]);
  });

  testWidgets(
      'flushes modified custom prompt on back navigation before popping',
      (tester) async {
    final backend = _FakeBackend(notificationsEnabled: true);
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const ValueKey('open-reminder-settings'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          JournalReminderSettingsPage(service: service),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open-reminder-settings')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    final promptField =
        find.byKey(const ValueKey('journal-reminder-prompt-field'));
    await tester.ensureVisible(promptField);
    await tester.pumpAndSettle();
    await tester.enterText(promptField, '  What made today meaningful?  ');

    // Trigger system back without submitting or unfocusing the text field.
    await tester.binding.handlePopRoute();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('open-reminder-settings')), findsOneWidget);
    final persisted = await service.loadSettings();
    expect(persisted.customPrompt, 'What made today meaningful?');
  });

  testWidgets('shows feedback when tapping the last active weekday chip',
      (tester) async {
    const initial = JournalReminderSettings(
      enabled: true,
      hour: 21,
      minute: 0,
      weekdays: {1},
    );
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      JournalReminderService.storageKey: initial.toJsonString(),
    });
    await UserStorage.initL10n();

    final backend = _FakeBackend(notificationsEnabled: true);
    final service = JournalReminderService.forTesting(
      backend: backend,
      now: () => DateTime(2026, 5, 18, 10, 0),
    );

    await pumpPage(tester, service);

    final monChip = find.byKey(const ValueKey('journal-reminder-day-1'));
    await tester.ensureVisible(monChip);
    await tester.pumpAndSettle();
    await tester.tap(monChip);
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.journalReminderMinOneDaySelected),
      findsOneWidget,
    );
    final monSemantics = tester.widget<Semantics>(
      find.ancestor(of: monChip, matching: find.byType(Semantics)).first,
    );
    expect(monSemantics.properties.selected, isTrue);
  });
}
