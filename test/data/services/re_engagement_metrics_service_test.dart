import 'dart:convert';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/re_engagement_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/re_engagement_metrics.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp(
      'memex_re_engagement_metrics_test_',
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ReEngagementMetricsService', () {
    test('persists privacy-safe events to daily JSONL and exports weekly JSON',
        () async {
      var seq = 0;
      final now = DateTime(2026, 5, 7, 18, 0);
      final service = ReEngagementMetricsService(
        dataRoot: tempDir.path,
        clock: () => now,
        idGenerator: () => 'evt_${++seq}',
      );

      final recordedDelivery = await service.recordPersonaDelivery(
        userId: 'user_1',
        messageKind: PersonaMessageKind.contextualNudge,
        outcome: PersonaDeliveryOutcome.delivered,
        episodeId: 'daily_persona:user_1:2026-05-06',
        characterId: 'char_luna',
        factId: '2026/05/05.md#ts_1',
        screenLocked: true,
        hasReferenceLink: true,
        timestamp: DateTime(2026, 5, 6, 9, 0),
      );
      expect(recordedDelivery, isTrue);

      await service.recordNotificationOpen(
        userId: 'user_1',
        messageKind: PersonaMessageKind.contextualNudge,
        episodeId: 'daily_persona:user_1:2026-05-06',
        characterId: 'char_luna',
        timestamp: DateTime(2026, 5, 6, 9, 5),
      );

      await service.recordContextRelevance(
        userId: 'user_1',
        episodeId: 'daily_persona:user_1:2026-05-06',
        isRelevant: true,
        messageKind: PersonaMessageKind.contextualNudge,
        characterId: 'char_luna',
        factId: '2026/05/05.md#ts_1',
        hasReferenceLink: true,
        timestamp: DateTime(2026, 5, 6, 9, 6),
      );

      await service.recordMeaningfulReturn(
        userId: 'user_1',
        action: MeaningfulReturnAction.reply,
        episodeId: 'daily_persona:user_1:2026-05-06',
        characterId: 'char_luna',
        timestamp: DateTime(2026, 5, 6, 10, 0),
      );

      final exportFile = await service.writeWeeklySummaryExport(
        userId: 'user_1',
        windowEndLocal: DateTime(2026, 5, 7),
      );
      expect(await exportFile.exists(), isTrue);

      final rawJson = await exportFile.readAsString();
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      expect(decoded['schema_version'], kReEngagementMetricsSchemaVersion);
      expect(decoded['daily_reach_days'], 1);
      final ctx = decoded['contextual_nudge'] as Map<String, dynamic>;
      expect(ctx['delivered_count'], 1);
      expect(ctx['screen_locked_delivery_count'], 1);
      expect(ctx['notification_open_count'], 1);
      expect(ctx['meaningful_return_count'], 1);
      expect(ctx['relevance_sample_count'], 1);
      expect(ctx['relevant_count'], 1);
    });

    test('rejects free-text payloads via schema guard without writing to disk',
        () async {
      final service = ReEngagementMetricsService(dataRoot: tempDir.path);
      final badPayload = <String, dynamic>{
        'schema_version': kReEngagementMetricsSchemaVersion,
        'event_id': 'evt_bad',
        'family': ReEngagementEventFamily.personaDelivery.wireValue,
        'occurred_at_utc': '2026-05-06T12:00:00.000Z',
        'occurred_at_local': '2026-05-06T09:00:00-03:00',
        'local_date_key': '2026-05-06',
        'timezone_offset_minutes': -180,
        'outcome': PersonaDeliveryOutcome.delivered.wireValue,
        'chat_body': 'My private therapy note',
      };

      await expectLater(
        service.recordRawPayload(userId: 'user_1', payload: badPayload),
        throwsA(isA<ReEngagementMetricsSchemaException>()),
      );

      final file = File(service.getDailyMetricsPath('user_1', '2026-05-06'));
      expect(await file.exists(), isFalse);
    });

    test('storage errors are best-effort and never throw to callers', () async {
      // Create a regular file where the workspace directory would be so mkdir fails.
      final blocker = File('${tempDir.path}/workspace');
      await blocker.writeAsString('not-a-directory');

      final service = ReEngagementMetricsService(dataRoot: tempDir.path);
      final ok = await service.recordPersonaDelivery(
        userId: 'user_1',
        messageKind: PersonaMessageKind.dailyGreeting,
        outcome: PersonaDeliveryOutcome.delivered,
        episodeId: 'daily_persona:user_1:2026-05-06',
        characterId: 'char_luna',
        timestamp: DateTime(2026, 5, 6, 9, 0),
      );
      expect(ok, isFalse);
    });

    test('skips malformed JSONL lines while preserving valid metric rows',
        () async {
      final service = ReEngagementMetricsService(dataRoot: tempDir.path);
      final file = File(service.getDailyMetricsPath('user_1', '2026-05-06'));
      await file.parent.create(recursive: true);
      final valid = ReEngagementMetricEvent.create(
        eventId: 'evt_good',
        family: ReEngagementEventFamily.feedbackAdaptation,
        timestamp: DateTime(2026, 5, 6, 10, 0),
        outcome: FeedbackAdaptationOutcome.snooze.wireValue,
        taskId: 'todo_1',
      ).toJson();
      await file.writeAsString(
        'not-json\n'
        '{"schema_version":1,"title":"forbidden"}\n'
        '${jsonEncode(valid)}\n',
      );

      final events = await service.readEvents(
        userId: 'user_1',
        startLocalDate: DateTime(2026, 5, 6),
        endLocalDate: DateTime(2026, 5, 6),
      );
      expect(events, hasLength(1));
      expect(events.single.eventId, 'evt_good');
    });
  });

  group('Service integration', () {
    test(
      'PersonaDailyMessageService records contextual_nudge vs daily_greeting and never blocks on metric store failure',
      () async {
        SharedPreferences.setMockInitialValues({});
        await UserStorage.initL10n();

        final metrics = ReEngagementMetricsService(dataRoot: tempDir.path);
        final prefsStore = _InMemoryDailyPrefsStore()
          ..settings['user_1'] = const PersonaDailyMessageSettings(
            enabled: true,
            characterId: 'char_luna',
            hour: 9,
            minute: 0,
          );
        final notifBackend = _FakeDailyNotificationBackend();
        final workScheduler = _FakeDailyWorkScheduler();
        final historyWriter = _FakeDailyHistoryWriter();
        final characterResolver = _FakeDailyCharacterResolver(
          CharacterModel(
            id: 'char_luna',
            name: 'Luna',
            tags: const [],
            persona: 'Helpful',
            enabled: true,
          ),
        );

        final assistantService = ActiveAssistantService.forTesting(
          clock: () => DateTime(2026, 5, 6, 9, 15),
          loadSettings: () async => ActiveAssistantSettings(
            quietHoursEnabled: false,
          ),
          saveSettings: (_) async {},
          loadStalledSnoozeMap: () async => const {},
          loadPersonaSuggestionsRaw: () async => null,
        );

        // 1. Contextual nudge run (screen locked)
        final contextService = PersonaDailyMessageService(
          prefsStore: prefsStore,
          notificationBackend: notifBackend,
          workScheduler: workScheduler,
          contentGenerator: _FakeDailyContentGenerator(
            candidate: PersonaDailyContextCandidate(
              factId: '2026/05/05.md#ts_1',
              title: 'Secret Private Note Title',
              summary: 'Secret private note body that must never leak',
              timestamp: DateTime(2026, 5, 5, 20, 0),
            ),
            aiReply: 'How did that secret private project go?',
          ),
          historyWriter: historyWriter,
          characterResolver: characterResolver,
          activeAssistantService: assistantService,
          feedbackRecorder: (_) async {},
          reEngagementMetricsService: metrics,
          clock: () => DateTime(2026, 5, 6, 9, 15),
          languageCodeProvider: () => 'en',
        );

        final ctxOutcome = await contextService.runScheduledCheck(
          userId: 'user_1',
          screenLocked: true,
        );
        expect(ctxOutcome, PersonaDailyRunOutcome.deliveredWithContext);

        // 2. Fallback daily greeting on next day with a FAILING metrics store
        final blockerDir = await Directory.systemTemp.createTemp(
          'memex_blocked_metrics_',
        );
        addTearDown(() async {
          if (await blockerDir.exists()) {
            await blockerDir.delete(recursive: true);
          }
        });
        await File('${blockerDir.path}/workspace').writeAsString('blocker');
        final brokenMetrics = ReEngagementMetricsService(
          dataRoot: blockerDir.path,
        );

        final fallbackService = PersonaDailyMessageService(
          prefsStore: prefsStore,
          notificationBackend: notifBackend,
          workScheduler: workScheduler,
          contentGenerator: _FakeDailyContentGenerator(candidate: null),
          historyWriter: historyWriter,
          characterResolver: characterResolver,
          activeAssistantService: assistantService,
          feedbackRecorder: (_) async {},
          reEngagementMetricsService: brokenMetrics,
          clock: () => DateTime(2026, 5, 7, 9, 15),
          languageCodeProvider: () => 'en',
        );

        final fallbackOutcome = await fallbackService.runScheduledCheck(
          userId: 'user_1',
        );
        // Notification delivery succeeds despite broken metrics storage!
        expect(fallbackOutcome, PersonaDailyRunOutcome.deliveredWithFallback);
        expect(notifBackend.shownCount, 2);

        // Verify persisted JSONL contains contextual_nudge and ZERO private text
        final dayFile = File(
          metrics.getDailyMetricsPath('user_1', '2026-05-06'),
        );
        final rawText = await dayFile.readAsString();
        expect(rawText, contains('contextual_nudge'));
        expect(rawText, isNot(contains('Secret Private Note Title')));
        expect(rawText, isNot(contains('secret private')));
      },
    );

    test(
      'TodoAlarmService records scheduled and cancelled reminder metrics with zero todo title text',
      () async {
        SharedPreferences.setMockInitialValues({});
        await UserStorage.initL10n();

        final metrics = ReEngagementMetricsService(dataRoot: tempDir.path);
        final backend = _FakeTodoAlarmBackend();
        final now = DateTime(2026, 5, 6, 8, 0);
        final alarmService = TodoAlarmService.forTesting(
          backend: backend,
          now: () => now,
          reEngagementMetricsService: metrics,
          userIdProvider: () async => 'user_1',
        );

        final item = TodoItem(
          id: 'todo_secret_1',
          text: 'Private medical appointment at Dr. Silva',
          due: '2026-05-06',
          done: false,
          createdAt: now.toIso8601String(),
          dueDate: '2026-05-06',
          dueTime: '10:30',
          timeZone: 'America/Sao_Paulo',
          alertMinutes: 0,
        );

        final status = await alarmService.synchronize([item]);
        expect(status, TodoAlarmStatus.ready);

        await alarmService.cancelNotificationsForTaskIds([item.id]);

        final dayFile = File(
          metrics.getDailyMetricsPath('user_1', '2026-05-06'),
        );
        expect(await dayFile.exists(), isTrue);
        final rawText = await dayFile.readAsString();
        expect(rawText, isNot(contains('Private medical appointment')));
        expect(rawText, isNot(contains('Dr. Silva')));

        final summary = await metrics.computeWeeklySummary(
          userId: 'user_1',
          windowEndLocal: DateTime(2026, 5, 6),
        );
        expect(summary.reminderReliability.scheduledCount, 1);
        expect(summary.reminderReliability.cancelledCount, 1);
      },
    );
  });
}

class _InMemoryDailyPrefsStore implements PersonaDailyPrefsStore {
  final Map<String, PersonaDailyMessageSettings> settings = {};
  final Map<String, PersonaDailyDeliveryRecord> records = {};
  final Map<String, PersonaDailyDeliveryRecord> latest = {};
  final Map<String, int> tzOffsets = {};
  bool asked = false;

  @override
  Future<PersonaDailyMessageSettings> loadSettings(String userId) async =>
      settings[userId] ?? const PersonaDailyMessageSettings();

  @override
  Future<void> saveSettings(
    String userId,
    PersonaDailyMessageSettings value,
  ) async {
    settings[userId] = value;
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadDeliveryRecord(
    String profileDateKey,
  ) async =>
      records[profileDateKey];

  @override
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record) async {
    records[record.profileDateKey] = record;
    latest[record.userId] = record;
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(
    String userId,
  ) async =>
      latest[userId];

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async {
    asked = true;
  }

  @override
  Future<int?> loadLastTimezoneOffsetMinutes(String userId) async =>
      tzOffsets[userId];

  @override
  Future<void> saveLastTimezoneOffsetMinutes(
    String userId,
    int offsetMinutes,
  ) async {
    tzOffsets[userId] = offsetMinutes;
  }
}

class _FakeDailyNotificationBackend implements PersonaDailyNotificationBackend {
  int shownCount = 0;

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async =>
      const PersonaDailyNotificationStatus(
        notificationsEnabled: true,
        channelEnabled: true,
      );

  @override
  Future<bool?> requestPermission() async => true;

  @override
  Future<bool?> openAppNotificationSettings() async => true;

  @override
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  }) async {
    shownCount++;
    return true;
  }
}

class _FakeDailyWorkScheduler implements PersonaDailyWorkScheduler {
  @override
  Future<void> cancelScheduledRun() async {}

  @override
  Future<void> scheduleNextRun(Duration delay) async {}
}

class _FakeDailyContentGenerator implements PersonaDailyContentGenerator {
  _FakeDailyContentGenerator({this.candidate, this.aiReply});

  final PersonaDailyContextCandidate? candidate;
  final String? aiReply;

  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId, {
    Set<String> excludedIds = const {},
  }) async =>
      candidate;

  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async =>
      aiReply;
}

class _FakeDailyHistoryWriter implements PersonaDailyHistoryWriter {
  var _nextId = 1;

  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async =>
      _nextId++;
}

class _FakeDailyCharacterResolver implements PersonaDailyCharacterResolver {
  _FakeDailyCharacterResolver(this.character);
  final CharacterModel character;

  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) async =>
      [character];

  @override
  Future<CharacterModel?> getCharacter(
    String userId,
    String characterId,
  ) async =>
      character.id == characterId ? character : null;

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) async => character;
}

class _FakeTodoAlarmBackend implements TodoAlarmBackend {
  @override
  bool get isSupported => true;

  @override
  Future<bool?> initialize({required TodoAlarmActionHandler onAction}) async =>
      true;

  @override
  Future<NotificationAppLaunchDetails?>
      getNotificationAppLaunchDetails() async =>
          const NotificationAppLaunchDetails(false);

  @override
  Future<TodoAlarmStatus> readStatus({required String channelId}) async =>
      TodoAlarmStatus.ready;

  @override
  Future<bool?> areNotificationsEnabled() async => true;

  @override
  Future<bool?> exactAlarmsEnabled() async => true;

  @override
  Future<bool?> channelEnabled({required String channelId}) async => true;

  @override
  Future<bool?> openAppNotificationSettings() async => true;

  @override
  Future<bool?> requestNotificationsPermission() async => true;

  @override
  Future<bool?> requestExactAlarmsPermission() async => true;

  @override
  Future<List<PendingNotificationRequest>>
      pendingNotificationRequests() async => const [];

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async => const [];

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationDetails notificationDetails,
    required String payload,
  }) async {}

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required String payload,
  }) async {}
}
