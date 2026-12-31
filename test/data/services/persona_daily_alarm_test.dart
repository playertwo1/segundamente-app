import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const alarm = PersonaDailyAlarm();

  tearDown(
    () => messenger.setMockMethodCallHandler(PersonaDailyAlarm.channel, null),
  );

  test('schedules the alarm at the exact instant and cancels it', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(PersonaDailyAlarm.channel, (call) async {
      calls.add(call);
      return null;
    });
    final at = DateTime(2027, 1, 1, 9);
    await alarm.schedule(at);
    await alarm.cancel();
    expect(calls.map((c) => c.method), ['schedule', 'cancel']);
    expect(calls.first.arguments, at.millisecondsSinceEpoch);
  });

  test('a failing alarm does not break the WorkManager backup', () async {
    messenger.setMockMethodCallHandler(
      PersonaDailyAlarm.channel,
      (_) async => throw PlatformException(code: 'boom'),
    );
    await alarm.schedule(DateTime(2027, 1, 1, 9));
    messenger.setMockMethodCallHandler(PersonaDailyAlarm.channel, null);
    await alarm.cancel();
  });
}
