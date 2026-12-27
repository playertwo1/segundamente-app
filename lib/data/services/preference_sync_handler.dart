import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/utils/file_lock.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Separate state file for preference sync metadata (version, `updated_at`,
/// `device_id`, `initial_sync_sent`).
///
/// Kept outside `todo-sync-v1.json`, `sync_v11_state.json`, SharedPreferences
/// and `comment_settings.yaml` so rollback leaves all existing formats intact.
const String preferenceSyncStateFileName = 'sync_preferences_state.json';

const int preferenceSyncStateSchemaVersion = 1;

const String preferenceTodoShortcutsId = 'todo.shortcuts';
const String preferenceCommentSettingsId = 'comment.settings';

const int _minutesPerDay = 1440;
const int _requiredTimeShortcutCount = 3;

/// Warning key exposed when local `todo.shortcuts` violates contract §9.4.
const String todoShortcutsInvalidLengthWarning =
    'todo_shortcuts_invalid_length';
const String todoShortcutsDuplicateTimesWarning =
    'todo_shortcuts_duplicate_times';
const String todoShortcutsOutOfRangeWarning =
    'todo_shortcuts_time_out_of_range';

/// Per-preference sync metadata used for whole-preference LWW (§9.4 + §6.3).
class PreferenceSyncRecord {
  final int version;
  final String updatedAt;
  final String deviceId;

  const PreferenceSyncRecord({
    required this.version,
    required this.updatedAt,
    required this.deviceId,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'updated_at': updatedAt,
        'device_id': deviceId,
      };

  static PreferenceSyncRecord fromJson(Map<String, dynamic> json) =>
      PreferenceSyncRecord(
        version: (json['version'] as num?)?.toInt() ?? 0,
        updatedAt: json['updated_at']?.toString() ?? '',
        deviceId: json['device_id']?.toString() ?? '',
      );
}

/// Persisted state in `sync_preferences_state.json`.
class PreferenceSyncState {
  int schemaVersion;
  String? pairedRoom;
  bool initialSyncSent;
  final Map<String, PreferenceSyncRecord> records;

  PreferenceSyncState({
    this.schemaVersion = preferenceSyncStateSchemaVersion,
    this.pairedRoom,
    this.initialSyncSent = false,
    Map<String, PreferenceSyncRecord>? records,
  }) : records = records ?? {};

  void resetForNewRoom(String roomDigest) {
    pairedRoom = roomDigest;
    initialSyncSent = false;
    records.clear();
  }

  /// Clears room-scoped sync metadata (e.g. after backup restore) while
  /// keeping local preference values untouched (§9.3).
  void clearPairingState() {
    pairedRoom = null;
    initialSyncSent = false;
    records.clear();
  }

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'paired_room': pairedRoom,
        'initial_sync_sent': initialSyncSent,
        'records': {
          for (final entry in records.entries) entry.key: entry.value.toJson(),
        },
      };

  static PreferenceSyncState fromJson(Map<String, dynamic> json) {
    final records = <String, PreferenceSyncRecord>{};
    final rawRecords = json['records'];
    if (rawRecords is Map) {
      for (final entry in rawRecords.entries) {
        if (entry.key is String && entry.value is Map) {
          records[entry.key as String] = PreferenceSyncRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }
    return PreferenceSyncState(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ??
          preferenceSyncStateSchemaVersion,
      pairedRoom: json['paired_room']?.toString(),
      initialSyncSent: json['initial_sync_sent'] == true,
      records: records,
    );
  }
}

/// Atomic locked persistence helper for `sync_preferences_state.json`.
class PreferenceSyncStateStore {
  const PreferenceSyncStateStore();

  String filePathForTodoDir(String todoDir) =>
      p.join(todoDir, preferenceSyncStateFileName);

  Future<T> withLock<T>(
    String filePath,
    FutureOr<T> Function() action,
  ) =>
      withFileLock(p.normalize(filePath), action);

  Future<PreferenceSyncState> readOrInit(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            return PreferenceSyncState.fromJson(decoded);
          }
        }
      } on FileSystemException {
        rethrow;
      } catch (_) {
        final kept =
            '$filePath.corrupt-${DateTime.now().microsecondsSinceEpoch}';
        await file.rename(kept);
      }
    }
    return PreferenceSyncState();
  }

  Future<void> writeAtomic(String filePath, PreferenceSyncState state) async {
    final dir = Directory(p.dirname(filePath));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final tmp = File('$filePath.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
    await tmp.rename(filePath);
  }
}

/// Result of attempting to enqueue the initial preference snapshot (§9.3).
class PreferenceInitialSyncResult {
  final List<SyncEnvelope> queuedEnvelopes;
  final bool todoShortcutsSkippedInvalid;
  final String? todoShortcutsWarning;
  final bool peerInfoUpdated;

  const PreferenceInitialSyncResult({
    required this.queuedEnvelopes,
    required this.todoShortcutsSkippedInvalid,
    this.todoShortcutsWarning,
    required this.peerInfoUpdated,
  });
}

/// Handles `preference` sync (`todo.shortcuts` and `comment.settings`) per
/// `docs/lumen/CONTRATO-SYNC.md` §6.3, §9.1, §9.3 and §9.4.
class PreferenceSyncHandler implements SyncEntityHandler {
  static final _logger = getLogger('PreferenceSyncHandler');
  static const _uuid = Uuid();

  final Future<TodoShortcutSettings> Function() _loadTodoShortcuts;
  final Future<void> Function(TodoShortcutSettings settings) _saveTodoShortcuts;
  final Future<CommentSettings> Function(String userId) _loadCommentSettings;
  final Future<void> Function(String userId, CommentSettings settings)
      _saveCommentSettings;
  final Future<String> Function(String userId) _resolveTodoDir;
  final SyncV11StateStore _v11StateStore;
  final PreferenceSyncStateStore _stateStore;
  final DateTime Function() _now;
  final String Function() _uuidGenerator;

  String? _todoShortcutsWarning;
  String? _lastError;

  PreferenceSyncHandler({
    Future<TodoShortcutSettings> Function()? loadTodoShortcuts,
    Future<void> Function(TodoShortcutSettings settings)? saveTodoShortcuts,
    Future<CommentSettings> Function(String userId)? loadCommentSettings,
    Future<void> Function(String userId, CommentSettings settings)?
        saveCommentSettings,
    Future<String> Function(String userId)? resolveTodoDir,
    SyncV11StateStore v11StateStore = const SyncV11StateStore(),
    PreferenceSyncStateStore stateStore = const PreferenceSyncStateStore(),
    DateTime Function()? now,
    String Function()? uuidGenerator,
  })  : _loadTodoShortcuts =
            loadTodoShortcuts ?? UserStorage.getTodoShortcutSettings,
        _saveTodoShortcuts =
            saveTodoShortcuts ?? UserStorage.setTodoShortcutSettings,
        _loadCommentSettings =
            loadCommentSettings ?? CommentSettingsService.load,
        _saveCommentSettings =
            saveCommentSettings ?? CommentSettingsService.save,
        _resolveTodoDir = resolveTodoDir ?? _defaultResolveTodoDir,
        _v11StateStore = v11StateStore,
        _stateStore = stateStore,
        _now = now ?? DateTime.now,
        _uuidGenerator = uuidGenerator ?? _uuid.v4;

  static Future<String> _defaultResolveTodoDir(String userId) async {
    return FileSystemService.instance.getTodoPath(userId);
  }

  @override
  String get entityType => 'preference';

  /// Non-null when local `todo.shortcuts` violates contract §9.4 (e.g.
  /// duplicate times or length != 3).
  String? get todoShortcutsWarning => _todoShortcutsWarning;

  /// True when local `todo.shortcuts` is blocked from sync due to invalid times.
  bool get hasInvalidLocalTodoShortcuts => _todoShortcutsWarning != null;

  /// Last sanitized error reason recorded during validation/application.
  String? get lastError => _lastError;

  /// Checks whether [minutes] satisfies §9.4: exactly 3 distinct values in
  /// `0..1439`. Returns `null` if valid, or a warning code string otherwise.
  static String? validateLocalTimeShortcuts(List<int> minutes) {
    if (minutes.length != _requiredTimeShortcutCount) {
      return todoShortcutsInvalidLengthWarning;
    }
    if (minutes.any((m) => m < 0 || m >= _minutesPerDay)) {
      return todoShortcutsOutOfRangeWarning;
    }
    if (minutes.toSet().length != _requiredTimeShortcutCount) {
      return todoShortcutsDuplicateTimesWarning;
    }
    return null;
  }

  /// Compares two `(updatedAt, deviceId, version)` tuples using §6.3
  /// tie-breaking: later UTC timestamp wins; ties break by lexicographically
  /// greater `deviceId`, then greater `version`.
  ///
  /// Returns `true` if `incoming` strictly beats `current`.
  static bool incomingWinsLww({
    required String incomingUpdatedAt,
    required String incomingDeviceId,
    required PreferenceSyncRecord current,
    int? incomingVersion,
  }) {
    final incomingTime = DateTime.tryParse(incomingUpdatedAt)?.toUtc();
    final currentTime = DateTime.tryParse(current.updatedAt)?.toUtc();
    if (incomingTime == null) return false;
    if (currentTime == null) return true;

    final timeCmp = incomingTime.compareTo(currentTime);
    if (timeCmp != 0) return timeCmp > 0;
    final devCmp = incomingDeviceId.compareTo(current.deviceId);
    if (devCmp != 0) return devCmp > 0;
    if (incomingVersion == null) return false;
    return incomingVersion > current.version;
  }

  /// Reads the current metadata state for [userId].
  Future<PreferenceSyncState> loadState(String userId) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    return _stateStore.withLock(
      statePath,
      () => _stateStore.readOrInit(statePath),
    );
  }

  /// Clears pairing-scoped metadata (e.g. after backup restore) while keeping
  /// actual local preference values untouched (§9.3).
  Future<void> clearPairingState(String userId) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.clearPairingState();
      await _stateStore.writeAtomic(statePath, state);
    });
  }

  /// Resets preference sync metadata for a new pairing room while keeping
  /// actual local preference values untouched (§9.3).
  Future<void> resetForNewRoom({
    required String userId,
    required String roomDigest,
  }) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
        await _stateStore.writeAtomic(statePath, state);
      }
    });
  }

  @override
  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    if (envelope.entityType != entityType) {
      return SyncDispatchOutcome.quarantine;
    }

    // Parse and validate strictly via the v1.1 contract layer.
    final SyncEntity decoded;
    try {
      decoded = decodeSyncEntity(entityType, envelope.payload);
    } on SyncUnsupportedEnvelope catch (e) {
      _logger.warning('Quarantining unknown preference: ${e.message}');
      return SyncDispatchOutcome.quarantine;
    } on FormatException catch (e) {
      _lastError = 'invalid_preference:${e.message}';
      _logger.warning('Rejecting invalid preference envelope: ${e.message}');
      return SyncDispatchOutcome.poison;
    }

    if (decoded.id != envelope.entityId ||
        decoded.version != envelope.newVersion) {
      _lastError = 'invalid_preference:header_mismatch';
      return SyncDispatchOutcome.poison;
    }

    final todoDir = await _resolveTodoDir(context.userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);

    // Check first-encounter guard (§9.3): while paired and initial sync from
    // the phone is not done yet, do not let a PC preference overwrite local
    // initial values.
    final v11State = await _v11StateStore.withLock(
      v11Path,
      () => _v11StateStore.readOrInit(v11Path),
    );
    if (v11State.pairedRoom != null &&
        !v11State.initialSyncDone &&
        envelope.originRole == LumenMailboxRole.pc.wireName) {
      return SyncDispatchOutcome.ignored;
    }

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (v11State.pairedRoom != null &&
          state.pairedRoom != v11State.pairedRoom) {
        state.resetForNewRoom(v11State.pairedRoom!);
      }

      // If local `todo.shortcuts` has invalid times (duplicates or != 3),
      // neither send nor apply `todo.shortcuts` (§9.4).
      if (decoded is SyncTodoShortcutsPreference) {
        final localShortcuts = await _loadTodoShortcuts();
        final warning =
            validateLocalTimeShortcuts(localShortcuts.timeShortcutsMinutes);
        _todoShortcutsWarning = warning;
        if (warning != null) {
          _logger.warning(
            'Ignoring remote todo.shortcuts while local value is invalid ($warning)',
          );
          await _stateStore.writeAtomic(statePath, state);
          return SyncDispatchOutcome.ignored;
        }
      }

      final existing = state.records[decoded.id];
      if (existing != null &&
          !incomingWinsLww(
            incomingUpdatedAt: envelope.updatedAt,
            incomingDeviceId: envelope.deviceId,
            current: existing,
            incomingVersion: decoded.version,
          )) {
        return SyncDispatchOutcome.ignored;
      }

      // Apply the winning whole preference.
      switch (decoded) {
        case final SyncTodoShortcutsPreference pref:
          await _saveTodoShortcuts(_toLocalTodoShortcuts(pref));
        case final SyncCommentSettingsPreference pref:
          final current = await _loadCommentSettings(context.userId);
          // `show_insight_text` is phone-local and MUST be preserved (§9.4).
          await _saveCommentSettings(
            context.userId,
            current.copyWith(
              enableCharacterComment: pref.enableCharacterComment,
              maxCommentCharacters: pref.maxCommentCharacters,
            ),
          );
        default:
          return SyncDispatchOutcome.quarantine;
      }

      final nextVersion = existing == null
          ? decoded.version
          : (decoded.version > existing.version
              ? decoded.version
              : existing.version);
      state.records[decoded.id] = PreferenceSyncRecord(
        version: nextVersion,
        updatedAt: envelope.updatedAt,
        deviceId: envelope.deviceId,
      );
      await _stateStore.writeAtomic(statePath, state);
      _lastError = null;
      return SyncDispatchOutcome.applied;
    });
  }

  /// Builds and queues the current local `todo.shortcuts` preference into the
  /// v1.1 outbox. Returns `null` if local times violate §9.4.
  Future<SyncEnvelope?> enqueueTodoShortcutsChange({
    required String userId,
    required String deviceId,
    required String roomDigest,
    TodoShortcutSettings? settings,
  }) async {
    final current = settings ?? await _loadTodoShortcuts();
    final warning = validateLocalTimeShortcuts(current.timeShortcutsMinutes);
    _todoShortcutsWarning = warning;
    if (warning != null) {
      _logger.warning(
        'Refusing to send invalid local todo.shortcuts ($warning)',
      );
      return null;
    }

    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }
      final prevVersion =
          state.records[preferenceTodoShortcutsId]?.version ?? 0;
      final nextVersion = prevVersion + 1;
      final env = _buildTodoShortcutsEnvelope(
        settings: current,
        deviceId: deviceId,
        baseVersion: prevVersion,
        newVersion: nextVersion,
        updatedAt: nowIso,
      );

      await _enqueueInV11Outbox(
        v11Path: v11Path,
        roomDigest: roomDigest,
        envelope: env,
        queuedAtMs: nowMs,
      );

      state.records[preferenceTodoShortcutsId] = PreferenceSyncRecord(
        version: nextVersion,
        updatedAt: nowIso,
        deviceId: deviceId,
      );
      await _stateStore.writeAtomic(statePath, state);
      return env;
    });
  }

  /// Builds and queues the current local `comment.settings` preference into
  /// the v1.1 outbox. Never includes phone-local `show_insight_text` (§9.4).
  Future<SyncEnvelope?> enqueueCommentSettingsChange({
    required String userId,
    required String deviceId,
    required String roomDigest,
    CommentSettings? settings,
  }) async {
    final current = settings ?? await _loadCommentSettings(userId);
    if (current.maxCommentCharacters < 1 ||
        current.maxCommentCharacters >
            CommentSettings.maxCommentCharactersLimit) {
      _lastError = 'invalid_preference:max_comment_characters';
      return null;
    }

    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }
      final prevVersion =
          state.records[preferenceCommentSettingsId]?.version ?? 0;
      final nextVersion = prevVersion + 1;
      final env = _buildCommentSettingsEnvelope(
        settings: current,
        deviceId: deviceId,
        baseVersion: prevVersion,
        newVersion: nextVersion,
        updatedAt: nowIso,
      );

      await _enqueueInV11Outbox(
        v11Path: v11Path,
        roomDigest: roomDigest,
        envelope: env,
        queuedAtMs: nowMs,
      );

      state.records[preferenceCommentSettingsId] = PreferenceSyncRecord(
        version: nextVersion,
        updatedAt: nowIso,
        deviceId: deviceId,
      );
      await _stateStore.writeAtomic(statePath, state);
      return env;
    });
  }

  /// First encounter (§9.3): phone is the source after each pairing.
  ///
  /// Enqueues the current state of `todo.shortcuts` (if valid) and
  /// `comment.settings`. When [markInitialSyncDone] is `true` (default), also
  /// marks `initial_sync_done: true` in `sync_v11_state.json` and queues an
  /// updated `peer_info` envelope. Coordinated multi-handler initial sync
  /// passes `markInitialSyncDone: false` so the flag is only set after both
  /// `preference` and `persona` succeed.
  Future<PreferenceInitialSyncResult> queueInitialSync({
    required String userId,
    required String deviceId,
    required String roomDigest,
    required SyncEntityRouter entityRouter,
    bool markInitialSyncDone = true,
  }) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    final todoShortcuts = await _loadTodoShortcuts();
    final commentSettings = await _loadCommentSettings(userId);
    final todoWarning =
        validateLocalTimeShortcuts(todoShortcuts.timeShortcutsMinutes);
    _todoShortcutsWarning = todoWarning;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }

      if (state.initialSyncSent) {
        return PreferenceInitialSyncResult(
          queuedEnvelopes: const [],
          todoShortcutsSkippedInvalid: todoWarning != null,
          todoShortcutsWarning: todoWarning,
          peerInfoUpdated: false,
        );
      }

      final queued = <SyncEnvelope>[];
      if (todoWarning == null) {
        final env = _buildTodoShortcutsEnvelope(
          settings: todoShortcuts,
          deviceId: deviceId,
          baseVersion: 0,
          newVersion: 1,
          updatedAt: nowIso,
        );
        queued.add(env);
        state.records[preferenceTodoShortcutsId] = PreferenceSyncRecord(
          version: 1,
          updatedAt: nowIso,
          deviceId: deviceId,
        );
      }

      if (commentSettings.maxCommentCharacters >= 1 &&
          commentSettings.maxCommentCharacters <=
              CommentSettings.maxCommentCharactersLimit) {
        final env = _buildCommentSettingsEnvelope(
          settings: commentSettings,
          deviceId: deviceId,
          baseVersion: 0,
          newVersion: 1,
          updatedAt: nowIso,
        );
        queued.add(env);
        state.records[preferenceCommentSettingsId] = PreferenceSyncRecord(
          version: 1,
          updatedAt: nowIso,
          deviceId: deviceId,
        );
      }

      var peerInfoUpdated = false;
      await _v11StateStore.withLock(v11Path, () async {
        final v11State = await _v11StateStore.readOrInit(v11Path);
        if (v11State.pairedRoom != roomDigest) {
          v11State.resetForNewRoom(roomDigest);
        }
        for (final env in queued) {
          v11State.upsertOutbox(env, queuedAtMs: nowMs);
        }
        if (markInitialSyncDone) {
          v11State.initialSyncDone = true;

          final advertised = entityRouter.advertisedEntityTypes();
          final chunks = entityRouter.chunksSupported;
          final lastSent = v11State.lastSentPeerInfo;
          if (lastSent == null ||
              !lastSent.matchesContent(
                entityTypes: advertised,
                chunks: chunks,
                initialSyncDone: true,
              )) {
            final nextVersion = (lastSent?.version ?? 0) + 1;
            final peerInfoEnv = SyncEnvelope(
              contractVersion: todoSyncContractVersion,
              mutationId: _uuidGenerator(),
              deviceId: deviceId,
              originRole: LumenMailboxRole.phone.wireName,
              entityType: 'peer_info',
              entityId: deviceId,
              baseVersion: lastSent?.version ?? 0,
              newVersion: nextVersion,
              updatedAt: nowIso,
              payload: <String, dynamic>{
                'id': deviceId,
                'app': entityRouter.appName,
                'app_version': entityRouter.appVersion,
                'entity_types': advertised,
                'chunks': chunks,
                'initial_sync_done': true,
                'version': nextVersion,
                'deleted_at': null,
              },
            );
            v11State.upsertOutbox(peerInfoEnv, queuedAtMs: nowMs);
            v11State.lastSentPeerInfo = SyncLocalPeerInfoSnapshot(
              entityTypes: advertised,
              chunks: chunks,
              initialSyncDone: true,
              version: nextVersion,
            );
            peerInfoUpdated = true;
          }
        }
        await _v11StateStore.writeAtomic(v11Path, v11State);
      });

      state.initialSyncSent = true;
      await _stateStore.writeAtomic(statePath, state);

      return PreferenceInitialSyncResult(
        queuedEnvelopes: queued,
        todoShortcutsSkippedInvalid: todoWarning != null,
        todoShortcutsWarning: todoWarning,
        peerInfoUpdated: peerInfoUpdated,
      );
    });
  }

  Future<void> _enqueueInV11Outbox({
    required String v11Path,
    required String roomDigest,
    required SyncEnvelope envelope,
    required int queuedAtMs,
  }) async {
    await _v11StateStore.withLock(v11Path, () async {
      final v11State = await _v11StateStore.readOrInit(v11Path);
      if (v11State.pairedRoom != roomDigest) {
        v11State.resetForNewRoom(roomDigest);
      }
      v11State.upsertOutbox(envelope, queuedAtMs: queuedAtMs);
      await _v11StateStore.writeAtomic(v11Path, v11State);
    });
  }

  SyncEnvelope _buildTodoShortcutsEnvelope({
    required TodoShortcutSettings settings,
    required String deviceId,
    required int baseVersion,
    required int newVersion,
    required String updatedAt,
  }) {
    final sortedTimes = [...settings.timeShortcutsMinutes]..sort();
    return SyncEnvelope(
      contractVersion: todoSyncContractVersion,
      mutationId: _uuidGenerator(),
      deviceId: deviceId,
      originRole: LumenMailboxRole.phone.wireName,
      entityType: entityType,
      entityId: preferenceTodoShortcutsId,
      baseVersion: baseVersion,
      newVersion: newVersion,
      updatedAt: updatedAt,
      payload: <String, dynamic>{
        'id': preferenceTodoShortcutsId,
        'enabled_date_shortcuts': [
          for (final shortcut in TodoDateShortcut.values)
            if (settings.enabledDateShortcuts.contains(shortcut)) shortcut.name,
        ],
        'time_shortcuts_minutes': sortedTimes,
        'default_alert_minutes': settings.defaultAlertMinutes,
        'version': newVersion,
        'deleted_at': null,
      },
    );
  }

  SyncEnvelope _buildCommentSettingsEnvelope({
    required CommentSettings settings,
    required String deviceId,
    required int baseVersion,
    required int newVersion,
    required String updatedAt,
  }) =>
      SyncEnvelope(
        contractVersion: todoSyncContractVersion,
        mutationId: _uuidGenerator(),
        deviceId: deviceId,
        originRole: LumenMailboxRole.phone.wireName,
        entityType: entityType,
        entityId: preferenceCommentSettingsId,
        baseVersion: baseVersion,
        newVersion: newVersion,
        updatedAt: updatedAt,
        payload: <String, dynamic>{
          'id': preferenceCommentSettingsId,
          'enable_character_comment': settings.enableCharacterComment,
          'max_comment_characters': settings.maxCommentCharacters,
          'version': newVersion,
          'deleted_at': null,
        },
      );

  static TodoShortcutSettings _toLocalTodoShortcuts(
    SyncTodoShortcutsPreference pref,
  ) {
    final days = <TodoDateShortcut>{};
    for (final name in pref.enabledDateShortcuts) {
      for (final shortcut in TodoDateShortcut.values) {
        if (shortcut.name == name) {
          days.add(shortcut);
        }
      }
    }
    return TodoShortcutSettings(
      enabledDateShortcuts: days,
      timeShortcutsMinutes: pref.timeShortcutsMinutes,
      defaultAlertMinutes: pref.defaultAlertMinutes,
    );
  }
}
