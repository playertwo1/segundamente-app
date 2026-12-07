import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/utils/user_storage.dart';

class _FakeClock {
  _FakeClock(this.now);
  DateTime now;
  DateTime call() => now;
}

class _InMemoryPrefsStore implements PersonaDailyPrefsStore {
  final Map<String, PersonaDailyMessageSettings> settingsByUser = {};
  final Map<String, PersonaDailyDeliveryRecord> recordsByKey = {};
  final Map<String, PersonaDailyDeliveryRecord> latestByUser = {};
  final Map<String, int> tzOffsets = {};
  bool askedPermission = false;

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
  });

  final int id;
  final String characterId;
  final String characterName;
  final String title;
  final String neutralBody;
  final String payload;
  final String channelName;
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
      ),
    );
    return true;
  }
}

class _FakeWorkScheduler implements PersonaDailyWorkScheduler {
  final List<Duration> scheduledDelays = [];
  int cancelCalls = 0;

  @override
  Future<void> scheduleNextRun(Duration delay) async {
    scheduledDelays.add(delay);
  }

  @override
  Future<void> cancelScheduledRun() async {
    cancelCalls++;
  }
}

class _FakeContentGenerator implements PersonaDailyContentGenerator {
  PersonaDailyContextCandidate? candidate;
  String? aiResponse;
  bool throwOnGenerate = false;
  int generateCalls = 0;

  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId,
  ) async =>
      candidate;

  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async {
    generateCalls++;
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

  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async {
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
    required _InMemoryPrefsStore prefs,
    required _FakeNotificationBackend notifications,
    required _FakeWorkScheduler scheduler,
    required _FakeContentGenerator contentGenerator,
    required _FakeHistoryWriter historyWriter,
    String languageCode = 'pt',
  }) {
    return PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: notifications,
      workScheduler: scheduler,
      contentGenerator: contentGenerator,
      historyWriter: historyWriter,
      characterResolver: _FakeCharacterResolver([aria, theo]),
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
    // Lock screen body must stay neutral (not leak the idea text).
    expect(notifications.posted.first.neutralBody, isNot(contains('local-first')));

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

  test('reconciles interruption between saving history and posting notification',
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
}
