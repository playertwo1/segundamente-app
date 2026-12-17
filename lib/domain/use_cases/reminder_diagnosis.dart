import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';

enum ReminderTri { on, off, unverified }

enum ReminderOrigin { local, received, unverified }

enum ReminderCheck { yes, no, unverified }

enum ReminderTestResult { posted, blocked, unverified, unsupported }

enum ReminderSchedulingMode {
  exact,
  approximate,
  blocked,
  unverified,
  unsupported,
}

class ReminderTaskRow {
  const ReminderTaskRow({
    required this.id,
    required this.text,
    required this.origin,
    required this.schedule,
    required this.scheduledAt,
    required this.inTray,
  });

  final String id;
  final String text;
  final ReminderOrigin origin;
  final ReminderCheck schedule;
  final DateTime? scheduledAt;

  /// Current presence in the notification tray (`getActiveNotifications`).
  /// [ReminderCheck.no] means the tray was readable and the notification is
  /// absent right now (never fired, or fired and dismissed); it does not mean
  /// delivery failed historically.
  final ReminderCheck inTray;
}

class ReminderPlatformFacts {
  const ReminderPlatformFacts({
    required this.supported,
    required this.notificationsEnabled,
    required this.channelEnabled,
    required this.exactAlarmsEnabled,
    required this.pendingTaskIds,
    required this.pendingReadable,
    required this.activeTaskIds,
    required this.activeReadable,
  });

  const ReminderPlatformFacts.unsupported()
      : supported = false,
        notificationsEnabled = null,
        channelEnabled = null,
        exactAlarmsEnabled = null,
        pendingTaskIds = const {},
        pendingReadable = false,
        activeTaskIds = const {},
        activeReadable = false;

  final bool supported;
  final bool? notificationsEnabled;
  final bool? channelEnabled;
  final bool? exactAlarmsEnabled;
  final Set<String> pendingTaskIds;
  final bool pendingReadable;

  /// Task IDs whose notification is currently active in the tray on the
  /// reminders channel (`getActiveNotifications`). Dismissed notifications are
  /// not included.
  final Set<String> activeTaskIds;
  final bool activeReadable;
}

class ReminderDiagnosis {
  const ReminderDiagnosis({
    required this.supported,
    required this.notifications,
    required this.channel,
    required this.exactAlarms,
    required this.syncFailed,
    required this.tasks,
  });

  final bool supported;
  final ReminderTri notifications;
  final ReminderTri channel;
  final ReminderTri exactAlarms;
  final bool syncFailed;
  final List<ReminderTaskRow> tasks;

  /// An immediate test does not need an exact alarm. It does need a known,
  /// open notification channel.
  bool get canTest =>
      supported && notifications == ReminderTri.on && channel == ReminderTri.on;

  /// Distinguishes reminders active in exact mode, active in approximate mode
  /// (exact alarms denied while notifications and channel remain on), and
  /// blocked (notifications or channel off).
  ReminderSchedulingMode get schedulingMode {
    if (!supported) return ReminderSchedulingMode.unsupported;
    if (notifications == ReminderTri.off || channel == ReminderTri.off) {
      return ReminderSchedulingMode.blocked;
    }
    if (notifications == ReminderTri.unverified ||
        channel == ReminderTri.unverified ||
        exactAlarms == ReminderTri.unverified) {
      return ReminderSchedulingMode.unverified;
    }
    if (exactAlarms == ReminderTri.off) {
      return ReminderSchedulingMode.approximate;
    }
    return ReminderSchedulingMode.exact;
  }
}

ReminderTri _tri(bool? value) => switch (value) {
      true => ReminderTri.on,
      false => ReminderTri.off,
      null => ReminderTri.unverified,
    };

ReminderDiagnosis diagnoseReminders({
  required List<TodoItem> items,
  required bool syncKnown,
  required bool syncFailed,
  required bool Function(String id) isSynced,
  required ReminderPlatformFacts facts,
  required DateTime now,
}) {
  final rows = <ReminderTaskRow>[];
  for (final item in items) {
    if (item.done || item.isTombstoned || !item.hasAlarmTime) continue;
    final ReminderOrigin origin;
    if (!syncKnown) {
      origin = ReminderOrigin.unverified;
    } else if (isSynced(item.id)) {
      origin = ReminderOrigin.received;
    } else {
      origin = ReminderOrigin.local;
    }

    final ReminderCheck schedule;
    DateTime? scheduledAt;
    if (!facts.pendingReadable) {
      schedule = ReminderCheck.unverified;
    } else if (facts.pendingTaskIds.contains(item.id)) {
      schedule = ReminderCheck.yes;
      scheduledAt = TodoScheduleCalculator.alarmDateTimeFor(
        dueDate: item.dueDate,
        dueTime: item.dueTime,
        timeZone: item.timeZone,
        alertMinutes: item.alertMinutes,
        snoozedUntil: item.snoozedUntil,
        now: now,
      );
    } else {
      schedule = ReminderCheck.no;
    }

    final ReminderCheck inTray;
    if (!facts.activeReadable) {
      inTray = ReminderCheck.unverified;
    } else if (facts.activeTaskIds.contains(item.id)) {
      inTray = ReminderCheck.yes;
    } else {
      inTray = ReminderCheck.no;
    }

    rows.add(
      ReminderTaskRow(
        id: item.id,
        text: item.text,
        origin: origin,
        schedule: schedule,
        scheduledAt: scheduledAt,
        inTray: inTray,
      ),
    );
  }

  if (!facts.supported) {
    return ReminderDiagnosis(
      supported: false,
      notifications: ReminderTri.unverified,
      channel: ReminderTri.unverified,
      exactAlarms: ReminderTri.unverified,
      syncFailed: syncKnown && syncFailed,
      tasks: rows,
    );
  }

  return ReminderDiagnosis(
    supported: true,
    notifications: _tri(facts.notificationsEnabled),
    channel: _tri(facts.channelEnabled),
    exactAlarms: _tri(facts.exactAlarmsEnabled),
    syncFailed: syncKnown && syncFailed,
    tasks: rows,
  );
}
