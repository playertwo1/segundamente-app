import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:memex/utils/logger.dart';

/// Android alarm that starts a background Dart task at a chosen time.
///
/// WorkManager alone is held back while the app goes unused, so work the
/// person expects at a set time also needs this. The task must not repeat what
/// it already sent: its WorkManager job stays as a backup.
class TaskAlarm {
  const TaskAlarm();

  @visibleForTesting
  static const channel = MethodChannel('com.memexlab.memex/task_alarm');

  Future<void> schedule(String task, DateTime at) => _invoke(
        'schedule',
        {'task': task, 'atMillis': at.millisecondsSinceEpoch},
      );

  Future<void> cancel(String task) => _invoke('cancel', {'task': task});

  Future<void> _invoke(String method, Map<String, Object> arguments) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await channel.invokeMethod<void>(method, arguments);
    } catch (e, st) {
      getLogger('TaskAlarm').warning('$method failed', e, st);
    }
  }
}
