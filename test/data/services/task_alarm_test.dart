import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/task_alarm.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(TaskAlarm.channel, (call) async {
      calls.add(call);
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(TaskAlarm.channel, null));

  test('schedules a task at the exact instant and cancels it', () async {
    final at = DateTime(2027, 1, 1, 9);
    await const TaskAlarm().schedule('a_task', at);
    await const TaskAlarm().cancel('a_task');
    expect(calls.map((c) => c.method), ['schedule', 'cancel']);
    expect(calls.first.arguments, {
      'task': 'a_task',
      'atMillis': at.millisecondsSinceEpoch,
    });
    expect(calls.last.arguments, {'task': 'a_task'});
  });

  test('a failing alarm does not break the WorkManager backup', () async {
    messenger.setMockMethodCallHandler(
      TaskAlarm.channel,
      (_) async => throw PlatformException(code: 'boom'),
    );
    await const TaskAlarm().schedule('a_task', DateTime(2027, 1, 1, 9));
    messenger.setMockMethodCallHandler(TaskAlarm.channel, null);
    await const TaskAlarm().cancel('a_task');
  });

  group('briefing alarm', () {
    // 10:00 in São Paulo: the 9:00 briefing has passed, the 14:00 one has not.
    final now = DateTime.utc(2026, 12, 31, 13);
    late ActiveAssistantSettings stored;

    ActiveAssistantService service() => ActiveAssistantService.forTesting(
          clock: () => now,
          getUserId: () async => 'u1',
          loadSettings: () async => stored,
          saveSettings: (value) async => stored = value,
        );

    int millis(DateTime at) => at.millisecondsSinceEpoch;

    setUp(() => stored = ActiveAssistantSettings());

    test('points at the next briefing', () async {
      await service().scheduleNextBriefing();
      expect(calls.single.arguments, {
        'task': activeAssistantNoticeTask,
        'atMillis': millis(DateTime.utc(2026, 12, 31, 17)),
      });
    });

    test('follows a changed time', () async {
      await service().saveSettings(
        stored.copyWith(afternoonBriefingMinutes: 15 * 60),
      );
      expect(
        calls.single.arguments['atMillis'],
        millis(DateTime.utc(2026, 12, 31, 18)),
      );
    });

    test('skips a briefing inside the silence', () async {
      await service().silenceFor(const Duration(hours: 12));
      expect(
        calls.single.arguments['atMillis'],
        millis(DateTime.utc(2027, 1, 1, 12)),
      );
    });

    test('is removed when both briefings are off', () async {
      await service().saveSettings(
        stored.copyWith(
          morningBriefingEnabled: false,
          afternoonBriefingEnabled: false,
        ),
      );
      expect(calls.single.method, 'cancel');
    });
  });
}
