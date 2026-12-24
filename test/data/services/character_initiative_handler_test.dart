import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/character_initiative_notification_recovery.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/task_handlers/character_initiative_handler.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';
import 'package:memex/domain/use_cases/persona_outreach_policy.dart';

class _InMemoryDailyPrefsStore implements PersonaDailyPrefsStore {
  final Map<String, PersonaDailyMessageSettings> settingsByUser = {};
  final Map<String, PersonaDailyDeliveryRecord> recordsByKey = {};
  final Map<String, PersonaDailyDeliveryRecord> latestByUser = {};
  final Map<String, int> tzOffsets = {};
  final Map<String, List<PersonaDailyNudgedEntry>> recentNudgesByUser = {};
  bool askedPermission = false;
  final Map<String, List<PersonaDailyNudgedEntry>> nudgesByUser = {};

  @override
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(
    String userId,
  ) async =>
      nudgesByUser[userId] ?? const [];

  @override
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  ) async {
    nudgesByUser[userId] = entries;
  }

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

class _FakeDailyNotificationBackend implements PersonaDailyNotificationBackend {
  int showCalls = 0;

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
    String? userId,
    int? messageId,
  }) async {
    showCalls++;
    return true;
  }
}

class _NoopWorkScheduler implements PersonaDailyWorkScheduler {
  @override
  Future<void> scheduleNextRun(Duration delay) async {}

  @override
  Future<void> cancelScheduledRun() async {}
}

class _NoopContentGenerator implements PersonaDailyContentGenerator {
  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId, {
    Set<String> excludedIds = const {},
  }) async =>
      null;

  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async =>
      null;
}

class _FakeHistoryWriter implements PersonaDailyHistoryWriter {
  int savedCount = 0;

  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async {
    savedCount++;
    return 900 + savedCount;
  }
}

class _SingleCharacterResolver implements PersonaDailyCharacterResolver {
  _SingleCharacterResolver(this.character);
  final CharacterModel character;

  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) async =>
      [character];

  @override
  Future<CharacterModel?> getCharacter(
    String userId,
    String characterId,
  ) async =>
      characterId == character.id ? character : null;

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) async => character;
}

void main() {
  final now = DateTime.parse('2026-07-13T21:00:00+08:00');
  final character = CharacterModel(
    id: 'yaoyao',
    name: '瑶瑶',
    tags: const [],
    persona: '她喜欢平常、轻轻的来往。',
    enabled: true,
  );
  late Directory tempRoot;
  late CharacterWorkspaceService workspaceService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempRoot = await Directory.systemTemp.createTemp('initiative_handler_');
    workspaceService = CharacterWorkspaceService(
      fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
    );
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('persists one unread message turn selected by the character', () async {
    List<CharacterOutgoingMessage>? sentMessages;
    String? sentFactId;
    String? sentEpisodeId;
    DateTime? scheduledWakeAt;
    String? scheduledWakeReason;
    var clockReads = 0;
    int? notifiedMessageId;
    final dailyPrefs = _InMemoryDailyPrefsStore();
    final dailyService = PersonaDailyMessageService(
      prefsStore: dailyPrefs,
      notificationBackend: _FakeDailyNotificationBackend(),
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _SingleCharacterResolver(character),
      clock: () => now,
      languageCodeProvider: () => 'en',
    );
    final handler = CharacterInitiativeTaskHandler(
      dailyMessageService: dailyService,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        expect(characterId, character.id);
        expect(characterName, character.name);
        notifiedMessageId = messageId;
        return true;
      },
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now.add(Duration(seconds: clockReads++)),
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          factId: factId,
          now: now,
          characterComment: '哈哈，是的，每天都玩不够。',
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        expect(context.characterComment, '哈哈，是的，每天都玩不够。');
        return CharacterInitiativeDecision.speak(
          const [
            '你刚才那句，',
            '我过了一会儿还是觉得有点可爱。',
          ],
          wakeAt: now.add(const Duration(hours: 6)),
          reason: '晚上再想想她今天过得怎么样。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        expect(characterId, 'yaoyao');
        expect(timestamp, now.add(const Duration(seconds: 1)));
        sentMessages = messages;
        sentFactId = factId;
        sentEpisodeId = contactEpisodeId;
        return 42;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        scheduledWakeAt = wakeAt;
        scheduledWakeReason = reason;
      },
    );

    await handler.call(
      'user-1',
      {
        'source_event_id': 'event-1',
        'fact_id': '2026/07/13.md#ts_1',
      },
      TaskContext(taskId: 'task-1', taskType: 'character_initiative_task'),
    );

    expect(
      sentMessages?.map((message) => message.content),
      ['你刚才那句，', '我过了一会儿还是觉得有点可爱。'],
    );
    expect(notifiedMessageId, 42);
    expect(sentFactId, '2026/07/13.md#ts_1');
    expect(sentEpisodeId, 'character_initiative:event-1');
    expect(scheduledWakeAt, now.add(const Duration(hours: 6)));
    expect(scheduledWakeReason, '晚上再想想她今天过得怎么样。');
  });

  test('lets the agent decide while the character owns the last chat turn',
      () async {
    var decided = false;
    var sent = false;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          now: now,
          recentPrivateChat: [
            CharacterConversationTurn(
              isFromCharacter: true,
              content: '你慢慢玩，我在呢。',
              timestamp: now.subtract(const Duration(hours: 1)),
            ),
          ],
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        decided = true;
        return CharacterInitiativeDecision.sleepUntil(
          wakeAt: now.add(const Duration(days: 1)),
          reason: '明天再看看她有没有想说话。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        sent = true;
        return 1;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-2'},
      TaskContext(taskId: 'task-2', taskType: 'character_initiative_task'),
    );

    expect(decided, isTrue);
    expect(sent, isFalse);
  });

  test('defers initiative while direct user messages await a reply', () async {
    var contextLoaded = false;
    var decided = false;
    var sent = false;
    var conversationScheduled = false;
    var wakeScheduled = false;
    DateTime? scheduledRetryAt;
    String? scheduledRetryReason;
    Map<String, dynamic>? scheduledRetryPayload;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      pendingUserMessagesLoader: (characterId) async {
        expect(characterId, character.id);
        return true;
      },
      conversationReplyScheduler: ({
        required userId,
        required characterId,
      }) async {
        expect(userId, 'user-1');
        expect(characterId, character.id);
        conversationScheduled = true;
      },
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {
        expect(userId, 'user-1');
        expect(characterId, character.id);
        scheduledRetryAt = retryAt;
        scheduledRetryReason = reason;
        scheduledRetryPayload = payload;
      },
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        contextLoaded = true;
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          now: now,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        decided = true;
        return CharacterInitiativeDecision.speak(
          ['这条不应该发出。'],
          wakeAt: now.add(const Duration(hours: 1)),
          reason: '不应该运行到这里。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        sent = true;
        return 1;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        wakeScheduled = true;
      },
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-pending-chat'},
      TaskContext(
        taskId: 'task-pending-chat',
        taskType: 'character_initiative_task',
      ),
    );

    expect(contextLoaded, isFalse);
    expect(decided, isFalse);
    expect(sent, isFalse);
    expect(conversationScheduled, isTrue);
    expect(wakeScheduled, isFalse);
    expect(scheduledRetryAt, now.add(const Duration(seconds: 2)));
    expect(scheduledRetryReason, contains('direct conversation'));
    expect(
      scheduledRetryPayload,
      {'source_event_id': 'event-pending-chat'},
    );
  });

  test('turns SleepUntil into an agent-chosen persistent wake', () async {
    DateTime? capturedScheduledFor;
    String? capturedReason;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          factId: factId,
          now: now,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        return CharacterInitiativeDecision.sleepUntil(
          wakeAt: now.add(const Duration(days: 3, hours: 2)),
          reason: '等她忙完再说。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        capturedScheduledFor = wakeAt;
        capturedReason = reason;
      },
    );

    await handler.call(
      'user-1',
      {
        'source_event_id': 'event-3',
        'fact_id': 'fact-3',
      },
      TaskContext(taskId: 'task-3', taskType: 'character_initiative_task'),
    );

    expect(
      capturedScheduledFor,
      now.add(const Duration(days: 3, hours: 2)),
    );
    expect(capturedReason, '等她忙完再说。');
    expect(
      await workspaceService.loadPendingThoughts('user-1', 'yaoyao'),
      isEmpty,
    );
  });

  test('ignores stale schedules and resolves a revisited thought', () async {
    final thought = await workspaceService.rememberPendingThought(
      userId: 'user-1',
      characterId: character.id,
      sourceEventId: 'event-pending',
      reason: '晚点想问她今天是不是累了。',
      wakeAt: now,
      now: now.subtract(const Duration(hours: 1)),
    );
    var decisions = 0;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        decisions += 1;
        expect(context.resumedThought?.id, thought.id);
        expect(context.pendingThoughts.map((item) => item.id),
            contains(thought.id));
        return CharacterInitiativeDecision.sleepUntil(
          wakeAt: now.add(const Duration(days: 1)),
          reason: '她已经聊过了，这个念头可以放下。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {
        'pending_thought_id': thought.id,
        'pending_thought_wake_at':
            now.subtract(const Duration(minutes: 1)).toIso8601String(),
      },
      TaskContext(
        taskId: 'stale-task',
        taskType: 'character_initiative_task',
      ),
    );
    expect(decisions, 0);

    await handler.call(
      'user-1',
      {
        'pending_thought_id': thought.id,
        'pending_thought_wake_at': thought.wakeAt.toIso8601String(),
      },
      TaskContext(
        taskId: 'current-task',
        taskType: 'character_initiative_task',
      ),
    );

    expect(decisions, 1);
    expect(
      await workspaceService.loadPendingThoughts('user-1', 'yaoyao'),
      isEmpty,
    );
  });

  test('discards a proactive decision when direct chat changes mid-thought',
      () async {
    var sent = false;
    var scheduled = false;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      latestMessageIdLoader: (_) async => 8,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          now: now,
          latestPrivateMessageId: 7,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        return CharacterInitiativeDecision.speak(
          ['刚想找你。'],
          wakeAt: now.add(const Duration(hours: 3)),
          reason: '过一会儿再看看她有没有聊完。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        sent = true;
        return 1;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        scheduled = true;
      },
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-race'},
      TaskContext(taskId: 'task-race', taskType: 'character_initiative_task'),
    );

    expect(sent, isFalse);
    expect(scheduled, isTrue);
  });

  test('keeps a resumed thought when direct chat arrives mid-decision',
      () async {
    final thought = await workspaceService.rememberPendingThought(
      userId: 'user-1',
      characterId: character.id,
      sourceEventId: 'event-resumed-race',
      reason: '想问问她旅途准备得怎么样。',
      wakeAt: now,
      now: now.subtract(const Duration(hours: 1)),
    );
    var pendingChecks = 0;
    var sent = false;
    var conversationScheduled = false;
    var normalWakeScheduled = false;
    Map<String, dynamic>? retryPayload;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      clock: () => now,
      latestMessageIdLoader: (_) async => 7,
      pendingUserMessagesLoader: (_) async {
        pendingChecks += 1;
        return pendingChecks > 1;
      },
      conversationReplyScheduler: ({
        required userId,
        required characterId,
      }) async {
        conversationScheduled = true;
      },
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {
        retryPayload = Map<String, dynamic>.from(payload);
      },
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          now: now,
          latestPrivateMessageId: 7,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        expect(context.resumedThought?.id, thought.id);
        return CharacterInitiativeDecision.speak(
          ['这条决定应该被直接对话打断。'],
          wakeAt: now.add(const Duration(hours: 3)),
          reason: '稍后再看看。',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        sent = true;
        return 1;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        normalWakeScheduled = true;
      },
    );
    final payload = {
      'pending_thought_id': thought.id,
      'pending_thought_wake_at': thought.wakeAt.toIso8601String(),
    };

    await handler.call(
      'user-1',
      payload,
      TaskContext(
        taskId: 'resumed-race-task',
        taskType: 'character_initiative_task',
      ),
    );

    expect(pendingChecks, 2);
    expect(sent, isFalse);
    expect(conversationScheduled, isTrue);
    expect(normalWakeScheduled, isFalse);
    expect(retryPayload, payload);
    expect(
      await workspaceService.getPendingThought(
        'user-1',
        character.id,
        thought.id,
      ),
      isNotNull,
    );
  });

  test(
      'adds a persona task suggestion to ActiveAssistantService when character speaks with a suggested task',
      () async {
    final proposal = TodoProposal(
      id: 'prop-suggest',
      title: 'Comprar chá verde',
      dateState: TodoProposalDateState.unspecified,
      timeState: TodoProposalTimeState.unspecified,
    );
    String? storedRaw;
    final capturingService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => ActiveAssistantSettings(
        personaSuggestionsEnabled: true,
        quietHoursEnabled: false,
      ),
      saveSettings: (_) async {},
      loadPersonaSuggestionsRaw: () async => storedRaw,
      savePersonaSuggestionsRaw: (raw) async {
        storedRaw = raw;
      },
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      activeAssistantService: capturingService,
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        ['Você me lembrou de tomar chá.'],
        wakeAt: now.add(const Duration(hours: 4)),
        reason: '再自然地看看要不要说话。',
        suggestedTask: proposal,
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-with-task'},
      TaskContext(
        taskId: 'task-task',
        taskType: 'character_initiative_task',
      ),
    );

    final suggestions = await capturingService.loadPersonaSuggestions();
    expect(suggestions.length, 1);
    expect(suggestions.first.characterId, character.id);
    expect(suggestions.first.characterName, character.name);
    expect(suggestions.first.message, 'Você me lembrou de tomar chá.');
    expect(suggestions.first.proposal.title, 'Comprar chá verde');
  });

  test('defers wake and notification during quiet hours with zero LLM calls',
      () async {
    // 2026-07-13 23:30 Sao Paulo = 2026-07-14 02:30 UTC (inside 22:00-08:00)
    final quietNow = DateTime.utc(2026, 7, 14, 2, 30);
    var contextLoaded = false;
    var deciderCalled = false;
    var messageSent = false;
    var notified = false;
    DateTime? rescheduledWakeAt;
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final assistantService = ActiveAssistantService.forTesting(
      clock: () => quietNow,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        quietHoursStartMinutes: 1320, // 22:00
        quietHoursEndMinutes: 480, // 08:00
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => const {},
      loadPersonaSuggestionsRaw: () async => null,
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
      clock: () => quietNow,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        contextLoaded = true;
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          now: now,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async {
        deciderCalled = true;
        return CharacterInitiativeDecision.speak(
          ['Should not run'],
          wakeAt: quietNow.add(const Duration(hours: 2)),
          reason: 'Should not run',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        messageSent = true;
        return 1;
      },
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        notified = true;
        return PersonaNotificationOutcome.posted;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async =>
          fail('a postponed initiative keeps its payload in the retry'),
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {
        rescheduledWakeAt = retryAt;
      },
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-quiet'},
      TaskContext(
        taskId: 'task-quiet',
        taskType: 'character_initiative_task',
      ),
    );

    expect(contextLoaded, isFalse);
    expect(deciderCalled, isFalse);
    expect(messageSent, isFalse);
    expect(notified, isFalse);
    // 08:00 Sao Paulo = 11:00 UTC, plus the pause that lets the daily message
    // of the morning come first (D-095).
    final resumeAt =
        DateTime.utc(2026, 7, 14, 11).add(PersonaOutreachPolicy.afterSilence);
    expect(rescheduledWakeAt, resumeAt);
    expect(complianceEvents.length, 1);
    expect(
      complianceEvents.first.channel,
      PersonaOutreachChannel.characterInitiative,
    );
    expect(complianceEvents.first.gate, PersonaFeedbackGate.quietHours);
    expect(
      complianceEvents.first.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    expect(
      complianceEvents.first.deferredUntil,
      resumeAt,
    );
  });

  test('defers wake during temporary silencedUntilIso outside quiet hours',
      () async {
    // 2026-07-13 10:00 Sao Paulo = 2026-07-13 13:00 UTC
    final silencedUntil = now.add(const Duration(hours: 3)).toUtc();
    var deciderCalled = false;
    DateTime? rescheduledWakeAt;
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: true,
        silencedUntilIso: silencedUntil.toIso8601String(),
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => const {},
      loadPersonaSuggestionsRaw: () async => null,
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async {
        deciderCalled = true;
        return CharacterInitiativeDecision.sleepUntil(
          wakeAt: now.add(const Duration(hours: 2)),
          reason: 'Should not run',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async =>
          fail('a postponed initiative keeps its payload in the retry'),
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {
        rescheduledWakeAt = retryAt;
      },
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-silenced'},
      TaskContext(
        taskId: 'task-silenced',
        taskType: 'character_initiative_task',
      ),
    );

    expect(deciderCalled, isFalse);
    final resumeAt = silencedUntil.add(PersonaOutreachPolicy.afterSilence);
    expect(rescheduledWakeAt, resumeAt);
    expect(complianceEvents.single.gate, PersonaFeedbackGate.temporarySilence);
    expect(complianceEvents.single.deferredUntil, resumeAt);
  });

  test(
      'passes active snoozed task IDs and recent dismissed suggestions into CharacterInitiativeContext and blocks re-suggesting them',
      () async {
    final dismissedSuggestion = PersonaTaskSuggestion(
      id: 'sug-old-1',
      characterId: character.id,
      characterName: character.name,
      message: 'Private chat text that must never enter feedback logs',
      proposal: TodoProposal(
        id: 'prop-dismissed-1',
        title: 'Clean desk',
        dateState: TodoProposalDateState.unspecified,
        timeState: TodoProposalTimeState.unspecified,
      ),
      createdAt:
          now.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      dismissed: true,
      dismissedAt:
          now.subtract(const Duration(hours: 5)).toUtc().toIso8601String(),
    );
    var storedRaw = jsonEncode([dismissedSuggestion.toJson()]);
    final complianceEvents = <PersonaFeedbackComplianceEvent>[];
    final assistantService = ActiveAssistantService.forTesting(
      clock: () => now,
      loadSettings: () async => ActiveAssistantSettings(
        quietHoursEnabled: false,
      ),
      saveSettings: (_) async {},
      loadStalledSnoozeMap: () async => {
        'task-snoozed-1':
            now.add(const Duration(days: 2)).toUtc().toIso8601String(),
        'task-expired-9':
            now.subtract(const Duration(hours: 2)).toUtc().toIso8601String(),
      },
      loadPersonaSuggestionsRaw: () async => storedRaw,
      savePersonaSuggestionsRaw: (raw) async => storedRaw = raw,
    );

    CharacterInitiativeContext? capturedContext;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      activeAssistantService: assistantService,
      feedbackRecorder: (event) async => complianceEvents.add(event),
      clock: () => now,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async {
        capturedContext = context;
        return CharacterInitiativeDecision.speak(
          ['Oi, tudo bem por aí?'],
          wakeAt: now.add(const Duration(hours: 4)),
          reason: 'Later check-in',
          suggestedTask: TodoProposal(
            id: 'task-snoozed-1',
            title: 'Should be suppressed because snoozed',
            dateState: TodoProposalDateState.unspecified,
            timeState: TodoProposalTimeState.unspecified,
          ),
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async =>
          PersonaNotificationOutcome.posted,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-feedback'},
      TaskContext(
        taskId: 'task-feedback',
        taskType: 'character_initiative_task',
      ),
    );

    expect(capturedContext, isNotNull);
    expect(capturedContext!.snoozedTaskIds, ['task-snoozed-1']);
    expect(capturedContext!.recentDismissedSuggestions.length, 1);
    expect(
      capturedContext!.recentDismissedSuggestions.first.taskId,
      'prop-dismissed-1',
    );
    expect(
      capturedContext!.recentDismissedSuggestions.first.category,
      'task_suggestion',
    );
    // Excluded suggestedTask was NOT appended to stored suggestions.
    final storedSuggestions = await assistantService.loadPersonaSuggestions();
    expect(storedSuggestions.length, 1);
    expect(storedSuggestions.single.id, 'sug-old-1');

    // Privacy-safe compliance event was recorded without raw chat/note text.
    expect(complianceEvents.length, 1);
    expect(complianceEvents.first.gate, PersonaFeedbackGate.snoozedTask);
    expect(
      complianceEvents.first.status,
      PersonaFeedbackComplianceStatus.respected,
    );
    expect(complianceEvents.first.targetId, 'task-snoozed-1');
    final encoded = jsonEncode(complianceEvents.first.toJson());
    expect(encoded, isNot(contains('Private chat text')));
    expect(encoded, isNot(contains('Should be suppressed')));
  });

  test(
      'coordinates with PersonaDailyMessageService to avoid duplicate same-day pings when daily already notified',
      () async {
    final dailyPrefs = _InMemoryDailyPrefsStore();
    final dateKey = PersonaDailyScheduler.formatLocalDateKey(now);
    final pKey = PersonaDailyScheduler.profileDateKey('user-1', now);
    await dailyPrefs.saveDeliveryRecord(
      PersonaDailyDeliveryRecord(
        profileDateKey: pKey,
        userId: 'user-1',
        localDateKey: dateKey,
        characterId: character.id,
        episodeId: PersonaDailyScheduler.episodeId('user-1', now),
        messageId: 10,
        historySaved: true,
        notificationPosted: true,
        notificationBlocked: false,
        source: PersonaDailyMessageSource.localFallback,
        timezoneOffsetMinutes: now.timeZoneOffset.inMinutes,
        updatedAt: now.subtract(const Duration(hours: 2)),
      ),
    );

    final dailyService = PersonaDailyMessageService(
      prefsStore: dailyPrefs,
      notificationBackend: _FakeDailyNotificationBackend(),
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _SingleCharacterResolver(character),
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    var notifyCalls = 0;
    var committed = false;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: dailyService,
      clock: () => now,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        notifyCalls++;
        return true;
      },
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        ['Thought of you again.'],
        wakeAt: now.add(const Duration(hours: 6)),
        reason: 'Check in tomorrow.',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        committed = true;
        return 55;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-after-daily'},
      TaskContext(
        taskId: 'task-after-daily',
        taskType: 'character_initiative_task',
      ),
    );

    expect(committed, isTrue);
    expect(notifyCalls, 0);
  });

  test(
      'records initiative notification in daily ledger so daily check and later initiative do not double-notify',
      () async {
    final dailyPrefs = _InMemoryDailyPrefsStore();
    await dailyPrefs.saveSettings(
      'user-1',
      const PersonaDailyMessageSettings(
        enabled: true,
        hour: 9,
        minute: 0,
      ),
    );
    final dailyBackend = _FakeDailyNotificationBackend();
    final historyWriter = _FakeHistoryWriter();
    final dailyService = PersonaDailyMessageService(
      prefsStore: dailyPrefs,
      notificationBackend: dailyBackend,
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: historyWriter,
      characterResolver: _SingleCharacterResolver(character),
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    final notifiedIds = <int>[];
    var nextMessageId = 70;
    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: dailyService,
      clock: () => now,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        notifiedIds.add(messageId);
        return true;
      },
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        ['Checking in.'],
        wakeAt: now.add(const Duration(hours: 6)),
        reason: 'Check in later.',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          nextMessageId++,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    // 1. First initiative notifies and records today's delivery ledger entry.
    await handler.call(
      'user-1',
      {'source_event_id': 'event-first-today'},
      TaskContext(
        taskId: 'task-first-today',
        taskType: 'character_initiative_task',
      ),
    );

    expect(notifiedIds, [70]);
    final record = await dailyService.loadTodayRecord('user-1');
    expect(record, isNotNull);
    expect(record!.notificationPosted, isTrue);
    expect(record.historySaved, isTrue);
    expect(record.messageId, 70);
    expect(record.source, PersonaDailyMessageSource.initiative);

    // 2. Daily scheduled check on the same day sees alreadyDeliveredToday.
    final dailyOutcome = await dailyService.runScheduledCheck(userId: 'user-1');
    expect(dailyOutcome, PersonaDailyRunOutcome.alreadyDeliveredToday);
    expect(dailyBackend.showCalls, 0);
    expect(historyWriter.savedCount, 0);

    // 3. Second initiative on the same day does not post a second notification.
    await handler.call(
      'user-1',
      {'source_event_id': 'character_wake:second-today'},
      TaskContext(
        taskId: 'task-second-today',
        taskType: 'character_initiative_task',
      ),
    );
    expect(notifiedIds, [70]);
  });

  test(
      'records privacy-safe traces distinguishing posted, suppressedForeground, '
      'failed, silence, and deferred without duplicating messages', () async {
    final traces = <CharacterInitiativeAttemptTrace>[];

    Future<void> runScenario({
      required CharacterInitiativeDecision decision,
      required PersonaNotificationOutcome notifierOutcome,
      bool pendingUserMessage = false,
    }) async {
      var sendCount = 0;
      var wakeCount = 0;
      final dailyService = PersonaDailyMessageService(
        prefsStore: _InMemoryDailyPrefsStore(),
        notificationBackend: _FakeDailyNotificationBackend(),
        workScheduler: _NoopWorkScheduler(),
        contentGenerator: _NoopContentGenerator(),
        historyWriter: _FakeHistoryWriter(),
        characterResolver: _SingleCharacterResolver(character),
        clock: () => now,
        languageCodeProvider: () => 'en',
      );
      final handler = CharacterInitiativeTaskHandler(
        workspaceService: workspaceService,
        primaryCompanionLoader: (_) async => character,
        dailyMessageService: dailyService,
        clock: () => now,
        traceRecorder: traces.add,
        pendingUserMessagesLoader: (_) async => pendingUserMessage,
        conversationReplyScheduler: ({
          required userId,
          required characterId,
        }) async {},
        initiativeRetryScheduler: ({
          required userId,
          required characterId,
          required payload,
          required retryAt,
          required reason,
        }) async {},
        contextLoader: ({
          required userId,
          required character,
          required sourceEventId,
          required now,
          factId,
        }) async =>
            CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          factId: factId,
          now: now,
        ),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async =>
            decision,
        messageSender: ({
          required characterId,
          required messages,
          required timestamp,
          required contactEpisodeId,
          required expectedGeneration,
          factId,
        }) async {
          sendCount++;
          return 1;
        },
        notifier: ({
          required characterId,
          required characterName,
          required messageId,
          avatarPath,
          timestamp,
        }) async =>
            notifierOutcome,
        wakeScheduler: ({
          required userId,
          required wakeAt,
          required reason,
        }) async {
          wakeCount++;
        },
      );

      await handler.call(
        'user-1',
        {
          'source_event_id': 'character_wake:1',
          'scheduled_wake_at': now.toIso8601String(),
        },
        TaskContext(
          taskId: 'task-trace',
          taskType: 'character_initiative_task',
        ),
      );

      if (!pendingUserMessage &&
          decision.action == CharacterInitiativeAction.speak) {
        expect(sendCount, 1);
        expect(wakeCount, 1);
      } else if (!pendingUserMessage) {
        expect(sendCount, 0);
        expect(wakeCount, 1);
      }
    }

    final speakDecision = CharacterInitiativeDecision.speak(
      const ['Oi!'],
      wakeAt: now.add(const Duration(hours: 2)),
      reason: 'Check in later',
    );
    final silenceDecision = CharacterInitiativeDecision.sleepUntil(
      wakeAt: now.add(const Duration(hours: 4)),
      reason: 'User is busy',
    );

    await runScenario(
      decision: speakDecision,
      notifierOutcome: PersonaNotificationOutcome.posted,
    );
    await runScenario(
      decision: speakDecision,
      notifierOutcome: PersonaNotificationOutcome.suppressedForeground,
    );
    await runScenario(
      decision: speakDecision,
      notifierOutcome: PersonaNotificationOutcome.failed,
    );
    await runScenario(
      decision: silenceDecision,
      notifierOutcome: PersonaNotificationOutcome.posted,
    );
    await runScenario(
      decision: speakDecision,
      notifierOutcome: PersonaNotificationOutcome.posted,
      pendingUserMessage: true,
    );

    expect(traces.length, 5);
    expect(traces[0].outcome, CharacterInitiativeAttemptOutcome.speak);
    expect(traces[0].historySaved, isTrue);
    expect(traces[0].notificationOutcome, PersonaNotificationOutcome.posted);

    expect(traces[1].outcome, CharacterInitiativeAttemptOutcome.speak);
    expect(traces[1].historySaved, isTrue);
    expect(
      traces[1].notificationOutcome,
      PersonaNotificationOutcome.suppressedForeground,
    );

    expect(traces[2].outcome, CharacterInitiativeAttemptOutcome.speak);
    expect(traces[2].historySaved, isTrue);
    expect(traces[2].notificationOutcome, PersonaNotificationOutcome.failed);

    expect(traces[3].outcome, CharacterInitiativeAttemptOutcome.silence);
    expect(traces[3].historySaved, isFalse);
    expect(traces[3].notificationOutcome, isNull);

    expect(traces[4].outcome, CharacterInitiativeAttemptOutcome.deferred);
    expect(traces[4].historySaved, isFalse);
    expect(traces[4].notificationOutcome, isNull);
  });

  test(
      'blocked notification is recorded as failed (never posted) and recovered '
      'once by an independent recovery instance after unblock', () async {
    var lifecycle = AppLifecycleState.paused;
    var notificationsEnabled = false;
    final postedPayloads = <String>[];
    final traces = <CharacterInitiativeAttemptTrace>[];

    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => lifecycle,
      areNotificationsEnabled: () async => notificationsEnabled,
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

    final workerRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      notify: notifier.notify,
    );

    final dailyService = PersonaDailyMessageService(
      prefsStore: _InMemoryDailyPrefsStore(),
      notificationBackend: _FakeDailyNotificationBackend(),
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _SingleCharacterResolver(character),
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: dailyService,
      clock: () => now,
      traceRecorder: traces.add,
      pendingUserMessagesLoader: (_) async => false,
      conversationReplyScheduler: ({
        required userId,
        required characterId,
      }) async {},
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {},
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        factId: factId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        const ['Oi!'],
        wakeAt: now.add(const Duration(hours: 2)),
        reason: 'Check in later',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      notifier: notifier.notify,
      notificationRecovery: workerRecovery,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {
        'source_event_id': 'character_wake:blocked-1',
        'scheduled_wake_at': now.toIso8601String(),
      },
      TaskContext(
        taskId: 'task-blocked',
        taskType: 'character_initiative_task',
      ),
    );

    expect(
        traces.single.notificationOutcome, PersonaNotificationOutcome.failed);
    expect(postedPayloads, isEmpty);
    expect(await workerRecovery.pendingCountForUser('user-1'), 1);

    // Simulate new process / main isolate after user enables notifications.
    notificationsEnabled = true;
    lifecycle = AppLifecycleState.resumed;

    final mainRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      characterNameLoader: (_, __) async => character.name,
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Oi!'),
      notify: notifier.notify,
      dailyMessageService: dailyService,
    );

    // Resumed foreground suppresses without discarding.
    await mainRecovery.recoverForUser('user-1');
    expect(postedPayloads, isEmpty);
    expect(await mainRecovery.pendingCountForUser('user-1'), 1);

    // Going to background posts once with original messageId payload.
    lifecycle = AppLifecycleState.paused;
    await mainRecovery.recoverForUser('user-1');
    expect(postedPayloads, ['persona:yaoyao:1']);
    expect(await mainRecovery.pendingCountForUser('user-1'), 0);
  });

  test(
      'records PersonaDeliveryMetricRecord when initiative notification posts '
      'so notification opens and meaningful returns attribute cleanly',
      () async {
    const secretMessage = 'PRIVATE_INITIATIVE_TEXT_DO_NOT_LEAK_424242';
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final dailyPrefs = _InMemoryDailyPrefsStore();
    final dailyService = PersonaDailyMessageService(
      prefsStore: dailyPrefs,
      notificationBackend: _FakeDailyNotificationBackend(),
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _SingleCharacterResolver(character),
      metricsService: metrics,
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: dailyService,
      clock: () => now,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async =>
          PersonaNotificationOutcome.posted,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        const [secretMessage],
        wakeAt: now.add(const Duration(hours: 6)),
        reason: 'Check in later.',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          88,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'event-metrics-posted'},
      TaskContext(
        taskId: 'task-metrics-posted',
        taskType: 'character_initiative_task',
      ),
    );

    final snapshot = await metrics.loadSnapshot('user-1');
    expect(snapshot.deliveries.length, 1);
    final delivery = snapshot.deliveries.single;
    expect(
      delivery.messageRefId,
      opaqueMetricHash('character_initiative:event-metrics-posted'),
    );
    expect(delivery.characterIdHash, opaqueMetricHash(character.id));
    expect(delivery.kind, PersonaMessageKind.contextualNudge);
    expect(delivery.deliveredOnAndroid, isTrue);
    expect(delivery.notificationBlocked, isFalse);
    expect(
        delivery.localDateKey, PersonaDailyScheduler.formatLocalDateKey(now));

    // Downstream notification tap and chat reply attribute to the initiative.
    await metrics.recordNotificationOpened(
      userId: 'user-1',
      characterId: character.id,
      timestamp: now.add(const Duration(minutes: 10)),
    );
    await metrics.recordMeaningfulReturn(
      userId: 'user-1',
      characterId: character.id,
      action: PersonaReturnAction.reply,
      timestamp: now.add(const Duration(minutes: 12)),
    );

    final report = await metrics.buildWeeklyReport(userId: 'user-1', now: now);
    expect(report.dailyReach.daysWithAndroidDelivery, 1);
    expect(report.dailyReach.daysWithContextualNudge, 1);
    expect(report.dailyReach.daysWithDailyGreeting, 0);
    expect(report.contextualNudges.deliveredCount, 1);
    expect(report.contextualNudges.deliveredOnAndroidCount, 1);
    expect(report.contextualNudges.notificationOpenedCount, 1);
    expect(report.contextualNudges.meaningfulReturnCount, 1);
    expect(report.dailyGreetings.deliveredCount, 0);

    final snapshotJson =
        jsonEncode((await metrics.loadSnapshot('user-1')).toJson());
    expect(snapshotJson, isNot(contains(secretMessage)));
    expect(snapshotJson, isNot(contains('event-metrics-posted')));
    expect(snapshotJson, isNot(contains(character.id)));
  });

  test(
      'records blocked initiative metric and updates it to deliveredOnAndroid '
      'on recovery without duplicating delivery records', () async {
    var lifecycle = AppLifecycleState.paused;
    var notificationsEnabled = false;
    final postedPayloads = <String>[];
    final metrics = PersonaMetricsService.forTesting(
      clock: () => now,
      userIdResolver: () async => 'user-1',
    );
    final dailyPrefs = _InMemoryDailyPrefsStore();
    final dailyService = PersonaDailyMessageService(
      prefsStore: dailyPrefs,
      notificationBackend: _FakeDailyNotificationBackend(),
      workScheduler: _NoopWorkScheduler(),
      contentGenerator: _NoopContentGenerator(),
      historyWriter: _FakeHistoryWriter(),
      characterResolver: _SingleCharacterResolver(character),
      metricsService: metrics,
      clock: () => now,
      languageCodeProvider: () => 'en',
    );

    final notifier = PersonaMessageNotifier.forTesting(
      isAndroid: () => true,
      lifecycleState: () => lifecycle,
      areNotificationsEnabled: () async => notificationsEnabled,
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

    final workerRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now,
      notify: notifier.notify,
      dailyMessageService: dailyService,
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: dailyService,
      clock: () => now,
      notifier: notifier.notify,
      notificationRecovery: workerRecovery,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.speak(
        const ['Blocked secret body'],
        wakeAt: now.add(const Duration(hours: 2)),
        reason: 'Check in later',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          77,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
    );

    await handler.call(
      'user-1',
      {'source_event_id': 'character_wake:blocked-metric'},
      TaskContext(
        taskId: 'task-blocked-metric',
        taskType: 'character_initiative_task',
      ),
    );

    // Blocked attempt is visible in metrics diagnostics without consuming daily budget.
    expect(await dailyService.hasNotifiedToday(userId: 'user-1', now: now),
        isFalse);
    final blockedSnapshot = await metrics.loadSnapshot('user-1');
    expect(blockedSnapshot.deliveries.length, 1);
    expect(blockedSnapshot.deliveries.single.deliveredOnAndroid, isFalse);
    expect(blockedSnapshot.deliveries.single.notificationBlocked, isTrue);
    expect(blockedSnapshot.deliveries.single.kind,
        PersonaMessageKind.contextualNudge);

    final blockedReport =
        await metrics.buildWeeklyReport(userId: 'user-1', now: now);
    expect(blockedReport.dailyReach.daysWithAndroidDelivery, 0);

    // Unblock and recover in background.
    notificationsEnabled = true;
    final mainRecovery = CharacterInitiativeNotificationRecovery.forTesting(
      clock: () => now.add(const Duration(minutes: 15)),
      characterNameLoader: (_, __) async => character.name,
      messageLoader: (_, __, ___) async =>
          const ResolvedInitiativeMessage.message('Blocked secret body'),
      notify: notifier.notify,
      dailyMessageService: dailyService,
    );

    await mainRecovery.recoverForUser('user-1');

    expect(postedPayloads, ['persona:yaoyao:77']);
    expect(await dailyService.hasNotifiedToday(userId: 'user-1', now: now),
        isTrue);
    final ledgerRecord = await dailyService.loadTodayRecord('user-1');
    expect(ledgerRecord, isNotNull);
    expect(ledgerRecord!.notificationPosted, isTrue);
    expect(ledgerRecord.messageId, 77);
    expect(ledgerRecord.source, PersonaDailyMessageSource.initiative);
    expect(ledgerRecord.kind, PersonaMessageKind.contextualNudge);

    // Metric record was updated in place without creating a duplicate.
    final recoveredSnapshot = await metrics.loadSnapshot('user-1');
    expect(recoveredSnapshot.deliveries.length, 1);
    expect(
      recoveredSnapshot.deliveries.single.messageRefId,
      opaqueMetricHash('character_initiative:character_wake:blocked-metric'),
    );
    expect(recoveredSnapshot.deliveries.single.deliveredOnAndroid, isTrue);
    expect(recoveredSnapshot.deliveries.single.notificationBlocked, isFalse);
    expect(recoveredSnapshot.deliveries.single.kind,
        PersonaMessageKind.contextualNudge);

    final recoveredReport = await metrics.buildWeeklyReport(
      userId: 'user-1',
      now: now.add(const Duration(minutes: 15)),
    );
    expect(recoveredReport.dailyReach.daysWithAndroidDelivery, 1);
    expect(recoveredReport.dailyReach.daysWithContextualNudge, 1);
    expect(recoveredReport.dailyReach.daysWithDailyGreeting, 0);
  });

  test(
      'records quiet-hours (deduped across retries), temporary-silence, snoozed-task, '
      'and dismissed-suggestion compliance in PersonaMetricsService.buildWeeklyReport '
      'without leaking raw task or suggestion text', () async {
    const secretSnoozedTitle = 'SECRET_INITIATIVE_SNOOZED_TASK_444';
    const secretDismissedTitle = 'SECRET_INITIATIVE_DISMISSED_TASK_555';
    const secretSuggestionBody = 'SECRET_INITIATIVE_SUGGESTION_BODY_666';

    // 2026-07-13 23:30 Sao Paulo = 2026-07-14 02:30 UTC (inside quiet hours 22:00-08:00)
    var currentNow = DateTime.utc(2026, 7, 14, 2, 30);
    final metrics = PersonaMetricsService.forTesting(
      clock: () => currentNow,
      userIdResolver: () async => 'user-1',
    );
    var assistantSettings = ActiveAssistantSettings(
      quietHoursEnabled: true,
      quietHoursStartMinutes: 22 * 60,
      quietHoursEndMinutes: 8 * 60,
    );
    var snoozeMap = <String, String>{};
    String? suggestionsRaw;

    final assistantService = ActiveAssistantService.forTesting(
      clock: () => currentNow,
      loadSettings: () async => assistantSettings,
      saveSettings: (s) async => assistantSettings = s,
      loadStalledSnoozeMap: () async => snoozeMap,
      saveStalledSnoozeMap: (m) async => snoozeMap = m,
      loadPersonaSuggestionsRaw: () async => suggestionsRaw,
      savePersonaSuggestionsRaw: (raw) async => suggestionsRaw = raw,
      metricsService: metrics,
    );

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
      activeAssistantService: assistantService,
      metricsService: metrics,
      clock: () => currentNow,
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        now: now,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async =>
          CharacterInitiativeDecision.sleepUntil(
        wakeAt: currentNow.add(const Duration(hours: 4)),
        reason: 'Respecting snoozed and dismissed items.',
      ),
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          1,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {},
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {},
    );

    // 1. Quiet hours deferral + retry 25 min later in same silence window (deduped to 1).
    await handler.call(
      'user-1',
      {'source_event_id': 'event-qh-1'},
      TaskContext(
        taskId: 'task-qh-1',
        taskType: 'character_initiative_task',
      ),
    );
    currentNow = DateTime.utc(2026, 7, 14, 2, 55);
    await handler.call(
      'user-1',
      {'source_event_id': 'event-qh-retry'},
      TaskContext(
        taskId: 'task-qh-retry',
        taskType: 'character_initiative_task',
      ),
    );

    // 2. Temporary silence deferral outside quiet hours (10:00 Sao Paulo = 13:00 UTC).
    currentNow = DateTime.utc(2026, 7, 14, 13, 0);
    final silencedUntil = DateTime.utc(2026, 7, 14, 15, 0);
    assistantSettings = ActiveAssistantSettings(
      quietHoursEnabled: true,
      silencedUntilIso: silencedUntil.toIso8601String(),
    );
    await handler.call(
      'user-1',
      {'source_event_id': 'event-temp-silence'},
      TaskContext(
        taskId: 'task-temp-silence',
        taskType: 'character_initiative_task',
      ),
    );

    // 3. After silence ends: initiative runs with active snoozed task & dismissed suggestion.
    currentNow = silencedUntil;
    final dismissedSuggestion = PersonaTaskSuggestion(
      id: 'sug-init-dismissed-1',
      characterId: character.id,
      characterName: character.name,
      message: secretSuggestionBody,
      proposal: TodoProposal(
        id: 'prop-init-dismissed-1',
        title: secretDismissedTitle,
        dateState: TodoProposalDateState.unspecified,
        timeState: TodoProposalTimeState.unspecified,
      ),
      createdAt: currentNow
          .subtract(const Duration(days: 1))
          .toUtc()
          .toIso8601String(),
      dismissed: true,
      dismissedAt: currentNow
          .subtract(const Duration(hours: 3))
          .toUtc()
          .toIso8601String(),
    );
    snoozeMap = {
      'task-init-snoozed-1':
          currentNow.add(const Duration(days: 2)).toUtc().toIso8601String(),
    };
    suggestionsRaw = jsonEncode([dismissedSuggestion.toJson()]);

    await handler.call(
      'user-1',
      {'source_event_id': 'event-exclusions'},
      TaskContext(
        taskId: 'task-exclusions',
        taskType: 'character_initiative_task',
      ),
    );

    final report = await metrics.buildWeeklyReport(
      userId: 'user-1',
      now: currentNow,
    );
    expect(report.feedbackAdaptation.totalEvaluated, 4);
    expect(report.feedbackAdaptation.totalHonored, 4);
    // preferenceChange: 1 quiet_hours (deduped); snooze: 1 temporary_silence + 1 snoozed_task.
    expect(
      report.feedbackAdaptation.byType[FeedbackDirectiveType.preferenceChange]
          ?.honoredCount,
      1,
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

    final snapshotJson =
        jsonEncode((await metrics.loadSnapshot('user-1')).toJson());
    expect(snapshotJson, isNot(contains(secretSnoozedTitle)));
    expect(snapshotJson, isNot(contains(secretDismissedTitle)));
    expect(snapshotJson, isNot(contains(secretSuggestionBody)));
    expect(snapshotJson, isNot(contains('task-init-snoozed-1')));
    expect(snapshotJson, isNot(contains('sug-init-dismissed-1')));
  });
}
