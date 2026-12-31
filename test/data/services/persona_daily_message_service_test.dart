import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_daily_diagnostic.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/persona_outreach_feedback_logger.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeClock {
  _FakeClock(this.now);
  DateTime now;
  DateTime call() => now;
}

class _StaleCacheSharedPreferences implements SharedPreferences {
  _StaleCacheSharedPreferences({Map<String, Object>? sharedDisk})
      : disk = sharedDisk ?? {};

  final Map<String, Object> disk;
  final Map<String, Object> _cache = {};
  int reloadCount = 0;

  /// Simulates another isolate (e.g. WorkManager) writing directly to disk
  /// without updating this isolate's in-memory SharedPreferences cache.
  void writeExternal(String key, Object value) {
    disk[key] = value;
  }

  @override
  Future<void> reload() async {
    reloadCount++;
    _cache
      ..clear()
      ..addAll(disk);
  }

  @override
  Set<String> getKeys() => _cache.keys.toSet();

  @override
  Object? get(String key) => _cache[key];

  @override
  bool? getBool(String key) => _cache[key] as bool?;

  @override
  int? getInt(String key) => _cache[key] as int?;

  @override
  double? getDouble(String key) => _cache[key] as double?;

  @override
  String? getString(String key) => _cache[key] as String?;

  @override
  bool containsKey(String key) => _cache.containsKey(key);

  @override
  List<String>? getStringList(String key) =>
      (_cache[key] as List?)?.cast<String>();

  @override
  Future<bool> setBool(String key, bool value) async {
    disk[key] = value;
    _cache[key] = value;
    return true;
  }

  @override
  Future<bool> setInt(String key, int value) async {
    disk[key] = value;
    _cache[key] = value;
    return true;
  }

  @override
  Future<bool> setDouble(String key, double value) async {
    disk[key] = value;
    _cache[key] = value;
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    disk[key] = value;
    _cache[key] = value;
    return true;
  }

  @override
  Future<bool> setStringList(String key, List<String> value) async {
    final copy = List<String>.from(value);
    disk[key] = copy;
    _cache[key] = copy;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    disk.remove(key);
    _cache.remove(key);
    return true;
  }

  @override
  Future<bool> commit() async => true;

  @override
  Future<bool> clear() async {
    disk.clear();
    _cache.clear();
    return true;
  }
}

class _InMemoryPrefsStore implements PersonaDailyPrefsStore {
  final Map<String, PersonaDailyMessageSettings> settingsByUser = {};
  final Map<String, PersonaDailyDeliveryRecord> recordsByKey = {};
  final Map<String, PersonaDailyDeliveryRecord> latestByUser = {};
  final Map<String, int> tzOffsets = {};
  final Map<String, List<PersonaDailyNudgedEntry>> recentNudgesByUser = {};
  bool askedPermission = false;
  bool throwOnLoadSettings = false;

  @override
  Future<PersonaDailyMessageSettings> loadSettings(String userId) async {
    if (throwOnLoadSettings) {
      throw StateError('Simulated prefs failure');
    }
    return settingsByUser[userId] ?? const PersonaDailyMessageSettings();
  }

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
      recordsByKey[profileDateKey];

  @override
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record) async {
    recordsByKey[record.profileDateKey] = record;
    latestByUser[record.userId] = record;
  }

  @override
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(
    String userId,
  ) async =>
      latestByUser[userId];

  @override
  Future<bool> wasPermissionAsked() async => askedPermission;

  @override
  Future<void> markPermissionAsked() async {
    askedPermission = true;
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

  @override
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(
    String userId,
  ) async =>
      recentNudgesByUser[userId] ?? const [];

  @override
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  ) async {
    recentNudgesByUser[userId] = List.unmodifiable(entries);
  }
}

class _PostedNotification {
  const _PostedNotification({
    required this.id,
    required this.characterId,
    required this.characterName,
    required this.title,
    required this.neutralBody,
    required this.payload,
    required this.channelName,
    required this.userId,
    required this.messageId,
  });

  final int id;
  final String characterId;
  final String characterName;
  final String title;
  final String neutralBody;
  final String payload;
  final String channelName;
  final String? userId;
  final int? messageId;
}

class _FakeNotificationBackend implements PersonaDailyNotificationBackend {
  bool notificationsEnabled = true;
  bool channelEnabled = true;
  bool failOnShow = false;
  int permissionRequests = 0;
  int openSettingsCalls = 0;
  final List<_PostedNotification> posted = [];

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async =>
      PersonaDailyNotificationStatus(
        notificationsEnabled: notificationsEnabled,
        channelEnabled: channelEnabled,
      );

  @override
  Future<bool?> requestPermission() async {
    permissionRequests++;
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<bool?> openAppNotificationSettings() async {
    openSettingsCalls++;
    return true;
  }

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
    if (failOnShow) return false;
    posted.add(
      _PostedNotification(
        id: id,
        characterId: characterId,
        characterName: characterName,
        title: title,
        neutralBody: neutralBody,
        payload: payload,
        channelName: channelName,
        userId: userId,
        messageId: messageId,
      ),
    );
    return true;
  }
}

class _FakeWorkScheduler implements PersonaDailyWorkScheduler {
  final List<Duration> scheduledDelays = [];
  int cancelCalls = 0;
  bool throwOnSchedule = false;

  @override
  Future<void> scheduleNextRun(Duration delay) async {
    if (throwOnSchedule) {
      throw StateError('Simulated scheduler failure');
    }
    scheduledDelays.add(delay);
  }

  @override
  Future<void> cancelScheduledRun() async {
    cancelCalls++;
  }
}

class _FakeContentGenerator implements PersonaDailyContentGenerator {
  PersonaDailyContextCandidate? candidate;
  List<PersonaDailyContextCandidate>? candidates;
  Set<String> lastExcludedIds = const {};
  String? aiResponse;
  bool throwOnGenerate = false;
  int generateCalls = 0;
  Completer<void>? generateGate;
  Completer<void>? generateStarted;

  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId, {
    Set<String> excludedIds = const {},
  }) async {
    lastExcludedIds = Set.unmodifiable(excludedIds);
    if (candidates != null) {
      for (final item in candidates!) {
        if (!excludedIds.contains(item.factId) &&
            (item.taskId == null || !excludedIds.contains(item.taskId))) {
          return item;
        }
      }
      return null;
    }
    return candidate;
  }

  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async {
    generateCalls++;
    if (generateStarted != null && !generateStarted!.isCompleted) {
      generateStarted!.complete();
    }
    if (generateGate != null) {
      await generateGate!.future;
    }
    if (throwOnGenerate) {
      throw Exception('Network offline');
    }
    return aiResponse;
  }
}

class _SavedHistoryMessage {
  const _SavedHistoryMessage({
    required this.id,
    required this.characterId,
    required this.content,
    required this.episodeId,
    required this.factId,
  });

  final int id;
  final String characterId;
  final String content;
  final String episodeId;
  final String? factId;
}

class _FakeHistoryWriter implements PersonaDailyHistoryWriter {
  int _nextId = 100;
  final List<_SavedHistoryMessage> saved = [];
  bool throwOnSave = false;

  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async {
    if (throwOnSave) {
      throw StateError('Simulated history write failure');
    }
    // Mimic PersonaChatConversationStorage.appendTurn idempotency by episodeId.
    final existing = saved.where((m) => m.episodeId == episodeId).firstOrNull;
    if (existing != null) return existing.id;
    final id = _nextId++;
    saved.add(
      _SavedHistoryMessage(
        id: id,
        characterId: characterId,
        content: content,
        episodeId: episodeId,
        factId: factId,
      ),
    );
    return id;
  }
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
  ) async =>
      characters.where((c) => c.id == characterId).firstOrNull;

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) async =>
      characters.where((c) => c.isPrimaryCompanion).firstOrNull;
}

void main() {
  setUpAll(() async {
    await UserStorage.initL10n();
  });

  final aria = CharacterModel(
    id: 'aria',
    name: 'Aria',
    tags: const ['planner'],
    persona: 'Helpful persona',
    enabled: true,
    isPrimaryCompanion: true,
  );
  final theo = CharacterModel(
    id: 'theo',
    name: 'Theo',
    tags: const ['coach'],
    persona: 'Calm persona',
    enabled: true,
  );

  PersonaDailyMessageService createService({
    required _FakeClock clock,
    required PersonaDailyPrefsStore prefs,
    required _FakeNotificationBackend notifications,
    required _FakeWorkScheduler scheduler,
    required PersonaDailyContentGenerator contentGenerator,
    required _FakeHistoryWriter historyWriter,
    List<CharacterModel>? characters,
    ActiveAssistantService? activeAssistantService,
    PersonaFeedbackComplianceRecorder? feedbackRecorder,
    String languageCode = 'pt',
  }) {
    return PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: notifications,
      workScheduler: scheduler,
      contentGenerator: contentGenerator,
      historyWriter: historyWriter,
      characterResolver: _FakeCharacterResolver(characters ?? [aria, theo]),
      activeAssistantService: activeAssistantService ??
          ActiveAssistantService.forTesting(
            clock: clock.call,
            loadSettings: () async => ActiveAssistantSettings(
              quietHoursEnabled: false,
            ),
            saveSettings: (_) async {},
            loadStalledSnoozeMap: () async => const {},
            loadPersonaSuggestionsRaw: () async => null,
          ),
      feedbackRecorder: feedbackRecorder ?? (_) async {},
      clock: clock.call,
      languageCodeProvider: () => languageCode,
    );
  }

  test('runs 3 days: valid context, no context, and offline/AI failure',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    // Day 1: valid context + AI succeeds -> link to origin included.
    generator.candidate = PersonaDailyContextCandidate(
      factId: 'fact_123',
      title: 'Project idea',
      summary: 'Sketch a local-first note flow.',
      timestamp: DateTime(2026, 12, 6, 18, 0),
    );
    generator.aiResponse = 'Como ficou aquela ideia de fluxo local-first?';

    final day1 = await service.runScheduledCheck(userId: 'u1');
    expect(day1, PersonaDailyRunOutcome.deliveredWithContext);
    expect(history.saved.length, 1);
    expect(history.saved.first.factId, 'fact_123');
    expect(history.saved.first.content, contains('memex://card/fact_123'));
    expect(notifications.posted.length, 1);
    expect(notifications.posted.first.payload, 'persona:aria:100');
    // The notifier shows this message; the fallback text stays neutral.
    expect(notifications.posted.first.messageId, 100);
    expect(notifications.posted.first.userId, 'u1');
    expect(
        notifications.posted.first.neutralBody, isNot(contains('local-first')));

    // Day 2: no eligible context -> brief local greeting, no AI call.
    clock.now = DateTime(2026, 12, 8, 9, 10);
    generator.candidate = null;
    generator.aiResponse = null;

    final day2 = await service.runScheduledCheck(userId: 'u1');
    expect(day2, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(generator.generateCalls, 1);
    expect(history.saved.length, 2);
    expect(history.saved[1].factId, isNull);
    expect(
      history.saved[1].content,
      PersonaDailyScheduler.localFallbackGreeting(
        characterName: 'Aria',
        languageCode: 'pt',
        date: clock.now,
      ),
    );
    expect(notifications.posted.length, 2);

    // Day 3: context exists, but AI/network fails -> local greeting fallback.
    clock.now = DateTime(2026, 12, 9, 9, 15);
    generator.candidate = PersonaDailyContextCandidate(
      factId: 'fact_999',
      title: 'Reading note',
      summary: 'Notes on sleep habits.',
      timestamp: DateTime(2026, 12, 8, 20, 0),
    );
    generator.throwOnGenerate = true;

    final day3 = await service.runScheduledCheck(userId: 'u1');
    expect(day3, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(history.saved.length, 3);
    expect(history.saved[2].factId, isNull);
    expect(notifications.posted.length, 3);
  });

  test('does not duplicate on same day or when changing hour/persona',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 30));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    expect(
      await service.runScheduledCheck(userId: 'u1'),
      PersonaDailyRunOutcome.deliveredWithFallback,
    );

    // Repeating on same day does nothing.
    expect(
      await service.runScheduledCheck(userId: 'u1'),
      PersonaDailyRunOutcome.alreadyDeliveredToday,
    );

    // Changing hour and persona on the same day does not send another message.
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'theo',
        hour: 10,
        minute: 0,
      ),
    );
    clock.now = DateTime(2026, 12, 7, 10, 5);
    expect(
      await service.runScheduledCheck(userId: 'u1'),
      PersonaDailyRunOutcome.alreadyDeliveredToday,
    );
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
  });

  test('does not publish backlog from missed past days after reboot/reopen',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    await service.runScheduledCheck(userId: 'u1');
    expect(history.saved.length, 1);

    // Simulate device off / no runs on Dec 8 and Dec 9; reopen on Dec 10.
    clock.now = DateTime(2026, 12, 10, 11, 0);
    final outcome = await service.reconcileOnAppOpen(userId: 'u1');
    expect(outcome, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(history.saved.length, 2);
    expect(history.saved.last.episodeId, 'daily_persona:u1:2026-12-10');
    expect(notifications.posted.length, 2);
  });

  test(
      'reconciles interruption between saving history and posting notification',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend()..failOnShow = true;
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    // Interruption: history saved, notification failed.
    final first = await service.runScheduledCheck(userId: 'u1');
    expect(first, PersonaDailyRunOutcome.savedHistoryNotificationBlocked);
    expect(history.saved.length, 1);
    expect(notifications.posted, isEmpty);

    // Retry / reconcile: posts notification without duplicating history.
    notifications.failOnShow = false;
    clock.now = DateTime(2026, 12, 7, 9, 10);
    final second = await service.runScheduledCheck(userId: 'u1');
    expect(second, PersonaDailyRunOutcome.reconciledNotification);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
    expect(notifications.posted.first.payload, 'persona:aria:100');
  });

  test('handles timezone change and blocked channel/permission', () async {
    final clock = _FakeClock(DateTime.utc(2026, 12, 7, 12, 0));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend()
      ..notificationsEnabled = false;
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    // Blocked notifications: saves history, marks notificationBlocked, never claims delivered.
    final blockedOutcome = await service.runScheduledCheck(userId: 'u1');
    expect(
      blockedOutcome,
      PersonaDailyRunOutcome.savedHistoryNotificationBlocked,
    );
    final record = await service.loadTodayRecord('u1');
    expect(record?.notificationPosted, isFalse);
    expect(record?.notificationBlocked, isTrue);
    expect(await service.sendTestNotification(userId: 'u1'), isFalse);

    // Unblock channel and advance to next local day -> reconciles/delivers.
    notifications.notificationsEnabled = true;
    notifications.channelEnabled = false;
    expect(await service.sendTestNotification(userId: 'u1'), isFalse);

    notifications.channelEnabled = true;
    expect(await service.sendTestNotification(userId: 'u1'), isTrue);
    expect(history.saved.length, 1); // Test notice never writes chat history.

    // Timezone shift / next day:
    clock.now = DateTime(2026, 12, 8, 9, 5);
    expect(
      await service.runScheduledCheck(userId: 'u1'),
      PersonaDailyRunOutcome.deliveredWithFallback,
    );
    expect(history.saved.length, 2);
  });

  test('disabled setting cancels schedule and does not emit messages',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    expect(
      await service.runScheduledCheck(userId: 'u1'),
      PersonaDailyRunOutcome.disabled,
    );
    expect(scheduler.cancelCalls, 1);
    expect(history.saved, isEmpty);
    expect(notifications.posted, isEmpty);
  });

  test('SharedPrefsDailyStore reloads SharedPreferences on every read method',
      () async {
    final fakePrefs = _StaleCacheSharedPreferences();
    final store = PersonaDailyMessageService.createSharedPrefsStore(
      getInstance: () async => fakePrefs,
    );
    final now = DateTime(2026, 12, 7, 9, 5);
    final pKey = PersonaDailyScheduler.profileDateKey('u1', now);
    final record = PersonaDailyDeliveryRecord(
      profileDateKey: pKey,
      userId: 'u1',
      localDateKey: PersonaDailyScheduler.formatLocalDateKey(now),
      characterId: 'aria',
      episodeId: PersonaDailyScheduler.episodeId('u1', now),
      messageId: 42,
      historySaved: true,
      notificationPosted: true,
      notificationBlocked: false,
      source: PersonaDailyMessageSource.contextAi,
      factId: 'fact_1',
      timezoneOffsetMinutes: -180,
      updatedAt: now,
    );

    // Simulate a background isolate writing directly to disk without updating
    // the warm main isolate's SharedPreferences cache.
    fakePrefs.writeExternal(
      'persona_daily_settings_v1_u1',
      jsonEncode(
        const PersonaDailyMessageSettings(
          enabled: true,
          characterId: 'theo',
          hour: 10,
          minute: 30,
        ).toJson(),
      ),
    );
    fakePrefs.writeExternal(
      'persona_daily_record_v1_$pKey',
      jsonEncode(record.toJson()),
    );
    fakePrefs.writeExternal(
      'persona_daily_latest_v1_u1',
      jsonEncode(record.toJson()),
    );
    fakePrefs.writeExternal('persona_daily_permission_asked_v1', true);
    fakePrefs.writeExternal('persona_daily_tz_offset_v1_u1', -180);

    expect(fakePrefs.reloadCount, 0);

    final loadedSettings = await store.loadSettings('u1');
    expect(loadedSettings.enabled, isTrue);
    expect(loadedSettings.characterId, 'theo');
    expect(loadedSettings.hour, 10);
    expect(loadedSettings.minute, 30);
    expect(fakePrefs.reloadCount, 1);

    final loadedRecord = await store.loadDeliveryRecord(pKey);
    expect(loadedRecord?.messageId, 42);
    expect(loadedRecord?.notificationPosted, isTrue);
    expect(fakePrefs.reloadCount, 2);

    final latestRecord = await store.loadLatestDeliveryRecord('u1');
    expect(latestRecord?.profileDateKey, pKey);
    expect(fakePrefs.reloadCount, 3);

    expect(await store.wasPermissionAsked(), isTrue);
    expect(fakePrefs.reloadCount, 4);

    expect(await store.loadLastTimezoneOffsetMinutes('u1'), -180);
    expect(fakePrefs.reloadCount, 5);
  });

  test(
      'main isolate observes background isolate delivery without duplicating message',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 30));
    final fakePrefs = _StaleCacheSharedPreferences();
    final store = PersonaDailyMessageService.createSharedPrefsStore(
      getInstance: () async => fakePrefs,
    );
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator()
      ..candidate = PersonaDailyContextCandidate(
        factId: 'fact_bg',
        title: 'Note',
        summary: 'Background test note.',
        timestamp: DateTime(2026, 12, 6, 18, 0),
      )
      ..aiResponse = 'Oi!';
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: store,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    // Warm main isolate cache with enabled settings.
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    expect(await service.loadTodayRecord('u1'), isNull);

    // Simulate WorkManager background isolate writing today's delivery record
    // directly to disk while main isolate cache remains stale.
    final pKey = PersonaDailyScheduler.profileDateKey('u1', clock.now);
    final bgRecord = PersonaDailyDeliveryRecord(
      profileDateKey: pKey,
      userId: 'u1',
      localDateKey: PersonaDailyScheduler.formatLocalDateKey(clock.now),
      characterId: 'aria',
      episodeId: PersonaDailyScheduler.episodeId('u1', clock.now),
      messageId: 77,
      historySaved: true,
      notificationPosted: true,
      notificationBlocked: false,
      source: PersonaDailyMessageSource.contextAi,
      factId: 'fact_bg',
      timezoneOffsetMinutes: clock.now.timeZoneOffset.inMinutes,
      updatedAt: clock.now,
    );
    final encoded = jsonEncode(bgRecord.toJson());
    fakePrefs.writeExternal('persona_daily_record_v1_$pKey', encoded);
    fakePrefs.writeExternal('persona_daily_latest_v1_u1', encoded);

    // App resume reconciles in warm main isolate: must reload and skip delivery.
    final outcome = await service.reconcileOnAppOpen(userId: 'u1');
    expect(outcome, PersonaDailyRunOutcome.alreadyDeliveredToday);
    expect(generator.generateCalls, 0);
    expect(history.saved, isEmpty);
    expect(notifications.posted, isEmpty);

    // Settings card reads refreshed latest record.
    final latest = await service.loadLatestRecord('u1');
    expect(latest?.messageId, 77);
    expect(latest?.notificationPosted, isTrue);

    // Same-day schedule edit reads refreshed record and schedules for tomorrow.
    scheduler.scheduledDelays.clear();
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'theo',
        hour: 10,
        minute: 0,
      ),
    );
    expect(scheduler.scheduledDelays.length, 1);
    expect(
      scheduler.scheduledDelays.single,
      greaterThan(const Duration(hours: 12)),
    );
  });

  test('coalesces concurrent runScheduledCheck calls for the same userId',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final gate = Completer<void>();
    final started = Completer<void>();
    final generator = _FakeContentGenerator()
      ..candidate = PersonaDailyContextCandidate(
        factId: 'fact_concurrent',
        title: 'Concurrent test',
        summary: 'Ensure at-most-once execution.',
        timestamp: DateTime(2026, 12, 6, 20, 0),
      )
      ..aiResponse = 'Bom dia!'
      ..generateGate = gate
      ..generateStarted = started;
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    final firstFuture = service.runScheduledCheck(userId: 'u1');
    await started.future;
    final secondFuture = service.runScheduledCheck(userId: 'u1');
    final thirdFuture = service.reconcileOnAppOpen(userId: 'u1');

    expect(identical(firstFuture, secondFuture), isTrue);

    gate.complete();
    final outcomes =
        await Future.wait([firstFuture, secondFuture, thirdFuture]);

    expect(
      outcomes,
      everyElement(PersonaDailyRunOutcome.deliveredWithContext),
    );
    expect(generator.generateCalls, 1);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);

    // Subsequent sequential call is not stuck on the old future.
    final followUp = await service.runScheduledCheck(userId: 'u1');
    expect(followUp, PersonaDailyRunOutcome.alreadyDeliveredToday);
  });

  test('a failure waits for tomorrow once the retry window is over', () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 8, 0));
    final scheduler = _FakeWorkScheduler();
    final history = _FakeHistoryWriter()..throwOnSave = true;
    final service = createService(
      clock: clock,
      prefs: _InMemoryPrefsStore(),
      notifications: _FakeNotificationBackend(),
      scheduler: scheduler,
      contentGenerator: _FakeContentGenerator(),
      historyWriter: history,
    );
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    Future<Duration> delayAfterFailureAt(int hour, int minute) async {
      clock.now = DateTime(2026, 12, 7, hour, minute);
      scheduler.scheduledDelays.clear();
      expect(
        await service.runScheduledCheck(userId: 'u1'),
        PersonaDailyRunOutcome.failed,
      );
      return scheduler.scheduledDelays.single;
    }

    expect(await delayAfterFailureAt(11, 59), const Duration(minutes: 15));
    expect(await delayAfterFailureAt(12, 0), const Duration(hours: 21));
  });

  test('cleans up in-flight guard after failure so later checks can succeed',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    prefs.throwOnLoadSettings = true;
    final failedOutcome = await service.runScheduledCheck(userId: 'u1');
    expect(failedOutcome, PersonaDailyRunOutcome.failed);

    prefs.throwOnLoadSettings = false;
    final recoveredOutcome = await service.runScheduledCheck(userId: 'u1');
    expect(recoveredOutcome, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
  });

  test('defers delivery during quiet hours and delivers after quiet hours end',
      () async {
    // 2026-12-07 06:30 Sao Paulo = 09:30 UTC (inside 22:00-08:00 quiet hours)
    final clock = _FakeClock(DateTime.utc(2026, 12, 7, 9, 30));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator()
      ..candidate = PersonaDailyContextCandidate(
        factId: 'fact_quiet',
        title: 'Private note',
        summary: 'Sensitive private note text that must not appear in logs.',
        timestamp: DateTime.utc(2026, 12, 6, 18, 0),
      )
      ..aiResponse = 'Oi! Vamos retomar aquela nota?';
    final history = _FakeHistoryWriter();
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final assistantService = ActiveAssistantService.forTesting(
      clock: clock.call,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        quietHoursStartMinutes: 1320, // 22:00
        quietHoursEndMinutes: 480, // 08:00
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => const {},
      loadPersonaSuggestionsRaw: () async => null,
    );
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        // Due in any machine time zone at 09:30 UTC, so silence decides.
        hour: 0,
        minute: 0,
      ),
    );
    scheduler.scheduledDelays.clear();

    final deferred = await service.runScheduledCheck(userId: 'u1');
    expect(deferred, PersonaDailyRunOutcome.deferredSilenced);
    expect(generator.generateCalls, 0);
    expect(history.saved, isEmpty);
    expect(notifications.posted, isEmpty);
    // 06:30 -> 08:00 Sao Paulo = 90 minutes
    expect(scheduler.scheduledDelays, [const Duration(minutes: 90)]);
    expect(complianceEvents.length, 1);
    expect(complianceEvents.first.channel, PersonaOutreachChannel.dailyMessage);
    expect(complianceEvents.first.gate, PersonaFeedbackGate.quietHours);
    expect(
      complianceEvents.first.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    expect(
      complianceEvents.first.deferredUntil,
      DateTime.utc(2026, 12, 7, 11, 0),
    );
    expect(
      jsonEncode(complianceEvents.first.toJson()),
      isNot(contains('Sensitive private note')),
    );

    // Advance clock to 08:00 Sao Paulo (11:00 UTC) -> quiet hours ended -> delivers.
    clock.now = DateTime.utc(2026, 12, 7, 11, 0);
    final delivered = await service.runScheduledCheck(userId: 'u1');
    expect(delivered, PersonaDailyRunOutcome.deliveredWithContext);
    expect(generator.generateCalls, 1);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
  });

  test('defers delivery during temporary silencedUntilIso and delivers after',
      () async {
    // 2026-12-07 10:00 Sao Paulo = 13:00 UTC (outside quiet hours)
    final clock = _FakeClock(DateTime.utc(2026, 12, 7, 13, 0));
    final silencedUntil = DateTime.utc(2026, 12, 7, 15, 0);
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final assistantService = ActiveAssistantService.forTesting(
      clock: clock.call,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        silencedUntilIso: silencedUntil.toIso8601String(),
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => const {},
      loadPersonaSuggestionsRaw: () async => null,
    );
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    scheduler.scheduledDelays.clear();

    final deferred = await service.runScheduledCheck(userId: 'u1');
    expect(deferred, PersonaDailyRunOutcome.deferredSilenced);
    expect(scheduler.scheduledDelays, [const Duration(hours: 2)]);
    expect(complianceEvents.single.gate, PersonaFeedbackGate.temporarySilence);
    expect(history.saved, isEmpty);
    expect(notifications.posted, isEmpty);

    clock.now = silencedUntil;
    final delivered = await service.runScheduledCheck(userId: 'u1');
    expect(delivered, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
  });

  test(
      'excludes snoozed task IDs and recently dismissed suggestions from daily candidate selection',
      () async {
    final clock = _FakeClock(DateTime.utc(2026, 12, 7, 13, 0));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator()
      ..candidates = [
        PersonaDailyContextCandidate(
          factId: 'snoozed-task-1',
          taskId: 'snoozed-task-1',
          title: 'Snoozed task',
          summary: 'Secret snoozed task details.',
          timestamp: DateTime.utc(2026, 12, 6, 18, 0),
        ),
        PersonaDailyContextCandidate(
          factId: 'dismissed-prop-1',
          taskId: 'dismissed-prop-1',
          title: 'Dismissed suggestion',
          summary: 'Secret dismissed suggestion details.',
          timestamp: DateTime.utc(2026, 12, 6, 17, 0),
        ),
        PersonaDailyContextCandidate(
          factId: 'eligible-fact-2',
          title: 'Fresh note',
          summary: 'Eligible note to discuss today.',
          timestamp: DateTime.utc(2026, 12, 6, 16, 0),
        ),
      ]
      ..aiResponse = 'Como está andando aquela nota elegível?';
    final history = _FakeHistoryWriter();
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final dismissedSuggestion = PersonaTaskSuggestion(
      id: 'sug-dismissed-1',
      characterId: 'aria',
      characterName: 'Aria',
      message: 'Raw suggestion text that must never be logged',
      proposal: TodoProposal(
        id: 'dismissed-prop-1',
        title: 'Dismissed task title',
        dateState: TodoProposalDateState.unspecified,
        timeState: TodoProposalTimeState.unspecified,
      ),
      createdAt: DateTime.utc(2026, 12, 6, 10, 0).toIso8601String(),
      dismissed: true,
      dismissedAt: DateTime.utc(2026, 12, 6, 12, 0).toIso8601String(),
    );
    final assistantService = ActiveAssistantService.forTesting(
      clock: clock.call,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: false,
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => {
        'snoozed-task-1': DateTime.utc(2026, 12, 10, 0, 0).toIso8601String(),
      },
      loadPersonaSuggestionsRaw: () async =>
          jsonEncode([dismissedSuggestion.toJson()]),
    );
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    final outcome = await service.runScheduledCheck(userId: 'u1');
    expect(outcome, PersonaDailyRunOutcome.deliveredWithContext);
    expect(
      generator.lastExcludedIds,
      containsAll(['snoozed-task-1', 'dismissed-prop-1', 'sug-dismissed-1']),
    );
    expect(history.saved.single.factId, 'eligible-fact-2');
    expect(complianceEvents, isNotEmpty);
    expect(
      complianceEvents.first.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    final loggedJson = jsonEncode(complianceEvents.first.toJson());
    expect(loggedJson, isNot(contains('Secret snoozed task')));
    expect(loggedJson, isNot(contains('Raw suggestion text')));
  });

  test(
      'does not repeat unchanged card on consecutive days and falls back to greeting',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final history = _FakeHistoryWriter();
    final cardTime = DateTime(2026, 12, 6, 18, 0);
    final capturedPrompts = <String>[];

    final generator = PersonaDailyMessageService.createDefaultContentGenerator(
      prefsStore: prefs,
      clock: clock.call,
      loadCards: (_) async => [
        TimelineCardModel(
          id: 'fact_repeat_guard',
          title: 'Local-first design',
          rawText: 'Should we keep all persona state in SharedPreferences?',
          timestamp: cardTime,
          tags: const [],
          status: 'completed',
          uiConfigs: const [],
        ),
      ],
      loadTodos: (_) async => const [],
      invokeLlm: ({required String userId, required String prompt}) async {
        capturedPrompts.add(prompt);
        return 'Como ficou a decisão sobre guardar o estado local?';
      },
    );

    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    // Day 1: card is selected, whyNowSignal is in prompt, origin link preserved.
    final day1 = await service.runScheduledCheck(userId: 'u1');
    expect(day1, PersonaDailyRunOutcome.deliveredWithContext);
    expect(capturedPrompts.length, 1);
    expect(capturedPrompts.single, contains('whyNowSignal=open_question'));
    expect(history.saved.length, 1);
    expect(history.saved.first.factId, 'fact_repeat_guard');
    expect(
      history.saved.first.content,
      contains('memex://card/fact_repeat_guard'),
    );

    // Day 2: same unchanged card is excluded -> falls back to local greeting with 0 LLM calls.
    clock.now = DateTime(2026, 12, 8, 9, 5);
    final day2 = await service.runScheduledCheck(userId: 'u1');
    expect(day2, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(capturedPrompts.length, 1);
    expect(history.saved.length, 2);
    expect(history.saved[1].factId, isNull);
    expect(
      history.saved[1].content,
      PersonaDailyScheduler.localFallbackGreeting(
        characterName: 'Aria',
        languageCode: 'pt',
        date: clock.now,
      ),
    );
  });

  test('offline fallback makes no AI call and writes the local-day greeting',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 31, 9, 0));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    generator.candidate = null;

    final outcome = await service.runScheduledCheck(userId: 'u1');

    expect(outcome, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(generator.generateCalls, 0);
    expect(history.saved.single.factId, isNull);
    expect(
      history.saved.single.content,
      PersonaDailyScheduler.localFallbackGreeting(
        characterName: 'Aria',
        languageCode: 'pt',
        date: clock.now,
      ),
    );
  });

  test(
      'default generator selects open commitment when latest card is in cooldown and passes whyNowSignal in EN',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 8, 9, 5));
    final fakePrefs = _StaleCacheSharedPreferences();
    final store = PersonaDailyMessageService.createSharedPrefsStore(
      getInstance: () async => fakePrefs,
    );
    final cardTime = DateTime(2026, 12, 6, 18, 0);

    // Persist Day 1 nudge externally to verify reload() + cooldown persistence.
    fakePrefs.writeExternal(
      'persona_daily_recent_nudges_v1_u1',
      jsonEncode([
        PersonaDailyNudgedEntry(
          factId: 'fact_seen',
          updatedAt: cardTime,
          nudgedAt: DateTime(2026, 12, 7, 9, 5),
        ).toJson(),
      ]),
    );

    final capturedPrompts = <String>[];
    final generator = PersonaDailyMessageService.createDefaultContentGenerator(
      prefsStore: store,
      clock: clock.call,
      loadCards: (_) async => [
        TimelineCardModel(
          id: 'fact_seen',
          title: 'Seen card',
          rawText: 'Already nudged yesterday and not updated since.',
          timestamp: cardTime,
          tags: const [],
          status: 'completed',
          uiConfigs: const [],
        ),
      ],
      loadTodos: (_) async => [
        TodoItem(
          id: 'todo_due',
          text: 'Confirm dentist appointment',
          due: '2026-12-08',
          dueDate: '2026-12-08',
          done: false,
          createdAt: DateTime(2026, 12, 5, 10, 0).toIso8601String(),
        ),
      ],
      invokeLlm: ({required String userId, required String prompt}) async {
        capturedPrompts.add(prompt);
        return 'Your dentist appointment confirmation is due today — did you get a chance to call?';
      },
    );

    final candidate = await generator.loadEligibleContext('u1');
    expect(fakePrefs.reloadCount, 1);
    expect(candidate, isNotNull);
    expect(candidate!.factId, 'todo:todo_due');
    expect(candidate.whyNowSignal, 'open_commitment_due_today');

    final generated = await generator.generateFromContext(
      userId: 'u1',
      character: aria,
      candidate: candidate,
      languageCode: 'en',
    );
    expect(generated, isNotNull);
    expect(
      capturedPrompts.single,
      contains('whyNowSignal=open_commitment_due_today'),
    );
    expect(capturedPrompts.single, contains('2 days ago'));
  });

  test(
      'default generator skips excluded top-scoring todo and sends contextual nudge for lower-scoring eligible card',
      () async {
    final clock = _FakeClock(DateTime.utc(2026, 12, 8, 13, 0));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final history = _FakeHistoryWriter();
    final capturedPrompts = <String>[];
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];

    final generator = PersonaDailyMessageService.createDefaultContentGenerator(
      prefsStore: prefs,
      clock: clock.call,
      loadCards: (_) async => [
        TimelineCardModel(
          id: 'eligible_card_1',
          title: 'Study plan',
          rawText: 'Outline the next two chapters of the systems book.',
          timestamp: DateTime.utc(2026, 12, 6, 18, 0),
          tags: const [],
          status: 'completed',
          uiConfigs: const [],
        ),
      ],
      loadTodos: (_) async => [
        TodoItem(
          id: 'snoozed_todo_1',
          text: 'Pay annual domain renewal',
          due: '2026-12-08',
          dueDate: '2026-12-08',
          done: false,
          createdAt: DateTime.utc(2026, 12, 5, 10, 0).toIso8601String(),
        ),
      ],
      invokeLlm: ({required String userId, required String prompt}) async {
        capturedPrompts.add(prompt);
        return 'Como está indo o plano dos próximos capítulos do livro?';
      },
    );

    final assistantService = ActiveAssistantService.forTesting(
      clock: clock.call,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: false,
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => {
        'snoozed_todo_1': DateTime.utc(2026, 12, 10, 0, 0).toIso8601String(),
      },
      loadPersonaSuggestionsRaw: () async => null,
    );

    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    final outcome = await service.runScheduledCheck(userId: 'u1');

    expect(outcome, PersonaDailyRunOutcome.deliveredWithContext);
    expect(capturedPrompts, hasLength(1));
    expect(capturedPrompts.single, contains('Study plan'));
    expect(
        capturedPrompts.single, isNot(contains('Pay annual domain renewal')));
    expect(history.saved, hasLength(1));
    expect(history.saved.single.factId, 'eligible_card_1');
    expect(
      history.saved.single.content,
      contains('memex://card/eligible_card_1'),
    );
    expect(complianceEvents, isNotEmpty);
    expect(
      complianceEvents.first.gate,
      PersonaFeedbackGate.snoozedTask,
    );
    expect(
      complianceEvents.first.status,
      PersonaFeedbackComplianceStatus.respected,
    );
  });

  test('isDailyMessageTask matches one-off and periodic task names', () {
    expect(
      PersonaDailyMessageService.isDailyMessageTask(personaDailyMessageTask),
      isTrue,
    );
    expect(
      PersonaDailyMessageService.isDailyMessageTask(
        personaDailyMessageUniqueName,
      ),
      isTrue,
    );
    expect(
      PersonaDailyMessageService.isDailyMessageTask(
        personaDailyMessagePeriodicTask,
      ),
      isTrue,
    );
    expect(
      PersonaDailyMessageService.isDailyMessageTask(
        personaDailyMessagePeriodicUniqueName,
      ),
      isTrue,
    );
    expect(
      PersonaDailyMessageService.isDailyMessageTask('unrelated_task'),
      isFalse,
    );
  });

  test('runBackgroundTask returns false when initialization throws', () async {
    final l10nFailed = await PersonaDailyMessageService.runBackgroundTask(
      initL10n: () async => throw StateError('l10n init failed'),
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(l10nFailed, isFalse);

    final routerFailed = await PersonaDailyMessageService.runBackgroundTask(
      initL10n: () async {},
      ensureRouterInitialized: () async =>
          throw StateError('router init failed'),
      getUserId: () async => 'u1',
    );
    expect(routerFailed, isFalse);
  });

  test('runBackgroundTask returns false when userId is null or empty',
      () async {
    final nullUser = await PersonaDailyMessageService.runBackgroundTask(
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => null,
    );
    expect(nullUser, isFalse);

    final emptyUser = await PersonaDailyMessageService.runBackgroundTask(
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => '',
    );
    expect(emptyUser, isFalse);
  });

  test(
      'runBackgroundTask returns false on check failure and true on disabled/success/already-delivered',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    // Disabled -> returns true (no retry).
    final disabledResult = await PersonaDailyMessageService.runBackgroundTask(
      service: service,
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(disabledResult, isTrue);

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );

    // Check failure (loadSettings throws) -> returns false (retry).
    prefs.throwOnLoadSettings = true;
    final failedResult = await PersonaDailyMessageService.runBackgroundTask(
      service: service,
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(failedResult, isFalse);
    expect(history.saved, isEmpty);

    // Retry succeeds -> returns true and delivers once.
    prefs.throwOnLoadSettings = false;
    final deliveredResult = await PersonaDailyMessageService.runBackgroundTask(
      service: service,
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(deliveredResult, isTrue);
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);

    // Repeated periodic safety-net triggers on the same day return true and
    // never double-deliver.
    for (final hour in [12, 18, 23]) {
      clock.now = DateTime(2026, 12, 7, hour, 0);
      final periodicResult = await PersonaDailyMessageService.runBackgroundTask(
        service: service,
        initL10n: () async {},
        ensureRouterInitialized: () async {},
        getUserId: () async => 'u1',
      );
      expect(periodicResult, isTrue);
    }
    expect(history.saved.length, 1);
    expect(notifications.posted.length, 1);
  });

  test('retries today when the check fails after loading enabled settings',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter()..throwOnSave = true;
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      ),
    );
    scheduler.scheduledDelays.clear();

    // Downstream failure after settings loaded -> returns false via
    // runBackgroundTask, and tries again in 15 minutes.
    final result = await PersonaDailyMessageService.runBackgroundTask(
      service: service,
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(result, isFalse);
    expect(scheduler.scheduledDelays.length, 1);
    expect(
      scheduler.scheduledDelays.single,
      const Duration(minutes: 15),
    );

    // Even if best-effort scheduling also throws, failure is returned cleanly.
    scheduler.throwOnSchedule = true;
    final resultWhenSchedulerFails =
        await PersonaDailyMessageService.runBackgroundTask(
      service: service,
      initL10n: () async {},
      ensureRouterInitialized: () async {},
      getUserId: () async => 'u1',
    );
    expect(resultWhenSchedulerFails, isFalse);
  });

  test('noCharacter still schedules tomorrow so the daily loop survives',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore()
      ..settingsByUser['u1'] = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'missing_char',
        hour: 9,
        minute: 0,
      );
    final scheduler = _FakeWorkScheduler();
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: _FakeNotificationBackend(),
      workScheduler: scheduler,
      contentGenerator: _FakeContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _FakeCharacterResolver(const []),
      clock: clock.call,
      languageCodeProvider: () => 'pt',
    );

    final outcome = await service.runScheduledCheck(userId: 'u1');
    expect(outcome, PersonaDailyRunOutcome.noCharacter);
    expect(scheduler.scheduledDelays.length, 1);
    expect(
      scheduler.scheduledDelays.single,
      const Duration(hours: 23, minutes: 55),
    );
  });

  ActiveAssistantService unsilencedAssistant() =>
      ActiveAssistantService.forTesting(
        loadSettings: () async => ActiveAssistantSettings(
          quietHoursEnabled: false,
        ),
        saveSettings: (_) async {},
        loadStalledSnoozeMap: () async => const {},
        loadPersonaSuggestionsRaw: () async => null,
      );

  test('records sanitized diagnostics without personal IDs, names, or text',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore()
      ..settingsByUser['secret-user-123'] = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      );
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: _FakeNotificationBackend(),
      workScheduler: _FakeWorkScheduler(),
      contentGenerator: _FakeContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _FakeCharacterResolver(
        [
          CharacterModel(
            id: 'aria',
            name: 'Aria',
            tags: const [],
            persona: 'Synthetic persona',
            enabled: true,
          ),
        ],
      ),
      activeAssistantService: unsilencedAssistant(),
      clock: clock.call,
      languageCodeProvider: () => 'pt',
    );

    final outcome = await service.runScheduledCheck(
      userId: 'secret-user-123',
      deliveryContext: PersonaDeliveryContext.androidBackground,
    );
    expect(outcome, PersonaDailyRunOutcome.deliveredWithFallback);

    final latest = await service.loadLatestDiagnostic('secret-user-123');
    expect(latest, isNotNull);
    expect(latest!.origin, PersonaDeliveryContext.androidBackground.wireValue);
    expect(latest.decision, PersonaDailyRunOutcome.deliveredWithFallback.name);
    expect(latest.historySaved, isTrue);
    expect(latest.notificationAttempted, isTrue);
    expect(latest.notificationPosted, isTrue);

    final serialized = jsonEncode(latest.toJson());
    expect(serialized, isNot(contains('secret-user-123')));
    expect(serialized, isNot(contains('Aria')));
  });

  test(
      'cross-isolate run lock prevents duplicate history or notification on concurrent runs',
      () async {
    final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
    final prefs = _InMemoryPrefsStore()
      ..settingsByUser['u1'] = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 9,
        minute: 0,
      );
    final lockStore = InMemoryPersonaDailyRunLockStore();
    final history = _FakeHistoryWriter();
    final backend = _FakeNotificationBackend();

    final workerService = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: backend,
      workScheduler: _FakeWorkScheduler(),
      contentGenerator: _FakeContentGenerator(),
      historyWriter: history,
      characterResolver: _FakeCharacterResolver(
        [
          CharacterModel(
            id: 'aria',
            name: 'Aria',
            tags: const [],
            persona: 'Synthetic persona',
            enabled: true,
          ),
        ],
      ),
      runLockStore: lockStore,
      activeAssistantService: unsilencedAssistant(),
      clock: clock.call,
      languageCodeProvider: () => 'pt',
    );

    final foregroundService = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: backend,
      workScheduler: _FakeWorkScheduler(),
      contentGenerator: _FakeContentGenerator(),
      historyWriter: history,
      characterResolver: _FakeCharacterResolver(
        [
          CharacterModel(
            id: 'aria',
            name: 'Aria',
            tags: const [],
            persona: 'Synthetic persona',
            enabled: true,
          ),
        ],
      ),
      runLockStore: lockStore,
      activeAssistantService: unsilencedAssistant(),
      clock: clock.call,
      languageCodeProvider: () => 'pt',
    );

    final results = await Future.wait([
      workerService.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      ),
      foregroundService.reconcileOnAppOpen(userId: 'u1'),
    ]);

    expect(history.saved.length, 1);
    expect(backend.posted.length, 1);
    expect(results, contains(PersonaDailyRunOutcome.deliveredWithFallback));
  });

  group('SqlitePersonaDailyRunLockStore (real SQLite two-connection)', () {
    late Directory tempDir;
    late String dbPath;
    late SqlitePersonaDailyRunLockStore connA;
    late SqlitePersonaDailyRunLockStore connB;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('persona_lock_test_');
      dbPath = '${tempDir.path}/persona_daily_locks.sqlite';
      connA = SqlitePersonaDailyRunLockStore(databasePath: dbPath);
      connB = SqlitePersonaDailyRunLockStore(databasePath: dbPath);
    });

    tearDown(() async {
      await connA.close();
      await connB.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('enforces atomic mutual exclusion across two independent connections',
        () async {
      final baseTime = DateTime(2026, 12, 7, 9, 0);
      for (var i = 0; i < 10; i++) {
        final key = 'u1:2026-12-${(10 + i).toString().padLeft(2, '0')}';
        final results = await Future.wait([
          connA.tryAcquire(
            key,
            'owner_a_$i',
            baseTime,
            const Duration(minutes: 2),
          ),
          connB.tryAcquire(
            key,
            'owner_b_$i',
            baseTime,
            const Duration(minutes: 2),
          ),
        ]);
        expect(results.where((won) => won).length, 1);
        expect(results.where((won) => !won).length, 1);
      }
    });

    test(
        'enforces owner-only release and protects expired takeover from stale release',
        () async {
      final t0 = DateTime(2026, 12, 7, 9, 0);
      const key = 'u1:2026-12-07';

      expect(
        await connA.tryAcquire(key, 'owner_a', t0, const Duration(minutes: 2)),
        isTrue,
      );

      // Non-owner cannot release active lock.
      await connB.release(key, 'owner_b');
      expect(
        await connB.tryAcquire(key, 'owner_b', t0, const Duration(minutes: 2)),
        isFalse,
      );

      // Same owner can renew.
      expect(
        await connA.tryAcquire(
          key,
          'owner_a',
          t0.add(const Duration(seconds: 45)),
          const Duration(minutes: 2),
        ),
        isTrue,
      );

      // After TTL expires, connB can take over.
      final afterExpiry = t0.add(const Duration(minutes: 3));
      expect(
        await connB.tryAcquire(
          key,
          'owner_b',
          afterExpiry,
          const Duration(minutes: 2),
        ),
        isTrue,
      );

      // Stale owner_a release must NOT delete owner_b's lock.
      await connA.release(key, 'owner_a');
      expect(
        await connA.tryAcquire(
          key,
          'owner_a',
          afterExpiry.add(const Duration(seconds: 10)),
          const Duration(minutes: 2),
        ),
        isFalse,
      );

      // Owner_b release frees the key.
      await connB.release(key, 'owner_b');
      expect(
        await connA.tryAcquire(
          key,
          'owner_a',
          afterExpiry.add(const Duration(seconds: 11)),
          const Duration(minutes: 2),
        ),
        isTrue,
      );
    });

    test('isolates lock keys per profile', () async {
      final t0 = DateTime(2026, 12, 7, 9, 0);
      expect(
        await connA.tryAcquire(
          'u1:2026-12-07',
          'owner_u1',
          t0,
          const Duration(minutes: 2),
        ),
        isTrue,
      );
      expect(
        await connB.tryAcquire(
          'u2:2026-12-07',
          'owner_u2',
          t0,
          const Duration(minutes: 2),
        ),
        isTrue,
      );
    });

    test(
        'two services with real SQLite lock connections and stale SharedPrefs caches deliver at most once',
        () async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
      final sharedDisk = <String, Object>{};
      final workerPrefsRaw =
          _StaleCacheSharedPreferences(sharedDisk: sharedDisk);
      final fgPrefsRaw = _StaleCacheSharedPreferences(sharedDisk: sharedDisk);

      final workerPrefs = PersonaDailyMessageService.createSharedPrefsStore(
        getInstance: () async => workerPrefsRaw,
      );
      final fgPrefs = PersonaDailyMessageService.createSharedPrefsStore(
        getInstance: () async => fgPrefsRaw,
      );

      final gate = Completer<void>();
      final started = Completer<void>();
      final workerGen = _FakeContentGenerator()
        ..candidate = PersonaDailyContextCandidate(
          factId: 'fact_sqlite',
          title: 'Note',
          summary: 'Synthetic concurrent SQLite test.',
          timestamp: DateTime(2026, 12, 6, 18, 0),
        )
        ..aiResponse = 'Bom dia!'
        ..generateGate = gate
        ..generateStarted = started;
      final fgGen = _FakeContentGenerator()
        ..candidate = workerGen.candidate
        ..aiResponse = 'Bom dia!';

      final history = _FakeHistoryWriter();
      final backend = _FakeNotificationBackend();
      final workerScheduler = _FakeWorkScheduler();
      final fgScheduler = _FakeWorkScheduler();

      final workerService = PersonaDailyMessageService(
        prefsStore: workerPrefs,
        notificationBackend: backend,
        workScheduler: workerScheduler,
        contentGenerator: workerGen,
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connA,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );
      final fgService = PersonaDailyMessageService(
        prefsStore: fgPrefs,
        notificationBackend: backend,
        workScheduler: fgScheduler,
        contentGenerator: fgGen,
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connB,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );

      await workerService.updateSettings(
        'u1',
        const PersonaDailyMessageSettings(
          enabled: true,
          characterId: 'aria',
          hour: 9,
          minute: 0,
        ),
      );
      // Warm foreground prefs cache before worker runs.
      expect(await fgService.loadTodayRecord('u1'), isNull);

      final workerFuture = workerService.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      );
      await started.future;

      // Foreground isolate tries to reconcile while worker holds SQLite lock.
      final fgOutcome = await fgService.reconcileOnAppOpen(userId: 'u1');
      expect(fgOutcome, PersonaDailyRunOutcome.alreadyDeliveredToday);
      expect(fgGen.generateCalls, 0);

      gate.complete();
      final workerOutcome = await workerFuture;
      expect(workerOutcome, PersonaDailyRunOutcome.deliveredWithContext);
      expect(history.saved.length, 1);
      expect(backend.posted.length, 1);
      expect(workerScheduler.scheduledDelays.length, 2);

      // Foreground sees refreshed delivery record after reload.
      final postRecord = await fgService.loadTodayRecord('u1');
      expect(postRecord?.historySaved, isTrue);
      expect(postRecord?.notificationPosted, isTrue);
    });

    test(
        'aborts without duplicating if lease expires after >2 min and another connection takes over',
        () async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
      final prefs = _InMemoryPrefsStore()
        ..settingsByUser['u1'] = const PersonaDailyMessageSettings(
          enabled: true,
          characterId: 'aria',
          hour: 9,
          minute: 0,
        );
      final gate = Completer<void>();
      final started = Completer<void>();
      final slowGen = _FakeContentGenerator()
        ..candidate = PersonaDailyContextCandidate(
          factId: 'fact_slow',
          title: 'Slow AI',
          summary: 'Simulates >2m execution.',
          timestamp: DateTime(2026, 12, 6, 18, 0),
        )
        ..aiResponse = 'Resposta tardia'
        ..generateGate = gate
        ..generateStarted = started;
      final fastGen = _FakeContentGenerator();
      final history = _FakeHistoryWriter();
      final backend = _FakeNotificationBackend();

      final slowService = PersonaDailyMessageService(
        prefsStore: prefs,
        notificationBackend: backend,
        workScheduler: _FakeWorkScheduler(),
        contentGenerator: slowGen,
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connA,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );
      final fastService = PersonaDailyMessageService(
        prefsStore: prefs,
        notificationBackend: backend,
        workScheduler: _FakeWorkScheduler(),
        contentGenerator: fastGen,
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connB,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );

      final slowFuture = slowService.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      );
      await started.future;

      // Advance clock past the 2-minute TTL; second connection takes over.
      clock.now = DateTime(2026, 12, 7, 9, 8);
      final fastOutcome = await fastService.reconcileOnAppOpen(userId: 'u1');
      expect(fastOutcome, PersonaDailyRunOutcome.deliveredWithFallback);
      expect(history.saved.length, 1);
      expect(backend.posted.length, 1);

      // Slow isolate finishes AI call, detects lease_lost, and does NOT duplicate.
      gate.complete();
      final slowOutcome = await slowFuture;
      expect(slowOutcome, PersonaDailyRunOutcome.alreadyDeliveredToday);
      expect(history.saved.length, 1);
      expect(backend.posted.length, 1);

      final diagnostics = await slowService.loadDiagnostics('u1');
      expect(diagnostics.map((d) => d.decision), contains('lease_lost'));
    });

    test(
        'releases SQLite lock on failure/interruption so second connection can recover',
        () async {
      final clock = _FakeClock(DateTime(2026, 12, 7, 9, 5));
      final prefs = _InMemoryPrefsStore()
        ..settingsByUser['u1'] = const PersonaDailyMessageSettings(
          enabled: true,
          characterId: 'aria',
          hour: 9,
          minute: 0,
        );
      final history = _FakeHistoryWriter()..throwOnSave = true;
      final backend = _FakeNotificationBackend();
      final scheduler = _FakeWorkScheduler();

      final failingService = PersonaDailyMessageService(
        prefsStore: prefs,
        notificationBackend: backend,
        workScheduler: scheduler,
        contentGenerator: _FakeContentGenerator(),
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connA,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );
      final recoveryService = PersonaDailyMessageService(
        prefsStore: prefs,
        notificationBackend: backend,
        workScheduler: scheduler,
        contentGenerator: _FakeContentGenerator(),
        historyWriter: history,
        characterResolver: _FakeCharacterResolver([aria]),
        runLockStore: connB,
        activeAssistantService: unsilencedAssistant(),
        clock: clock.call,
        languageCodeProvider: () => 'pt',
      );

      expect(
        await failingService.runScheduledCheck(userId: 'u1'),
        PersonaDailyRunOutcome.failed,
      );
      // Still close to the chosen time: tries again today.
      expect(scheduler.scheduledDelays, [const Duration(minutes: 15)]);

      // Immediately after failure (same timestamp), connB can acquire and succeed.
      history.throwOnSave = false;
      expect(
        await recoveryService.runScheduledCheck(userId: 'u1'),
        PersonaDailyRunOutcome.deliveredWithFallback,
      );
      expect(history.saved.length, 1);
      expect(backend.posted.length, 1);
    });
  });

  test(
      'recordBlockedInitiativeNotification and recordInitiativeNotification '
      'record contextualNudge metrics and reconcile in place without duplicates',
      () async {
    final now = DateTime(2026, 12, 20, 14, 30);
    final prefs = _InMemoryPrefsStore();
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'u1',
    );
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: _FakeNotificationBackend(),
      workScheduler: _FakeWorkScheduler(),
      contentGenerator: _FakeContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _FakeCharacterResolver([aria]),
      metricsService: metrics,
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    await service.recordBlockedInitiativeNotification(
      userId: 'u1',
      characterId: 'aria',
      episodeId: 'character_initiative:ep-1',
      timestamp: now,
    );

    expect(await service.hasNotifiedToday(userId: 'u1', now: now), isFalse);
    var snapshot = await metrics.loadSnapshot('u1');
    expect(snapshot.deliveries.length, 1);
    expect(snapshot.deliveries.single.deliveredOnAndroid, isFalse);
    expect(snapshot.deliveries.single.notificationBlocked, isTrue);
    expect(snapshot.deliveries.single.kind, PersonaMessageKind.contextualNudge);

    await service.recordInitiativeNotification(
      userId: 'u1',
      characterId: 'aria',
      messageId: 55,
      episodeId: 'character_initiative:ep-1',
      timestamp: now.add(const Duration(minutes: 5)),
      deliveryContext: PersonaDeliveryContext.foregroundReconcile,
    );

    expect(await service.hasNotifiedToday(userId: 'u1', now: now), isTrue);
    final ledger = await service.loadTodayRecord('u1');
    expect(ledger?.source, PersonaDailyMessageSource.initiative);
    expect(ledger?.kind, PersonaMessageKind.contextualNudge);
    expect(ledger?.messageId, 55);

    snapshot = await metrics.loadSnapshot('u1');
    expect(snapshot.deliveries.length, 1);
    final metric = snapshot.deliveries.single;
    expect(
      metric.messageRefId,
      opaqueMetricHash('character_initiative:ep-1'),
    );
    expect(metric.characterIdHash, opaqueMetricHash('aria'));
    expect(metric.kind, PersonaMessageKind.contextualNudge);
    expect(metric.deliveredOnAndroid, isTrue);
    expect(metric.notificationBlocked, isFalse);
    expect(metric.deliveryContext, PersonaDeliveryContext.foregroundReconcile);
    expect(metric.localDateKey, '2026-12-20');
  });

  test(
      'records quiet-hours (deduped across retries), temporary-silence, snoozed-task, '
      'and dismissed-suggestion compliance in PersonaMetricsService.buildWeeklyReport '
      'without leaking raw task or suggestion text', () async {
    const secretSnoozedTitle = 'CONFIDENTIAL_SNOOZED_TASK_TITLE_111';
    const secretDismissedTitle = 'CONFIDENTIAL_DISMISSED_TASK_TITLE_222';
    const secretSuggestionBody = 'CONFIDENTIAL_SUGGESTION_MESSAGE_333';

    // 2026-12-07 06:30 Sao Paulo = 09:30 UTC (inside quiet hours 22:00-08:00)
    final clock = _FakeClock(DateTime.utc(2026, 12, 7, 9, 30));
    final prefs = _InMemoryPrefsStore();
    final metrics = PersonaMetricsService.forTesting(
      clock: clock.call,
      userIdResolver: () async => 'u1',
    );

    var assistantSettings = ActiveAssistantSettings(
      quietHoursEnabled: true,
      quietHoursStartMinutes: 22 * 60,
      quietHoursEndMinutes: 8 * 60,
    );
    var snoozeMap = <String, String>{};
    String? suggestionsRaw;

    final assistantService = ActiveAssistantService.forTesting(
      clock: clock.call,
      loadSettings: () async => assistantSettings,
      saveSettings: (s) async => assistantSettings = s,
      loadStalledSnoozeMap: () async => snoozeMap,
      saveStalledSnoozeMap: (m) async => snoozeMap = m,
      loadPersonaSuggestionsRaw: () async => suggestionsRaw,
      savePersonaSuggestionsRaw: (raw) async => suggestionsRaw = raw,
      metricsService: metrics,
    );

    final generator = _FakeContentGenerator()
      ..candidates = [
        PersonaDailyContextCandidate(
          factId: 'snoozed-task-1',
          taskId: 'snoozed-task-1',
          title: secretSnoozedTitle,
          summary: secretSnoozedTitle,
          timestamp: DateTime.utc(2026, 12, 6, 18, 0),
        ),
        PersonaDailyContextCandidate(
          factId: 'dismissed-prop-1',
          taskId: 'dismissed-prop-1',
          title: secretDismissedTitle,
          summary: secretDismissedTitle,
          timestamp: DateTime.utc(2026, 12, 6, 17, 0),
        ),
        PersonaDailyContextCandidate(
          factId: 'eligible-fact-1',
          title: 'Eligible note',
          summary: 'Eligible note summary',
          timestamp: DateTime.utc(2026, 12, 6, 16, 0),
        ),
      ]
      ..aiResponse = 'Oi! Vamos conversar sobre aquela nota?';

    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: _FakeNotificationBackend(),
      workScheduler: _FakeWorkScheduler(),
      contentGenerator: generator,
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _FakeCharacterResolver([aria]),
      activeAssistantService: assistantService,
      metricsService: metrics,
      clock: clock.call,
      languageCodeProvider: () => 'en',
    );

    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'aria',
        hour: 6,
        minute: 0,
      ),
    );

    // 1. Quiet hours deferral + background worker retry 20 min later in same window.
    expect(
      await service.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      ),
      PersonaDailyRunOutcome.deferredSilenced,
    );
    clock.now = DateTime.utc(2026, 12, 7, 9, 50);
    expect(
      await service.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      ),
      PersonaDailyRunOutcome.deferredSilenced,
    );

    // 2. Temporary silence deferral outside quiet hours (10:00 Sao Paulo = 13:00 UTC).
    clock.now = DateTime.utc(2026, 12, 7, 13, 0);
    final silencedUntil = DateTime.utc(2026, 12, 7, 15, 0);
    assistantSettings = ActiveAssistantSettings(
      quietHoursEnabled: true,
      silencedUntilIso: silencedUntil.toIso8601String(),
    );
    expect(
      await service.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      ),
      PersonaDailyRunOutcome.deferredSilenced,
    );

    // 3. Silence ends: active snoozed task + dismissed suggestion are both excluded.
    clock.now = silencedUntil;
    final dismissedSuggestion = PersonaTaskSuggestion(
      id: 'sug-dismissed-1',
      characterId: 'aria',
      characterName: 'Aria',
      message: secretSuggestionBody,
      proposal: TodoProposal(
        id: 'dismissed-prop-1',
        title: secretDismissedTitle,
        dateState: TodoProposalDateState.unspecified,
        timeState: TodoProposalTimeState.unspecified,
      ),
      createdAt: DateTime.utc(2026, 12, 6, 10, 0).toIso8601String(),
      dismissed: true,
      dismissedAt: DateTime.utc(2026, 12, 6, 12, 0).toIso8601String(),
    );
    snoozeMap = {
      'snoozed-task-1': DateTime.utc(2026, 12, 10, 0, 0).toIso8601String(),
    };
    suggestionsRaw = jsonEncode([dismissedSuggestion.toJson()]);

    expect(
      await service.runScheduledCheck(
        userId: 'u1',
        deliveryContext: PersonaDeliveryContext.androidBackground,
      ),
      PersonaDailyRunOutcome.deliveredWithContext,
    );

    final report = await metrics.buildWeeklyReport(
      userId: 'u1',
      now: clock.now,
    );
    // preferenceChange: 1 quiet_hours (deduped) + 1 daily settings preference.
    // snooze: 1 temporary_silence + 1 snoozed_task.
    expect(
      report.feedbackAdaptation.byType[FeedbackDirectiveType.preferenceChange]
          ?.honoredCount,
      2,
    );
    expect(
      report.feedbackAdaptation.byType[FeedbackDirectiveType.snooze]
          ?.honoredCount,
      2,
    );
    expect(
      report.feedbackAdaptation.byType[FeedbackDirectiveType.dismissal]
          ?.honoredCount,
      1,
    );
    expect(report.feedbackAdaptation.totalEvaluated, 5);
    expect(report.feedbackAdaptation.totalHonored, 5);

    // Privacy check: zero raw titles, bodies, or raw task/suggestion IDs in snapshot.
    final snapshotJson =
        jsonEncode((await metrics.loadSnapshot('u1')).toJson());
    expect(snapshotJson, isNot(contains(secretSnoozedTitle)));
    expect(snapshotJson, isNot(contains(secretDismissedTitle)));
    expect(snapshotJson, isNot(contains(secretSuggestionBody)));
    expect(snapshotJson, isNot(contains('snoozed-task-1')));
    expect(snapshotJson, isNot(contains('sug-dismissed-1')));
  });

  test(
      'passes character.id to localFallbackGreeting for F21 pilot personas on both fallback paths',
      () async {
    final previousPilotEnabled = VoiceComposer.enabled;
    addTearDown(() => VoiceComposer.enabled = previousPilotEnabled);
    VoiceComposer.enabled = true;

    final amigoBar = CharacterModel(
      id: 'amigo_bar',
      name: 'Amigo de bar',
      tags: const ['Humor'],
      persona: 'Dry bar friend',
      enabled: true,
    );
    final clock = _FakeClock(DateTime(2026, 12, 23, 9, 5));
    final prefs = _InMemoryPrefsStore();
    final notifications = _FakeNotificationBackend();
    final scheduler = _FakeWorkScheduler();
    final generator = _FakeContentGenerator();
    final history = _FakeHistoryWriter();
    final service = createService(
      clock: clock,
      prefs: prefs,
      notifications: notifications,
      scheduler: scheduler,
      contentGenerator: generator,
      historyWriter: history,
      characters: [amigoBar],
      languageCode: 'pt_BR',
    );
    await service.updateSettings(
      'u1',
      const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'amigo_bar',
        hour: 9,
        minute: 0,
      ),
    );

    // Path 1: no candidate -> pilot-calibrated fallback greeting.
    generator.candidate = null;
    final day1 = await service.runScheduledCheck(userId: 'u1');
    expect(day1, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(
      history.saved[0].content,
      PersonaDailyScheduler.localFallbackGreeting(
        characterId: 'amigo_bar',
        characterName: 'Amigo de bar',
        languageCode: 'pt_BR',
        date: clock.now,
        pilotVoiceEnabled: true,
      ),
    );
    expect(history.saved[0].content, isNot(contains('?')));

    // Path 2: candidate exists, AI returns null -> pilot-calibrated fallback greeting.
    clock.now = DateTime(2026, 12, 24, 9, 5);
    generator.candidate = PersonaDailyContextCandidate(
      factId: 'fact_pilot_fallback',
      title: 'Note',
      summary: 'Summary',
      timestamp: DateTime(2026, 12, 23, 18, 0),
    );
    generator.aiResponse = null;
    final day2 = await service.runScheduledCheck(userId: 'u1');
    expect(day2, PersonaDailyRunOutcome.deliveredWithFallback);
    expect(
      history.saved[1].content,
      PersonaDailyScheduler.localFallbackGreeting(
        characterId: 'amigo_bar',
        characterName: 'Amigo de bar',
        languageCode: 'pt_BR',
        date: clock.now,
        pilotVoiceEnabled: true,
      ),
    );
    expect(history.saved[1].content, isNot(contains('?')));
    expect(history.saved[1].content, isNot(history.saved[0].content));
  });
}
