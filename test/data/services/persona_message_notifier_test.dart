import 'dart:ui' show AppLifecycleState;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/domain/models/persona_daily_message.dart';

class _CapturedShow {
  const _CapturedShow({
    required this.id,
    required this.title,
    required this.body,
    required this.details,
    required this.payload,
  });

  final int id;
  final String title;
  final String body;
  final NotificationDetails details;
  final String payload;
}

void main() {
  final now = DateTime(2026, 7, 13, 21, 30);

  test(
      'notify posts private notification with neutral text and messageId payload',
      () async {
    final captured = <_CapturedShow>[];
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleStateProvider: () => AppLifecycleState.paused,
      neutralBodyProvider: () => 'You have a new message',
      channelNameProvider: () => 'Persona messages',
      clock: () => now,
      statusReader: () async => const PersonaDailyNotificationStatus(
        notificationsEnabled: true,
        channelEnabled: true,
      ),
      showHandler: ({
        required int id,
        required String title,
        required String body,
        required NotificationDetails notificationDetails,
        required String payload,
      }) async {
        captured.add(
          _CapturedShow(
            id: id,
            title: title,
            body: body,
            details: notificationDetails,
            payload: payload,
          ),
        );
      },
    );

    final posted = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
      timestamp: now,
    );

    expect(posted, isTrue);
    expect(captured, hasLength(1));
    final call = captured.single;
    expect(call.title, '瑶瑶');
    expect(call.body, 'You have a new message');
    expect(call.payload, 'persona:yaoyao:42');

    final android = call.details.android!;
    expect(android.channelId, PersonaMessageNotifier.channelId);
    expect(android.channelName, 'Persona messages');
    expect(android.visibility, NotificationVisibility.private);
    expect(android.category, AndroidNotificationCategory.message);

    final style = android.styleInformation! as MessagingStyleInformation;
    expect(style.conversationTitle, '瑶瑶');
    expect(style.messages, hasLength(1));
    expect(style.messages!.single.text, 'You have a new message');
  });

  test('notify skips when app is in foreground (resumed)', () async {
    var showCalls = 0;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleStateProvider: () => AppLifecycleState.resumed,
      statusReader: () async => const PersonaDailyNotificationStatus(
        notificationsEnabled: true,
        channelEnabled: true,
      ),
      showHandler: ({
        required int id,
        required String title,
        required String body,
        required NotificationDetails notificationDetails,
        required String payload,
      }) async {
        showCalls++;
      },
    );

    final posted = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(posted, isFalse);
    expect(showCalls, 0);
  });

  test('notify skips when notifications or channel are disabled', () async {
    var showCalls = 0;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleStateProvider: () => AppLifecycleState.paused,
      statusReader: () async => const PersonaDailyNotificationStatus(
        notificationsEnabled: true,
        channelEnabled: false,
      ),
      showHandler: ({
        required int id,
        required String title,
        required String body,
        required NotificationDetails notificationDetails,
        required String payload,
      }) async {
        showCalls++;
      },
    );

    final posted = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(posted, isFalse);
    expect(showCalls, 0);
  });

  test('notify skips on non-Android platforms', () async {
    var showCalls = 0;
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => false,
      lifecycleStateProvider: () => AppLifecycleState.paused,
      showHandler: ({
        required int id,
        required String title,
        required String body,
        required NotificationDetails notificationDetails,
        required String payload,
      }) async {
        showCalls++;
      },
    );

    final posted = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(posted, isFalse);
    expect(showCalls, 0);
  });

  test('showDailyNotification uses private visibility and exact payload',
      () async {
    final captured = <_CapturedShow>[];
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      showHandler: ({
        required int id,
        required String title,
        required String body,
        required NotificationDetails notificationDetails,
        required String payload,
      }) async {
        captured.add(
          _CapturedShow(
            id: id,
            title: title,
            body: body,
            details: notificationDetails,
            payload: payload,
          ),
        );
      },
    );

    final posted = await notifier.showDailyNotification(
      id: 2000001001,
      characterId: 'aria',
      characterName: 'Aria',
      title: 'Aria',
      neutralBody: 'Você recebeu uma nova mensagem',
      payload: PersonaMessageNotifier.buildPayload(
        characterId: 'aria',
        messageId: 99,
      ),
      channelName: 'Mensagens das personas',
      timestamp: now,
    );

    expect(posted, isTrue);
    expect(captured, hasLength(1));
    expect(captured.single.id, 2000001001);
    expect(captured.single.body, 'Você recebeu uma nova mensagem');
    expect(captured.single.payload, 'persona:aria:99');
    expect(
      captured.single.details.android?.visibility,
      NotificationVisibility.private,
    );
  });
}
