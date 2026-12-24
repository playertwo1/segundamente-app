import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakePrefsStore implements PersonaDailyPrefsStore {
  final Map<String, PersonaDailyMessageSettings> settingsByUser = {};
  final Map<String, PersonaDailyDeliveryRecord> records = {};
  final Map<String, PersonaDailyDeliveryRecord> latestByUser = {};
  final Map<String, int> tzByUser = {};
  final Map<String, List<PersonaDailyNudgedEntry>> recentNudgesByUser = {};
  bool asked = false;

  @override
  Future<PersonaDailyMessageSettings> loadSettings(String userId) async =>
      settingsByUser[userId] ?? const PersonaDailyMessageSettings();

  @override
  Future<void> saveSettings(
    String userId,
    PersonaDailyMessageSettings settings,
  ) async {
    settingsByUser[userId] = settings;
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadDeliveryRecord(
    String profileDateKey,
  ) async =>
      records[profileDateKey];

  @override
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record) async {
    records[record.profileDateKey] = record;
    latestByUser[record.userId] = record;
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(
    String userId,
  ) async =>
      latestByUser[userId];

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async {
    asked = true;
  }

  @override
  Future<int?> loadLastTimezoneOffsetMinutes(String userId) async =>
      tzByUser[userId];

  @override
  Future<void> saveLastTimezoneOffsetMinutes(
    String userId,
    int offsetMinutes,
  ) async {
    tzByUser[userId] = offsetMinutes;
  }

  @override
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(
    String userId,
  ) async =>
      List.unmodifiable(recentNudgesByUser[userId] ?? const []);

  @override
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  ) async {
    recentNudgesByUser[userId] = List.unmodifiable(entries);
  }
}

class _FakeNotificationBackend implements PersonaDailyNotificationBackend {
  bool canPost = true;
  int shownCount = 0;

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async =>
      PersonaDailyNotificationStatus(
        notificationsEnabled: canPost,
        channelEnabled: canPost,
      );

  @override
  Future<bool?> requestPermission() async => canPost;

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
    String? userId,
    int? messageId,
  }) async {
    if (!canPost) return false;
    shownCount++;
    return true;
  }
}

class _FakeWorkScheduler implements PersonaDailyWorkScheduler {
  @override
  Future<void> scheduleNextRun(Duration delay) async {}

  @override
  Future<void> cancelScheduledRun() async {}
}

class _FakeContentGenerator implements PersonaDailyContentGenerator {
  PersonaDailyContextCandidate? candidate;
  String? aiResponse;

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
      aiResponse;
}

class _FakeHistoryWriter implements PersonaDailyHistoryWriter {
  int _nextId = 1;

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

class _FakeCharacterResolver implements PersonaDailyCharacterResolver {
  _FakeCharacterResolver(this.characters);
  final List<CharacterModel> characters;

  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) async =>
      characters;

  @override
  Future<CharacterModel?> getCharacter(
    String userId,
    String characterId,
  ) async {
    for (final c in characters) {
      if (c.id == characterId) return c;
    }
    return null;
  }

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) async =>
      characters.firstOrNull;
}

class _FakeTodoBackend implements TodoAlarmBackend {
  final Map<int, PendingNotificationRequest> pending = {};
  final List<ActiveNotification> active = [];
  final List<int> cancelled = [];

  @override
  bool get isSupported => true;

  @override
  Future<bool?> initialize({required TodoAlarmActionHandler onAction}) async =>
      true;

  @override
  Future<NotificationAppLaunchDetails?>
      getNotificationAppLaunchDetails() async => null;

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
      pendingNotificationRequests() async =>
          pending.values.toList(growable: false);

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async =>
      List.of(active);

  @override
  Future<void> cancel({required int id}) async {
    cancelled.add(id);
    pending.remove(id);
    active.removeWhere((n) => n.id == id);
  }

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
  }) async {
    pending[id] = PendingNotificationRequest(id, title, body, payload);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  test(
    'PersonaDailyMessageService tracks contextual_nudge vs daily_greeting, Android background reach, preference adaptation, and leaks zero raw note text',
    () async {
      const userId = 'u_daily';
      const secretNoteText = 'PRIVATE_NOTE_TEXT_DO_NOT_STORE_IN_METRICS_987654';
      const secretAiMessage =
          'PRIVATE_PERSONA_MESSAGE_BODY_DO_NOT_STORE_123456';

      var fakeNow = DateTime(2026, 12, 16, 9, 0);
      final metricsStore = InMemoryPersonaMetricsStore();
      final metrics = PersonaMetricsService.forTesting(
        store: metricsStore,
        clock: () => fakeNow,
        userIdResolver: () async => userId,
      );
      final contentGen = _FakeContentGenerator()
        ..candidate = PersonaDailyContextCandidate(
          factId: 'fact-secret-1',
          title: 'Private Title',
          summary: secretNoteText,
          timestamp: DateTime(2026, 12, 15, 20, 0),
        )
        ..aiResponse = secretAiMessage;

      final service = PersonaDailyMessageService(
        prefsStore: _FakePrefsStore(),
        notificationBackend: _FakeNotificationBackend(),
        workScheduler: _FakeWorkScheduler(),
        contentGenerator: contentGen,
        historyWriter: _FakeHistoryWriter(),
        characterResolver: _FakeCharacterResolver([
          CharacterModel(
            id: 'char_a',
            name: 'Aria',
            tags: const [],
            persona: '',
            enabled: true,
          ),
        ]),
        activeAssistantService: ActiveAssistantService.forTesting(
          clock: () => fakeNow,
          loadSettings: () async =>
              ActiveAssistantSettings(quietHoursEnabled: false),
          loadStalledSnoozeMap: () async => const {},
          loadPersonaSuggestionsRaw: () async => null,
        ),
        metricsService: metrics,
        clock: () => fakeNow,
        languageCodeProvider: () => 'en',
      );

      // Preference change -> enabled at 09:00 with char_a
      await service.updateSettings(
        userId,
        const PersonaDailyMessageSettings(
          enabled: true,
          characterId: 'char_a',
          hour: 9,
          minute: 0,
        ),
      );

      // Day 1: contextual nudge delivered via Android background worker
      final outcome1 = await service.runScheduledCheck(
        userId: userId,
        deliveryContext: PersonaDeliveryContext.androidBackground,
      );
      expect(outcome1, PersonaDailyRunOutcome.deliveredWithContext);

      // Day 2: no context -> fallback daily greeting in Android background
      fakeNow = DateTime(2026, 12, 17, 9, 0);
      contentGen.candidate = null;
      contentGen.aiResponse = null;
      final outcome2 = await service.runScheduledCheck(
        userId: userId,
        deliveryContext: PersonaDeliveryContext.androidBackground,
      );
      expect(outcome2, PersonaDailyRunOutcome.deliveredWithFallback);

      final report = await metrics.buildWeeklyReport(
        userId: userId,
        now: fakeNow,
      );
      expect(report.dailyReach.daysWithAndroidDelivery, 2);
      expect(report.dailyReach.daysWithBackgroundDelivery, 2);
      expect(report.dailyReach.daysWithContextualNudge, 1);
      expect(report.dailyReach.daysWithDailyGreeting, 1);
      expect(report.contextualNudges.deliveredCount, 1);
      expect(report.dailyGreetings.deliveredCount, 1);
      expect(
        report.feedbackAdaptation.byType[FeedbackDirectiveType.preferenceChange]
            ?.honoredCount,
        1,
      );

      // Strict privacy check: neither snapshot nor report contains raw note or
      // message text.
      final snapshotJson =
          jsonEncode((await metrics.loadSnapshot(userId)).toJson());
      final reportJson = jsonEncode(report.toJson());
      final reportMd = report.toSummaryMarkdown();
      expect(snapshotJson, isNot(contains(secretNoteText)));
      expect(snapshotJson, isNot(contains(secretAiMessage)));
      expect(reportJson, isNot(contains(secretNoteText)));
      expect(reportJson, isNot(contains(secretAiMessage)));
      expect(reportMd, isNot(contains(secretNoteText)));
      expect(reportMd, isNot(contains(secretAiMessage)));
    },
  );

  test(
    'TodoAlarmService records on-time, late, missed, and duplicate reminder deliveries separately',
    () async {
      const userId = 'u_todo';
      var fakeNow = DateTime.utc(2026, 12, 17, 10, 0);
      final metrics = PersonaMetricsService.forTesting(
        clock: () => fakeNow,
        userIdResolver: () async => userId,
      );
      final backend = _FakeTodoBackend();
      final alarmService = TodoAlarmService.forTesting(
        backend: backend,
        now: () => fakeNow,
        metricsService: metrics,
      );

      const tOnTime = TodoItem(
        id: 'task-ontime',
        text: 'Secret task 1',
        due: '',
        done: false,
        dueDate: '2026-12-17',
        dueTime: '08:00', // 11:00 UTC in America/Sao_Paulo (UTC-3)
        alertMinutes: 0,
        createdAt: '2026-12-17T08:00:00Z',
      );
      const tLate = TodoItem(
        id: 'task-late',
        text: 'Secret task 2',
        due: '',
        done: false,
        dueDate: '2026-12-17',
        dueTime: '08:00',
        alertMinutes: 0,
        createdAt: '2026-12-17T08:00:00Z',
      );
      const tMissed = TodoItem(
        id: 'task-missed',
        text: 'Secret task 3',
        due: '',
        done: false,
        dueDate: '2026-12-17',
        dueTime: '08:00',
        alertMinutes: 0,
        createdAt: '2026-12-17T08:00:00Z',
      );

      final items = [tOnTime, tLate, tMissed];
      await alarmService.synchronize(items);
      final ids = TodoAlarmService.notificationIdsForTaskIds(
        items.map((e) => e.id),
      );

      // 11:02 UTC (2 min after 11:00 UTC): tOnTime fires with a duplicate in tray!
      fakeNow = DateTime.utc(2026, 12, 17, 11, 2);
      backend.pending.remove(ids[tOnTime.id]);
      backend.active.add(
        ActiveNotification(id: ids[tOnTime.id], channelId: 'todo_reminders'),
      );
      backend.active.add(
        ActiveNotification(id: ids[tOnTime.id], channelId: 'todo_reminders'),
      );
      await alarmService.synchronize(items);

      // 11:20 UTC (20 min after 11:00 UTC): tLate fires late; tMissed never appeared.
      fakeNow = DateTime.utc(2026, 12, 17, 11, 20);
      backend.pending.remove(ids[tLate.id]);
      backend.pending.remove(ids[tMissed.id]);
      backend.active.clear();
      backend.active.add(
        ActiveNotification(id: ids[tLate.id], channelId: 'todo_reminders'),
      );
      await alarmService.synchronize(items);

      final report = await metrics.buildWeeklyReport(
        userId: userId,
        now: fakeNow,
      );
      expect(report.reminderReliability.onTimeCount, 1);
      expect(report.reminderReliability.duplicateCount, 1);
      expect(report.reminderReliability.lateCount, 1);
      expect(report.reminderReliability.missedCount, 1);
      expect(report.reminderReliability.totalTrackedDeliveries, 4);

      // Privacy check: no task text in stored snapshot.
      final snapshotJson =
          jsonEncode((await metrics.loadSnapshot(userId)).toJson());
      expect(snapshotJson, isNot(contains('Secret task')));
    },
  );

  test(
    'ActiveAssistantService tracks feedback adaptation for snoozes, dismissals, and preference changes',
    () async {
      const userId = 'u_assist';
      var fakeNow = DateTime.utc(2026, 12, 17, 14, 0);
      final metrics = PersonaMetricsService.forTesting(
        clock: () => fakeNow,
        userIdResolver: () async => userId,
      );

      var settings = ActiveAssistantSettings(
        quietHoursEnabled: false,
        stalledThresholdDays: 3,
      );
      String? dismissedBriefing;
      var snoozeMap = <String, String>{};
      String? suggestionsRaw;

      final assistant = ActiveAssistantService.forTesting(
        clock: () => fakeNow,
        loadSettings: () async => settings,
        saveSettings: (s) async => settings = s,
        loadDismissedBriefingKey: () async => dismissedBriefing,
        saveDismissedBriefingKey: (k) async => dismissedBriefing = k,
        loadStalledSnoozeMap: () async => snoozeMap,
        saveStalledSnoozeMap: (m) async => snoozeMap = m,
        loadPersonaSuggestionsRaw: () async => suggestionsRaw,
        savePersonaSuggestionsRaw: (raw) async => suggestionsRaw = raw,
        metricsService: metrics,
      );

      const stalledTask = TodoItem(
        id: 'stalled-1',
        text: 'Private stalled task',
        due: '',
        done: false,
        createdAt: '2026-12-10T08:00:00Z',
      );
      final suggestion = PersonaTaskSuggestion(
        id: 'sug-1',
        characterId: 'char_a',
        characterName: 'Aria',
        message: 'Private reason',
        proposal: TodoProposal(
          id: 'prop-1',
          title: 'Private suggested task',
          dateState: TodoProposalDateState.unspecified,
          timeState: TodoProposalTimeState.unspecified,
        ),
        createdAt: '2026-12-17T12:00:00Z',
      );

      expect(
        await assistant.tryAddPersonaSuggestion(suggestion, now: fakeNow),
        isTrue,
      );

      // 1. User snoozes stalled task.
      await assistant.snoozeStalledTask(stalledTask.id, now: fakeNow);
      // 2. User dismisses persona suggestion.
      await assistant.dismissPersonaSuggestion(suggestion.id);

      // Next occasion: buildState evaluates snooze & dismissal directives.
      fakeNow = DateTime.utc(2026, 12, 17, 15, 0);
      final state = await assistant.buildState([stalledTask], now: fakeNow);
      expect(state.stalledNudges, isEmpty);
      expect(state.personaSuggestions, isEmpty);

      // 3. User disables persona suggestions (preference change).
      await assistant.saveSettings(
        settings.copyWith(personaSuggestionsEnabled: false),
      );
      fakeNow = DateTime.utc(2026, 12, 17, 16, 0);
      final addedAfterDisable = await assistant.tryAddPersonaSuggestion(
        PersonaTaskSuggestion(
          id: 'sug-2',
          characterId: 'char_a',
          characterName: 'Aria',
          message: 'Another reason',
          proposal: TodoProposal(
            id: 'prop-2',
            title: 'Another private task',
            dateState: TodoProposalDateState.unspecified,
            timeState: TodoProposalTimeState.unspecified,
          ),
          createdAt: '2026-12-17T16:00:00Z',
        ),
        now: fakeNow,
      );
      expect(addedAfterDisable, isFalse);

      final report = await metrics.buildWeeklyReport(
        userId: userId,
        now: fakeNow,
      );
      expect(report.feedbackAdaptation.totalEvaluated, 3);
      expect(report.feedbackAdaptation.totalHonored, 3);
      expect(report.feedbackAdaptation.adaptationRate, 1.0);
      expect(
        report.feedbackAdaptation.byType[FeedbackDirectiveType.snooze]
            ?.honoredCount,
        1,
      );
      expect(
        report.feedbackAdaptation.byType[FeedbackDirectiveType.dismissal]
            ?.honoredCount,
        1,
      );
      expect(
        report.feedbackAdaptation.byType[FeedbackDirectiveType.preferenceChange]
            ?.honoredCount,
        1,
      );
    },
  );
}
