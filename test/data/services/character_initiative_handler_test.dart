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
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/task_handlers/character_initiative_handler.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/todo_proposal.dart';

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
    String? notifiedBody;
    final handler = CharacterInitiativeTaskHandler(
      notifier: (
          {required characterId, required characterName, required body}) async {
        expect(characterName, character.name);
        notifiedBody = body;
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
        return true;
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
    expect(notifiedBody, '你刚才那句，');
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
        return true;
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
        return true;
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
          true,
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
          true,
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
        return true;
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
        return true;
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
          true,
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
        return true;
      },
      notifier: ({
        required characterId,
        required characterName,
        required body,
      }) async {
        notified = true;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        rescheduledWakeAt = wakeAt;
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
    // 2026-07-14 08:00 Sao Paulo = 2026-07-14 11:00 UTC
    expect(rescheduledWakeAt, DateTime.utc(2026, 7, 14, 11, 0));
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
      DateTime.utc(2026, 7, 14, 11, 0),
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
          true,
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async {
        rescheduledWakeAt = wakeAt;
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
    expect(rescheduledWakeAt, silencedUntil);
    expect(complianceEvents.single.gate, PersonaFeedbackGate.temporarySilence);
    expect(complianceEvents.single.deferredUntil, silencedUntil);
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
          true,
      notifier: ({
        required characterId,
        required characterName,
        required body,
      }) async {},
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
      final handler = CharacterInitiativeTaskHandler(
        workspaceService: workspaceService,
        primaryCompanionLoader: (_) async => character,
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
          return true;
        },
        notifier: ({
          required characterId,
          required characterName,
          required body,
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

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => character,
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
          true,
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
    );

    // Resumed foreground suppresses without discarding.
    await mainRecovery.recoverForUser('user-1');
    expect(postedPayloads, isEmpty);
    expect(await mainRecovery.pendingCountForUser('user-1'), 1);

    // Going to background posts once.
    lifecycle = AppLifecycleState.paused;
    await mainRecovery.recoverForUser('user-1');
    expect(postedPayloads, ['persona:yaoyao']);
    expect(await mainRecovery.pendingCountForUser('user-1'), 0);
  });
}
