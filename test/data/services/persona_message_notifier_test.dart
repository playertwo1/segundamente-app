import 'dart:ui' show AppLifecycleState;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/db/app_database.dart' show PersonaChatMessage;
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

  PersonaChatMessage chat(
    int id,
    bool fromPersona,
    String content,
    int minutesAgo, {
    String type = 'chat',
  }) =>
      PersonaChatMessage(
        id: id,
        characterId: 'yaoyao',
        isFromCharacter: fromPersona,
        content: content,
        isRead: false,
        timestamp: now.subtract(Duration(minutes: minutesAgo)),
        messageType: type,
        origin: 'conversation',
      );

  test(
      'notify shows the message and recent conversation, leaving the lock '
      'screen to the phone setting', () async {
    final captured = <_CapturedShow>[];
    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleStateProvider: () => AppLifecycleState.paused,
      neutralBodyProvider: () => 'You have a new message',
      channelNameProvider: () => 'Persona messages',
      clock: () => now,
      conversationLoader: (characterId, _) async => [
        // Newest first, as the chat service returns them.
        chat(43, true, 'Conta como foi? [Ver origem](memex://card/f1)', 0),
        chat(42, true, 'A reunião era **hoje**, né?', 0),
        chat(41, true, 'sorri', 5, type: 'action'),
        chat(40, false, 'Amanhã tenho reunião', 90),
        chat(39, true, 'Assunto antigo', 60 * 30),
      ],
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

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      avatarPath: 'asset://characters/advogado_diabo.png',
      messageId: 42,
      timestamp: now,
    );

    expect(outcome, PersonaNotificationOutcome.posted);
    expect(captured, hasLength(1));
    final call = captured.single;
    expect(call.title, '瑶瑶');
    expect(call.body, 'Conta como foi?');
    expect(call.payload, 'persona:yaoyao:42');

    final android = call.details.android!;
    expect(android.channelId, PersonaMessageNotifier.channelId);
    expect(android.channelName, 'Persona messages');
    expect(android.visibility, NotificationVisibility.private);
    expect(android.category, AndroidNotificationCategory.message);

    final style = android.styleInformation! as MessagingStyleInformation;
    expect(style.conversationTitle, '瑶瑶');
    expect(style.messages!.map((m) => m.text), [
      'Amanhã tenho reunião',
      'A reunião era hoje, né?',
      'Conta como foi?',
    ]);
    expect(style.messages!.map((m) => m.person?.name), [null, '瑶瑶', '瑶瑶']);
    expect(
      style.messages!.last.person!.icon!.data,
      'assets/characters/advogado_diabo.png',
    );
    expect(style.person.name, isNot('瑶瑶'));
  });

  for (final (name, loader)
      in <(String, Future<List<PersonaChatMessage>> Function(String, String?))>[
    ('is missing', (_, __) async => [chat(7, true, 'Outra conversa', 0)]),
    ('cannot be read', (_, __) async => throw StateError('locked')),
  ]) {
    test('falls back to the neutral text when the message $name', () async {
      final bodies = <String>[];
      final notifier = PersonaMessageNotifier.forTesting(
        isAndroid: () => true,
        lifecycleState: () => AppLifecycleState.paused,
        neutralBodyProvider: () => 'You have a new message',
        conversationLoader: loader,
        showNotification: ({
          required id,
          required title,
          required body,
          required notificationDetails,
          required payload,
        }) async =>
            bodies.add(body),
      );

      final outcome = await notifier.notify(
        characterId: 'yaoyao',
        characterName: 'Yaoyao',
        messageId: 42,
      );

      expect(outcome, PersonaNotificationOutcome.posted);
      expect(bodies, ['You have a new message']);
    });
  }

  test('posts notification once when app is in background on Android',
      () async {
    var calls = 0;
    String? capturedPayload;
    String? capturedBody;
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
        capturedBody = body;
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
    expect(capturedBody, 'Oi!');
  });

  test('suppresses notification intentionally when app is in foreground',
      () async {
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

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(outcome, PersonaNotificationOutcome.suppressedForeground);
    expect(showCalls, 0);
  });

  test('suppresses notification on non-Android platforms', () async {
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

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(outcome, PersonaNotificationOutcome.suppressedUnsupportedPlatform);
    expect(showCalls, 0);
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

  test('notify fails when statusReader reports channel disabled', () async {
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

    final outcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: '瑶瑶',
      messageId: 42,
    );

    expect(outcome, PersonaNotificationOutcome.failed);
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
