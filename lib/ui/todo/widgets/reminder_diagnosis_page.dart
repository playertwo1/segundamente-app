import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/reminder_diagnosis.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/ui/settings/widgets/persona_weekly_metrics_page.dart';
import 'package:memex/utils/logger.dart';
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

class _ReminderDiagnosisPageState extends State<ReminderDiagnosisPage>
    with WidgetsBindingObserver {
  static final _logger = getLogger('ReminderDiagnosisPage');

  ReminderDiagnosis? _diagnosis;
  ReminderTestResult? _testResult;
  var _busy = false;

  TodoAlarmService get _alarms => widget.alarms ?? TodoAlarmService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(initial: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) {
      _load();
    }
  }

  Future<void> _load({bool initial = false}) async {
    if (initial) {
      _busy = true;
    } else {
      if (!mounted) return;
      setState(() => _busy = true);
    }
    try {
      await _inspect();
    } catch (error, stackTrace) {
      _logger.warning('Could not load reminder diagnosis', error, stackTrace);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _inspect() async {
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
    try {
      final result = await _alarms.postTestReminder(
        title: l10n.reminderTestTitle,
        body: l10n.reminderTestBody,
      );
      if (!mounted) return;
      setState(() {
        _testResult = result;
      });
      if (result == ReminderTestResult.blocked ||
          result == ReminderTestResult.unverified) {
        await _inspect();
      }
    } catch (error, stackTrace) {
      _logger.warning('Could not post reminder test', error, stackTrace);
      if (mounted) {
        setState(() {
          _testResult = ReminderTestResult.unverified;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _cancelTest() async {
    setState(() => _busy = true);
    try {
      await _alarms.cancelTestReminder();
      if (!mounted) return;
      setState(() {
        _testResult = null;
      });
    } catch (error, stackTrace) {
      _logger.warning('Could not cancel reminder test', error, stackTrace);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final diagnosis = _diagnosis;
    return Scaffold(
      appBar: EditorialAppBar(
        title: l10n.reminderDiagnosisTitle,
        actions: [
          IconButton(
            key: const ValueKey('reminder_refresh'),
            tooltip: l10n.refresh,
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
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
                ...switch (_testResult) {
                  ReminderTestResult.posted => [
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
                  ReminderTestResult.blocked => [
                      const SizedBox(height: 8),
                      Text(
                        l10n.reminderTestBlocked,
                        key: const ValueKey('reminder_test_blocked'),
                        style: const TextStyle(color: AppColors.danger),
                      ),
                    ],
                  ReminderTestResult.unverified => [
                      const SizedBox(height: 8),
                      Text(
                        l10n.reminderTestUnverified,
                        key: const ValueKey('reminder_test_unverified'),
                        style: const TextStyle(color: AppColors.warning),
                      ),
                    ],
                  ReminderTestResult.unsupported => [
                      const SizedBox(height: 8),
                      Text(
                        l10n.reminderTestUnsupported,
                        key: const ValueKey('reminder_test_unsupported'),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  null => const <Widget>[],
                },
                const SizedBox(height: 16),
                const Divider(color: AppColors.divider),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('reminder_weekly_metrics_link'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PersonaWeeklyMetricsPage(
                          viewModel: PersonaWeeklyMetricsViewModel(
                            router: MemexRouter(),
                          ),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.analytics_outlined, size: 18),
                  label: Text(l10n.personaWeeklyMetricsTitle),
                ),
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
