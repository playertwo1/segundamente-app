import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/reminder_diagnosis.dart';

TodoItem _task(String id) => TodoItem(
      id: id,
      text: id,
      due: '2026-11-16 09:00',
      dueDate: '2026-11-16',
      dueTime: '09:00',
      alertMinutes: 20,
      done: false,
      createdAt: '2026-11-15T08:00:00Z',
    );

ReminderPlatformFacts _facts({
  bool supported = true,
  bool? notifications = true,
  bool? channel = true,
  bool? exact = true,
  Set<String> pending = const {},
  bool pendingReadable = true,
  Set<String> delivered = const {},
  bool activeReadable = true,
}) =>
    ReminderPlatformFacts(
      supported: supported,
      notificationsEnabled: notifications,
      channelEnabled: channel,
      exactAlarmsEnabled: exact,
      pendingTaskIds: pending,
      pendingReadable: pendingReadable,
      deliveredTaskIds: delivered,
      activeReadable: activeReadable,
    );

void main() {
  final now = DateTime.utc(2026, 11, 15, 12);

  ReminderDiagnosis run(
    ReminderPlatformFacts facts, {
    bool syncKnown = true,
    bool syncFailed = false,
    Set<String> synced = const {},
  }) =>
      diagnoseReminders(
        items: [_task('local'), _task('remote')],
        syncKnown: syncKnown,
        syncFailed: syncFailed,
        isSynced: synced.contains,
        facts: facts,
        now: now,
      );

  test('test is allowed only when notifications and the channel are on', () {
    expect(run(_facts()).canTest, isTrue);
    expect(run(_facts(notifications: false)).canTest, isFalse);
    expect(run(_facts(channel: false)).canTest, isFalse);
    expect(run(_facts(exact: false)).canTest, isTrue);
    expect(run(_facts(notifications: null)).canTest, isFalse);
    expect(run(_facts(supported: false)).canTest, isFalse);
  });

  test('separates a known alarm from a delivered notice', () {
    final row = run(
      _facts(pending: {'local'}, delivered: {'remote'}),
    ).tasks.firstWhere((task) => task.id == 'local');
    final other = run(
      _facts(pending: {'local'}, delivered: {'remote'}),
    ).tasks.firstWhere((task) => task.id == 'remote');

    expect(row.schedule, ReminderCheck.yes);
    expect(row.scheduledAt, isNotNull);
    expect(row.delivered, ReminderCheck.no);
    expect(other.schedule, ReminderCheck.no);
    expect(other.delivered, ReminderCheck.yes);
  });

  test('sync failure does not mark an unsynced task as received', () {
    final diagnosis = run(_facts(), syncFailed: true, synced: {'remote'});
    expect(diagnosis.syncFailed, isTrue);
    expect(
      diagnosis.tasks.firstWhere((task) => task.id == 'local').origin,
      ReminderOrigin.local,
    );
    expect(
      diagnosis.tasks.firstWhere((task) => task.id == 'remote').origin,
      ReminderOrigin.received,
    );
  });

  test('unknown platform state stays unverified', () {
    final diagnosis = run(
      _facts(
        notifications: null,
        channel: null,
        exact: null,
        pendingReadable: false,
        activeReadable: false,
      ),
      syncKnown: false,
    );
    final row = diagnosis.tasks.singleWhere((task) => task.id == 'local');
    expect(diagnosis.notifications, ReminderTri.unverified);
    expect(diagnosis.channel, ReminderTri.unverified);
    expect(row.origin, ReminderOrigin.unverified);
    expect(row.schedule, ReminderCheck.unverified);
    expect(row.delivered, ReminderCheck.unverified);
    expect(diagnosis.canTest, isFalse);
  });
}
