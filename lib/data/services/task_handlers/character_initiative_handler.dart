import 'package:memex/agent/character_agent/character_agent.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/character_conversation_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/character_execution_coordinator.dart';
import 'package:memex/data/services/character_initiative_notification_recovery.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/persona_outreach_feedback_logger.dart';
import 'package:memex/data/services/task_handlers/llm_error_utils.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/use_cases/persona_outreach_policy.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/utils/logger.dart';
import 'package:uuid/uuid.dart';

typedef CharacterInitiativeContextLoader = Future<CharacterInitiativeContext>
    Function({
  required String userId,
  required CharacterModel character,
  required String sourceEventId,
  required DateTime now,
  String? factId,
});

typedef CharacterInitiativeDecider = Future<CharacterInitiativeDecision>
    Function({
  required String userId,
  required CharacterModel character,
  required CharacterInitiativeContext context,
  CharacterWorkspaceService? workspaceService,
});

typedef CharacterInitiativeMessageSender = Future<int?> Function({
  required String characterId,
  required List<CharacterOutgoingMessage> messages,
  required DateTime timestamp,
  required String contactEpisodeId,
  required int expectedGeneration,
  String? factId,
});

typedef CharacterInitiativeWakeScheduler = Future<void> Function({
  required String userId,
  required DateTime wakeAt,
  required String reason,
});

typedef CharacterInitiativeNotifier = Future<dynamic> Function({
  required String characterId,
  required String characterName,
  required int messageId,
  String? avatarPath,
  DateTime? timestamp,
});

typedef CharacterInitiativeTraceRecorder = void Function(
  CharacterInitiativeAttemptTrace trace,
);

typedef CharacterLatestMessageIdLoader = Future<int> Function(
  String characterId,
);

typedef CharacterPendingUserMessagesLoader = Future<bool> Function(
  String characterId,
);

typedef CharacterConversationReplyScheduler = Future<void> Function({
  required String userId,
  required String characterId,
});

typedef CharacterInitiativeRetryScheduler = Future<void> Function({
  required String userId,
  required String characterId,
  required Map<String, dynamic> payload,
  required DateTime retryAt,
  required String reason,
});

/// Open tasks of the user worth bringing up at [now].
typedef CharacterOpenCommitmentsLoader
    = Future<List<PersonaDailyContextCandidate>> Function({
  required String userId,
  required DateTime now,
  required Set<String> excludedIds,
});

class CharacterInitiativeTaskHandler {
  CharacterInitiativeTaskHandler({
    CharacterWorkspaceService? workspaceService,
    Future<CharacterModel?> Function(String userId)? primaryCompanionLoader,
    CharacterInitiativeContextLoader? contextLoader,
    CharacterInitiativeDecider? decider,
    CharacterInitiativeMessageSender? messageSender,
    PersonaChatService? chatService,
    EventBusService? eventBus,
    CharacterInitiativeWakeScheduler? wakeScheduler,
    CharacterLatestMessageIdLoader? latestMessageIdLoader,
    CharacterPendingUserMessagesLoader? pendingUserMessagesLoader,
    CharacterConversationReplyScheduler? conversationReplyScheduler,
    CharacterInitiativeRetryScheduler? initiativeRetryScheduler,
    CharacterExecutionCoordinator? executionCoordinator,
    ActiveAssistantService? activeAssistantService,
    CharacterInitiativeNotifier? notifier,
    String quietHoursTimeZone = todoTimeZone,
    PersonaFeedbackComplianceRecorder? feedbackRecorder,
    PersonaMetricsService? metricsService,
    PersonaDailyMessageService? dailyMessageService,
    CharacterInitiativeNotificationRecovery? notificationRecovery,
    CharacterInitiativeTraceRecorder? traceRecorder,
    CharacterOpenCommitmentsLoader? commitmentsLoader,
    CharacterInitiativeService? initiativeService,
    DateTime Function()? clock,
  })  : _workspaceService =
            workspaceService ?? CharacterWorkspaceService.instance,
        _primaryCompanionLoader = primaryCompanionLoader ??
            CharacterService.instance.getPrimaryCompanion,
        _contextLoader = contextLoader ?? _loadContext,
        _decider = decider ?? CharacterAgent.considerInitiative,
        _messageSender = messageSender ??
            _buildMessageSender(
              chatService ?? PersonaChatService.instance,
              eventBus ?? EventBusService.instance,
            ),
        _wakeScheduler = wakeScheduler ??
            CharacterInitiativeService.instance.scheduleNextWake,
        _latestMessageIdLoader = latestMessageIdLoader ??
            (messageSender == null
                ? _buildLatestMessageIdLoader(
                    chatService ?? PersonaChatService.instance,
                  )
                : null),
        _pendingUserMessagesLoader = pendingUserMessagesLoader ??
            (messageSender == null || chatService != null
                ? _buildPendingUserMessagesLoader(
                    chatService ?? PersonaChatService.instance,
                  )
                : null),
        _conversationReplyScheduler = conversationReplyScheduler ??
            (({required String userId, required String characterId}) =>
                CharacterConversationService.instance
                    .ensurePendingReplyScheduled(
                  userId: userId,
                  characterId: characterId,
                )),
        _initiativeRetryScheduler = initiativeRetryScheduler ??
            CharacterInitiativeService
                .instance.scheduleConversationDeferredRetry,
        _executionCoordinator =
            executionCoordinator ?? CharacterExecutionCoordinator.instance,
        _activeAssistantService =
            activeAssistantService ?? ActiveAssistantService.instance,
        _notifier = notifier ?? PersonaMessageNotifier.instance.notify,
        _quietHoursTimeZone = quietHoursTimeZone,
        _feedbackRecorder = feedbackRecorder,
        _metricsService = metricsService ?? PersonaMetricsService.instance,
        _dailyMessageService =
            dailyMessageService ?? PersonaDailyMessageService.instance,
        _notificationRecovery = notificationRecovery ??
            CharacterInitiativeNotificationRecovery.instance,
        _traceRecorder = traceRecorder ??
            CharacterInitiativeService.instance.recordAttemptTrace,
        _commitmentsLoader = commitmentsLoader ??
            _buildCommitmentsLoader(
              dailyMessageService ?? PersonaDailyMessageService.instance,
            ),
        _initiativeService =
            initiativeService ?? CharacterInitiativeService.instance,
        _clock = clock ?? DateTime.now;

  final CharacterWorkspaceService _workspaceService;
  final Future<CharacterModel?> Function(String userId) _primaryCompanionLoader;
  final CharacterInitiativeContextLoader _contextLoader;
  final CharacterInitiativeDecider _decider;
  final CharacterInitiativeMessageSender _messageSender;
  final CharacterInitiativeWakeScheduler _wakeScheduler;
  final CharacterLatestMessageIdLoader? _latestMessageIdLoader;
  final CharacterPendingUserMessagesLoader? _pendingUserMessagesLoader;
  final CharacterConversationReplyScheduler _conversationReplyScheduler;
  final CharacterInitiativeRetryScheduler _initiativeRetryScheduler;
  final CharacterExecutionCoordinator _executionCoordinator;
  final ActiveAssistantService _activeAssistantService;
  final CharacterInitiativeNotifier _notifier;
  final String _quietHoursTimeZone;
  final PersonaFeedbackComplianceRecorder? _feedbackRecorder;
  final PersonaMetricsService _metricsService;
  final PersonaDailyMessageService _dailyMessageService;
  final CharacterInitiativeNotificationRecovery _notificationRecovery;
  final CharacterInitiativeTraceRecorder _traceRecorder;
  final CharacterOpenCommitmentsLoader _commitmentsLoader;
  final CharacterInitiativeService _initiativeService;
  final DateTime Function() _clock;
  final _logger = getLogger('CharacterInitiativeTaskHandler');

  static const _conversationDeferralDelay = Duration(seconds: 2);
  static const _postponedReason =
      'Something new happened. Think about it and about what is still open.';
  static const _conversationDeferralReason =
      'A direct conversation is waiting for my reply. Reconsider initiative '
      'after I have answered it.';

  Future<void> call(
    String userId,
    Map<String, dynamic> payload,
    TaskContext taskContext,
  ) async {
    final requestedCharacterId = payload['character_id'] as String?;
    final character = requestedCharacterId == null
        ? await _primaryCompanionLoader(userId)
        : await CharacterService.instance.getCharacter(
            userId,
            requestedCharacterId,
          );
    if (character == null || !character.enabled) {
      _logger.info('No enabled primary companion for user $userId');
      return;
    }

    await _executionCoordinator.run(
      userId: userId,
      characterId: character.id,
      action: () => _runForCharacter(
        userId: userId,
        payload: payload,
        taskContext: taskContext,
        character: character,
      ),
    );
  }

  Future<void> _runForCharacter({
    required String userId,
    required Map<String, dynamic> payload,
    required TaskContext taskContext,
    required CharacterModel character,
  }) async {
    await _workspaceService.ensureInitialized(userId, character);

    CharacterPendingThought? resumedThought;
    final pendingThoughtId = payload['pending_thought_id'] as String?;
    if (pendingThoughtId != null) {
      resumedThought = await _workspaceService.getPendingThought(
        userId,
        character.id,
        pendingThoughtId,
      );
      if (resumedThought == null) {
        _logger.info('Skipping resolved pending thought $pendingThoughtId');
        return;
      }
      final expectedWakeAt = DateTime.tryParse(
        payload['pending_thought_wake_at'] as String? ?? '',
      );
      if (expectedWakeAt == null ||
          !expectedWakeAt.isAtSameMomentAs(resumedThought.wakeAt)) {
        _logger.info('Skipping stale schedule for $pendingThoughtId');
        return;
      }
    }

    final now = _clock();
    final attemptId =
        (payload['source_event_id'] as String?)?.trim().isNotEmpty == true
            ? payload['source_event_id'] as String
            : (taskContext.bizId ?? taskContext.taskId);
    final origin = pendingThoughtId != null
        ? 'pending_thought'
        : (payload['character_id'] != null
            ? 'conversation_retry'
            : ((payload['source_event_id'] as String?)
                        ?.startsWith('character_wake:') ==
                    true
                ? 'scheduled_wake'
                : 'event_wake'));
    final scheduledWakeAt = resumedThought?.wakeAt ??
        DateTime.tryParse(payload['scheduled_wake_at'] as String? ?? '');

    if (await _hasPendingUserMessages(character.id)) {
      await _deferUntilConversationCompletes(
        userId: userId,
        characterId: character.id,
        payload: payload,
        now: now,
      );
      _traceRecorder(
        CharacterInitiativeAttemptTrace(
          attemptId: attemptId,
          origin: origin,
          scheduledWakeAt: scheduledWakeAt,
          executedAt: now,
          outcome: CharacterInitiativeAttemptOutcome.deferred,
          historySaved: false,
          nextWakeAt: now.add(_conversationDeferralDelay),
        ),
      );
      return;
    }

    // No model call while the user asked for silence, nor for every record
    // written right after the character has just thought about contact.
    final settings = await _loadAssistantSettings();

    Future<bool> postponeOutsideRhythm(
      DateTime at, {
      bool afterLastThought = false,
    }) async {
      final silenced = settings.isSilencedAt(at, timeZone: _quietHoursTimeZone);
      var postponedTo = PersonaOutreachPolicy.outsideSilence(
        at,
        settings,
        timeZone: _quietHoursTimeZone,
      );
      if (!silenced && afterLastThought) {
        final lastThoughtAt = await _initiativeService.lastThoughtAt(userId);
        if (lastThoughtAt != null && !lastThoughtAt.isAfter(at)) {
          postponedTo = PersonaOutreachPolicy.outsideSilence(
            lastThoughtAt.add(PersonaOutreachPolicy.minThoughtGap),
            settings,
            timeZone: _quietHoursTimeZone,
          );
        }
      }
      if (!postponedTo.isAfter(at)) return false;
      await _initiativeRetryScheduler(
        userId: userId,
        characterId: character.id,
        payload: payload,
        retryAt: postponedTo,
        reason: (payload['wake_reason'] as String?) ?? _postponedReason,
      );
      if (silenced) {
        await _recordFeedbackSafely(
          userId: userId,
          event: PersonaFeedbackComplianceEvent(
            channel: PersonaOutreachChannel.characterInitiative,
            gate: settings.isTemporarilySilencedAt(at)
                ? PersonaFeedbackGate.temporarySilence
                : PersonaFeedbackGate.quietHours,
            status: PersonaFeedbackComplianceStatus.respected,
            timestamp: at,
            characterId: character.id,
            deferredUntil: postponedTo,
          ),
        );
      }
      _traceRecorder(
        CharacterInitiativeAttemptTrace(
          attemptId: attemptId,
          origin: origin,
          scheduledWakeAt: scheduledWakeAt,
          executedAt: now,
          outcome: CharacterInitiativeAttemptOutcome.skipped,
          historySaved: false,
          nextWakeAt: postponedTo,
        ),
      );
      _logger.info('Postponed initiative for ${character.id} to $postponedTo');
      return true;
    }

    if (await postponeOutsideRhythm(
      now,
      afterLastThought: origin == 'event_wake',
    )) {
      return;
    }

    final feedback =
        await _activeAssistantService.loadOutreachFeedbackSnapshot(now: now);
    final sourceEventId = resumedThought?.sourceEventId ??
        ((payload['source_event_id'] as String?)?.trim().isNotEmpty == true
            ? payload['source_event_id'] as String
            : taskContext.bizId ?? taskContext.taskId);
    final factId = resumedThought?.factId ?? payload['fact_id'] as String?;
    final baseContext = await _contextLoader(
      userId: userId,
      character: character,
      sourceEventId: sourceEventId,
      factId: factId,
      now: now,
    );
    final snoozedTaskIds = <String>{
      ...baseContext.snoozedTaskIds,
      ...feedback.activeSnoozedTaskIds,
    }.toList()
      ..sort();
    final recentDismissedSuggestions = [
      ...baseContext.recentDismissedSuggestions,
      ...feedback.recentDismissedSuggestions,
    ];
    final context = CharacterInitiativeContext(
      sourceEventId: baseContext.sourceEventId,
      factId: baseContext.factId,
      now: baseContext.now,
      recentPrivateChat: baseContext.recentPrivateChat,
      characterComment: baseContext.characterComment,
      pendingThoughts: await _workspaceService.loadPendingThoughts(
        userId,
        character.id,
      ),
      resumedThought: resumedThought,
      wakeReason: resumedThought?.reason ?? payload['wake_reason'] as String?,
      latestPrivateMessageId: baseContext.latestPrivateMessageId,
      conversationGeneration: baseContext.conversationGeneration,
      openCommitments: await _loadCommitments(
        userId,
        now,
        feedback.excludedIds,
      ),
      unansweredContacts: PersonaOutreachPolicy.unansweredContacts(
        baseContext.recentPrivateChat,
      ),
      snoozedTaskIds: List.unmodifiable(snoozedTaskIds),
      recentDismissedSuggestions: List.unmodifiable(recentDismissedSuggestions),
    );

    try {
      final decision = await _decider(
        userId: userId,
        character: character,
        context: context,
        workspaceService: _workspaceService,
      );
      if (!decision.wakeAt.isAfter(now)) {
        throw StateError('Character selected an invalid future wake time.');
      }
      final wakeReason = decision.reason.trim();
      if (wakeReason.isEmpty) {
        throw StateError('The next wake requires a private reason.');
      }
      await _initiativeService.recordThought(userId, now);
      var deferredForConversation = false;
      var recordedFeedbackEvent = false;
      var historySaved = false;
      PersonaNotificationOutcome? notificationOutcome;
      var attemptOutcome = CharacterInitiativeAttemptOutcome.silence;

      switch (decision.action) {
        case CharacterInitiativeAction.speak:
          final messages = decision.messages;
          if (messages.isEmpty) {
            throw StateError('Character selected invalid private messages.');
          }
          final speakCheckNow = _clock();
          if (await postponeOutsideRhythm(speakCheckNow)) return;
          var shouldSend = true;
          final latestMessageIdLoader = _latestMessageIdLoader;
          if (latestMessageIdLoader != null) {
            final currentRevision = await latestMessageIdLoader(character.id);
            if (currentRevision != context.latestPrivateMessageId) {
              shouldSend = false;
              attemptOutcome = CharacterInitiativeAttemptOutcome.deferred;
              _logger.info(
                'Discarded stale initiative for ${character.id}: chat changed '
                'from ${context.latestPrivateMessageId} to $currentRevision',
              );
            }
          }
          if (await _hasPendingUserMessages(character.id)) {
            shouldSend = false;
            deferredForConversation = true;
            attemptOutcome = CharacterInitiativeAttemptOutcome.deferred;
            await _conversationReplyScheduler(
              userId: userId,
              characterId: character.id,
            );
            _logger.info(
              'Discarded initiative for ${character.id}: '
              'a direct reply is pending',
            );
          }
          if (shouldSend) {
            final contactEpisodeId = 'character_initiative:$sourceEventId';
            final committedMessageId = await _messageSender(
              characterId: character.id,
              messages: messages,
              factId: factId,
              timestamp: speakCheckNow,
              contactEpisodeId: contactEpisodeId,
              expectedGeneration: context.conversationGeneration,
            );
            if (committedMessageId != null) {
              historySaved = true;
              attemptOutcome = CharacterInitiativeAttemptOutcome.speak;
              _logger.info(
                'Character ${character.id} initiated private contact with '
                '${messages.length} message(s)',
              );
              notificationOutcome = await _notifyIfWithinDailyBudget(
                userId: userId,
                character: character,
                messageId: committedMessageId,
                contactEpisodeId: contactEpisodeId,
                timestamp: speakCheckNow,
                factId: factId,
                unansweredContacts: context.unansweredContacts,
              );
              await _recordMentionedCommitment(
                userId: userId,
                commitmentId: decision.commitmentId,
                context: context,
                now: speakCheckNow,
              );
            } else {
              deferredForConversation = true;
              attemptOutcome = CharacterInitiativeAttemptOutcome.deferred;
              await _conversationReplyScheduler(
                userId: userId,
                characterId: character.id,
              );
              _logger.info(
                'Discarded initiative for ${character.id}: '
                'a direct message arrived while contact was being committed',
              );
            }

            if (decision.suggestedTask != null) {
              final suggestedTaskId = decision.suggestedTask!.id;
              if (feedback.isExcludedId(suggestedTaskId)) {
                final gate = feedback.gateForExcludedId(suggestedTaskId) ??
                    PersonaFeedbackGate.snoozedTask;
                await _recordFeedbackSafely(
                  userId: userId,
                  event: PersonaFeedbackComplianceEvent(
                    channel: PersonaOutreachChannel.characterInitiative,
                    gate: gate,
                    status: PersonaFeedbackComplianceStatus.respected,
                    timestamp: _clock(),
                    characterId: character.id,
                    targetId: suggestedTaskId,
                  ),
                );
                recordedFeedbackEvent = true;
              } else {
                try {
                  final textMessage = messages.firstWhere(
                    (m) => m.type == CharacterOutgoingMessageType.text,
                    orElse: () => messages.first,
                  );
                  await _activeAssistantService.tryAddPersonaSuggestion(
                    PersonaTaskSuggestion(
                      id: const Uuid().v4(),
                      characterId: character.id,
                      characterName: character.name,
                      message: textMessage.content,
                      proposal: decision.suggestedTask!,
                      createdAt: _clock().toUtc().toIso8601String(),
                    ),
                  );
                } catch (e, st) {
                  _logger.warning(
                    'Failed to add persona task suggestion: $e',
                    e,
                    st,
                  );
                }
              }
            }
          }
        case CharacterInitiativeAction.sleepUntil:
          _logger.info(
            'Character ${character.id} chose not to speak now',
          );
      }

      if (!feedback.isEmpty && !recordedFeedbackEvent) {
        if (feedback.activeSnoozedTaskIds.isNotEmpty) {
          final sortedSnoozed = feedback.activeSnoozedTaskIds.toList()..sort();
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.characterInitiative,
              gate: PersonaFeedbackGate.snoozedTask,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: _clock(),
              characterId: character.id,
              targetId: sortedSnoozed.first,
            ),
          );
        }
        if (feedback.recentDismissedSuggestions.isNotEmpty) {
          await _recordFeedbackSafely(
            userId: userId,
            event: PersonaFeedbackComplianceEvent(
              channel: PersonaOutreachChannel.characterInitiative,
              gate: PersonaFeedbackGate.dismissedSuggestion,
              status: PersonaFeedbackComplianceStatus.respected,
              timestamp: _clock(),
              characterId: character.id,
              targetId: feedback.recentDismissedSuggestions.first.suggestionId,
            ),
          );
        }
      }

      if (deferredForConversation) {
        final retryAt = _clock().add(_conversationDeferralDelay);
        await _initiativeRetryScheduler(
          userId: userId,
          characterId: character.id,
          payload: payload,
          retryAt: retryAt,
          reason: _conversationDeferralReason,
        );
        _traceRecorder(
          CharacterInitiativeAttemptTrace(
            attemptId: attemptId,
            origin: origin,
            scheduledWakeAt: scheduledWakeAt,
            executedAt: now,
            outcome: CharacterInitiativeAttemptOutcome.deferred,
            historySaved: false,
            nextWakeAt: retryAt,
          ),
        );
        return;
      }
      if (resumedThought != null) {
        await _workspaceService.resolvePendingThought(
          userId,
          character.id,
          resumedThought.id,
        );
      }
      final wakeAt = PersonaOutreachPolicy.nextWake(
        wanted: decision.wakeAt,
        now: now,
        settings: settings,
        timeZone: _quietHoursTimeZone,
        unansweredContacts: context.unansweredContacts + (historySaved ? 1 : 0),
      );
      await _wakeScheduler(
        userId: userId,
        wakeAt: wakeAt,
        reason: wakeReason,
      );
      _traceRecorder(
        CharacterInitiativeAttemptTrace(
          attemptId: attemptId,
          origin: origin,
          scheduledWakeAt: scheduledWakeAt,
          executedAt: now,
          outcome: attemptOutcome,
          historySaved: historySaved,
          notificationOutcome: notificationOutcome,
          nextWakeAt: wakeAt,
        ),
      );
      _logger.info(
        'Character ${character.id} initiative attempt=$attemptId origin=$origin '
        'outcome=${attemptOutcome.name} historySaved=$historySaved '
        'notification=${notificationOutcome?.name ?? 'none'} nextWake=$wakeAt',
      );
    } catch (error, stackTrace) {
      _traceRecorder(
        CharacterInitiativeAttemptTrace(
          attemptId: attemptId,
          origin: origin,
          scheduledWakeAt: scheduledWakeAt,
          executedAt: now,
          outcome: CharacterInitiativeAttemptOutcome.failed,
          historySaved: false,
        ),
      );
      _logger.severe(
        'Character initiative failed for ${character.id}',
        error,
        stackTrace,
      );
      rethrowIfNonRetryable(error);
    }
  }

  Future<ActiveAssistantSettings> _loadAssistantSettings() async {
    try {
      return await _activeAssistantService.loadSettings();
    } catch (error, stackTrace) {
      _logger.warning('Using default silence hours', error, stackTrace);
      return ActiveAssistantSettings.defaults;
    }
  }

  /// Commitments only enrich the thought, so a failure leaves them out.
  Future<List<PersonaDailyContextCandidate>> _loadCommitments(
    String userId,
    DateTime now,
    Set<String> excludedIds,
  ) async {
    try {
      return await _commitmentsLoader(
        userId: userId,
        now: now,
        excludedIds: excludedIds,
      );
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to load open commitments for initiative',
        error,
        stackTrace,
      );
      return const [];
    }
  }

  Future<void> _recordMentionedCommitment({
    required String userId,
    required String? commitmentId,
    required CharacterInitiativeContext context,
    required DateTime now,
  }) async {
    final commitment = context.openCommitments
        .where((candidate) => candidate.factId == commitmentId)
        .firstOrNull;
    if (commitment == null) return;
    try {
      await _dailyMessageService.recordCommitmentMentioned(
        userId: userId,
        commitment: commitment,
        now: now,
      );
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to record the mentioned commitment',
        error,
        stackTrace,
      );
    }
  }

  static CharacterOpenCommitmentsLoader _buildCommitmentsLoader(
    PersonaDailyMessageService dailyMessageService,
  ) =>
      ({
        required String userId,
        required DateTime now,
        required Set<String> excludedIds,
      }) async =>
          dailyMessageService.openCommitmentsFor(
            userId: userId,
            todos: await TodoService().load(userId),
            now: now,
            excludedIds: excludedIds,
          );

  static Future<CharacterInitiativeContext> _loadContext({
    required String userId,
    required CharacterModel character,
    required String sourceEventId,
    required DateTime now,
    String? factId,
  }) async {
    final chatService = PersonaChatService.instance;
    var conversationGeneration = await chatService.getConversationGeneration(
      character.id,
      userId: userId,
    );
    var messages = await chatService.getMessages(
      character.id,
      limit: 24,
      userId: userId,
    );
    var generationAfterRead = await chatService.getConversationGeneration(
      character.id,
      userId: userId,
    );
    if (generationAfterRead != conversationGeneration) {
      conversationGeneration = generationAfterRead;
      messages = await chatService.getMessages(
        character.id,
        limit: 24,
        userId: userId,
      );
      generationAfterRead = await chatService.getConversationGeneration(
        character.id,
        userId: userId,
      );
      if (generationAfterRead != conversationGeneration) {
        throw StateError('Persona conversation changed while loading context.');
      }
    }
    final recentPrivateChat = messages.reversed
        .map(
          (message) => CharacterConversationTurn(
            id: message.id,
            isFromCharacter: message.isFromCharacter,
            content: message.content,
            timestamp: message.timestamp,
            isRead: message.isRead,
            origin: message.origin,
            contactEpisodeId: message.contactEpisodeId,
            messageType: message.messageType,
          ),
        )
        .toList();

    String? characterComment;
    if (factId != null) {
      final card =
          await FileSystemService.instance.readCardFile(userId, factId);
      characterComment = card?.comments.reversed
          .where(
            (comment) => comment.isAi && comment.characterId == character.id,
          )
          .firstOrNull
          ?.content;
    }

    return CharacterInitiativeContext(
      sourceEventId: sourceEventId,
      factId: factId,
      now: now,
      recentPrivateChat: recentPrivateChat,
      characterComment: characterComment,
      latestPrivateMessageId: messages.fold<int>(
        0,
        (latest, message) => message.id > latest ? message.id : latest,
      ),
      conversationGeneration: conversationGeneration,
    );
  }

  static CharacterLatestMessageIdLoader _buildLatestMessageIdLoader(
    PersonaChatService chatService,
  ) {
    return chatService.getLatestMessageId;
  }

  Future<void> _recordFeedbackSafely({
    required String userId,
    required PersonaFeedbackComplianceEvent event,
  }) async {
    try {
      await _metricsService.recordOutreachFeedbackCompliance(
        userId: userId,
        event: event,
      );
    } catch (error, stackTrace) {
      _logger.info(
        'Failed to record character initiative feedback compliance metrics',
        error,
        stackTrace,
      );
    }
    final recorder = _feedbackRecorder;
    if (recorder != null) {
      try {
        await recorder(event);
      } catch (error, stackTrace) {
        _logger.info(
          'Failed to record character initiative feedback compliance event',
          error,
          stackTrace,
        );
      }
    }
  }

  Future<bool> _hasPendingUserMessages(String characterId) async {
    final loader = _pendingUserMessagesLoader;
    return loader != null && await loader(characterId);
  }

  Future<void> _deferUntilConversationCompletes({
    required String userId,
    required String characterId,
    required Map<String, dynamic> payload,
    required DateTime now,
  }) async {
    await _conversationReplyScheduler(userId: userId, characterId: characterId);
    final retryAt = now.add(_conversationDeferralDelay);
    await _initiativeRetryScheduler(
      userId: userId,
      characterId: characterId,
      payload: payload,
      retryAt: retryAt,
      reason: _conversationDeferralReason,
    );
    _logger.info(
      'Deferred initiative for $characterId until direct conversation '
      'settles; retry at $retryAt',
    );
  }

  static CharacterPendingUserMessagesLoader _buildPendingUserMessagesLoader(
    PersonaChatService chatService,
  ) {
    return (characterId) async {
      final pending = await chatService.getPendingUserMessages(
        characterId,
        limit: 1,
      );
      return pending.isNotEmpty;
    };
  }

  Future<PersonaNotificationOutcome?> _notifyIfWithinDailyBudget({
    required String userId,
    required CharacterModel character,
    required int messageId,
    required String contactEpisodeId,
    required DateTime timestamp,
    required int unansweredContacts,
    String? factId,
  }) async {
    var canNotify = true;
    try {
      canNotify = await _dailyMessageService.canNotifyInitiative(
        userId: userId,
        now: timestamp,
        unansweredContacts: unansweredContacts,
      );
    } catch (e, st) {
      _logger.warning(
        'Failed to check daily persona notification ledger',
        e,
        st,
      );
    }
    if (!canNotify) {
      _logger.info(
        'Skipping initiative notification for ${character.id}: '
        'no persona notification left for now',
      );
      return null;
    }

    final rawOutcome = await _notifier(
      characterId: character.id,
      characterName: character.name,
      messageId: messageId,
      avatarPath: character.avatar,
      timestamp: timestamp,
    );
    final outcome = rawOutcome is PersonaNotificationOutcome
        ? rawOutcome
        : (rawOutcome == false
            ? PersonaNotificationOutcome.failed
            : PersonaNotificationOutcome.posted);

    if (outcome == PersonaNotificationOutcome.posted) {
      try {
        await _dailyMessageService.recordInitiativeNotification(
          userId: userId,
          characterId: character.id,
          messageId: messageId,
          episodeId: contactEpisodeId,
          timestamp: timestamp,
          factId: factId,
        );
      } catch (e, st) {
        _logger.warning(
          'Failed to record initiative notification in daily ledger',
          e,
          st,
        );
      }
    } else if (outcome == PersonaNotificationOutcome.failed) {
      await _notificationRecovery.recordBlocked(
        userId: userId,
        characterId: character.id,
        episodeId: contactEpisodeId,
        messageId: messageId,
      );
      try {
        await _dailyMessageService.recordBlockedInitiativeNotification(
          userId: userId,
          characterId: character.id,
          episodeId: contactEpisodeId,
          timestamp: timestamp,
        );
      } catch (e, st) {
        _logger.warning(
          'Failed to record blocked initiative notification metric',
          e,
          st,
        );
      }
    }
    return outcome;
  }

  static CharacterInitiativeMessageSender _buildMessageSender(
    PersonaChatService chatService,
    EventBusService eventBus,
  ) {
    return ({
      required String characterId,
      required List<CharacterOutgoingMessage> messages,
      required DateTime timestamp,
      required String contactEpisodeId,
      required int expectedGeneration,
      String? factId,
    }) async {
      final committedIds = await chatService.tryAddInitiativeMessageIds(
        characterId,
        messages,
        factId: factId,
        isRead: false,
        timestamp: timestamp,
        contactEpisodeId: contactEpisodeId,
        expectedGeneration: expectedGeneration,
      );
      if (committedIds == null || committedIds.isEmpty) return null;
      eventBus.emitEvent(
        PersonaChatMessageAddedMessage(characterId: characterId),
      );
      return committedIds.first;
    };
  }
}

final CharacterInitiativeTaskHandler _defaultHandler =
    CharacterInitiativeTaskHandler();

Future<void> handleCharacterInitiativeImpl(
  String userId,
  Map<String, dynamic> payload,
  TaskContext context,
) {
  return _defaultHandler(userId, payload, context);
}

Future<void> handleCharacterInitiativeFailure(
  String userId,
  Map<String, dynamic> payload,
  TaskContext context,
  Object error,
  StackTrace? stackTrace,
) async {
  getLogger('CharacterInitiativeTaskHandler').severe(
    'Character initiative task ${context.taskId} failed permanently for '
    'user $userId',
    error,
    stackTrace,
  );
}
