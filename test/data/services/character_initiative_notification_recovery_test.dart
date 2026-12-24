import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/app_action_service.dart';
import 'package:memex/data/services/character_initiative_notification_recovery.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/main.dart' show handleNotificationResponseForTesting;
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.setActiveAssistantSettings(
      ActiveAssistantSettings(quietHoursEnabled: false),
    );
    AppActionService.instance.consumeIfPending();
    AppActionService.instance.resetConsumed();
  });

  test(
      'persists minimal marker without body/name and recovers once across '
      'independent instances with idempotency', () async {
    var now = DateTime.utc(2026, 12, 20, 9, 0);
    final sent = <({String id, String name, String body})>[];

    // Instance 1: simulates WorkManager background isolate.
    final workerRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async =>
          PersonaNotificationOutcome.posted,
    );

    await workerRecovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-1',
    );
    now = now.add(const Duration(minutes: 5));
    await workerRecovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-2',
    );

    // Verify persisted marker is minimal (no body, no character name) and
    // keeps only the latest episode per character.
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(
      '${SharedPrefsInitiativeNotificationMarkerStore.keyPrefix}user-1',
    );
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, dynamic>;
    final pending = decoded['pending'] as Map<String, dynamic>;
    expect(pending.keys, ['yaoyao']);
    final markerJson = pending['yaoyao'] as Map<String, dynamic>;
    expect(markerJson.keys.toSet(), {'episodeId', 'createdAt'});
    expect(markerJson['episodeId'], 'ep-2');
    expect(raw.contains('Yaoyao'), isFalse);
    expect(raw.contains('Latest message'), isFalse);

    // Instance 2: independent instance simulating a new app process.
    final mainRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      characterNameLoader: (userId, characterId) async {
        expect(userId, 'user-1');
        expect(characterId, 'yaoyao');
        return 'Yaoyao';
      },
      messageLoader: (userId, characterId, episodeId) async {
        expect(userId, 'user-1');
        expect(characterId, 'yaoyao');
        expect(episodeId, 'ep-2');
        return const ResolvedInitiativeMessage.message('Latest message');
      },
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add((id: characterId, name: characterName, body: body));
        return PersonaNotificationOutcome.posted;
      },
    );

    await mainRecovery.recoverForUser('user-1');
    expect(sent, [(id: 'yaoyao', name: 'Yaoyao', body: 'Latest message')]);
    expect(await mainRecovery.pendingCountForUser('user-1'), 0);

    // Instance 3: another new process must respect persisted idempotency.
    final nextProcessRecovery =
        CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add((id: characterId, name: characterName, body: body));
        return PersonaNotificationOutcome.posted;
      },
    );
    await nextProcessRecovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-2',
    );
    await nextProcessRecovery.recoverForUser('user-1');
    expect(sent.length, 1);
  });

  test('falls back to safe generic notice when authorized lookup fails',
      () async {
    final sent = <({String id, String name, String body})>[];
    final writer = CharacterInitiativeNotificationRecovery.forTesting(
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async =>
          PersonaNotificationOutcome.posted,
    );
    await writer.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-fallback',
    );

    final reader = CharacterInitiativeNotificationRecovery.forTesting(
      characterNameLoader: (_, __) async => throw StateError('unavailable'),
      messageLoader: (_, __, ___) async => throw StateError('db closed'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add((id: characterId, name: characterName, body: body));
        return PersonaNotificationOutcome.posted;
      },
    );

    await reader.recoverForUser('user-1');
    expect(sent.length, 1);
    expect(sent.single.id, 'yaoyao');
    expect(sent.single.name, 'Segunda Mente');
    expect(sent.single.body, isNotEmpty);
  });

  test('skips notification when message was already read in chat', () async {
    var notifyCalls = 0;
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.alreadyRead(),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        notifyCalls++;
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-read',
    );
    await recovery.recoverForUser('user-1');

    expect(notifyCalls, 0);
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test('respects account isolation and expires stale markers', () async {
    final sent = <String>[];
    var now = DateTime.utc(2026, 12, 20, 9, 0);
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Private A'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add('$characterId:$body');
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-a',
      characterId: 'yaoyao',
      episodeId: 'ep-a',
    );

    await recovery.recoverForUser('user-b');
    expect(sent, isEmpty);
    expect(await recovery.pendingCountForUser('user-a'), 1);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(
        '${SharedPrefsInitiativeNotificationMarkerStore.keyPrefix}user-b',
      ),
      isNull,
    );

    now = now.add(const Duration(hours: 25));
    await recovery.recoverForUser('user-a');
    expect(sent, isEmpty);
    expect(await recovery.pendingCountForUser('user-a'), 0);
  });

  test(
      'preserves marker on resumed foreground suppression and posts once on '
      'real paused transition after unblock', () async {
    var lifecycle = AppLifecycleState.paused;
    var notificationsEnabled = false;
    var channelImportance = Importance.none;
    final postedPayloads = <String>[];

    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => lifecycle,
      areNotificationsEnabled: () async => notificationsEnabled,
      getNotificationChannels: () async => [
        AndroidNotificationChannel(
          PersonaMessageNotifier.channelId,
          'Persona messages',
          importance: channelImportance,
        ),
      ],
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        postedPayloads.add(payload);
      },
    );

    // 1. Blocked in background: never becomes posted.
    final initialOutcome = await notifier.notify(
      characterId: 'yaoyao',
      characterName: 'Yaoyao',
      body: 'Oi!',
    );
    expect(initialOutcome, PersonaNotificationOutcome.failed);
    expect(postedPayloads, isEmpty);

    final workerRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      notify: notifier.notify,
    );
    await workerRecovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-seq-1',
    );

    // 2. User enables notifications & channel, then opens app (resumed).
    notificationsEnabled = true;
    channelImportance = Importance.high;
    lifecycle = AppLifecycleState.resumed;

    final appRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      notify: notifier.notify,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Oi!'),
    );
    await appRecovery.recoverForUser('user-1');

    // Foreground suppression must NOT post AND must NOT discard the marker.
    expect(postedPayloads, isEmpty);
    expect(await appRecovery.pendingCountForUser('user-1'), 1);

    // 3. App goes to background (paused): re-evaluate and post once.
    lifecycle = AppLifecycleState.paused;
    await appRecovery.recoverForUser('user-1');
    expect(postedPayloads, ['persona:yaoyao']);
    expect(await appRecovery.pendingCountForUser('user-1'), 0);

    // 4. Subsequent resumed/paused does not duplicate.
    lifecycle = AppLifecycleState.resumed;
    await appRecovery.recoverForUser('user-1');
    lifecycle = AppLifecycleState.paused;
    await appRecovery.recoverForUser('user-1');
    expect(postedPayloads, ['persona:yaoyao']);
  });

  test(
      'serializes concurrent recovery and resumed-to-paused race without dupes',
      () async {
    var lifecycle = AppLifecycleState.resumed;
    final gate = Completer<void>();
    var firstCallStarted = false;
    final posted = <String>[];

    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => lifecycle,
      areNotificationsEnabled: () async => true,
      showNotification: ({
        required id,
        required title,
        required body,
        required notificationDetails,
        required payload,
      }) async {
        posted.add(payload);
      },
    );

    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      characterNameLoader: (_, __) async {
        if (!firstCallStarted) {
          firstCallStarted = true;
          await gate.future;
        }
        return 'Yaoyao';
      },
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Oi!'),
      notify: notifier.notify,
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-race',
    );

    // Start recovery while resumed (paused on gate).
    final resumedFuture = recovery.recoverForUser('user-1');
    await Future<void>.delayed(Duration.zero);

    // Transition to paused while resumed recovery is in flight.
    lifecycle = AppLifecycleState.paused;
    final pausedFuture1 = recovery.recoverForUser('user-1');
    final pausedFuture2 = recovery.recoverForUser('user-1');

    gate.complete();
    await Future.wait([resumedFuture, pausedFuture1, pausedFuture2]);

    // Paused recovery was NOT dropped and posted exactly once.
    expect(posted, ['persona:yaoyao']);
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test('routes cold and warm notification taps to the right persona chat',
      () async {
    const response = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: 'persona:yaoyao',
    );

    // Cold tap: stored as pending action until UI consumes it.
    await handleNotificationResponseForTesting(response);
    expect(AppActionService.instance.hasPendingAction, isTrue);
    expect(
      AppActionService.instance.consumeIfPending(),
      '${AppActionService.openPersonaChatPrefix}yaoyao',
    );

    // Warm tap: emitted on actionStream for active UI listener.
    AppActionService.instance.resetConsumed();
    final emitted = <String>[];
    final sub = AppActionService.instance.actionStream.listen(emitted.add);
    addTearDown(sub.cancel);

    await handleNotificationResponseForTesting(response);
    await Future<void>.delayed(Duration.zero);

    expect(emitted, ['${AppActionService.openPersonaChatPrefix}yaoyao']);
  });

  test(
      'waits when today already had a persona notification, then records its own',
      () async {
    var now = DateTime(2026, 12, 20, 21);
    var sent = 0;
    final ledger = _FakeLedger()..notified = true;
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      dailyMessageService: ledger,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Hi', messageId: 7),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent++;
        return PersonaNotificationOutcome.posted;
      },
    );
    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-1',
    );

    await recovery.recoverForUser('user-1');
    expect(sent, 0);
    expect(await recovery.pendingCountForUser('user-1'), 1);

    now = DateTime(2026, 12, 21, 9);
    ledger.notified = false;
    await recovery.recoverForUser('user-1');
    expect(sent, 1);
    expect(ledger.recorded, [7]);
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test(
      'recoverForUser skips posting if hasNotifiedToday is true and never '
      'exceeds the daily notification budget', () async {
    final now = DateTime(2026, 12, 20, 10, 0);
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final dailyService = PersonaDailyMessageService(
      prefsStore: PersonaDailyMessageService.createSharedPrefsStore(),
      metricsService: metrics,
      clock: () => now,
    );

    // Daily budget already consumed today.
    await dailyService.recordInitiativeNotification(
      userId: 'user-1',
      characterId: 'yaoyao',
      messageId: 10,
      episodeId: 'ep-already-today',
      timestamp: now.subtract(const Duration(hours: 1)),
    );

    var notifyCalls = 0;
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      dailyMessageService: dailyService,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Blocked follow-up'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        notifyCalls++;
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-blocked-same-day',
      messageId: 42,
    );

    await recovery.recoverForUser('user-1');

    expect(notifyCalls, 0);
    // Metrics snapshot still contains only the original delivery.
    final snapshot = await metrics.loadSnapshot('user-1');
    expect(snapshot.deliveries.length, 1);
    expect(
      snapshot.deliveries.single.messageRefId,
      opaqueMetricHash('ep-already-today'),
    );
  });

  test(
      'persists optional messageId without message text, passes messageId when '
      'posting, and records daily ledger entry and delivery metric', () async {
    final now = DateTime(2026, 12, 20, 11, 0);
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final dailyService = PersonaDailyMessageService(
      prefsStore: PersonaDailyMessageService.createSharedPrefsStore(),
      metricsService: metrics,
      clock: () => now,
    );

    final capturedMessageIds = <int?>[];
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      dailyMessageService: dailyService,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Secret recovered body'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        capturedMessageIds.add(messageId);
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-with-id',
      messageId: 321,
    );

    // Marker persists messageId without raw message text or persona name.
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(
      '${SharedPrefsInitiativeNotificationMarkerStore.keyPrefix}user-1',
    );
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, dynamic>;
    final markerJson = (decoded['pending'] as Map<String, dynamic>)['yaoyao']
        as Map<String, dynamic>;
    expect(markerJson.keys.toSet(), {'episodeId', 'createdAt', 'messageId'});
    expect(markerJson['messageId'], 321);
    expect(raw.contains('Yaoyao'), isFalse);
    expect(raw.contains('Secret recovered body'), isFalse);

    await recovery.recoverForUser('user-1');

    expect(capturedMessageIds, [321]);
    expect(await recovery.pendingCountForUser('user-1'), 0);

    // Daily ledger updated with initiative notification.
    expect(
      await dailyService.hasNotifiedToday(userId: 'user-1', now: now),
      isTrue,
    );
    final ledger = await dailyService.loadTodayRecord('user-1');
    expect(ledger, isNotNull);
    expect(ledger!.notificationPosted, isTrue);
    expect(ledger.messageId, 321);
    expect(ledger.episodeId, 'ep-with-id');
    expect(ledger.source, PersonaDailyMessageSource.initiative);
    expect(ledger.kind, PersonaMessageKind.contextualNudge);

    // Delivery metric recorded with opaque hashed IDs and contextualNudge kind.
    final snapshot = await metrics.loadSnapshot('user-1');
    expect(snapshot.deliveries.length, 1);
    final metric = snapshot.deliveries.single;
    expect(metric.messageRefId, opaqueMetricHash('ep-with-id'));
    expect(metric.characterIdHash, opaqueMetricHash('yaoyao'));
    expect(metric.kind, PersonaMessageKind.contextualNudge);
    expect(metric.deliveredOnAndroid, isTrue);
    expect(metric.notificationBlocked, isFalse);
    expect(metric.localDateKey, PersonaDailyScheduler.formatLocalDateKey(now));
  });

  test(
      'remains backwards-compatible with stored PendingBlockedInitiativeMarker '
      'JSON payloads where messageId is absent', () async {
    final now = DateTime(2026, 12, 20, 12, 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      '${SharedPrefsInitiativeNotificationMarkerStore.keyPrefix}user-1',
      jsonEncode({
        'pending': {
          'yaoyao': {
            'episodeId': 'ep-legacy',
            'createdAt': now
                .subtract(const Duration(minutes: 5))
                .toUtc()
                .toIso8601String(),
          },
        },
        'handledEpisodeIds': <String>[],
      }),
    );

    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final dailyService = PersonaDailyMessageService(
      prefsStore: PersonaDailyMessageService.createSharedPrefsStore(),
      metricsService: metrics,
      clock: () => now,
    );

    final capturedMessageIds = <int?>[];
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      dailyMessageService: dailyService,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Legacy message'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        capturedMessageIds.add(messageId);
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recoverForUser('user-1');

    expect(capturedMessageIds, [null]);
    expect(await recovery.pendingCountForUser('user-1'), 0);
    final ledger = await dailyService.loadTodayRecord('user-1');
    expect(ledger?.notificationPosted, isTrue);
    expect(ledger?.messageId, isNull);
    final snapshot = await metrics.loadSnapshot('user-1');
    expect(snapshot.deliveries.length, 1);
    expect(snapshot.deliveries.single.deliveredOnAndroid, isTrue);
    expect(snapshot.deliveries.single.kind, PersonaMessageKind.contextualNudge);
  });

  test(
      'defers recovery during active quiet hours, preserves marker, records '
      'compliance event, and posts once clock advances past nextUnsilencedAt',
      () async {
    // 23:00 in America/Sao_Paulo = 02:00 UTC next day.
    var now = DateTime.utc(2026, 12, 21, 2, 0);
    final settings = ActiveAssistantSettings(
      quietHoursEnabled: true,
      quietHoursStartMinutes: 22 * 60, // 22:00
      quietHoursEndMinutes: 8 * 60, // 08:00
    );
    final expectedResumeAt = settings.nextUnsilencedAt(
      now,
      timeZone: 'America/Sao_Paulo',
    );
    expect(expectedResumeAt, isNotNull);

    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => settings,
    );
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final sent = <({String id, String name, String body})>[];

    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      activeAssistantService: assistantService,
      quietHoursTimeZone: 'America/Sao_Paulo',
      feedbackRecorder: (event) async => complianceEvents.add(event),
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Quiet hours message'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add((id: characterId, name: characterName, body: body));
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-quiet-hours',
    );

    // During quiet hours: must not post, must keep pending marker, must log compliance.
    await recovery.recoverForUser('user-1');
    expect(sent, isEmpty);
    expect(await recovery.pendingCountForUser('user-1'), 1);
    expect(complianceEvents.length, 1);
    expect(
      complianceEvents.single.channel,
      PersonaOutreachChannel.characterInitiative,
    );
    expect(complianceEvents.single.gate, PersonaFeedbackGate.quietHours);
    expect(
      complianceEvents.single.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    expect(complianceEvents.single.characterId, 'yaoyao');
    expect(complianceEvents.single.deferredUntil, expectedResumeAt);

    // Advance clock to nextUnsilencedAt (08:00 America/Sao_Paulo = 11:00 UTC).
    now = expectedResumeAt!;
    await recovery.recoverForUser('user-1');
    expect(sent, [(id: 'yaoyao', name: 'Yaoyao', body: 'Quiet hours message')]);
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test(
      'defers recovery during active temporary silence, preserves marker, '
      'records compliance event, and posts once silence expires', () async {
    var now =
        DateTime.utc(2026, 12, 20, 15, 0); // 12:00 BRT (outside quiet hours)
    final silencedUntil = now.add(const Duration(hours: 2));
    final settings = ActiveAssistantSettings(
      quietHoursEnabled: false,
      silencedUntilIso: silencedUntil.toIso8601String(),
    );
    final expectedResumeAt = settings.nextUnsilencedAt(
      now,
      timeZone: 'America/Sao_Paulo',
    );
    expect(expectedResumeAt, silencedUntil);

    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => settings,
    );
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final sent = <({String id, String name, String body})>[];

    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      activeAssistantService: assistantService,
      quietHoursTimeZone: 'America/Sao_Paulo',
      feedbackRecorder: (event) async => complianceEvents.add(event),
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Temporarily silenced msg'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add((id: characterId, name: characterName, body: body));
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-temp-silence',
    );

    // During temporary silence: must not post, must keep pending marker.
    await recovery.recoverForUser('user-1');
    expect(sent, isEmpty);
    expect(await recovery.pendingCountForUser('user-1'), 1);
    expect(complianceEvents.length, 1);
    expect(
      complianceEvents.single.channel,
      PersonaOutreachChannel.characterInitiative,
    );
    expect(
      complianceEvents.single.gate,
      PersonaFeedbackGate.temporarySilence,
    );
    expect(
      complianceEvents.single.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    expect(complianceEvents.single.characterId, 'yaoyao');
    expect(complianceEvents.single.deferredUntil, expectedResumeAt);

    // Advance clock past silencedUntil.
    now = expectedResumeAt!.add(const Duration(seconds: 1));
    await recovery.recoverForUser('user-1');
    expect(
      sent,
      [(id: 'yaoyao', name: 'Yaoyao', body: 'Temporarily silenced msg')],
    );
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test(
      'expires stale markers and discards already-read messages even while '
      'quiet hours are active', () async {
    // 23:00 BRT = 02:00 UTC next day (inside quiet hours 22:00-08:00 BRT).
    var now = DateTime.utc(2026, 12, 21, 2, 0);
    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        quietHoursStartMinutes: 22 * 60,
        quietHoursEndMinutes: 8 * 60,
      ),
    );
    var notifyCalls = 0;
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];

    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      activeAssistantService: assistantService,
      quietHoursTimeZone: 'America/Sao_Paulo',
      feedbackRecorder: (event) async => complianceEvents.add(event),
      messageLoader: (_, characterId, __) async {
        if (characterId == 'char-read') {
          return const ResolvedInitiativeMessage.alreadyRead();
        }
        return const ResolvedInitiativeMessage.message('Still unread');
      },
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        notifyCalls++;
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'char-stale',
      episodeId: 'ep-stale',
    );

    // Advance 25 hours so char-stale expires, still at 03:00 UTC (00:00 BRT, quiet hours).
    now = now.add(const Duration(hours: 25));
    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'char-read',
      episodeId: 'ep-read-in-quiet',
    );
    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'char-unread',
      episodeId: 'ep-unread-in-quiet',
    );

    await recovery.recoverForUser('user-1');

    expect(notifyCalls, 0);
    // char-stale expired and char-read was discarded; only char-unread remains.
    expect(await recovery.pendingCountForUser('user-1'), 1);
    expect(complianceEvents.length, 1);
    expect(complianceEvents.single.characterId, 'char-unread');
  });

  test(
      'falls back cleanly without crashing when loading ActiveAssistantSettings '
      'throws', () async {
    final now = DateTime.utc(2026, 12, 20, 15, 0);
    final failingAssistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => throw StateError('storage error'),
    );
    final sent = <String>[];

    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      activeAssistantService: failingAssistantService,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Fallback delivery'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async {
        sent.add('$characterId:$body');
        return PersonaNotificationOutcome.posted;
      },
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-settings-error',
    );

    await recovery.recoverForUser('user-1');

    expect(sent, ['yaoyao:Fallback delivery']);
    expect(await recovery.pendingCountForUser('user-1'), 0);
  });

  test(
      'records quiet-hours deferral into PersonaMetricsService and deduplicates '
      'retries within the same silence window', () async {
    var now = DateTime.utc(2026, 12, 21, 2, 0); // 23:00 BRT (quiet hours)
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        quietHoursStartMinutes: 22 * 60,
        quietHoursEndMinutes: 8 * 60,
      ),
    );
    final recovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      activeAssistantService: assistantService,
      quietHoursTimeZone: 'America/Sao_Paulo',
      metricsService: metrics,
      characterNameLoader: (_, __) async => 'Yaoyao',
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Quiet hours secret body'),
      notify: ({
        required characterId,
        required characterName,
        required body,
        int? messageId,
      }) async =>
          PersonaNotificationOutcome.posted,
    );

    await recovery.recordBlocked(
      userId: 'user-1',
      characterId: 'yaoyao',
      episodeId: 'ep-qh-metrics',
    );

    await recovery.recoverForUser('user-1');
    now = now.add(const Duration(minutes: 30));
    await recovery.recoverForUser('user-1');

    final report = await metrics.buildWeeklyReport(
      userId: 'user-1',
      now: now,
    );
    expect(report.feedbackAdaptation.totalEvaluated, 1);
    expect(report.feedbackAdaptation.totalHonored, 1);
    expect(
      report.feedbackAdaptation.byType[FeedbackDirectiveType.preferenceChange]
          ?.honoredCount,
      1,
    );
  });
}

class _FakeLedger implements PersonaDailyMessageService {
  bool notified = false;
  final List<int?> recorded = [];

  @override
  Future<bool> hasNotifiedToday(
          {required String userId, DateTime? now}) async =>
      notified;

  @override
  Future<void> recordInitiativeNotification({
    required String userId,
    required String characterId,
    int? messageId,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
    PersonaDeliveryContext deliveryContext =
        PersonaDeliveryContext.androidBackground,
  }) async =>
      recorded.add(messageId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
