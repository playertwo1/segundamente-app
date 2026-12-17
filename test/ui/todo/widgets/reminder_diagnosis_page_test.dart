import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/todo/widgets/reminder_diagnosis_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _Backend implements TodoAlarmBackend {
  bool? notifications = true;
  bool? channel = true;
  bool? exact = true;
  Object? getActiveError;
  final pending = <PendingNotificationRequest>[];
  final active = <ActiveNotification>[];
  final shown = <String>[];
  var permissionRequests = 0;

  @override
  bool get isSupported => true;

  @override
  Future<bool?> initialize({required TodoAlarmActionHandler onAction}) async =>
      true;

  @override
  Future<NotificationAppLaunchDetails?>
      getNotificationAppLaunchDetails() async =>
          const NotificationAppLaunchDetails(false);

  @override
  Future<TodoAlarmStatus> readStatus({required String channelId}) async =>
      TodoAlarmStatus.ready;

  @override
  Future<bool?> areNotificationsEnabled() async => notifications;

  @override
  Future<bool?> exactAlarmsEnabled() async => exact;

  @override
  Future<bool?> channelEnabled({required String channelId}) async => channel;

  @override
  Future<bool?> openAppNotificationSettings() async => true;

  @override
  Future<bool?> requestNotificationsPermission() async {
    permissionRequests += 1;
    return true;
  }

  @override
  Future<bool?> requestExactAlarmsPermission() async => true;

  @override
  Future<List<PendingNotificationRequest>>
      pendingNotificationRequests() async => pending;

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async {
    if (getActiveError != null) throw getActiveError!;
    return active;
  }

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationDetails notificationDetails,
    required String payload,
  }) async {
    shown.add(payload);
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required String payload,
  }) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  testWidgets('test reminder posts a notice and does not create a task',
      (tester) async {
    final backend = _Backend();
    final alarms = TodoAlarmService.forTesting(backend: backend);
    const item = TodoItem(
      id: 'local-1',
      text: 'Regar a planta',
      due: '2026-11-16 09:00',
      dueDate: '2026-11-16',
      dueTime: '09:00',
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ReminderDiagnosisPage(
          items: const [item],
          syncKnown: true,
          syncFailed: false,
          isSynced: (_) => false,
          alarms: alarms,
          now: () => DateTime.utc(2026, 11, 15, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tarefa local'), findsOneWidget);
    expect(find.text('Nenhum alarme agendado'), findsOneWidget);
    expect(find.text('A notificação não está na bandeja'), findsOneWidget);
    expect(find.text('A notificação ainda não foi entregue'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('reminder_test')));
    await tester.pumpAndSettle();

    expect(backend.shown, [TodoAlarmService.testPayload]);
    expect(backend.permissionRequests, 0);
    expect(find.text('Aviso de teste publicado. Não é uma tarefa.'),
        findsOneWidget);
  });

  testWidgets(
      'shows active notification in tray and reports current absence after dismissal',
      (tester) async {
    final backend = _Backend();
    final alarms = TodoAlarmService.forTesting(backend: backend);
    const item = TodoItem(
      id: 'local-tray-1',
      text: 'Revisar pauta',
      due: '2026-11-16 09:00',
      dueDate: '2026-11-16',
      dueTime: '09:00',
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );
    final notificationId =
        TodoAlarmService.deterministicNotificationId(item.id);
    backend.active.add(
      ActiveNotification(
        id: notificationId,
        channelId: 'todo_reminders',
        title: 'Lembrete de tarefa',
        body: item.text,
      ),
    );

    Widget buildPage(Key key) => MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReminderDiagnosisPage(
            key: key,
            items: const [item],
            syncKnown: true,
            syncFailed: false,
            isSynced: (_) => false,
            alarms: alarms,
            now: () => DateTime.utc(2026, 11, 15, 12),
          ),
        );

    await tester.pumpWidget(buildPage(const ValueKey('initial_active')));
    await tester.pumpAndSettle();

    expect(find.text('A notificação está na bandeja'), findsOneWidget);
    expect(find.text('Nenhum alarme agendado'), findsOneWidget);

    // Simulate the user dismissing the notification from the tray while the
    // task stays pending.
    backend.active.clear();
    await tester.pumpWidget(buildPage(const ValueKey('after_dismiss')));
    await tester.pumpAndSettle();

    expect(find.text('A notificação não está na bandeja'), findsOneWidget);
    expect(find.text('A notificação ainda não foi entregue'), findsNothing);
    expect(find.text('Nenhum alarme agendado'), findsOneWidget);
  });

  testWidgets('keeps scheduled alarm visible when tray check is unavailable',
      (tester) async {
    final backend = _Backend();
    final alarms = TodoAlarmService.forTesting(backend: backend);
    const item = TodoItem(
      id: 'local-unverified-1',
      text: 'Ligar para dentista',
      due: '2026-11-16 09:00',
      dueDate: '2026-11-16',
      dueTime: '09:00',
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );
    backend.pending.add(
      PendingNotificationRequest(
        TodoAlarmService.deterministicNotificationId(item.id),
        'Lembrete de tarefa',
        item.text,
        'todoAlarm:${item.id}',
      ),
    );
    backend.getActiveError = StateError('tray unavailable');

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ReminderDiagnosisPage(
          items: const [item],
          syncKnown: true,
          syncFailed: false,
          isSynced: (_) => false,
          alarms: alarms,
          now: () => DateTime.utc(2026, 11, 15, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Alarme agendado para'), findsOneWidget);
    expect(find.text('Não foi possível verificar a bandeja'), findsOneWidget);
    expect(find.text('A notificação ainda não foi entregue'), findsNothing);
  });

  testWidgets('renders all three tray states in English', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    final backend = _Backend();
    final alarms = TodoAlarmService.forTesting(backend: backend);
    const activeItem = TodoItem(
      id: 'en-active',
      text: 'Water plants',
      due: '2026-11-16 09:00',
      dueDate: '2026-11-16',
      dueTime: '09:00',
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );
    const absentItem = TodoItem(
      id: 'en-absent',
      text: 'Buy coffee',
      due: '2026-11-16 10:00',
      dueDate: '2026-11-16',
      dueTime: '10:00',
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );
    backend.active.add(
      ActiveNotification(
        id: TodoAlarmService.deterministicNotificationId(activeItem.id),
        channelId: 'todo_reminders',
        title: 'Task reminder',
        body: activeItem.text,
      ),
    );

    Widget buildEnPage(Key key) => MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReminderDiagnosisPage(
            key: key,
            items: const [activeItem, absentItem],
            syncKnown: true,
            syncFailed: false,
            isSynced: (_) => false,
            alarms: alarms,
            now: () => DateTime.utc(2026, 11, 15, 12),
          ),
        );

    await tester.pumpWidget(buildEnPage(const ValueKey('en_readable')));
    await tester.pumpAndSettle();

    expect(find.text('Notification is in the tray'), findsOneWidget);
    expect(find.text('Notification is not in the tray'), findsOneWidget);
    expect(find.text('Notification has not been delivered'), findsNothing);

    backend.getActiveError = StateError('tray unavailable');
    await tester.pumpWidget(buildEnPage(const ValueKey('en_unverified')));
    await tester.pumpAndSettle();

    expect(find.text('Could not check the tray'), findsNWidgets(2));
  });

  testWidgets(
      'distinguishes approximate mode guidance from blocked notifications guidance',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    final backend = _Backend()
      ..notifications = true
      ..channel = true
      ..exact = false;
    final alarms = TodoAlarmService.forTesting(backend: backend);

    Widget buildPage(Key key) => MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReminderDiagnosisPage(
            key: key,
            items: const [],
            syncKnown: true,
            syncFailed: false,
            isSynced: (_) => false,
            alarms: alarms,
            now: () => DateTime.utc(2026, 11, 15, 12),
          ),
        );

    await tester.pumpWidget(buildPage(const ValueKey('approximate_mode')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Reminders are active in approximate mode. Turn on exact alarms so they fire on time.',
      ),
      findsOneWidget,
    );

    backend.notifications = false;
    await tester.pumpWidget(buildPage(const ValueKey('blocked_mode')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Reminders are active in approximate mode. Turn on exact alarms so they fire on time.',
      ),
      findsNothing,
    );
    expect(
      find.textContaining('Turn on notifications for this app.'),
      findsOneWidget,
    );
  });
}
