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
  Future<List<ActiveNotification>> getActiveNotifications() async => active;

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
          items: [item],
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
    expect(find.text('A notificação ainda não foi entregue'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reminder_test')));
    await tester.pumpAndSettle();

    expect(backend.shown, [TodoAlarmService.testPayload]);
    expect(backend.permissionRequests, 0);
    expect(find.text('Aviso de teste publicado. Não é uma tarefa.'),
        findsOneWidget);
  });
}
