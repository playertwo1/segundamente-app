import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/reminder_diagnosis.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';

class ReminderDiagnosisPage extends StatefulWidget {
  const ReminderDiagnosisPage({
    super.key,
    required this.items,
    required this.syncKnown,
    required this.syncFailed,
    required this.isSynced,
    this.alarms,
    DateTime Function()? now,
  }) : _now = now;

  final List<TodoItem> items;
  final bool syncKnown;
  final bool syncFailed;
  final bool Function(String id) isSynced;
  final TodoAlarmService? alarms;
  final DateTime Function()? _now;

  @override
  State<ReminderDiagnosisPage> createState() => _ReminderDiagnosisPageState();
}

class _ReminderDiagnosisPageState extends State<ReminderDiagnosisPage> {
  ReminderDiagnosis? _diagnosis;
  ReminderTestResult? _testResult;
  var _busy = false;

  TodoAlarmService get _alarms => widget.alarms ?? TodoAlarmService.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final facts = await _alarms.inspect(widget.items.map((item) => item.id));
    if (!mounted) return;
    setState(() {
      _diagnosis = diagnoseReminders(
        items: widget.items,
        syncKnown: widget.syncKnown,
        syncFailed: widget.syncFailed,
        isSynced: widget.isSynced,
        facts: facts,
        now: widget._now?.call() ?? DateTime.now(),
      );
    });
  }

  Future<void> _test() async {
    final l10n = UserStorage.l10n;
    setState(() => _busy = true);
    final result = await _alarms.postTestReminder(
      title: l10n.reminderTestTitle,
      body: l10n.reminderTestBody,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _testResult = result;
    });
  }

  Future<void> _cancelTest() async {
    setState(() => _busy = true);
    await _alarms.cancelTestReminder();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _testResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final diagnosis = _diagnosis;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reminderDiagnosisTitle)),
      body: diagnosis == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  _triLine(
                    l10n.reminderNotificationsLabel,
                    diagnosis.notifications,
                    l10n,
                  ),
                  key: const ValueKey('reminder_notifications'),
                ),
                const SizedBox(height: 8),
                Text(
                  _triLine(
                    l10n.reminderChannelLabel,
                    diagnosis.channel,
                    l10n,
                  ),
                  key: const ValueKey('reminder_channel'),
                ),
                const SizedBox(height: 8),
                Text(
                  _triLine(
                      l10n.reminderExactLabel, diagnosis.exactAlarms, l10n),
                  key: const ValueKey('reminder_exact'),
                ),
                const SizedBox(height: 12),
                Text(
                  _guidance(diagnosis, l10n),
                  key: const ValueKey('reminder_guidance'),
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                if (diagnosis.syncFailed) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.reminderSyncFailed,
                    key: const ValueKey('reminder_sync_failed'),
                  ),
                ],
                const SizedBox(height: 16),
                for (final row in diagnosis.tasks) ...[
                  Text(
                    row.text,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    _origin(row, l10n),
                    key: ValueKey('reminder_task_${row.id}_origin'),
                  ),
                  Text(
                    _schedule(row, l10n, context),
                    key: ValueKey('reminder_task_${row.id}_schedule'),
                  ),
                  Text(
                    _inTray(row, l10n),
                    key: ValueKey('reminder_task_${row.id}_in_tray'),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  key: const ValueKey('reminder_test'),
                  onPressed: _busy || !diagnosis.canTest ? null : _test,
                  child: Text(l10n.reminderTestButton),
                ),
                if (_testResult == ReminderTestResult.posted) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.reminderTestPosted,
                    key: const ValueKey('reminder_test_posted'),
                  ),
                  TextButton(
                    key: const ValueKey('reminder_test_cancel'),
                    onPressed: _busy ? null : _cancelTest,
                    child: Text(l10n.reminderTestCancel),
                  ),
                ],
              ],
            ),
    );
  }
}

String _triLine(String label, ReminderTri value, AppLocalizations l10n) {
  final state = switch (value) {
    ReminderTri.on => l10n.reminderStateOn,
    ReminderTri.off => l10n.reminderStateOff,
    ReminderTri.unverified => l10n.reminderStateUnverified,
  };
  return '$label: $state';
}

String _guidance(ReminderDiagnosis diagnosis, AppLocalizations l10n) {
  if (!diagnosis.supported) return l10n.reminderUnsupported;
  if (diagnosis.schedulingMode == ReminderSchedulingMode.approximate) {
    return l10n.reminderGuideApproximate;
  }
  final blocked = <String>[
    if (diagnosis.notifications == ReminderTri.off)
      l10n.reminderGuideNotifications,
    if (diagnosis.channel == ReminderTri.off) l10n.reminderGuideChannel,
    if (diagnosis.exactAlarms == ReminderTri.off) l10n.reminderGuideExact,
  ];
  if (diagnosis.notifications == ReminderTri.unverified ||
      diagnosis.channel == ReminderTri.unverified ||
      diagnosis.exactAlarms == ReminderTri.unverified) {
    blocked.add(l10n.reminderStateUnverified);
  }
  if (blocked.isEmpty) return l10n.reminderGuideReady;
  return blocked.join(' ');
}

String _origin(ReminderTaskRow row, AppLocalizations l10n) =>
    switch (row.origin) {
      ReminderOrigin.local => l10n.reminderOriginLocal,
      ReminderOrigin.received => l10n.reminderOriginReceived,
      ReminderOrigin.unverified => l10n.reminderStateUnverified,
    };

String _schedule(
  ReminderTaskRow row,
  AppLocalizations l10n,
  BuildContext context,
) {
  return switch (row.schedule) {
    ReminderCheck.unverified => l10n.reminderScheduleUnverified,
    ReminderCheck.no => l10n.reminderScheduleNone,
    ReminderCheck.yes => row.scheduledAt == null
        ? l10n.reminderScheduleUnverified
        : l10n.reminderScheduleAt(
            DateFormat.yMd(Localizations.localeOf(context).toString())
                .add_Hm()
                .format(row.scheduledAt!.toLocal()),
          ),
  };
}

String _inTray(ReminderTaskRow row, AppLocalizations l10n) =>
    switch (row.inTray) {
      ReminderCheck.yes => l10n.reminderInTray,
      ReminderCheck.no => l10n.reminderNotInTray,
      ReminderCheck.unverified => l10n.reminderTrayUnverified,
    };
