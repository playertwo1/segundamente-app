import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:memex/agent/memory/memory_management.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/conversation_turn_sync_handler.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_mailbox_client.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/memory_entry_sync_handler.dart';
import 'package:memex/data/services/note_comment_sync_handler.dart';
import 'package:memex/data/services/note_sync_handler.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/data/services/preference_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// All v1.1 entity types wired into the production sync engine (§9.1).
const Set<String> lumenV11EnabledEntityTypes = {
  'task',
  'preference',
  'persona',
  'note',
  'note_comment',
  'conversation_turn',
  'memory_entry',
};

/// Wired sync v1.1 runtime holding the shared router, all 6 entity handlers,
/// and the backing [TodoSyncService].
class LumenSyncBundle {
  static final Logger _logger = getLogger('LumenSyncBundle');

  final TodoSyncService syncService;
  final SyncEntityRouter entityRouter;
  final PreferenceSyncHandler preferenceHandler;
  final PersonaSyncHandler personaHandler;
  final NoteSyncHandler noteHandler;
  final NoteCommentSyncHandler noteCommentHandler;
  final ConversationTurnSyncHandler conversationTurnHandler;
  final MemoryEntrySyncHandler memoryEntryHandler;
  final LumenPairingService pairingService;
  final SyncV11StateStore v11StateStore;
  final FileSystemService? fileService;

  LumenSyncBundle({
    required this.syncService,
    required this.entityRouter,
    required this.preferenceHandler,
    required this.personaHandler,
    required this.noteHandler,
    required this.noteCommentHandler,
    required this.conversationTurnHandler,
    required this.memoryEntryHandler,
    required this.pairingService,
    required this.v11StateStore,
    this.fileService,
  });

  static String _roomDigest(String room) =>
      sha256.convert(utf8.encode(room)).toString();

  Future<LumenPairingStatus?> _safeLoadPairing() async {
    try {
      return await pairingService.loadStatus();
    } catch (_) {
      return null;
    }
  }

  void _triggerAutoSync(String userId, String reason) {
    if (!syncService.autoSyncEnabled) return;
    unawaited(
      syncService
          .syncNow(userId: userId, reason: reason, files: fileService)
          .then((_) {}, onError: (_) {}),
    );
  }

  /// Enqueues a local `todo.shortcuts` change when paired and triggers sync.
  /// Never throws so local persistence cannot be blocked by sync errors.
  Future<void> handleLocalTodoShortcutsChanged(
    String userId,
    TodoShortcutSettings settings,
  ) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      final env = await preferenceHandler.enqueueTodoShortcutsChange(
        userId: userId,
        deviceId: status!.deviceId,
        roomDigest: _roomDigest(pairing.room),
        settings: settings,
      );
      if (env != null) {
        _triggerAutoSync(userId, 'local_preference_mutation');
      }
    } catch (e) {
      _logger.warning('Skipping shortcut sync enqueue (${e.runtimeType})');
    }
  }

  /// Enqueues a local `comment.settings` change when paired and triggers sync.
  /// Never throws so local persistence cannot be blocked by sync errors.
  Future<void> handleLocalCommentSettingsChanged(
    String userId,
    CommentSettings settings,
  ) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      final env = await preferenceHandler.enqueueCommentSettingsChange(
        userId: userId,
        deviceId: status!.deviceId,
        roomDigest: _roomDigest(pairing.room),
        settings: settings,
      );
      if (env != null) {
        _triggerAutoSync(userId, 'local_preference_mutation');
      }
    } catch (e) {
      _logger.warning('Skipping comment settings enqueue (${e.runtimeType})');
    }
  }

  /// Enqueues a local persona create/edit/enable/primary change when paired.
  /// Never throws so local persistence cannot be blocked by sync errors.
  Future<void> handleLocalCharacterChanged(
    String userId,
    CharacterModel character,
  ) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      await personaHandler.enqueuePersonaUpsert(
        userId: userId,
        deviceId: status!.deviceId,
        roomDigest: _roomDigest(pairing.room),
        character: character,
      );
      _triggerAutoSync(userId, 'local_persona_mutation');
    } catch (e) {
      _logger.warning('Skipping persona upsert enqueue (${e.runtimeType})');
    }
  }

  /// Enqueues a local persona deletion tombstone when paired.
  /// Never throws so local deletion cannot be blocked by sync errors.
  Future<void> handleLocalCharacterDeleted(
    String userId,
    String characterId,
  ) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      await personaHandler.enqueuePersonaDelete(
        userId: userId,
        deviceId: status!.deviceId,
        roomDigest: _roomDigest(pairing.room),
        characterId: characterId,
      );
      _triggerAutoSync(userId, 'local_persona_mutation');
    } catch (e) {
      _logger.warning('Skipping persona delete enqueue (${e.runtimeType})');
    }
  }

  /// Enqueues a local `conversation_turn` when paired and triggers sync.
  /// Never throws so local persistence cannot be blocked by sync errors.
  Future<void> handleLocalConversationTurn({
    required String userId,
    required String characterId,
    required String sender,
    String messageType = 'chat',
    required String content,
    String? id,
    String? createdAtIso,
  }) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      final env = await conversationTurnHandler.enqueueLocalTurn(
        userId: userId,
        deviceId: status!.deviceId,
        characterId: characterId,
        sender: sender,
        messageType: messageType,
        content: content,
        id: id,
        createdAtIso: createdAtIso,
      );
      if (env != null) {
        _triggerAutoSync(userId, 'local_conversation_turn');
      }
    } catch (e) {
      _logger.warning(
        'Skipping conversation turn sync enqueue (${e.runtimeType})',
      );
    }
  }

  /// Enqueues a local `memory_entry` upsert when paired and triggers sync.
  /// Never throws so local persistence cannot be blocked by sync errors.
  Future<void> handleLocalMemoryEntry({
    required String userId,
    String? characterId,
    required String label,
    required String content,
    double salience = 1.0,
    String? createdAtIso,
    String? updatedAtIso,
  }) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      final env = await memoryEntryHandler.enqueueMemoryEntry(
        userId: userId,
        deviceId: status!.deviceId,
        characterId: characterId,
        label: label,
        content: content,
        salience: salience,
        createdAtIso: createdAtIso,
        updatedAtIso: updatedAtIso,
      );
      if (env != null) {
        _triggerAutoSync(userId, 'local_memory_entry');
      }
    } catch (e) {
      _logger.warning('Skipping memory entry sync enqueue (${e.runtimeType})');
    }
  }

  /// Enqueues a local `memory_entry` delete tombstone when paired and triggers
  /// sync. Never throws so local deletion cannot be blocked by sync errors.
  Future<void> handleLocalMemoryDelete({
    required String userId,
    String? characterId,
    required String label,
    String? deletedAtIso,
  }) async {
    try {
      final status = await _safeLoadPairing();
      final pairing = status?.pairing;
      if (pairing == null) return;
      final env = await memoryEntryHandler.enqueueMemoryDelete(
        userId: userId,
        deviceId: status!.deviceId,
        characterId: characterId,
        label: label,
        deletedAtIso: deletedAtIso,
      );
      if (env != null) {
        _triggerAutoSync(userId, 'local_memory_delete');
      }
    } catch (e) {
      _logger.warning('Skipping memory delete sync enqueue (${e.runtimeType})');
    }
  }

  /// Lists all locally stored Lumen notes (sorted by `start` descending).
  Future<List<SyncNote>> listNotes(String userId) =>
      noteHandler.listNotes(userId);

  /// Counts locally stored non-deleted Lumen notes without decoding payloads.
  Future<int> countNotes(String userId) => noteHandler.countNotes(userId);

  /// Lists all live comments for [noteId] (sorted chronologically).
  Future<List<SyncNoteComment>> listCommentsForNote(
    String userId,
    String noteId,
  ) =>
      noteCommentHandler.listCommentsForNote(userId, noteId);

  /// Persists an owner reply (`author_kind: "user"`), enqueues its envelope in
  /// the v1.1 outbox, and triggers `syncNow` without awaiting when paired.
  Future<SyncNoteComment> replyToNote({
    required String userId,
    required String noteId,
    required String content,
    String? characterName,
    String? replyToId,
  }) async {
    final status = await _safeLoadPairing();
    final deviceId = status?.deviceId.isNotEmpty == true
        ? status!.deviceId
        : await syncService
            .loadStatus(userId: userId, files: fileService)
            .then((s) => s.deviceId);
    final resolvedName = characterName ?? _defaultAuthorName();
    final envelope = await noteCommentHandler.createUserReply(
      userId: userId,
      deviceId: deviceId,
      noteId: noteId,
      content: content,
      characterName: resolvedName,
      replyToId: replyToId,
    );
    if (status?.isPaired == true) {
      _triggerAutoSync(userId, 'local_note_comment_reply');
    }
    return SyncNoteComment.fromPayload(envelope.payload);
  }

  /// Deletes a note comment locally, enqueues its tombstone in the v1.1 outbox,
  /// and triggers `syncNow` without awaiting when paired.
  Future<void> deleteNoteComment({
    required String userId,
    required String noteId,
    required String commentId,
  }) async {
    final status = await _safeLoadPairing();
    final deviceId = status?.deviceId.isNotEmpty == true
        ? status!.deviceId
        : await syncService
            .loadStatus(userId: userId, files: fileService)
            .then((s) => s.deviceId);
    await noteCommentHandler.deleteComment(
      userId: userId,
      deviceId: deviceId,
      noteId: noteId,
      commentId: commentId,
    );
    if (status?.isPaired == true) {
      _triggerAutoSync(userId, 'local_note_comment_delete');
    }
  }

  /// Unlinks Lumen pairing (best-effort revoke) and clears room-scoped sync
  /// state after a successful backup restore without deleting data or
  /// tombstones (§9.3).
  Future<void> resetAfterRestore(String userId) async {
    try {
      await pairingService.unlink();
    } catch (e) {
      _logger.warning('Lumen unlink after restore failed (${e.runtimeType})');
    }
    try {
      await syncService.clearPairingState(userId: userId, files: fileService);
      await preferenceHandler.clearPairingState(userId);
      await personaHandler.clearPairingState(userId);
    } catch (e) {
      _logger.warning(
        'Clearing v1.1 pairing state after restore failed (${e.runtimeType})',
      );
    }
  }

  static String _defaultAuthorName() {
    try {
      return UserStorage.l10n.localeName.startsWith('pt') ? 'Você' : 'You';
    } catch (_) {
      return 'Você';
    }
  }
}

/// Default `app_version` lookup using [PackageInfo].
Future<String> resolveLumenAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    final version = info.version.trim();
    if (version.isNotEmpty) return version;
  } catch (_) {
    // Tests and headless environments may not register PackageInfo.
  }
  return 'unknown';
}

/// Single production factory assembling the v1.1 [SyncEntityRouter], all 6
/// entity handlers, and [TodoSyncService] (§9.1–§9.7).
LumenSyncBundle createLumenSyncBundle({
  LumenPairingService? pairingService,
  LumenMailboxClient? mailboxClient,
  FileSystemService? fileService,
  TodoService? todoService,
  DateTime Function()? now,
  String Function()? uuidGenerator,
  Future<String?> Function()? userIdResolver,
  SyncV11StateStore v11StateStore = const SyncV11StateStore(),
  PreferenceSyncStateStore preferenceStateStore =
      const PreferenceSyncStateStore(),
  PersonaSyncStateStore personaStateStore = const PersonaSyncStateStore(),
  NoteSyncStateStore noteStateStore = const NoteSyncStateStore(),
  NoteCommentSyncStateStore noteCommentStateStore =
      const NoteCommentSyncStateStore(),
  FutureOr<void> Function(SyncedConversationTurn turn)?
      onConversationTurnReceived,
  Future<TodoShortcutSettings> Function()? loadTodoShortcuts,
  Future<void> Function(TodoShortcutSettings settings)? saveTodoShortcuts,
  Future<CommentSettings> Function(String userId)? loadCommentSettings,
  Future<void> Function(String userId, CommentSettings settings)?
      saveCommentSettings,
  Future<List<CharacterModel>> Function(String userId)? loadAllCharacters,
  Future<CharacterModel?> Function(String userId, String characterId)?
      loadCharacter,
  Future<bool> Function(String userId, String characterId, bool enabled)?
      setCharacterEnabled,
  Future<String> Function(String userId)? resolveTodoDir,
  String appName = 'segundamente',
  String appVersion = 'unknown',
  Future<String> Function()? appVersionResolver,
  bool autoSyncEnabled = true,
  bool wireCharacterServiceHooks = false,
  bool wireConversationAndMemoryHooks = false,
  Future<void> Function(String userId, String deviceId, String roomDigest)?
      beforePersonaInitialSyncForTesting,
}) {
  final resolvedPairingService = pairingService ?? LumenPairingService();
  final resolvedTodoDir = resolveTodoDir ??
      ((userId) async {
        final fs = fileService ?? FileSystemService.instance;
        return fs.getTodoPath(userId);
      });

  final preferenceHandler = PreferenceSyncHandler(
    loadTodoShortcuts: loadTodoShortcuts,
    saveTodoShortcuts: saveTodoShortcuts,
    loadCommentSettings: loadCommentSettings,
    saveCommentSettings: saveCommentSettings,
    resolveTodoDir: resolvedTodoDir,
    v11StateStore: v11StateStore,
    stateStore: preferenceStateStore,
    now: now,
    uuidGenerator: uuidGenerator,
  );

  final personaHandler = PersonaSyncHandler(
    loadAllCharacters: loadAllCharacters,
    loadCharacter: loadCharacter,
    setCharacterEnabled: setCharacterEnabled,
    resolveTodoDir: resolvedTodoDir,
    v11StateStore: v11StateStore,
    stateStore: personaStateStore,
    now: now,
    uuidGenerator: uuidGenerator,
  );

  late final NoteCommentSyncHandler noteCommentHandler;
  late final TodoSyncService syncService;

  final noteHandler = NoteSyncHandler(
    fileService: fileService,
    stateStore: noteStateStore,
    onNoteStoredWithUser: (userId, noteId) async {
      final nowMs = (now ?? DateTime.now)().toUtc().millisecondsSinceEpoch;
      await noteCommentHandler.flushOrphansForNote(
        userId,
        noteId,
        nowMs: nowMs,
      );
    },
    onNoteDeletedWithUser: (userId, noteId) async {
      await noteCommentHandler.deleteAllForNote(userId, noteId);
    },
  );

  noteCommentHandler = NoteCommentSyncHandler(
    fileService: fileService,
    noteSyncHandler: noteHandler,
    stateStore: noteCommentStateStore,
    onEnqueueEnvelopeWithUser: (userId, envelope) async {
      await syncService.enqueueV11Envelope(
        userId: userId,
        envelope: envelope,
        files: fileService,
      );
    },
  );

  final resolveUserId = userIdResolver ?? UserStorage.getUserId;

  Future<void> enqueueForCurrentUser(SyncEnvelope envelope) async {
    final userId = await resolveUserId();
    if (userId == null || userId.isEmpty) return;
    await syncService.enqueueV11Envelope(
      userId: userId,
      envelope: envelope,
      files: fileService,
    );
  }

  final conversationTurnHandler = ConversationTurnSyncHandler(
    fileService: fileService,
    onEnqueueEnvelope: enqueueForCurrentUser,
    onTurnReceived: onConversationTurnReceived,
  );

  final memoryEntryHandler = MemoryEntrySyncHandler(
    fileService: fileService,
    onEnqueueEnvelope: enqueueForCurrentUser,
  );

  final entityRouter = SyncEntityRouter(
    enabledEntityTypes: lumenV11EnabledEntityTypes,
    chunksSupported: true,
    appName: appName,
    appVersion: appVersion,
    handlers: [
      preferenceHandler,
      personaHandler,
      noteHandler,
      noteCommentHandler,
      conversationTurnHandler,
      memoryEntryHandler,
    ],
  );

  syncService = TodoSyncService(
    pairingService: resolvedPairingService,
    mailboxClient: mailboxClient,
    fileService: fileService,
    todoService: todoService,
    now: now,
    uuidGenerator: uuidGenerator,
    userIdResolver: userIdResolver,
    entityRouter: entityRouter,
    v11StateStore: v11StateStore,
    announcePeerInfo: true,
    autoSyncEnabled: autoSyncEnabled,
    appVersionResolver: appVersionResolver,
    onNewRoom: (userId, roomDigest) async {
      await preferenceHandler.resetForNewRoom(
        userId: userId,
        roomDigest: roomDigest,
      );
      await personaHandler.resetForNewRoom(
        userId: userId,
        roomDigest: roomDigest,
      );
      await noteHandler.resetForNewRoom(userId: userId, roomDigest: roomDigest);
    },
    onInitialV11Sync: (userId, deviceId, roomDigest) async {
      await preferenceHandler.queueInitialSync(
        userId: userId,
        deviceId: deviceId,
        roomDigest: roomDigest,
        entityRouter: entityRouter,
        markInitialSyncDone: false,
      );
      if (beforePersonaInitialSyncForTesting != null) {
        await beforePersonaInitialSyncForTesting(userId, deviceId, roomDigest);
      }
      await personaHandler.queueInitialSync(
        userId: userId,
        deviceId: deviceId,
        roomDigest: roomDigest,
        entityRouter: entityRouter,
        markInitialSyncDone: false,
      );
      // Repeated here because the app may have died before `onNewRoom` ran.
      await noteHandler.resetForNewRoom(userId: userId, roomDigest: roomDigest);
      await noteCommentHandler.queueInitialSync(
        userId: userId,
        deviceId: deviceId,
      );
    },
  );

  final bundle = LumenSyncBundle(
    syncService: syncService,
    entityRouter: entityRouter,
    preferenceHandler: preferenceHandler,
    personaHandler: personaHandler,
    noteHandler: noteHandler,
    noteCommentHandler: noteCommentHandler,
    conversationTurnHandler: conversationTurnHandler,
    memoryEntryHandler: memoryEntryHandler,
    pairingService: resolvedPairingService,
    v11StateStore: v11StateStore,
    fileService: fileService,
  );

  if (wireCharacterServiceHooks) {
    CharacterService.instance.onCharacterChanged =
        bundle.handleLocalCharacterChanged;
    CharacterService.instance.onCharacterDeleted =
        bundle.handleLocalCharacterDeleted;
    CharacterService.instance.loadTombstonedIds =
        bundle.personaHandler.loadTombstonedIds;
  }

  if (wireConversationAndMemoryHooks) {
    PersonaChatService.instance.onConversationTurnSaved =
        bundle.handleLocalConversationTurn;
    MemoryManagement.onMemoryEntrySaved = bundle.handleLocalMemoryEntry;
    MemoryManagement.onMemoryEntryDeleted = bundle.handleLocalMemoryDelete;
    CharacterWorkspaceService.instance.onMemoryEntrySaved =
        bundle.handleLocalMemoryEntry;
    CharacterWorkspaceService.instance.onMemoryEntryDeleted =
        bundle.handleLocalMemoryDelete;
  }

  return bundle;
}

/// Process-wide singleton holder backing [TodoSyncService.instance].
class LumenSyncBootstrap {
  LumenSyncBootstrap._();

  static LumenSyncBundle? _instance;

  static LumenSyncBundle get instance => _instance ??= createLumenSyncBundle(
        appVersionResolver: resolveLumenAppVersion,
        wireCharacterServiceHooks: true,
        wireConversationAndMemoryHooks: true,
      );

  /// Ensures the shared bundle and [CharacterService] hooks are initialized.
  static void ensureInitialized() {
    // Accessing [instance] lazily builds the bundle and wires hooks.
    instance;
  }
}
