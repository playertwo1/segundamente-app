import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_message_notifier.dart';

void main() {
  test('posts notification once when app is in background on Android',
      () async {
    var calls = 0;
    String? capturedPayload;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => AppLifecycleState.paused,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        calls++;
        capturedPayload = payload;
      },
    );

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: 'Yaoyao',
      body: 'Oi!',
    );

    expect(outcome, PersonaNotificationOutcome.posted);
    expect(calls, 1);
    expect(capturedPayload, 'persona:yaoyao');
  });

  test('suppresses notification intentionally when app is in foreground',
      () async {
    var calls = 0;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => AppLifecycleState.resumed,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        calls++;
      },
    );

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: 'Yaoyao',
      body: 'Oi!',
    );

    expect(outcome, PersonaNotificationOutcome.suppressedForeground);
    expect(calls, 0);
  });

  test('suppresses notification on non-Android platforms', () async {
    var calls = 0;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => false,
      lifecycleState: () => AppLifecycleState.paused,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        calls++;
      },
    );

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: 'Yaoyao',
      body: 'Oi!',
    );

    expect(outcome, PersonaNotificationOutcome.suppressedUnsupportedPlatform);
    expect(calls, 0);
  });

  test('returns failed when notifications are disabled or plugin throws',
      () async {
    final disabledNotifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => AppLifecycleState.paused,
      areNotificationsEnabled: () async => false,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {},
    );

    expect(
      await disabledNotifier.notify(
        characterId: 'yaoyao',
        characterName: 'Yaoyao',
        body: 'Oi!',
      ),
      PersonaNotificationOutcome.failed,
    );

    final throwingNotifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => AppLifecycleState.paused,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        throw StateError('channel blocked');
      },
    );

    expect(
      await throwingNotifier.notify(
        characterId: 'yaoyao',
        characterName: 'Yaoyao',
        body: 'Oi!',
      ),
      PersonaNotificationOutcome.failed,
    );
  });

  test('returns failed when persona_messages channel is disabled', () async {
    var calls = 0;
    final channelBlockedNotifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => AppLifecycleState.paused,
      areNotificationsEnabled: () async => true,
      getNotificationChannels: () async => const [
        AndroidNotificationChannel(
          PersonaMessageNotifier.channelId,
          'Persona messages',
          importance: Importance.none,
        ),
      ],
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        calls++;
      },
    );

    final outcome = await channelBlockedNotifier.notify(
      characterId: 'yaoyao',
      characterName: 'Yaoyao',
      body: 'Oi!',
    );

    expect(outcome, PersonaNotificationOutcome.failed);
    expect(calls, 0);
  });
}
