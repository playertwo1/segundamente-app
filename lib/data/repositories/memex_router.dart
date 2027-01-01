import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:memex/data/services/user_memory_store.dart';
import 'package:memex/domain/models/user_memory.dart';
import 'package:memex/data/services/native_photo_picker_service.dart';
import 'package:memex/data/services/journal_map_service.dart';
import 'package:memex/data/services/media_library_service.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/domain/models/native_photo_selection.dart';
import 'package:memex/data/services/photo_attachment_service.dart';
import 'package:memex/domain/models/prepared_photo_attachment.dart';
import 'package:memex/data/repositories/migrate_cards_fact_assets.dart';
import 'package:memex/data/repositories/update_card_ui_config.dart'
    as update_config_endpoint;
import 'package:memex/data/services/search_service.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/file_import_service.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/data/repositories/get_on_this_day_cards.dart';
import 'package:memex/data/repositories/hydrate_card.dart';
import 'package:memex/data/services/table_change_notifier.dart';
import 'package:memex/data/services/card_attachment_service.dart';
import 'package:memex/data/services/card_detail_notifier.dart';
import 'package:memex/data/services/agent_background_coordinator.dart';
import 'package:memex/data/services/agent_background_task_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/user_notification_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/user_stats_service.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:path/path.dart' as path;
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/repositories/get_timeline_card.dart'; // Import for fetchTimelineCard
import 'package:logging/logging.dart';
import 'package:memex/data/services/card_renderer.dart';
import 'package:memex/data/services/timeline_card_event_publisher.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/domain/models/insight_detail_model.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:memex/domain/models/agent_definitions.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/domain/models/agent_config.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/data/services/chat_service.dart';
import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/session_report_export_service.dart';
import 'package:memex/data/services/card_pdf_service.dart';
import 'package:memex/data/services/task_handlers/thread_document_handler.dart';
import 'package:memex/data/services/thread_document_service.dart';
import 'package:memex/domain/models/thread_document.dart';
import 'package:memex/data/services/pdf_import_service.dart';
import 'package:memex/data/services/session_report_service.dart';
import 'package:memex/data/repositories/todo_repository.dart';
import 'package:memex/domain/models/card_task_state.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/data/services/glossary_service.dart';
import 'package:memex/data/services/saved_view_service.dart';
import 'package:memex/data/services/topic_service.dart';
import 'package:memex/data/services/transcript_correction_service.dart';
import 'package:memex/domain/models/saved_view.dart';
import 'package:memex/domain/models/report_memory.dart';
import 'package:memex/domain/models/topic.dart';
import 'package:memex/domain/models/transcript_correction.dart';
import 'package:memex/domain/models/session_report.dart';
import 'package:memex/domain/models/session_report_export.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:uuid/uuid.dart';
import 'package:memex/data/services/global_event_bus.dart';
import 'package:memex/data/services/knowledge_insight_trigger_service.dart';
import 'package:memex/data/services/task_handlers/fts_index_handler.dart';
import 'package:memex/data/services/task_handlers/llm_error_utils.dart';
import 'package:memex/data/services/task_handlers/comment_agent_handler.dart';
import 'package:memex/data/services/task_handlers/knowledge_insight_handler.dart';
import 'package:memex/data/services/task_handlers/character_initiative_handler.dart';
import 'package:memex/data/services/task_handlers/character_history_acquaintance_handler.dart';
import 'package:memex/data/services/task_handlers/character_perception_handler.dart';
import 'package:memex/data/services/task_handlers/character_conversation_handler.dart';
import 'package:memex/data/services/character_conversation_service.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_history_acquaintance_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/repositories/persona_chat_repository.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/repositories/character_editor_repository.dart';
import 'package:memex/data/services/task_handlers/reprocess_comments_handler.dart';
import 'package:memex/data/services/task_handlers/custom_agent_task_handler.dart';
import 'package:memex/data/services/custom_agent_config_service.dart';
import 'package:memex/data/repositories/get_tags.dart';
import 'package:memex/data/repositories/get_timeline_cards.dart';
import 'package:memex/data/repositories/get_aggregated_timeline.dart';
import 'package:memex/data/repositories/get_cards_by_ids.dart';
import 'package:memex/data/repositories/get_calendar_data.dart';
import 'package:memex/data/repositories/card.dart';
import 'package:memex/data/repositories/post_comment.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/repositories/pin_insight.dart';
import 'package:memex/data/repositories/character.dart';
import 'package:memex/data/repositories/health.dart' as health_endpoint;
import 'package:memex/data/repositories/pkm.dart' as pkm_endpoint;
import 'package:memex/domain/models/knowledge_insight_card.dart';
import 'package:memex/data/repositories/get_knowledge_insight_detail.dart';
import 'package:memex/data/repositories/chat.dart' as chat_endpoint;
import 'package:memex/data/services/llm_call_record_service.dart';
import 'package:memex/data/services/agent_activity_service.dart';
import 'package:memex/data/services/avatar_media_service.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/data/services/local_account_data.dart';
import 'package:memex/agent/state_util.dart';
import 'package:memex/agent/skills/knowledge_insight/native_widgets.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_sync_bootstrap.dart';
import 'package:memex/data/services/todo_sync_service.dart'
    show TodoSyncBadgeState;
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/domain/models/system_event.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/domain/models/character_editor.dart';

/// Local data service for Memex. Handles all data operations via local storage (FileSystemService, DB).
class MemexRouter {
  static final MemexRouter _instance = MemexRouter._();
  factory MemexRouter() => _instance;

  final Logger _logger = getLogger('MemexRouter');
  final PersonaChatRepository _personaChatRepository = PersonaChatRepository();
  final CharacterEditorRepository _characterEditorRepository =
      CharacterEditorRepository();
  final TodoRepository _todoRepository = TodoRepository();
  LumenPairingService _lumenPairingService = LumenPairingService();

  @visibleForTesting
  void setLumenPairingServiceForTesting(LumenPairingService service) {
    _lumenPairingService = service;
  }

  Future<void>? _initFuture;
  Future<void>? _fullInitFuture;
  Future<void>? _accountChange;
  bool _isClosingWorkspace = false;
  int _initGeneration = 0;

  Future<Result<PreparedPhotoAttachment>> preparePhotoAttachment(
    String assetId,
  ) =>
      PhotoAttachmentService.prepare(assetId);

  Future<Result<List<NativePhotoSelection>>> pickNativePhotos({
    int maxAssets = 9,
  }) =>
      NativePhotoPickerService.pick(maxAssets: maxAssets);
  Future<Result<PreparedPhotoAttachment>> prepareNativePhotoAttachment(
    String id,
  ) =>
      NativePhotoPickerService.prepare(id);
  Future<Result<Uint8List?>> nativePhotoThumbnail(String id) =>
      NativePhotoPickerService.thumbnail(id);
  Future<void> releaseNativePhoto(String id) =>
      NativePhotoPickerService.release(id);

  FileSystemService get fileSystemService => FileSystemService.instance;

  MemexRouter._() {
    AgentActivityService.setInstance(LocalAgentActivityService.instance);
    _ensureInitialized();
  }

  Future<void> _runInitLifecycle({
    required int generation,
    required Completer<void> coreCompleter,
    Future<void>? previousLifecycle,
  }) async {
    try {
      if (previousLifecycle != null) {
        try {
          await previousLifecycle;
        } catch (e, st) {
          _logger.warning('Previous MemexRouter init failed', e, st);
        }
      }
      if (generation != _initGeneration) {
        coreCompleter.complete();
        return;
      }

      final userId = await _initCore();
      if (!coreCompleter.isCompleted) coreCompleter.complete();
      if (userId == null || generation != _initGeneration) return;
      await _initDeferred(userId, generation: generation);
    } catch (e, st) {
      if (!coreCompleter.isCompleted) {
        coreCompleter.completeError(e, st);
      }
      _logger.severe('Failed to initialize MemexRouter: $e');
      rethrow;
    }
  }

  /// Workspace, DB, task queue, and search. Timeline first paint waits here.
  Future<String?> _initCore() async {
    var userId = await UserStorage.getUserId();
    if (userId != null) {
      // Can put back the previous account after an unfinished restore.
      await BackupService.recoverInterruptedRestore();
      userId = await UserStorage.getUserId();
    }
    final dataRoot = await UserStorage.resolveDataRoot(userId);
    await FileSystemService.init(dataRoot);

    if (userId == null) {
      _logger.warning(
        'No user ID found during initialization. Local DB will NOT be initialized until login.',
      );
      return null;
    }

    _logger.info('Initializing Local DB for user: $userId');
    await ChatSessionStorage.instance.ensureMigrated(userId);
    await AppDatabase.init(userId);
    await PersonaChatService.instance.initialize(userId, AppDatabase.instance);

    _registerTaskHandlers(LocalTaskExecutor.instance);
    await LocalTaskExecutor.instance.start(userId: userId);

    TableChangeNotifier.instance.init();
    CardAttachmentService.instance.init();
    UserNotificationService.instance.init();
    CardDetailNotifier.instance.init();

    _registerEventSubscriptions();
    initCustomAgentHandler();
    registerBuiltInEventSerializers();
    SearchService.instance.init(userId);
    await migrateCardsToFactAssets(userId);
    (await _todoRepository.synchronizeAlarms(userId)).when(
      onOk: (_) {},
      onError: (error, stackTrace) =>
          _logger.warning('Could not restore Todo alarms', error, stackTrace),
    );
    unawaited(_todoRepository.refreshWidgetSnapshot(userId));
    return userId;
  }

  /// Companion wake, custom agents, and background surfaces. Chat waits here.
  Future<void> _initDeferred(String userId, {required int generation}) async {
    try {
      await CharacterConversationService.instance.reconcilePendingReplies(
        userId: userId,
      );
      if (generation != _initGeneration) return;
      await CustomAgentConfigService.instance.registerAll(userId);
      if (generation != _initGeneration) return;
      await AgentBackgroundTaskService.instance.startMonitoring();
      if (generation != _initGeneration) return;
      AgentBackgroundCoordinator.instance.start(
        executor: LocalTaskExecutor.instance,
        activityService: LocalAgentActivityService.instance,
      );

      final primaryCompanion =
          await CharacterService.instance.getPrimaryCompanion(userId);
      if (generation != _initGeneration) return;
      if (primaryCompanion?.enabled == true) {
        await CharacterHistoryAcquaintanceService.instance.ensureScheduled(
          userId: userId,
          character: primaryCompanion!,
        );
        if (generation != _initGeneration) return;
        await CharacterInitiativeService.instance.ensureScheduled(
          userId: userId,
        );
      }

      if (generation != _initGeneration) return;
      scheduleAutoBackupCheck(trigger: 'app_start');
      await requestPeriodicInsightAnalysis(userId);
    } catch (e) {
      _logger.severe('Failed deferred MemexRouter init: $e');
      rethrow;
    }
  }

  String?
      _targetUserIdForInit; // Track the user ID we are currently initializing for

  void _registerEventSubscriptions() {
    final eventBus = GlobalEventBus.instance;

    // Capture happens inside SuperAgent. After a new card is saved,
    // SuperAgent re-publishes this event so independent consumers such as
    // comment_agent can react through the persistent task queue.
    eventBus.subscribe(
      eventType: SystemEventTypes.userInputSubmitted,
      subscription: EventTaskSubscription(
        subscriptionId: 'comment_agent',
        taskType: 'comment_agent_task',
        // Ordering only: a failed private digest must not silence comments.
        dependsOn: const ['character_perception'],
        payloadBuilder: (_, event) {
          final p = event.payload as UserInputSubmittedPayload;
          return Future.value({
            'fact_id': p.factId,
            'combined_text': p.combinedText,
            'created_at_ts': p.createdAtTs,
            'location_context_reminder': p.locationContextReminder,
          });
        },
      ),
    );

    // The primary companion privately transforms each new record into its own
    // workspace before deciding whether the moment warrants contact.
    eventBus.subscribe(
      eventType: SystemEventTypes.userInputSubmitted,
      subscription: EventTaskSubscription(
        subscriptionId: 'character_perception',
        taskType: 'character_perception_task',
        maxRetries: 3,
        payloadBuilder: (_, event) {
          final p = event.payload as UserInputSubmittedPayload;
          return Future.value({
            'source_event_id': event.eventId,
            'fact_id': p.factId,
            'combined_text': p.combinedText,
            'created_at_ts': p.createdAtTs,
          });
        },
      ),
    );

    eventBus.subscribe(
      eventType: SystemEventTypes.userInputSubmitted,
      subscription: EventTaskSubscription(
        subscriptionId: 'character_initiative',
        taskType: CharacterInitiativeService.taskType,
        requiresSuccessOf: const ['comment_agent', 'character_perception'],
        maxRetries: 3,
        payloadBuilder: (_, event) {
          final p = event.payload as UserInputSubmittedPayload;
          return Future.value({
            'source_event_id': event.eventId,
            'fact_id': p.factId,
          });
        },
      ),
    );

    // Knowledge Insights are generated by code, not on request: once a record
    // is saved, one batched analysis is queued.
    registerKnowledgeInsightTrigger(eventBus);

    eventBus.subscribe(
      eventType: SystemEventTypes.cardCommentPosted,
      subscription: EventTaskSubscription(
        subscriptionId: 'ai_reply',
        taskType: 'process_ai_reply',
        payloadBuilder: (_, event) {
          final p = event.payload as CardCommentPostedPayload;
          return Future.value({
            'card_id': p.cardId,
            'content': p.content,
            'comment_id': p.commentId,
            if (p.createdAtTs != null) 'created_at_ts': p.createdAtTs,
            if (p.replyToId != null) 'reply_to_id': p.replyToId,
            'location_context_reminder': p.locationContextReminder,
          });
        },
      ),
    );
  }

  Future<void> _ensureInitialized() async {
    // We double check if a user is logged in now, and if we need to re-init.
    final currentUser = await UserStorage.getUserId();

    // The old workspace stays usable while its tasks finish (they may call the
    // router), so only wait once it is actually being closed.
    final change = _accountChange;
    if (_isClosingWorkspace && change != null) {
      await change.catchError((Object _) {});
      return _ensureInitialized();
    }

    // If we are already initializing (or have initialized) for this user, return the existing future.
    // This prevents infinite loops when multiple calls happen while initialization is in progress.
    if (_targetUserIdForInit == currentUser && _initFuture != null) {
      return _initFuture!;
    }

    _logger.info(
      'Re-initializing MemexRouter. Previous Target: $_targetUserIdForInit, New Target: $currentUser',
    );

    final previousLifecycle = _fullInitFuture;
    final generation = ++_initGeneration;
    final coreCompleter = Completer<void>();
    _targetUserIdForInit = currentUser;
    _initFuture = coreCompleter.future;
    final lifecycle = _runInitLifecycle(
      generation: generation,
      coreCompleter: coreCompleter,
      previousLifecycle: previousLifecycle,
    );
    _fullInitFuture = lifecycle;
    unawaited(lifecycle.catchError((Object _, StackTrace __) {}));
    return _initFuture!;
  }

  Future<void> _ensureFullyInitialized() async {
    await _ensureInitialized();
    final fullInit = _fullInitFuture;
    if (fullInit != null) {
      await fullInit;
    }
  }

  Future<void> ensureInitialized() => _ensureInitialized();

  /// Initializes only the task queue pieces needed from a WorkManager callback
  /// isolate.
  ///
  /// Keep this as a background-only entry point. It deliberately avoids
  /// front-end observers, UI notifiers, event subscriptions, search startup, and
  /// platform background surfaces that are already owned by the foreground
  /// isolate.
  static Future<void> ensureTaskQueueInitializedForBackgroundTask(
    String userId, {
    LocalTaskExecutor? executor,
  }) async {
    final dataRoot = await UserStorage.resolveDataRoot(userId);
    await FileSystemService.init(dataRoot);
    await ChatSessionStorage.instance.ensureMigrated(userId);
    await AppDatabase.init(userId);
    await PersonaChatService.instance.initialize(userId, AppDatabase.instance);

    final taskExecutor = executor ?? LocalTaskExecutor.instance;
    AgentActivityService.setInstance(LocalAgentActivityService.instance);
    _registerTaskHandlers(taskExecutor);
    initCustomAgentHandler();
    registerBuiltInEventSerializers();
    await CustomAgentConfigService.instance.registerAll(userId);
  }

  static void _registerTaskHandlers(LocalTaskExecutor executor) {
    // LocalTaskExecutor handles this map; re-registering overwrites which is fine.
    executor.registerHandler(
      'super_agent_chat_turn_task',
      ChatService.instance.handleSuperAgentChatTurnTask,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler('fts_index_update', handleFtsIndexUpdateImpl);
    executor.registerHandler(
      'comment_agent_task',
      handleCommentAgentImpl,
      legacyDependenciesRequireSuccess: true,
    );
    executor.registerHandler(
      'character_perception_task',
      handleCharacterPerceptionImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler(
      CharacterHistoryAcquaintanceService.taskType,
      handleCharacterHistoryAcquaintanceImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler(
      CharacterInitiativeService.taskType,
      handleCharacterInitiativeImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
      legacyDependenciesRequireSuccess: true,
    );
    executor.registerHandler(
      CharacterConversationService.taskType,
      handleCharacterConversationImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler(
      'reprocess_comments_task',
      handleReprocessCommentsImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler('process_ai_reply', handleProcessAiReplyImpl);
    executor.registerHandler(
      threadDocumentTaskType,
      handleThreadDocumentImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    executor.registerHandler(
      insightTaskType,
      handleKnowledgeInsightImpl,
      concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
    );
    for (final taskType in [
      'comment_agent_task',
      'reprocess_comments_task',
      'process_ai_reply',
    ]) {
      executor.registerFailureHandler(taskType, handleGenericAgentFailure);
    }
    executor.registerFailureHandler(
      'character_perception_task',
      handleCharacterPerceptionFailure,
    );
    executor.registerFailureHandler(
      CharacterHistoryAcquaintanceService.taskType,
      handleCharacterHistoryAcquaintanceFailure,
    );
    executor.registerFailureHandler(
      CharacterInitiativeService.taskType,
      handleCharacterInitiativeFailure,
    );
    executor.registerFailureHandler(
      CharacterConversationService.taskType,
      handleCharacterConversationFailure,
    );
    executor.registerWaitingForNetworkHandler('super_agent_chat_turn_task', (
      userId,
      payload,
      context,
      error,
      _,
    ) async {
      final cardId = payload['card_id']?.toString() ??
          (context.bizId != null && !context.bizId!.startsWith('chat_turn:')
              ? context.bizId
              : null);
      if (cardId != null && cardId.isNotEmpty) {
        await markCardWaitingForNetwork(
          userId: userId,
          cardId: cardId,
          reason: error.toString(),
        );
      }
    });
  }

  /// Marks a saved timeline card as waiting for network connectivity without
  /// discarding its local text or attachments.
  static Future<void> markCardWaitingForNetwork({
    required String userId,
    required String cardId,
    String? reason,
  }) async {
    final updatedCard = await FileSystemService.instance.updateCardFile(
      userId,
      cardId,
      (card) => card.copyWith(
        status: LocalTaskExecutor.statusWaitingForNetwork,
        failureReason: reason,
      ),
    );
    if (updatedCard == null) return;
    HydratedCardCache.instance.clearUser(userId);
    await emitTimelineCardUpdated(
      userId: userId,
      cardId: cardId,
      cardData: updatedCard,
    );
  }

  /// Apply latest per-user workspace storage configuration immediately.
  /// Rebuilds card cache for current user so reads reflect new workspace root.
  Future<void> applyWorkspaceStorageChange() async {
    final userId = await UserStorage.getUserId();
    if (userId != null) HydratedCardCache.instance.clearUser(userId);
    final dataRoot = await UserStorage.resolveDataRoot(userId);
    await FileSystemService.init(dataRoot);
    if (userId != null && userId.isNotEmpty) {
      await ChatSessionStorage.instance.ensureMigrated(userId);
      try {
        await FileSystemService.instance.rebuildCardCache(userId);
      } catch (e) {
        _logger.warning('Failed to rebuild cache after storage switch: $e');
      }
    }
  }

  Future<BackupSnapshot?> maybeRunAutoBackup({
    required String trigger,
    bool force = false,
  }) async {
    await _ensureInitialized();
    return BackupService.maybeCreateAutoBackup(trigger: trigger, force: force);
  }

  void scheduleAutoBackupCheck({required String trigger}) {
    unawaited(
      maybeRunAutoBackup(trigger: trigger)
          .catchError((Object e, StackTrace st) {
        _logger.warning('Automatic backup check failed: $e', e, st);
        return null;
      }),
    );
  }

  /// Signs out ([nextUserId] null) or switches to another local account.
  ///
  /// The old account and its database stay in place until its last running task
  /// has written its result. If a task outlives [taskTimeout] this throws and
  /// nothing changes: the old account stays signed in and its queue resumes.
  Future<void> changeLocalUser(
    String? nextUserId, {
    Duration taskTimeout = const Duration(seconds: 30),
  }) =>
      _changeAccount(taskTimeout, () async {
        if (nextUserId == null) {
          await UserStorage.clearUser();
        } else {
          await UserStorage.saveUser(nextUserId);
        }
      });

  /// Deletes [userId]'s local data, then resets the app settings. Other local
  /// accounts and other files in the storage folder are kept. Fails like
  /// [changeLocalUser], with nothing deleted, while a task is still running.
  Future<void> deleteLocalAccount(
    String userId, {
    Duration taskTimeout = const Duration(seconds: 30),
  }) async {
    await _ensureInitialized();
    await _changeAccount(taskTimeout, () async {
      if (await UserStorage.getUserId() != userId) {
        throw StateError('Active account changed before deletion');
      }
      await deleteLocalAccountFiles(fileSystemService, userId);
      await _todoRepository.clearDeviceSurfaces();
      await UserStorage.clearAllData(userId: userId);
    });
  }

  /// Restores a local `.memex` backup file through the shared workspace
  /// teardown and reset lifecycle so database singletons, table watchers,
  /// caches, and search bindings re-initialize cleanly.
  Future<bool> restoreBackup(
    String backupFilePath, {
    BackupProgressCallback? onProgress,
    bool createSafetySnapshot = true,
    Duration taskTimeout = const Duration(seconds: 30),
  }) =>
      _runWorkspaceRestore(
        taskTimeout: taskTimeout,
        restore: () => BackupService.restoreBackup(
          backupFilePath,
          onProgress: onProgress,
          createSafetySnapshot: createSafetySnapshot,
        ),
      );

  /// Restores a stored backup snapshot through the shared workspace teardown
  /// and reset lifecycle.
  Future<bool> restoreStoredBackup(
    BackupSnapshot snapshot, {
    BackupProgressCallback? onProgress,
    bool createSafetySnapshot = true,
    Duration taskTimeout = const Duration(seconds: 30),
  }) =>
      _runWorkspaceRestore(
        taskTimeout: taskTimeout,
        restore: () => BackupService.restoreStoredBackup(
          snapshot,
          onProgress: onProgress,
          createSafetySnapshot: createSafetySnapshot,
        ),
      );

  Future<bool> _runWorkspaceRestore({
    required Duration taskTimeout,
    required Future<bool> Function() restore,
  }) async {
    try {
      return await _changeAccount<bool>(
        taskTimeout,
        restore,
        stopMonitoringReason: 'backup restore',
      );
    } catch (_) {
      if (!await BackupService.hasPendingRestore()) {
        try {
          await ensureInitialized();
        } catch (reinitError, reinitStack) {
          _logger.warning(
            'Failed to re-initialize workspace after restore failure',
            reinitError,
            reinitStack,
          );
        }
      }
      rethrow;
    }
  }

  Future<T> _changeAccount<T>(
    Duration taskTimeout,
    Future<T> Function() apply, {
    String stopMonitoringReason = 'account change',
  }) {
    final previous = _accountChange ?? Future<void>.value();
    late final Future<T> change;
    late final Future<void> trackedChange;
    change = previous.catchError((Object _) {}).then(
          (_) => _closeWorkspaceAndApply<T>(
            taskTimeout,
            apply,
            stopMonitoringReason: stopMonitoringReason,
          ),
        );
    trackedChange =
        change.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(trackedChange, _accountChange)) _accountChange = null;
    });
    _accountChange = trackedChange;
    return change;
  }

  Future<T> _closeWorkspaceAndApply<T>(
    Duration taskTimeout,
    Future<T> Function() apply, {
    String stopMonitoringReason = 'account change',
  }) async {
    _logger.info('Closing the current account workspace');
    try {
      await _fullInitFuture;
    } catch (e, st) {
      _logger.warning('Closing a partially initialized workspace', e, st);
    }
    await LocalTaskExecutor.instance.stopAndWaitForActiveTasks(
      timeout: taskTimeout,
    );

    _isClosingWorkspace = true;
    try {
      await AgentBackgroundCoordinator.instance.stop();
      await AgentBackgroundTaskService.instance.stopMonitoring(
        reason: stopMonitoringReason,
      );
      TableChangeNotifier.instance.dispose();
      await AppDatabase.closeCurrent();
      return await apply();
    } finally {
      HydratedCardCache.instance.clearAll();
      SearchService.instance.reset();
      _initGeneration += 1;
      _targetUserIdForInit = null;
      _initFuture = null;
      _isClosingWorkspace = false;
    }
  }

  void dispose() {
    unawaited(AgentBackgroundCoordinator.instance.stop());
    unawaited(
      AgentBackgroundTaskService.instance.stopMonitoring(
        reason: 'router_dispose',
      ),
    );
    LocalTaskExecutor.instance.stop();
  }

  AgentActivityService get agentActivityService =>
      LocalAgentActivityService.instance;

  Future<List<String>> checkProcessedHashes(List<String> hashes) async {
    await _ensureInitialized();
    if (hashes.isEmpty) return [];

    final userId = await UserStorage.getUserId();
    if (userId == null) return hashes;

    return fileSystemService.checkUnprocessedHashes(userId, hashes);
  }

  Future<void> recordProcessedHashes(List<String> hashes) async {
    await _ensureInitialized();
    if (hashes.isEmpty) return;

    final userId = await UserStorage.getUserId();
    if (userId == null) return;

    await fileSystemService.recordProcessedHashes(userId, hashes);
  }

  /// Tag list of every card, for the tag tree and its counts.
  Future<Result<List<List<String>>>> fetchCardTagLists() async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return const <List<String>>[];
      final db = AppDatabase.instance;
      if (await db.cardDao.isCacheEmpty()) {
        await FileSystemService.instance.rebuildCardCache(userId);
      }
      return db.cardDao.getAllTagLists();
    });
  }

  Future<Result<List<TagModel>>> fetchTags() async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: fetchTags called');
      return getTags();
    });
  }

  Future<Result<List<TimelineCardModel>>> fetchTimelineCards({
    int page = 1,
    int limit = 20,
    List<String>? tags,
    DateTime? dateFrom,
    DateTime? dateTo,
    bool favoritesOnly = false,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: fetchTimelineCards called: page=$page, limit=$limit, tags=$tags, dateFrom=$dateFrom, dateTo=$dateTo, favoritesOnly=$favoritesOnly',
      );
      return getTimelineCards(
        page: page,
        limit: limit,
        tags: tags,
        dateFrom: dateFrom,
        dateTo: dateTo,
        favoritesOnly: favoritesOnly,
      );
    });
  }

  Future<Result<Map<String, dynamic>>> fetchAggregatedTimeline({
    required String groupBy,
    int page = 1,
    int limit = 20,
    List<String>? tags,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: fetchAggregatedTimeline called: groupBy=$groupBy, page=$page, limit=$limit, tags=$tags',
      );
      return getAggregatedTimeline(
        groupBy: groupBy,
        page: page,
        limit: limit,
        tags: tags,
      );
    });
  }

  Future<List<TimelineCardModel>> fetchCardByIds(List<String> ids) async {
    await _ensureInitialized();
    _logger.info('LocalMode: fetchCardByIds called: ids=$ids');
    return getCardsByIds(ids);
  }

  Future<Result<List<CalendarDay>>> fetchCalendarData(
    int fromTimestamp,
    int toTimestamp,
  ) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: fetchCalendarData called: fromTimestamp=$fromTimestamp, toTimestamp=$toTimestamp',
      );
      return getCalendarData(fromTimestamp, toTimestamp);
    });
  }

  Future<Result<List<OnThisDayCard>>> fetchOnThisDayCards(
    int month,
    int day,
    int currentYear,
  ) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: fetchOnThisDayCards called: month=$month, day=$day, currentYear=$currentYear',
      );
      return getOnThisDayCards(month, day, currentYear);
    });
  }

  Future<Result<UserStatsSnapshot>> fetchUserStatsSnapshot({
    required UserStatsDateRange range,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        return UserStatsSnapshot.empty(range);
      }
      _logger.info(
        'LocalMode: fetchUserStatsSnapshot called: start=${range.start.toIso8601String()}, end=${range.end.toIso8601String()}',
      );
      return UserStatsService().fetchSnapshot(userId: userId, range: range);
    });
  }

  Future<TimelineCardModel?> fetchTimelineCard(String cardId) async {
    await _ensureInitialized();
    _logger.info('LocalMode: fetchTimelineCard called: cardId=$cardId');
    return getTimelineCard(cardId);
  }

  Future<CardDetailModel> fetchCardDetail(String cardId) async {
    await _ensureInitialized();
    _logger.info('LocalMode: fetchCardDetail called: cardId=$cardId');
    return getCardDetail(cardId);
  }

  Future<Map<String, dynamic>> postComment(
    String cardId,
    String content, {
    String? replyToId,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: postComment called: cardId=$cardId');

    try {
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        throw Exception('User not logged in, cannot submit comment');
      }

      return await postCommentEndpoint(
        cardId,
        userId,
        content,
        replyToId: replyToId,
      );
    } catch (e) {
      _logger.severe('Failed to post comment for card $cardId: $e');
      rethrow;
    }
  }

  /// Load per-user comment settings.
  Future<CommentSettings> getCommentSettings() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return const CommentSettings();
    return CommentSettingsService.load(userId);
  }

  /// Save per-user comment settings.
  Future<void> saveCommentSettings(CommentSettings settings) async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return;
    await CommentSettingsService.save(userId, settings);
    try {
      await LumenSyncBootstrap.instance.handleLocalCommentSettingsChanged(
        userId,
        settings,
      );
    } catch (_) {
      // Sync enqueue failure must never prevent saving locally.
    }
  }

  Future<void> enqueueTask({
    required String taskType,
    required Map<String, dynamic> payload,
    String? bizId,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: enqueueTask called: type=$taskType, bizId=$bizId');

    try {
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        throw Exception('User not logged in');
      }

      await LocalTaskExecutor.instance.enqueueTask(
        userId: userId,
        taskType: taskType,
        payload: payload,
        bizId: bizId,
      );
    } catch (e) {
      _logger.severe('Failed to enqueue task $taskType: $e');
      rethrow;
    }
  }

  /// Marks a failed timeline card as processing and queues reprocessing via
  /// the existing Super Agent task pipeline.
  Future<Result<void>> retryCardProcessing(String cardId) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        throw Exception('User not logged in');
      }

      final updatedCard = await fileSystemService.updateCardFile(
        userId,
        cardId,
        (card) => card.copyWith(status: 'processing', clearFailureReason: true),
      );
      if (updatedCard == null) {
        throw StateError('Card not found: $cardId');
      }

      HydratedCardCache.instance.clearUser(userId);
      await emitTimelineCardUpdated(
        userId: userId,
        cardId: cardId,
        cardData: updatedCard,
      );

      String? sessionId;
      final sessionsResult = await fetchChatSessions(
        agentName: 'memex_agent',
        limit: 30,
      );
      sessionsResult.when(
        onOk: (sessions) {
          for (final session in sessions) {
            if (session['scene'] == 'super_agent_home') {
              sessionId = session['session_id']?.toString();
              return;
            }
          }
        },
        onError: (_, __) {},
      );

      final message = [
        'Retry processing for existing timeline card $cardId.',
        'Do not create a new timeline card for this retry request.',
        'Use the existing Facts/Cards data for $cardId as the source of truth and regenerate the card.',
      ].join('\n');

      unawaited(
        sendMessage(
          message,
          sessionId: sessionId,
          agentName: 'memex_agent',
          scene: 'super_agent_home',
          sceneId: 'retry_card',
          refs: [
            {
              'type': 'retry_card',
              'title': updatedCard.title ?? cardId,
              'content': 'card_id: $cardId\n${updatedCard.fact ?? ''}'.trim(),
            },
          ],
          runMode: 'auto',
        ).drain<void>().catchError((_) {}),
      );
    });
  }

  /// Clears all workspace data for the current user.
  Future<void> clearData() async {
    await _ensureInitialized();
    try {
      final userId = await UserStorage.getUserId();
      if (userId == null) throw Exception('User not logged in');

      final workspacePath = fileSystemService.getWorkspacePath(userId);
      final workspaceDir = Directory(workspacePath);
      if (!await workspaceDir.exists()) return;

      await for (final entity in workspaceDir.list(followLinks: false)) {
        if (entity is Directory) {
          try {
            await entity.delete(recursive: true);
            _logger.info('Deleted directory: ${entity.path}');
          } catch (e) {
            _logger.warning('Failed to delete ${entity.path}: $e');
          }
        }
      }

      // Clear card cache
      await AppDatabase.instance.cardDao.clearCache();
    } catch (e) {
      _logger.severe('Failed to clear data locally: $e');
      rethrow;
    }
  }

  Future<int> clearFailedAgentConversationContexts() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) throw Exception('User not logged in');

    final deleted = await deleteAgentStatesWhere(userId, (sessionId, metadata) {
      final scene = metadata['scene']?.toString();
      return scene == 'insight' || scene == 'schedule_aggregation';
    });
    _logger.info(
      'Cleared ${deleted.length} failed agent conversation context(s): $deleted',
    );
    return deleted.length;
  }

  // Native widget IDs are now dynamically loaded from nativeWidgets definition

  /// Asks for an insight analysis of the latest records now. False when one is
  /// already waiting or running.
  Future<Result<bool>> requestInsightAnalysis() {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return false;
      return requestManualInsightAnalysis(userId);
    });
  }

  /// The latest insight analysis (waiting, running or finished), if any.
  Future<Result<InsightRunStatus?>> latestInsightRun() {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return null;
      final task = await LocalTaskExecutor.instance.latestTask(
        insightTaskType,
        bizIds: insightTaskBizIds(userId),
      );
      if (task == null) return null;
      return InsightRunStatus.fromTask(
        status: task.status,
        resultJson: task.result,
        completedAt: task.completedAt,
      );
    });
  }

  Future<Result<List<KnowledgeInsightCard>>> fetchKnowledgeInsights() async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: fetchKnowledgeInsights called');

      final userId = await UserStorage.getUserId();
      if (userId == null) return [];

      final cardsData = await fileSystemService.listKnowledgeInsightCards(
        userId,
      );
      final insights = <KnowledgeInsightCard>[];

      for (final card in cardsData) {
        final id = card['id'] as String? ?? 'unknown';
        final templateId = card['template_id'] as String? ?? '';
        final isNative = nativeWidgets.any((w) => w.id == templateId);

        final title = card['title'] as String?;

        int createdAt = DateTime.now().millisecondsSinceEpoch;
        if (card.containsKey('updated_at')) {
          createdAt = DateTime.parse(card['updated_at']).millisecondsSinceEpoch;
        }

        // HTML templates are rendered when the row is first built.
        const chartHtml = '';

        Map<String, dynamic>? widgetData;
        if (isNative) {
          widgetData = Map<String, dynamic>.from(card);
          if (card['data'] is Map) {
            widgetData.addAll((card['data'] as Map).cast<String, dynamic>());
          }
          widgetData.remove('data');
          widgetData = await replaceFsInData(widgetData, userId);
        }

        insights.add(
          KnowledgeInsightCard(
            id: id,
            title: title,
            html: chartHtml,
            createdAt: createdAt,
            isPinned: card['pinned'] == true,
            sortOrder: (card['sort_order'] as num? ?? 0).toInt(),
            tags: (card['tags'] as List?)?.cast<String>() ?? const [],
            widgetType: isNative ? 'native' : 'html',
            widgetTemplate: isNative ? templateId : null,
            widgetData: widgetData,
          ),
        );
      }

      insights.sort((a, b) {
        final sortCompare = a.sortOrder.compareTo(b.sortOrder);
        if (sortCompare != 0) return sortCompare;
        return b.createdAt.compareTo(a.createdAt);
      });

      return insights;
    });
  }

  Future<Result<String>> renderInsightCardHtml(String insightId) async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      var card = await fileSystemService.readKnowledgeInsightCard(
        userId,
        insightId,
      );
      if (card == null) {
        // Keep legacy cards whose YAML id differs from the filename readable,
        // without penalizing the normal direct lookup path.
        final cards = await fileSystemService.listKnowledgeInsightCards(userId);
        for (final candidate in cards) {
          if (candidate['id'] == insightId) {
            card = candidate;
            break;
          }
        }
      }
      if (card == null) {
        throw StateError('Insight card not found: $insightId');
      }
      final html = await _renderInsightCardHtml(userId, card);
      if (html.isEmpty) {
        throw StateError('Insight card HTML is unavailable: $insightId');
      }
      return html;
    });
  }

  Future<String> _renderInsightCardHtml(
    String userId,
    Map<String, dynamic> card,
  ) async {
    final templateId = card['template_id'] as String? ?? '';
    final title = card['title'] as String? ?? '';
    final insight = card['insight'] as String? ?? '';
    final data = card['data'] as Map<String, dynamic>? ?? {};

    final htmlTemplate = await fileSystemService
        .readKnowledgeInsightCardTemplateHtml(userId, templateId);

    if (htmlTemplate != null && htmlTemplate.isNotEmpty) {
      try {
        final templateData = <String, dynamic>{
          'title': title,
          'insight': insight,
        };
        templateData.addAll(data);

        final renderedHtml = fileSystemService.renderHtmlTemplate(
          htmlTemplate,
          templateData,
        );
        return await fileSystemService.replaceFsInHtml(renderedHtml, userId);
      } catch (e) {
        _logger.warning(
          'Failed to render insight card template $templateId: $e',
        );
      }
    }
    // Fallback? Currently returns empty if failed or no template
    return '';
  }

  Future<Result<bool>> unpinInsight(String id) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: unpinInsight called: id=$id');
      return await unpinInsightEndpoint(id);
    });
  }

  Future<Result<bool>> pinInsight(String id) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: pinInsight called: id=$id');
      return await pinInsightEndpoint(id);
    });
  }

  Future<Result<bool>> deleteKnowledgeInsight(String id) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: deleteKnowledgeInsight called: id=$id');
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        _logger.warning('No user logged in, cannot delete insight');
        return false;
      }
      final cardFileName = '$id.yaml';
      final title = (await fileSystemService.readKnowledgeInsightCard(
        userId,
        cardFileName,
      ))?['title'];
      final success = await fileSystemService.deleteKnowledgeInsightCard(
        userId,
        cardFileName,
      );
      if (success) {
        try {
          await fileSystemService.addRejectedInsight(
            userId,
            id,
            '${title ?? ''}',
          );
        } catch (e) {
          _logger.warning('Failed to remember the deleted insight: $e');
        }
        try {
          final cardPath = 'KnowledgeInsights/Cards/$cardFileName';
          await fileSystemService.eventLogService.logEvent(
            userId: userId,
            eventType: 'user_action',
            description: 'User deleted knowledge insight card',
            filePath: cardPath,
            metadata: {'action': 'delete', 'card_id': id},
          );
        } catch (e) {
          _logger.warning('Failed to log delete insight event: $e');
        }
      }
      return success;
    });
  }

  Future<Result<bool>> updateInsightCardSortOrder(
    List<String> sortedIds,
  ) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: updateInsightCardSortOrder called with ${sortedIds.length} ids',
      );
      final userId = await UserStorage.getUserId();
      if (userId == null) return false;
      for (int i = 0; i < sortedIds.length; i++) {
        final id = sortedIds[i];
        try {
          final cardData = await fileSystemService.readKnowledgeInsightCard(
            userId,
            id,
          );
          if (cardData != null) {
            final currentSortOrder =
                (cardData['sort_order'] as num? ?? 0).toInt();
            if (currentSortOrder != i) {
              cardData['sort_order'] = i;
              await fileSystemService.writeKnowledgeInsightCard(
                userId,
                id,
                cardData,
              );
            }
          }
        } catch (e) {
          _logger.warning('Failed to update sort order for card $id: $e');
        }
      }
      return true;
    });
  }

  /// Resumes any captures paused in [LocalTaskExecutor.statusWaitingForNetwork]
  /// for the active user and notifies the event bus that connectivity is back.
  Future<int> resumeOfflineCaptures() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return 0;
    EventBusService.instance.notifyNetworkStateChanged(true);
    return LocalTaskExecutor.instance.resumeWaitingForNetworkTasks(
      userId: userId,
    );
  }

  /// Cancels any pending or waiting-for-network tasks associated with [bizId]
  /// for the active user.
  Future<int> cancelPendingCapture(String bizId) async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return 0;
    return LocalTaskExecutor.instance.cancelPendingTasksForBizId(
      bizId,
      userId: userId,
    );
  }

  Future<bool> deleteCard(String id) async {
    await _ensureInitialized();
    _logger.info('LocalMode: deleteCard called: id=$id');

    try {
      final userId = await UserStorage.getUserId();
      final deleted = await deleteCardEndpoint(id);
      if (deleted && userId != null) {
        await LocalTaskExecutor.instance.cancelPendingTasksForBizId(
          id,
          userId: userId,
        );
      }
      return deleted;
    } catch (e) {
      _logger.severe('Failed to delete card $id: $e');
      return false;
    }
  }

  Future<bool> updateCardUiConfig(
    String cardId,
    int configIndex,
    Map<String, dynamic> data,
  ) async {
    await _ensureInitialized();
    _logger.info(
      'LocalMode: updateCardUiConfig called: cardId=$cardId, index=$configIndex',
    );

    try {
      return await update_config_endpoint.updateCardUiConfigEndpoint(
        cardId,
        configIndex,
        data,
      );
    } catch (e) {
      _logger.severe('Failed to update card ui config for $cardId: $e');
      return false;
    }
  }

  Future<bool> updateCardTime(String cardId, int timestamp) async {
    await _ensureInitialized();
    _logger.info(
      'LocalMode: updateCardTime called: cardId=$cardId, timestamp=$timestamp',
    );

    try {
      return await updateCardTimeEndpoint(cardId, timestamp);
    } catch (e) {
      _logger.severe('Failed to update card time for $cardId: $e');
      return false;
    }
  }

  Future<Result<bool>> setCardFavorite(String cardId, bool isFavorite) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: setCardFavorite called: cardId=$cardId, isFavorite=$isFavorite',
      );
      return setCardFavoriteEndpoint(cardId, isFavorite);
    });
  }

  Future<Result<bool>> toggleCardFavorite(String cardId) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: toggleCardFavorite called: cardId=$cardId');
      return toggleCardFavoriteEndpoint(cardId);
    });
  }

  Future<bool> updateCardLocation(
    String cardId,
    double lat,
    double lng,
    String name,
  ) async {
    await _ensureInitialized();
    _logger.info(
      'LocalMode: updateCardLocation called: cardId=$cardId, lat=$lat, lng=$lng, name=$name',
    );

    try {
      return await updateCardLocationEndpoint(cardId, lat, lng, name);
    } catch (e) {
      _logger.severe('Failed to update card location for $cardId: $e');
      return false;
    }
  }

  Future<InsightDetailModel> fetchInsightDetail(String insightId) async {
    await _ensureInitialized();
    _logger.info('LocalMode: fetchInsightDetail called: insightId=$insightId');

    try {
      // Knowledge insight
      return await getKnowledgeInsightDetail(insightId);
    } catch (e) {
      _logger.severe('Failed to fetch insight detail $insightId: $e');
      rethrow;
    }
  }

  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: fetchChatSessions called: agentName=$agentName, limit=$limit',
      );
      return await chat_endpoint.fetchChatSessionsEndpoint(
        agentName: agentName,
        limit: limit,
      );
    });
  }

  Future<Result<bool>> chatSessionExists(String sessionId) {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: chatSessionExists called: sessionId=$sessionId');
      return chat_endpoint.chatSessionExistsEndpoint(sessionId);
    });
  }

  Future<Map<String, dynamic>> fetchChatSessionDetail(
    String sessionId, {
    int? messageLimit,
    String? messageBeforeCursor,
  }) async {
    await _ensureInitialized();
    _logger.info(
      'LocalMode: fetchChatSessionDetail called: sessionId=$sessionId',
    );

    try {
      return await chat_endpoint.fetchChatSessionDetailEndpoint(
        sessionId,
        messageLimit: messageLimit,
        messageBeforeCursor: messageBeforeCursor,
      );
    } catch (e) {
      _logger.severe('Failed to fetch chat session detail: $e');
      rethrow;
    }
  }

  Future<bool> deleteChatSession(String sessionId) async {
    await _ensureInitialized();
    _logger.info('LocalMode: deleteChatSession called: sessionId=$sessionId');

    try {
      return await chat_endpoint.deleteChatSessionEndpoint(sessionId);
    } catch (e) {
      _logger.severe('Failed to delete chat session: $e');
      return false;
    }
  }

  Future<Result<SessionReport?>> loadSessionReport(String sessionId) {
    return runResult(() async {
      final userId = await _reportUserId();
      return SessionReportService().load(userId: userId, sessionId: sessionId);
    });
  }

  /// Sends a PDF the user confirmed to the chat model and stores the page text
  /// it copies. Only the ChatGPT (Codex) client is known to carry PDFs; the
  /// others would answer without seeing the file, so they are refused.
  Future<Result<({PdfImportOutcome outcome, String sessionId})>> importPdfFile({
    required List<int> bytes,
    required bool confirmedLarge,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      final resources = await UserStorage.getAgentLLMResources(
        AgentDefinitions.chatAgent,
        defaultClientKey: LLMConfig.defaultClientKey,
      );
      if (!modelCarriesPdf(resources.client)) throw const PdfModelUnsupported();
      final sessionId = 'pdf_${DateTime.now().millisecondsSinceEpoch}';
      final outcome = await PdfImportService().importPdf(
        userId: userId,
        sessionId: sessionId,
        pdfBytes: bytes,
        confirmed: true,
        confirmedLarge: confirmedLarge,
        askPdf: (system, pdf) => askModelForPdfPages(resources, system, pdf),
      );
      return (outcome: outcome, sessionId: sessionId);
    });
  }

  Future<Result<SessionReport>> draftSessionReport({
    required String sessionId,
    required ReportKind kind,
    required String? customTitle,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      return SessionReportService().draft(
        userId: userId,
        sessionId: sessionId,
        kind: kind,
        customTitle: customTitle,
      );
    });
  }

  /// Sends the session text to the configured chat model. The caller must
  /// have shown the "text leaves the phone" confirmation first.
  Future<Result<({SessionReport report, Object? modelError})>>
      draftSessionReportWithModel({
    required String sessionId,
    required ReportKind kind,
    required String? customTitle,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      final resources = await UserStorage.getAgentLLMResources(
        AgentDefinitions.chatAgent,
        defaultClientKey: LLMConfig.defaultClientKey,
      );
      return SessionReportService().draftWithModel(
        userId: userId,
        sessionId: sessionId,
        kind: kind,
        customTitle: customTitle,
        ask: (system, user) async {
          final response = await resources.client.generate(
            [
              SystemMessage(system),
              UserMessage([TextPart(user)]),
            ],
            modelConfig: resources.modelConfig,
            jsonOutput: true,
          );
          return response.textOutput ?? '';
        },
      );
    });
  }

  Future<Result<SessionReport>> editSessionReportItem({
    required String sessionId,
    required String itemId,
    required String text,
    required String assignee,
    required String due,
    String? reason,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      return SessionReportService().editItem(
        userId: userId,
        sessionId: sessionId,
        itemId: itemId,
        text: text,
        assignee: assignee,
        due: due,
        reason: reason,
      );
    });
  }

  Future<Result<SessionReport>> setSessionReportItemStatus({
    required String sessionId,
    required String itemId,
    required ReportItemStatus status,
    String? reason,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      return SessionReportService().setStatus(
        userId: userId,
        sessionId: sessionId,
        itemId: itemId,
        status: status,
        reason: reason,
      );
    });
  }

  Future<Result<String>> exportSessionReport({
    required String sessionId,
    required ReportExportFormat format,
    required DateTime exportedAt,
    Set<String>? itemIds,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      final file = await SessionReportExportService().write(
        userId: userId,
        sessionId: sessionId,
        format: format,
        exportedAt: exportedAt,
        itemIds: itemIds,
      );
      return file.path;
    });
  }

  // --- F10: documents made from a comment thread -------------------------

  /// Queues a draft (or, with [docId], a revision) from the thread as it is
  /// now. Comments that arrive later do not enter this work.
  Future<Result<String>> requestThreadDocument({
    required String cardId,
    required String instruction,
    String? docId,
    int? expectedLatest,
    List<String> relatedIds = const [],
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      final card = await FileSystemService.instance.readCardFile(
        userId,
        cardId,
      );
      if (card == null) throw StateError('record missing');
      final requestId = const Uuid().v4();
      await LocalTaskExecutor.instance.enqueueTask(
        userId: userId,
        taskType: threadDocumentTaskType,
        payload: {
          'card_id': cardId,
          'request_id': requestId,
          'instruction': instruction,
          'comment_ids': [for (final c in card.comments) c.id],
          if (relatedIds.isNotEmpty) 'related_ids': relatedIds,
          if (docId != null) 'doc_id': docId,
          if (expectedLatest != null) 'expected_latest': expectedLatest,
        },
        bizId: docId ?? requestId,
      );
      return requestId;
    });
  }

  Future<Result<List<ThreadDocument>>> listThreadDocuments(String cardId) {
    return runResult(
      () async =>
          ThreadDocumentService().listForCard(await _reportUserId(), cardId),
    );
  }

  Future<Result<ThreadDocument?>> loadThreadDocument(String id) {
    return runResult(
      () async => ThreadDocumentService().load(await _reportUserId(), id),
    );
  }

  /// Manual edit: saved as a new version by the user; refused when the
  /// document moved on since [expectedLatest].
  Future<Result<ThreadDocument>> editThreadDocument({
    required String id,
    required int expectedLatest,
    required String content,
  }) {
    return runResult(
      () async => ThreadDocumentService().addUserEdit(
        userId: await _reportUserId(),
        id: id,
        expectedLatest: expectedLatest,
        content: content,
        now: DateTime.now(),
      ),
    );
  }

  Future<Result<String>> exportThreadDocument({
    required String id,
    required int version,
    required ReportExportFormat format,
    bool draft = false,
  }) {
    return runResult(() async {
      final file = await ThreadDocumentService().export(
        userId: await _reportUserId(),
        id: id,
        version: version,
        format: format,
        draft: draft,
      );
      return file.path;
    });
  }

  /// Records that may help the document, found by search. Nothing is sent
  /// until the user ticks them in the confirmation.
  Future<Result<List<({String id, String title})>>> findRelatedRecords(
    String cardId,
    String query,
  ) {
    return runResult(() async {
      final hits = await searchCards(query, limit: 8);
      return hits.when(
        onOk: (cards) => [
          for (final c in cards)
            if (c.id != cardId)
              (id: c.id, title: (c.title ?? c.rawText ?? c.id).trim()),
        ],
        onError: (e, _) => throw e,
      );
    });
  }

  /// The record being deleted: keep its documents or delete them with it.
  Future<Result<void>> resolveThreadDocumentsOnDelete(
    String cardId, {
    required bool keep,
  }) {
    return runResult(() async {
      await ThreadDocumentService().resolveOrigin(
        await _reportUserId(),
        cardId,
        keep: keep,
      );
    });
  }

  Future<Result<List<({String asset, int bytes})>>> largePdfsAwaiting(
    String cardId,
  ) {
    return runResult(() async {
      final userId = await _reportUserId();
      final card = await FileSystemService.instance.readCardFile(
        userId,
        cardId,
      );
      if (card == null) return [];
      return CardPdfService().largeAwaitingConfirmation(userId, card);
    });
  }

  Future<Result<void>> confirmLargePdf(String asset) {
    return runResult(() async {
      await CardPdfService().confirmLarge(await _reportUserId(), asset);
    });
  }

  /// Document text with charts and record photos drawn in, for display.
  Future<Result<String>> renderThreadDocument(
    String markdown, {
    String? cardId,
  }) {
    return runResult(
      () async => ThreadDocumentService().render(
        await _reportUserId(),
        markdown,
        cardId: cardId,
      ),
    );
  }

  Future<Result<void>> deleteThreadDocument(String id) {
    return runResult(() async {
      await ThreadDocumentService().delete(await _reportUserId(), id);
    });
  }

  /// Proposed fixes (not yet stored) and the stored ones for a session.
  Future<Result<({List<TextFix> proposed, List<TextFix> stored})>>
      loadTranscriptFixes(String sessionId) {
    return runResult(() async {
      final userId = await _reportUserId();
      final service = TranscriptCorrectionService();
      return (
        proposed: await service.suggest(userId, sessionId),
        stored: await service.load(userId, sessionId),
      );
    });
  }

  /// Stores [fixes] for a session; an error when one no longer applies.
  Future<Result<void>> saveTranscriptFixes(
    String sessionId,
    List<TextFix> fixes,
  ) {
    return runResult(() async {
      await TranscriptCorrectionService().save(
        await _reportUserId(),
        sessionId,
        fixes,
      );
    });
  }

  Future<Result<List<String>>> loadGlossary() {
    return runResult(() async {
      return GlossaryService().load(await _reportUserId());
    });
  }

  /// Applies [change] to the term dictionary (see `glossary.dart`).
  Future<Result<List<String>>> updateGlossary(
    List<String> Function(List<String>) change,
  ) {
    return runResult(() async {
      return GlossaryService().update(await _reportUserId(), change);
    });
  }

  Future<Result<List<SavedView>>> loadSavedViews() {
    return runResult(() async {
      return SavedViewService().load(await _reportUserId());
    });
  }

  /// Applies [change] to the saved timeline views (see `saved_view.dart`).
  Future<Result<List<SavedView>>> updateSavedViews(
    List<SavedView> Function(List<SavedView>) change,
  ) {
    return runResult(() async {
      return SavedViewService().update(await _reportUserId(), change);
    });
  }

  Future<Result<List<Topic>>> loadTopics() {
    return runResult(() async {
      return TopicService().load(await _reportUserId());
    });
  }

  /// Applies [change] to the stored topics (see `topic.dart`) and saves.
  Future<Result<List<Topic>>> updateTopics(
    List<Topic> Function(List<Topic>) change,
  ) {
    return runResult(() async {
      return TopicService().update(await _reportUserId(), change);
    });
  }

  Future<Result<List<TodoItem>>> loadTodos({bool includeDeleted = false}) {
    return runResult(() async {
      // The Todo tab loads with the first frame, before the workspace is open.
      await _ensureInitialized();
      return (await _todoRepository.load(
        await _reportUserId(),
        includeDeleted: includeDeleted,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() =>
      _todoRepository.loadShortcutSettings();

  Future<Result<void>> saveTodoShortcutSettings(
    TodoShortcutSettings settings,
  ) =>
      _todoRepository.saveShortcutSettings(settings);

  Future<Result<ActiveAssistantSettings>> loadActiveAssistantSettings() =>
      _todoRepository.loadActiveAssistantSettings();

  Future<Result<void>> saveActiveAssistantSettings(
    ActiveAssistantSettings settings,
  ) =>
      _todoRepository.saveActiveAssistantSettings(settings);

  Future<Result<TodoItem>> addTodo({
    required String text,
    String? id,
    String? due,
    String? dueDate,
    String? dueTime,
    String timeZone = todoTimeZone,
    int alertMinutes = 20,
    TodoPriority priority = TodoPriority.normal,
    List<TodoSubtask> subtasks = const [],
    TodoRecurrence? recurrence,
    List<String> attachments = const [],
  }) {
    return runResult(() async {
      return (await _todoRepository.add(
        userId: await _reportUserId(),
        text: text,
        id: id,
        due: due,
        dueDate: dueDate,
        dueTime: dueTime,
        timeZone: timeZone,
        alertMinutes: alertMinutes,
        priority: priority,
        subtasks: subtasks,
        recurrence: recurrence,
        attachments: attachments,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<TodoItem>> addReportItemToTodo({
    required String sessionId,
    required ReportItem item,
  }) {
    return runResult(() async {
      return (await _todoRepository.addFromReport(
        userId: await _reportUserId(),
        sessionId: sessionId,
        item: item,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<void>> editTodo({
    required String id,
    required String text,
    required String due,
    String? dueDate,
    String? dueTime,
    String? timeZone,
    int? alertMinutes,
    TodoPriority? priority,
    List<TodoSubtask>? subtasks,
    TodoRecurrence? recurrence,
    bool clearRecurrence = false,
    List<String>? attachments,
  }) {
    return runResult(() async {
      (await _todoRepository.edit(
        userId: await _reportUserId(),
        id: id,
        text: text,
        due: due,
        dueDate: dueDate,
        dueTime: dueTime,
        timeZone: timeZone,
        alertMinutes: alertMinutes,
        priority: priority,
        subtasks: subtasks,
        recurrence: recurrence,
        clearRecurrence: clearRecurrence,
        attachments: attachments,
      ))
          .valueOrThrow;
    });
  }

  /// Copies picked photos into the workspace; returns their `fs://` references.
  Future<Result<void>> setTodoPlannedDay({
    required String id,
    required String? day,
  }) =>
      runResult(() async {
        (await _todoRepository.setPlannedDay(
          userId: await _reportUserId(),
          id: id,
          day: day,
        ))
            .valueOrThrow;
      });

  Future<Result<void>> separateTodoOccurrence(String id) => runResult(() async {
        (await _todoRepository.separateOccurrence(
          userId: await _reportUserId(),
          id: id,
        ))
            .valueOrThrow;
      });

  Future<Result<List<String>>> storeTodoPhotos(List<String> sourcePaths) =>
      runResult(
        () async => (await _todoRepository.storePhotos(
          userId: await _reportUserId(),
          sourcePaths: sourcePaths,
        ))
            .valueOrThrow,
      );

  Future<Result<String?>> todoAttachmentPath(String reference) => runResult(
        () async => (await _todoRepository.attachmentPath(
          userId: await _reportUserId(),
          reference: reference,
        ))
            .valueOrThrow,
      );

  Future<Result<void>> setTodoDone({required String id, required bool done}) {
    return runResult(() async {
      (await _todoRepository.setDone(
        userId: await _reportUserId(),
        id: id,
        done: done,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<void>> snoozeTodo(String id) {
    return runResult(() async {
      (await _todoRepository.snooze(
        userId: await _reportUserId(),
        id: id,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<String?>> todoDamagedLegacyFileName() async =>
      _todoRepository.damagedLegacyFileName(await _reportUserId());

  Future<Result<TodoAlarmStatus>> todoAlarmStatus() =>
      _todoRepository.alarmStatus();

  Future<Result<TodoAlarmStatus>> requestTodoAlarmPermissions() =>
      _todoRepository.requestAlarmPermissions();

  Future<Result<TodoAlarmStatus>> synchronizeTodoAlarms() async =>
      _todoRepository.synchronizeAlarms(await _reportUserId());

  Future<Result<void>> removeTodo(String id) {
    return runResult(() async {
      (await _todoRepository.remove(
        userId: await _reportUserId(),
        id: id,
      ))
          .valueOrThrow;
    });
  }

  /// What the user decided about the task list of record [cardId].
  Future<Result<CardTaskState?>> loadCardTaskState(String cardId) =>
      runResult(() => UserStorage.getCardTaskState(cardId));

  Future<Result<void>> saveCardTaskState(String cardId, CardTaskState? state) =>
      runResultVoid(() => UserStorage.setCardTaskState(cardId, state));

  Future<Result<void>> restoreTodo(String id) {
    return runResult(() async {
      (await _todoRepository.restore(
        userId: await _reportUserId(),
        id: id,
      ))
          .valueOrThrow;
    });
  }

  Future<Result<List<ReportRevision>>> loadSessionRevisions({
    required String sessionId,
    String? itemId,
  }) {
    return runResult(() async {
      final userId = await _reportUserId();
      return SessionReportService().loadRevisions(
        userId: userId,
        sessionId: sessionId,
        itemId: itemId,
      );
    });
  }

  Future<String> _reportUserId() async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) {
      throw StateError('user missing');
    }
    return userId;
  }

  Future<Result<List<CharacterModel>>> fetchCharacters() async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: fetchCharacters called');
      return await getCharacters();
    });
  }

  Future<Result<CharacterEditorData>> loadCharacterEditor(
    CharacterModel character,
  ) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _characterEditorRepository.load(
        userId: userId,
        character: character,
      );
    });
  }

  Future<Result<CharacterModel>> saveCharacterDraft(CharacterDraft draft) {
    return runResult(() async {
      await _ensureFullyInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _characterEditorRepository.save(userId: userId, draft: draft);
    });
  }

  Future<Result<CharacterEditorMedia>> importCharacterEditorImage(
    String sourcePath,
  ) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _characterEditorRepository.importImage(
        userId: userId,
        sourcePath: sourcePath,
      );
    });
  }

  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.loadThread(
        userId: userId,
        characterId: characterId,
        limit: limit,
        userAvatar: await getUserAvatar(),
      );
    });
  }

  Future<Result<PersonaAvatarSummary>> loadPersonaAvatarSummary() {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.loadAvatarSummary(userId);
    });
  }

  Future<Result<List<PersonaUnreadThread>>> fetchUnreadPersonaThreads() {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.loadUnreadThreads(userId);
    });
  }

  Future<Result<PersonaChatMessagePageModel>> fetchPersonaChatMessagePage(
    String characterId, {
    required int limit,
    int? beforeCursor,
  }) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.getMessagePage(
        characterId,
        userId: userId,
        limit: limit,
        beforeCursor: beforeCursor,
      );
    });
  }

  Future<Result<PersonaChatMessagePageModel>> fetchNewPersonaChatMessages(
    String characterId, {
    required int afterCursor,
  }) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.getMessagesAfter(
        characterId,
        userId: userId,
        afterCursor: afterCursor,
      );
    });
  }

  Future<Result<int>> sendPersonaChatMessage(
    String characterId,
    String content,
  ) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.sendMessage(
        userId: userId,
        characterId: characterId,
        content: content,
      );
    });
  }

  Future<Result<int>> markPersonaChatRead(String characterId) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      final count = await _personaChatRepository.markAllRead(
        characterId,
        userId: userId,
      );
      EventBusService.instance.emitEvent(
        PersonaChatUnreadChangedMessage(characterId: characterId),
      );
      return count;
    });
  }

  Future<Result<List<CharacterModel>>> fetchEnabledPersonaCharacters() {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      return _personaChatRepository.getEnabledCharacters(userId);
    });
  }

  Future<Result<PersonaChatThreadModel>> switchPersonaChatCharacter(
    String characterId, {
    int limit = 30,
  }) {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) throw StateError('No active user.');
      await _personaChatRepository.setPrimaryCharacter(userId, characterId);
      return _personaChatRepository.loadThread(
        userId: userId,
        characterId: characterId,
        limit: limit,
        userAvatar: await getUserAvatar(),
      );
    });
  }

  Future<CharacterModel> createCharacter({
    required String name,
    required List<String> tags,
    required String persona,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: createCharacter called: name=$name');

    try {
      return await createCharacterEndpoint(
        name: name,
        tags: tags,
        persona: persona,
      );
    } catch (e) {
      _logger.severe('Failed to create character: $e');
      rethrow;
    }
  }

  Future<CharacterModel> updateCharacter({
    required String characterId,
    String? name,
    List<String>? tags,
    String? persona,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: updateCharacter called: characterId=$characterId');

    try {
      return await updateCharacterEndpoint(
        characterId: characterId,
        name: name,
        tags: tags,
        persona: persona,
      );
    } catch (e) {
      _logger.severe('Failed to update character $characterId: $e');
      rethrow;
    }
  }

  Future<Result<bool>> deleteCharacter(String characterId) {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info(
        'LocalMode: deleteCharacter called: characterId=$characterId',
      );
      return await deleteCharacterEndpoint(characterId);
    });
  }

  Future<Result<bool>> setCharacterEnabled(
    String characterId,
    bool enabled,
  ) async {
    return runResult(() async {
      await _ensureFullyInitialized();
      _logger.info(
        'LocalMode: setCharacterEnabled called: characterId=$characterId, enabled=$enabled',
      );
      return await setCharacterEnabledEndpoint(characterId, enabled);
    });
  }

  Stream<ChatEvent> sendMessage(
    String message, {
    String? sessionId,
    String? turnId,
    String? agentName = 'memex_agent',
    String? scene = 'assistant',
    String? sceneId,
    List<Map<String, String>>? refs,
    List<XFile> images = const [],
    Map<String, String>? imageOriginalFilenames,
    List<Map<String, String>> files = const [],
    bool isQuickQuery = false,
    String runMode = 'auto',
  }) async* {
    await _ensureFullyInitialized();
    yield* ChatService.instance.sendMessage(
      message,
      sessionId: sessionId,
      turnId: turnId,
      agentName: agentName,
      scene: scene,
      sceneId: sceneId,
      refs: refs,
      images: images,
      imageOriginalFilenames: imageOriginalFilenames,
      files: files,
      isQuickQuery: isQuickQuery,
      runMode: runMode,
    );
  }

  /// Whether the session has an in-memory run or a persisted chat turn waiting
  /// to resume after app restart.
  Future<bool> hasActiveChatRun(String? sessionId) =>
      ChatService.instance.hasActiveRun(sessionId);

  /// Re-attaches to an in-flight chat run: replays missed events, then
  /// continues live.
  Stream<ChatEvent> attachToChatRun(String sessionId) =>
      ChatService.instance.attachToActiveRun(sessionId);

  /// Stops late personas from joining the running discussion of [sessionId].
  void stopDiscussion(String sessionId) =>
      ChatService.instance.stopDiscussion(sessionId);

  Future<Result<String>> refreshSuperAgentChatState(String sessionId) {
    return runResult(() async {
      await _ensureInitialized();
      return ChatService.instance.refreshAgentStateForSession(sessionId);
    });
  }

  Future<bool> reportDailyHealthSummary(
    Map<String, Map<String, dynamic>> dailySummary,
  ) async {
    await _ensureInitialized();
    _logger.info(
      'LocalMode: reportDailyHealthSummary called: ${dailySummary.length} days',
    );

    try {
      // We will create health_endpoint.dart to handle this
      return await health_endpoint.reportDailyHealthSummaryEndpoint(
        dailySummary,
      );
    } catch (e) {
      _logger.severe('Failed to report daily health summary: $e');
      return false;
    }
  }

  Future<Result<Map<String, dynamic>>> getMemory() async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        throw Exception('User ID not found');
      }

      final systemPath = fileSystemService.getSystemPath(userId);
      final memoryPath = path.join(systemPath, 'memory', 'memory.json');
      final file = File(memoryPath);

      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isEmpty) {
          return {'archived_memory': '', 'recent_buffer': []};
        }
        return jsonDecode(content) as Map<String, dynamic>;
      }
      return {'archived_memory': '', 'recent_buffer': []};
    });
  }

  Future<UserMemoryStore> _userMemoryStore() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) throw Exception('User ID not found');
    return UserMemoryStore(userId: userId, fileSystem: fileSystemService);
  }

  Future<Result<void>> addMemory(String text) =>
      runResult(() async => (await _userMemoryStore()).add(text));

  Future<Result<void>> correctMemory(UserMemoryEntry entry, String text) =>
      runResult(() async => (await _userMemoryStore()).correct(entry, text));

  Future<Result<ForgottenMemory>> forgetMemory(UserMemoryEntry entry) =>
      runResult(() async => (await _userMemoryStore()).forget(entry));

  Future<Result<void>> restoreMemory(ForgottenMemory forgotten) =>
      runResult(() async => (await _userMemoryStore()).restore(forgotten));

  Future<Result<void>> resolveMemoryUpdate({required bool keepNew}) =>
      runResult(
        () async => (await _userMemoryStore()).resolveUpdate(keepNew: keepNew),
      );

  Future<Result<List<Map<String, dynamic>>>> getRecentPkmFiles({
    int limit = 10,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: getRecentPkmFiles called: limit=$limit');
      final userId = await UserStorage.getUserId();
      if (userId == null) return <Map<String, dynamic>>[];
      return await fileSystemService.getRecentPkmFiles(userId, limit: limit);
    });
  }

  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return <Map<String, dynamic>>[];
      return await fileSystemService.getPinnedPkmFiles(userId);
    });
  }

  Future<Result<List<String>>> setPkmFilePinned(
    String relativePath, {
    required bool pinned,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return <String>[];
      return await fileSystemService.setPkmFilePinned(
        userId,
        relativePath,
        pinned: pinned,
      );
    });
  }

  Future<Result<Map<String, int>>> countPkmItems(List<String> paths) async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return <String, int>{};
      return await fileSystemService.countPkmItems(userId, paths);
    });
  }

  Future<Result<Map<String, dynamic>>> listPkmDirectory({String? path}) async {
    return runResult(() async {
      await _ensureInitialized();
      _logger.info('LocalMode: listPkmDirectory called: path=$path');
      return await pkm_endpoint.listPkmDirectory(path: path);
    });
  }

  Future<Result<List<Map<String, dynamic>>>> searchPkmFiles(
    String query, {
    PkmScanCancellationToken? cancelToken,
  }) async {
    return runResult(() async {
      if (cancelToken?.isCancelled ?? false) return <Map<String, dynamic>>[];
      await _ensureInitialized();
      if (cancelToken?.isCancelled ?? false) return <Map<String, dynamic>>[];
      final userId = await UserStorage.getUserId();
      if (userId == null || (cancelToken?.isCancelled ?? false)) {
        return <Map<String, dynamic>>[];
      }
      return await SearchService.instance.searchPkmFiles(
        userId,
        query,
        cancelToken: cancelToken,
      );
    });
  }

  /// Search timeline cards using FTS5 full-text search.
  ///
  /// Returns hydrated [TimelineCardModel] list, same format as [fetchTimelineCards].
  Future<Result<List<TimelineCardModel>>> searchCards(
    String query, {
    int limit = 50,
  }) async {
    return runResult(() async {
      await _ensureInitialized();
      final userId = await UserStorage.getUserId();
      if (userId == null) return <TimelineCardModel>[];

      final ftsResults = await SearchService.instance.searchCards(
        query,
        limit: limit,
      );

      return await hydrateCards(
        userId,
        ftsResults.map((r) => r['fact_id'] as String),
        onError: (factId, error) {
          _logger.warning('Failed to hydrate search result $factId: $error');
        },
      );
    });
  }

  /// Rebuild the PKM FTS index (e.g. after import or manual trigger).
  Future<void> rebuildPkmFtsIndex() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return;
    await SearchService.instance.rebuildPkmFtsIndex(userId);
  }

  Future<Result<FileImportResult>> importFilesToUserSettingsImported(
    List<String> sourcePaths, {
    void Function(String status)? onProgress,
  }) {
    return runResult(() async {
      await _ensureInitialized();
      return FileImportService.instance.importToUserSettingsImported(
        sourcePaths,
        onProgress: onProgress,
      );
    });
  }

  /// Rebuild all FTS indexes (card + PKM). Intended for debugging / manual trigger.
  Future<void> rebuildAllFtsIndexes() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return;
    await SearchService.instance.rebuildAll(userId);
  }

  Future<Map<String, dynamic>> readPkmFile(String filePath) async {
    await _ensureInitialized();
    _logger.info('LocalMode: readPkmFile called: path=$filePath');

    try {
      return await pkm_endpoint.readPkmFileEndpoint(filePath);
    } catch (e) {
      _logger.severe('Failed to read PKM file: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getAggregatedStatistics({
    DateTime? startDate,
    DateTime? endDate,
    String? scene,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: getAggregatedStatistics called');

    try {
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        _logger.warning(
          'getAggregatedStatistics called without logged in user, returning empty',
        );
        return {};
      }

      return await LLMCallRecordService.instance.getAggregatedStatistics(
        userId: userId,
        startDate: startDate,
        endDate: endDate,
        scene: scene,
      );
    } catch (e) {
      _logger.severe('Failed to get aggregated statistics: $e');
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> getAgentUsages({
    DateTime? startDate,
    DateTime? endDate,
    String? scene,
  }) async {
    await _ensureInitialized();
    _logger.info('LocalMode: getAgentUsages called');

    try {
      final userId = await UserStorage.getUserId();
      if (userId == null) {
        return [];
      }

      return await LLMCallRecordService.instance.getAllRecords(
        userId: userId,
        startDate: startDate,
        endDate: endDate,
        scene: scene,
      );
    } catch (e) {
      _logger.severe('Failed to get agent usages: $e');
      return [];
    }
  }

  Future<List<LLMConfig>> getLLMConfigs() => UserStorage.getLLMConfigs();

  Future<String?> getUserAvatar() async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return null;

    final meta = await fileSystemService.readProfileMeta(userId);
    var avatar = meta['avatar'] as String?;
    if (avatar == null || avatar.isEmpty) {
      final legacyAvatar = await UserStorage.getUserAvatar();
      if (legacyAvatar != null && legacyAvatar.isNotEmpty) {
        meta['avatar'] = legacyAvatar;
        await fileSystemService.writeProfileMeta(userId, meta);
        avatar = legacyAvatar;
      }
    }
    if (avatar == null || avatar.isEmpty) {
      return null;
    }

    return AvatarMediaService.resolveAvatarPath(
      avatar,
      fileSystemService: fileSystemService,
    );
  }

  Future<void> updateUserAvatar(String avatar) async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) {
      throw Exception('User not logged in');
    }

    final meta = await fileSystemService.readProfileMeta(userId);
    meta['avatar'] = avatar;
    await fileSystemService.writeProfileMeta(userId, meta);
    AvatarMediaService.precacheDiceBearAvatar(avatar);
    EventBusService.instance.emitEvent(
      ProfileUpdatedMessage(userId: userId, avatar: avatar),
    );
  }

  Future<void> saveLLMConfigs(List<LLMConfig> configs) async {
    await UserStorage.saveLLMConfigs(configs);
    _emitLLMConfigChanged(configs, reason: 'saved');
  }

  Future<void> resetLLMConfigs() async {
    await UserStorage.resetLLMConfigs();
    final configs = await UserStorage.getLLMConfigs();
    _emitLLMConfigChanged(configs, reason: 'reset');
  }

  Future<String> getDefaultLLMConfigKey() =>
      UserStorage.getDefaultLLMConfigKey();

  Future<void> setDefaultLLMConfigKey(String configKey) async {
    await UserStorage.setDefaultLLMConfigKey(configKey);
    final configs = await UserStorage.getLLMConfigs();
    _emitLLMConfigChanged(configs, reason: 'default_changed');
  }

  Future<bool> isFallbackEnabled() => UserStorage.isFallbackEnabled();
  Future<void> setFallbackEnabled(bool enabled) =>
      UserStorage.setFallbackEnabled(enabled);
  Future<List<String>> getFallbackOrder() => UserStorage.getFallbackOrder();
  Future<void> setFallbackOrder(List<String> order) =>
      UserStorage.setFallbackOrder(order);

  void _emitLLMConfigChanged(
    List<LLMConfig> configs, {
    required String reason,
  }) {
    EventBusService.instance.emitEvent(
      LLMConfigChangedMessage(
        hasValidConfig: configs.any((c) => c.isValid),
        reason: reason,
      ),
    );
  }

  Future<AgentConfig> getAgentConfig(String agentId) =>
      UserStorage.getAgentConfig(agentId);

  Future<void> saveAgentConfig(String agentId, AgentConfig config) =>
      UserStorage.saveAgentConfig(agentId, config);

  Future<void> saveOpenAiAuth(Map<String, dynamic> authData) async {
    // local_todo: to be implemented
    // Usually local mode doesn't need to sync to backend, but we can implement it as a no-op
    // or log it here.
    return;
  }

  Future<void> resetAllAgentConfigs() => UserStorage.resetAllAgentConfigs();

  Future<List<Task>> getTasks({int limit = 10, int offset = 0}) =>
      LocalTaskExecutor.instance.getTasks(limit: limit, offset: offset);

  Future<TaskActivitySnapshot> getTaskActivitySnapshot() async {
    await _ensureInitialized();
    return LocalTaskExecutor.instance.getTaskActivitySnapshot();
  }

  // ---------------------------------------------------------------------------
  // Card-detail notification helpers
  // ---------------------------------------------------------------------------

  /// Resolve the [CardData] for a notification's subject card.
  /// Returns `null` if the card no longer exists or the user is not logged in.
  Future<CardData?> resolveCardForNotification(String factId) async {
    await _ensureInitialized();
    final userId = await UserStorage.getUserId();
    if (userId == null) return null;
    return FileSystemService.instance.readCardFile(userId, factId);
  }

  /// Dismiss a user notification by its primary key.
  Future<void> dismissNotification(String id) async {
    await _ensureInitialized();
    await UserNotificationService.instance.dismiss(id);
  }

  /// Register a card detail page as viewing [factId] (foreground suppression).
  void registerCardDetailForeground(String factId) {
    CardDetailNotifier.instance.registerForeground(factId);
  }

  /// Unregister a card detail page for [factId].
  void unregisterCardDetailForeground(String factId) {
    CardDetailNotifier.instance.unregisterForeground(factId);
  }

  /// Dismiss any pending card-detail notification after the user has viewed
  /// the card's latest content.
  Future<void> dismissCardDetailOnViewed(String factId) async {
    final userId = await UserStorage.getUserId();
    if (userId == null) return;
    await CardDetailNotifier.instance.dismissOnViewed(userId, factId);
  }

  // ---------------------------------------------------------------------------
  // Lumen pairing
  // ---------------------------------------------------------------------------

  Future<Result<LumenPairingStatus>> getLumenPairingStatus() =>
      runResult(_lumenPairingService.loadStatus);

  Future<Result<LumenPairingStatus>> pairWithLumen(String rawUri) =>
      runResult(() => _lumenPairingService.pairFromUri(rawUri));

  Future<Result<LumenUnlinkResult>> unlinkLumen() =>
      runResult(_lumenPairingService.unlink);

  // ---------------------------------------------------------------------------
  // Lumen notes & comments (sync v1.1 read-only notes + owner replies)
  // ---------------------------------------------------------------------------

  Future<Result<List<SyncNote>>> fetchLumenNotes() => runResult(() async {
        await _ensureInitialized();
        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) return const <SyncNote>[];
        return LumenSyncBootstrap.instance.listNotes(userId);
      });

  Future<Result<int>> countLumenNotes() => runResult(() async {
        await _ensureInitialized();
        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) return 0;
        return LumenSyncBootstrap.instance.countNotes(userId);
      });

  /// Exchanges pending changes with Lumen; does nothing when unpaired. A failed
  /// exchange is an error even though [TodoSyncService.syncNow] does not throw.
  Future<Result<void>> syncLumenNow() => runResultVoid(() async {
        await _ensureInitialized();
        final status = await LumenSyncBootstrap.instance.syncService.syncNow(
          reason: 'lumen_notes_refresh',
        );
        switch (status.state) {
          case TodoSyncBadgeState.error:
          case TodoSyncBadgeState.offline:
          case TodoSyncBadgeState.revoked:
            throw StateError('Lumen sync failed: ${status.state.name}');
          default:
        }
      });

  Future<Result<List<SyncNoteComment>>> fetchLumenNoteComments(String noteId) =>
      runResult(() async {
        await _ensureInitialized();
        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) {
          return const <SyncNoteComment>[];
        }
        return LumenSyncBootstrap.instance.listCommentsForNote(userId, noteId);
      });

  Future<Result<SyncNoteComment>> replyToLumenNote({
    required String noteId,
    required String content,
    String? replyToId,
  }) =>
      runResult(() async {
        await _ensureInitialized();
        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) {
          throw StateError('No active user');
        }
        return LumenSyncBootstrap.instance.replyToNote(
          userId: userId,
          noteId: noteId,
          content: content,
          replyToId: replyToId,
        );
      });

  Future<Result<void>> deleteLumenNoteComment({
    required String noteId,
    required String commentId,
  }) =>
      runResultVoid(() async {
        await _ensureInitialized();
        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) {
          throw StateError('No active user');
        }
        await LumenSyncBootstrap.instance.deleteNoteComment(
          userId: userId,
          noteId: noteId,
          commentId: commentId,
        );
      });

  // ---------------------------------------------------------------------------
  // Media library
  // ---------------------------------------------------------------------------

  late final MediaLibraryService _mediaLibraryService = MediaLibraryService();

  Future<Result<List<MediaLibraryItem>>> fetchMediaLibrary() =>
      runResult(() async {
        await _ensureInitialized();
        return _mediaLibraryService.listAll();
      });

  // ---------------------------------------------------------------------------
  // Journal map
  // ---------------------------------------------------------------------------

  late final JournalMapService _journalMapService = JournalMapService();

  Future<Result<List<JournalMapEntry>>> fetchJournalMapEntries() =>
      runResult(() async {
        await _ensureInitialized();
        return _journalMapService.listAll();
      });

  // ---------------------------------------------------------------------------
  // Persona weekly effectiveness & reminder reliability metrics
  // ---------------------------------------------------------------------------

  Future<Result<PersonaWeeklyMetricsReport>> getPersonaWeeklyMetricsReport({
    DateTime? now,
    int windowDays = 7,
  }) =>
      runResult(
        () => PersonaMetricsService.instance.buildWeeklyReport(
          now: now,
          windowDays: windowDays,
        ),
      );

  Future<Result<void>> recordPersonaContextRelevanceSample({
    required String messageRefId,
    required PersonaMessageKind messageKind,
    required PersonaContextTargetKind targetKind,
    required bool rightTarget,
    required bool clearWhyNow,
  }) =>
      runResult(
        () => PersonaMetricsService.instance.recordContextRelevanceSample(
          messageRefId: messageRefId,
          messageKind: messageKind,
          targetKind: targetKind,
          rightTarget: rightTarget,
          clearWhyNow: clearWhyNow,
        ),
      );

  Future<Result<Set<String>>> loadRatedPersonaMessageRefHashes({
    String? userId,
  }) =>
      runResult(
        () => PersonaMetricsService.instance.loadRatedMessageRefHashes(
          userId: userId,
        ),
      );
}
