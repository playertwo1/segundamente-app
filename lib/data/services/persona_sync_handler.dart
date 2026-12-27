import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/file_lock.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Separate state file for persona sync metadata (versions, `enabled` LWW
/// timestamps, tombstones, and preserved Lumen-only optional fields).
///
/// Kept outside `todo-sync-v1.json`, `sync_v11_state.json` and character YAML
/// files so rollback leaves all existing formats intact.
const String personaSyncStateFileName = 'sync_personas_state.json';

const int personaSyncStateSchemaVersion = 1;

/// Minimum retention for persona tombstones (`CONTRATO-SYNC.md` §5, §9.3).
const Duration personaTombstoneRetention = Duration(days: 90);

/// Optional Lumen-owned fields preserved and echoed back untouched (§9.5).
const List<String> personaLumenOnlyFields = [
  'role',
  'identity',
  'user_profile',
  'rules',
  'color',
];

const String _assetPrefix = 'asset://';

/// Per-persona sync metadata stored in `sync_personas_state.json`.
class PersonaSyncRecord {
  final int version;
  final String enabledUpdatedAt;
  final String enabledDeviceId;

  /// Optional Lumen-only fields (`role`, `identity`, `user_profile`, `rules`,
  /// `color`) stored verbatim as received and echoed back without local use.
  final Map<String, String?> lumenFields;

  const PersonaSyncRecord({
    required this.version,
    required this.enabledUpdatedAt,
    required this.enabledDeviceId,
    this.lumenFields = const {},
  });

  PersonaSyncRecord copyWith({
    int? version,
    String? enabledUpdatedAt,
    String? enabledDeviceId,
    Map<String, String?>? lumenFields,
  }) =>
      PersonaSyncRecord(
        version: version ?? this.version,
        enabledUpdatedAt: enabledUpdatedAt ?? this.enabledUpdatedAt,
        enabledDeviceId: enabledDeviceId ?? this.enabledDeviceId,
        lumenFields: lumenFields ?? this.lumenFields,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'enabled_updated_at': enabledUpdatedAt,
        'enabled_device_id': enabledDeviceId,
        if (lumenFields.isNotEmpty) 'lumen_fields': lumenFields,
      };

  static PersonaSyncRecord fromJson(Map<String, dynamic> json) {
    final lumenFields = <String, String?>{};
    final rawLumen = json['lumen_fields'];
    if (rawLumen is Map) {
      for (final key in personaLumenOnlyFields) {
        if (rawLumen.containsKey(key)) {
          final value = rawLumen[key];
          if (value == null || value is String) {
            lumenFields[key] = value as String?;
          }
        }
      }
    }
    return PersonaSyncRecord(
      version: (json['version'] as num?)?.toInt() ?? 0,
      enabledUpdatedAt: json['enabled_updated_at']?.toString() ?? '',
      enabledDeviceId: json['enabled_device_id']?.toString() ?? '',
      lumenFields: lumenFields,
    );
  }
}

/// Short tombstone record for a deleted persona (§9.3).
class PersonaTombstoneRecord {
  final String id;
  final int version;
  final String deletedAt;

  const PersonaTombstoneRecord({
    required this.id,
    required this.version,
    required this.deletedAt,
  });

  bool isExpiredAt(int nowMs) {
    final deleted = DateTime.tryParse(deletedAt)?.toUtc();
    if (deleted == null) return false;
    return nowMs - deleted.millisecondsSinceEpoch >
        personaTombstoneRetention.inMilliseconds;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'version': version,
        'deleted_at': deletedAt,
      };

  static PersonaTombstoneRecord fromJson(Map<String, dynamic> json) =>
      PersonaTombstoneRecord(
        id: json['id']?.toString() ?? '',
        version: (json['version'] as num?)?.toInt() ?? 1,
        deletedAt: json['deleted_at']?.toString() ?? '',
      );
}

/// Persisted state in `sync_personas_state.json`.
class PersonaSyncState {
  int schemaVersion;
  String? pairedRoom;
  bool initialSyncSent;
  final Map<String, PersonaSyncRecord> records;
  final Map<String, PersonaTombstoneRecord> tombstones;

  PersonaSyncState({
    this.schemaVersion = personaSyncStateSchemaVersion,
    this.pairedRoom,
    this.initialSyncSent = false,
    Map<String, PersonaSyncRecord>? records,
    Map<String, PersonaTombstoneRecord>? tombstones,
  })  : records = records ?? {},
        tombstones = tombstones ?? {};

  /// Resets pairing-scoped metadata (`records` and `initialSyncSent`) while
  /// keeping [tombstones] intact (§9.3).
  void resetForNewRoom(String roomDigest) {
    pairedRoom = roomDigest;
    initialSyncSent = false;
    records.clear();
  }

  /// Clears room-scoped metadata (e.g. after backup restore) while keeping
  /// local persona data and [tombstones] intact (§9.3).
  void clearPairingState() {
    pairedRoom = null;
    initialSyncSent = false;
    records.clear();
  }

  /// Removes only tombstones strictly older than [personaTombstoneRetention].
  int pruneExpiredTombstones(int nowMs) {
    final expiredIds = [
      for (final entry in tombstones.entries)
        if (entry.value.isExpiredAt(nowMs)) entry.key,
    ];
    for (final id in expiredIds) {
      tombstones.remove(id);
    }
    return expiredIds.length;
  }

  bool hasTombstone(String personaId) => tombstones.containsKey(personaId);

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'paired_room': pairedRoom,
        'initial_sync_sent': initialSyncSent,
        'records': {
          for (final entry in records.entries) entry.key: entry.value.toJson(),
        },
        'tombstones': {
          for (final entry in tombstones.entries)
            entry.key: entry.value.toJson(),
        },
      };

  static PersonaSyncState fromJson(Map<String, dynamic> json) {
    final records = <String, PersonaSyncRecord>{};
    final rawRecords = json['records'];
    if (rawRecords is Map) {
      for (final entry in rawRecords.entries) {
        if (entry.key is String && entry.value is Map) {
          records[entry.key as String] = PersonaSyncRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    final tombstones = <String, PersonaTombstoneRecord>{};
    final rawTombstones = json['tombstones'];
    if (rawTombstones is Map) {
      for (final entry in rawTombstones.entries) {
        if (entry.key is String && entry.value is Map) {
          final parsed = PersonaTombstoneRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
          if (parsed.id.isNotEmpty) {
            tombstones[parsed.id] = parsed;
          }
        }
      }
    }

    return PersonaSyncState(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ??
          personaSyncStateSchemaVersion,
      pairedRoom: json['paired_room']?.toString(),
      initialSyncSent: json['initial_sync_sent'] == true,
      records: records,
      tombstones: tombstones,
    );
  }
}

/// Atomic locked persistence helper for `sync_personas_state.json`.
class PersonaSyncStateStore {
  const PersonaSyncStateStore();

  String filePathForTodoDir(String todoDir) =>
      p.join(todoDir, personaSyncStateFileName);

  Future<T> withLock<T>(
    String filePath,
    FutureOr<T> Function() action,
  ) =>
      withFileLock(p.normalize(filePath), action);

  Future<PersonaSyncState> readOrInit(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            return PersonaSyncState.fromJson(decoded);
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
    return PersonaSyncState();
  }

  Future<void> writeAtomic(String filePath, PersonaSyncState state) async {
    final dir = Directory(p.dirname(filePath));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final tmp = File('$filePath.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
    await tmp.rename(filePath);
  }
}

/// Result of attempting to enqueue the initial persona snapshot (§9.3, §9.5).
class PersonaInitialSyncResult {
  final List<SyncEnvelope> queuedLiveEnvelopes;
  final List<SyncEnvelope> queuedTombstoneEnvelopes;
  final bool peerInfoUpdated;

  const PersonaInitialSyncResult({
    required this.queuedLiveEnvelopes,
    required this.queuedTombstoneEnvelopes,
    required this.peerInfoUpdated,
  });

  List<SyncEnvelope> get allQueued => [
        ...queuedLiveEnvelopes,
        ...queuedTombstoneEnvelopes,
      ];
}

/// Handles `persona` sync per `docs/lumen/CONTRATO-SYNC.md` §6.3, §9.1, §9.3
/// and §9.5.
///
/// The phone is the source of truth:
/// - Only the phone creates, edits or deletes personas.
/// - From the Lumen, only `enabled` is applied (even in the sequential case,
///   exception to §6.3 step 2); all other fields are ignored.
/// - Optional Lumen-owned fields (`role`, `identity`, `user_profile`, `rules`,
///   `color`) are preserved and echoed back without local use.
/// - `memory` and `chat_background` never travel; `avatar` travels only if it
///   starts with `asset://`, otherwise `null`.
/// - Tombstones are retained for at least 90 days and prevent deleted default
///   personas from being recreated by seeding.
class PersonaSyncHandler implements SyncEntityHandler {
  static final _logger = getLogger('PersonaSyncHandler');
  static const _uuid = Uuid();

  final Future<List<CharacterModel>> Function(String userId) _loadAllCharacters;
  final Future<CharacterModel?> Function(String userId, String characterId)
      _loadCharacter;
  final Future<bool> Function(
    String userId,
    String characterId,
    bool enabled,
  ) _setCharacterEnabled;
  final Future<String> Function(String userId) _resolveTodoDir;
  final SyncV11StateStore _v11StateStore;
  final PersonaSyncStateStore _stateStore;
  final DateTime Function() _now;
  final String Function() _uuidGenerator;

  String? _lastError;

  PersonaSyncHandler({
    Future<List<CharacterModel>> Function(String userId)? loadAllCharacters,
    Future<CharacterModel?> Function(String userId, String characterId)?
        loadCharacter,
    Future<bool> Function(
      String userId,
      String characterId,
      bool enabled,
    )? setCharacterEnabled,
    Future<String> Function(String userId)? resolveTodoDir,
    SyncV11StateStore v11StateStore = const SyncV11StateStore(),
    PersonaSyncStateStore stateStore = const PersonaSyncStateStore(),
    DateTime Function()? now,
    String Function()? uuidGenerator,
  })  : _loadAllCharacters =
            loadAllCharacters ?? CharacterService.instance.getAllCharacters,
        _loadCharacter = loadCharacter ?? _defaultLoadCharacter,
        _setCharacterEnabled = setCharacterEnabled ??
            ((userId, characterId, enabled) =>
                CharacterService.instance.setCharacterEnabled(
                  userId,
                  characterId,
                  enabled,
                  notifySync: false,
                )),
        _resolveTodoDir = resolveTodoDir ?? _defaultResolveTodoDir,
        _v11StateStore = v11StateStore,
        _stateStore = stateStore,
        _now = now ?? DateTime.now,
        _uuidGenerator = uuidGenerator ?? _uuid.v4;

  static Future<CharacterModel?> _defaultLoadCharacter(
    String userId,
    String characterId,
  ) =>
      CharacterService.instance.getCharacter(
        userId,
        characterId,
        returnPlaceholder: false,
      );

  static Future<String> _defaultResolveTodoDir(String userId) async {
    return FileSystemService.instance.getTodoPath(userId);
  }

  @override
  String get entityType => 'persona';

  /// Last sanitized error reason recorded during validation/application.
  String? get lastError => _lastError;

  /// Sanitizes an avatar value for sync (§9.5): only `asset://...` leaves;
  /// everything else (local photo path, relative path, DiceBear seed) is `null`.
  static String? sanitizeAvatarForSync(String? avatar) {
    if (avatar == null || !avatar.startsWith(_assetPrefix)) return null;
    return avatar;
  }

  /// Extracts optional Lumen-only fields present in a raw payload map.
  static Map<String, String?> extractLumenFields(Map<String, dynamic> payload) {
    final out = <String, String?>{};
    for (final key in personaLumenOnlyFields) {
      if (payload.containsKey(key)) {
        final value = payload[key];
        if (value == null || value is String) {
          out[key] = value as String?;
        }
      }
    }
    return out;
  }

  /// Compares two `(updatedAt, deviceId, version)` tuples for `enabled` LWW
  /// (§6.3): later UTC timestamp wins; ties break by lexicographically
  /// greater `device_id`, then greater `version`.
  static bool incomingEnabledWinsLww({
    required String incomingUpdatedAt,
    required String incomingDeviceId,
    required PersonaSyncRecord current,
    int? incomingVersion,
  }) {
    final incomingTime = DateTime.tryParse(incomingUpdatedAt)?.toUtc();
    final currentTime = DateTime.tryParse(current.enabledUpdatedAt)?.toUtc();
    if (incomingTime == null) return false;
    if (currentTime == null) return true;

    final timeCmp = incomingTime.compareTo(currentTime);
    if (timeCmp != 0) return timeCmp > 0;
    final devCmp = incomingDeviceId.compareTo(current.enabledDeviceId);
    if (devCmp != 0) return devCmp > 0;
    if (incomingVersion == null) return false;
    return incomingVersion > current.version;
  }

  /// Reads the current persona sync metadata state for [userId].
  Future<PersonaSyncState> loadState(String userId) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    return _stateStore.withLock(
      statePath,
      () => _stateStore.readOrInit(statePath),
    );
  }

  /// Reads tombstoned persona IDs (pruning expired entries > 90 days).
  Future<Set<String>> loadTombstonedIds(String userId) async {
    final state = await loadState(userId);
    final nowMs = _now().toUtc().millisecondsSinceEpoch;
    return {
      for (final entry in state.tombstones.entries)
        if (!entry.value.isExpiredAt(nowMs)) entry.key,
    };
  }

  /// Records a local tombstone in `sync_personas_state.json` without needing
  /// an active pairing room. Ensures deleted default personas do not reappear
  /// on restart or new seed.
  Future<PersonaTombstoneRecord> recordLocalTombstone({
    required String userId,
    required String characterId,
  }) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpiredTombstones(nowMs);
      final prevVersion = state.records[characterId]?.version ??
          state.tombstones[characterId]?.version ??
          1;
      final nextVersion = prevVersion + 1;
      final tombstone = PersonaTombstoneRecord(
        id: characterId,
        version: nextVersion,
        deletedAt: nowIso,
      );
      state.tombstones[characterId] = tombstone;
      state.records.remove(characterId);
      await _stateStore.writeAtomic(statePath, state);
      return tombstone;
    });
  }

  /// Clears pairing-scoped metadata (e.g. after backup restore) while keeping
  /// local persona data and tombstones untouched (§9.3).
  Future<void> clearPairingState(String userId) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.clearPairingState();
      await _stateStore.writeAtomic(statePath, state);
    });
  }

  /// Resets pairing-scoped metadata for a new pairing room while keeping
  /// local persona data and tombstones untouched (§9.3).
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

    final SyncEntity decoded;
    try {
      decoded = decodeSyncEntity(entityType, envelope.payload);
    } on SyncUnsupportedEnvelope catch (e) {
      _logger.warning('Quarantining unsupported persona: ${e.message}');
      return SyncDispatchOutcome.quarantine;
    } on FormatException catch (e) {
      _lastError = 'invalid_persona:${e.message}';
      _logger.warning('Rejecting invalid persona envelope: ${e.message}');
      return SyncDispatchOutcome.poison;
    }

    if (decoded.id != envelope.entityId ||
        decoded.version != envelope.newVersion) {
      _lastError = 'invalid_persona:header_mismatch';
      return SyncDispatchOutcome.poison;
    }

    // Only the phone deletes personas (§9.5).
    if (decoded is SyncTombstone) {
      return SyncDispatchOutcome.ignored;
    }

    if (decoded is! SyncPersona) {
      return SyncDispatchOutcome.quarantine;
    }
    final persona = decoded;

    final todoDir = await _resolveTodoDir(context.userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);

    // First-encounter guard (§9.3 / §9.5): while paired and initial sync from
    // the phone is not done yet, never let the Lumen overwrite `enabled`.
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
      final nowMs = _now().toUtc().millisecondsSinceEpoch;
      state.pruneExpiredTombstones(nowMs);

      if (v11State.pairedRoom != null &&
          state.pairedRoom != v11State.pairedRoom) {
        state.resetForNewRoom(v11State.pairedRoom!);
      }

      // Tombstoned personas NEVER resurrect from a remote enabled update.
      if (state.hasTombstone(persona.id)) {
        await _stateStore.writeAtomic(statePath, state);
        return SyncDispatchOutcome.ignored;
      }

      // Only the phone creates personas (§9.5).
      final local = await _loadCharacter(context.userId, persona.id);
      if (local == null) {
        return SyncDispatchOutcome.ignored;
      }

      final existing = state.records[persona.id];
      if (existing != null &&
          !incomingEnabledWinsLww(
            incomingUpdatedAt: envelope.updatedAt,
            incomingDeviceId: envelope.deviceId,
            current: existing,
            incomingVersion: persona.version,
          )) {
        return SyncDispatchOutcome.ignored;
      }

      // Preserve Lumen-only optional fields without using them locally (§9.5).
      final incomingLumenFields = extractLumenFields(envelope.payload);
      final mergedLumenFields = <String, String?>{
        ...?existing?.lumenFields,
        ...incomingLumenFields,
      };

      // Exception to §6.3 step 2: even in the sequential case, apply ONLY
      // `enabled` from the Lumen. Ignore name, persona, tags, avatar, etc.
      if (local.enabled != persona.enabled) {
        await _setCharacterEnabled(
          context.userId,
          persona.id,
          persona.enabled,
        );
      }

      final nextVersion = existing == null
          ? persona.version
          : (persona.version > existing.version
              ? persona.version
              : existing.version);
      state.records[persona.id] = PersonaSyncRecord(
        version: nextVersion,
        enabledUpdatedAt: envelope.updatedAt,
        enabledDeviceId: envelope.deviceId,
        lumenFields: mergedLumenFields,
      );
      await _stateStore.writeAtomic(statePath, state);
      _lastError = null;
      return SyncDispatchOutcome.applied;
    });
  }

  /// Builds and queues a local persona creation or edit into the v1.1 outbox.
  ///
  /// Preserves stored Lumen-only fields, strips `memory` and
  /// `chat_background`, and sanitizes `avatar` (`asset://...` or `null`).
  Future<SyncEnvelope> enqueuePersonaUpsert({
    required String userId,
    required String deviceId,
    required String roomDigest,
    required CharacterModel character,
    bool? isPrimaryCompanionOverride,
  }) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpiredTombstones(nowMs);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }

      // If this persona is intentionally recreated locally, clear any old
      // tombstone so future sync treats it as live.
      state.tombstones.remove(character.id);

      final prev = state.records[character.id];
      final prevVersion = prev?.version ?? 0;
      final nextVersion = prevVersion + 1;
      final lumenFields = prev?.lumenFields ?? const <String, String?>{};

      final env = _buildPersonaEnvelope(
        character: character,
        deviceId: deviceId,
        baseVersion: prevVersion,
        newVersion: nextVersion,
        updatedAt: nowIso,
        isPrimaryCompanion:
            isPrimaryCompanionOverride ?? character.isPrimaryCompanion,
        lumenFields: lumenFields,
      );

      await _enqueueInV11Outbox(
        v11Path: v11Path,
        roomDigest: roomDigest,
        envelope: env,
        queuedAtMs: nowMs,
      );

      state.records[character.id] = PersonaSyncRecord(
        version: nextVersion,
        enabledUpdatedAt: nowIso,
        enabledDeviceId: deviceId,
        lumenFields: lumenFields,
      );
      await _stateStore.writeAtomic(statePath, state);
      return env;
    });
  }

  /// Records a short tombstone for [characterId] (retained >= 90 days) and
  /// queues the tombstone envelope in the v1.1 outbox (§9.3, §9.5).
  Future<SyncEnvelope> enqueuePersonaDelete({
    required String userId,
    required String deviceId,
    required String roomDigest,
    required String characterId,
  }) async {
    final todoDir = await _resolveTodoDir(userId);
    final statePath = _stateStore.filePathForTodoDir(todoDir);
    final v11Path = _v11StateStore.filePathForTodoDir(todoDir);
    final nowUtc = _now().toUtc();
    final nowIso = nowUtc.toIso8601String();
    final nowMs = nowUtc.millisecondsSinceEpoch;

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpiredTombstones(nowMs);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }

      final prevVersion = state.records[characterId]?.version ??
          state.tombstones[characterId]?.version ??
          0;
      final nextVersion = prevVersion + 1;

      final tombstone = PersonaTombstoneRecord(
        id: characterId,
        version: nextVersion,
        deletedAt: nowIso,
      );
      final env = _buildTombstoneEnvelope(
        tombstone: tombstone,
        deviceId: deviceId,
        baseVersion: prevVersion,
      );

      await _enqueueInV11Outbox(
        v11Path: v11Path,
        roomDigest: roomDigest,
        envelope: env,
        queuedAtMs: nowMs,
      );

      state.tombstones[characterId] = tombstone;
      state.records.remove(characterId);
      await _stateStore.writeAtomic(statePath, state);
      return env;
    });
  }

  /// First encounter (§9.3, §9.5): sends all current live personas and all
  /// stored tombstones. When [markInitialSyncDone] is `true` (default), also
  /// updates `peer_info` with `initial_sync_done: true`. Coordinated
  /// multi-handler initial sync passes `markInitialSyncDone: false` so the
  /// flag is only set after both `preference` and `persona` succeed.
  ///
  /// Guarantees at most one live persona is emitted with
  /// `is_primary_companion: true`.
  Future<PersonaInitialSyncResult> queueInitialSync({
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

    final characters = await _loadAllCharacters(userId);
    characters.sort((a, b) => a.id.compareTo(b.id));

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpiredTombstones(nowMs);
      if (state.pairedRoom != roomDigest) {
        state.resetForNewRoom(roomDigest);
      }

      if (state.initialSyncSent) {
        return const PersonaInitialSyncResult(
          queuedLiveEnvelopes: [],
          queuedTombstoneEnvelopes: [],
          peerInfoUpdated: false,
        );
      }

      final liveEnvelopes = <SyncEnvelope>[];
      final liveIds = <String>{};
      var primaryAssigned = false;

      for (final character in characters) {
        liveIds.add(character.id);
        final isPrimary = character.isPrimaryCompanion && !primaryAssigned;
        if (isPrimary) {
          primaryAssigned = true;
        }
        final lumenFields = state.records[character.id]?.lumenFields ??
            const <String, String?>{};
        final env = _buildPersonaEnvelope(
          character: character,
          deviceId: deviceId,
          baseVersion: 0,
          newVersion: 1,
          updatedAt: nowIso,
          isPrimaryCompanion: isPrimary,
          lumenFields: lumenFields,
        );
        liveEnvelopes.add(env);
        state.records[character.id] = PersonaSyncRecord(
          version: 1,
          enabledUpdatedAt: nowIso,
          enabledDeviceId: deviceId,
          lumenFields: lumenFields,
        );
      }

      final tombstoneEnvelopes = <SyncEnvelope>[];
      final sortedTombstoneIds = state.tombstones.keys.toList()..sort();
      for (final id in sortedTombstoneIds) {
        if (liveIds.contains(id)) continue;
        final tombstone = state.tombstones[id]!;
        final env = _buildTombstoneEnvelope(
          tombstone: tombstone,
          deviceId: deviceId,
          baseVersion: 0,
        );
        tombstoneEnvelopes.add(env);
      }

      var peerInfoUpdated = false;
      await _v11StateStore.withLock(v11Path, () async {
        final v11State = await _v11StateStore.readOrInit(v11Path);
        if (v11State.pairedRoom != roomDigest) {
          v11State.resetForNewRoom(roomDigest);
        }
        for (final env in liveEnvelopes) {
          v11State.upsertOutbox(env, queuedAtMs: nowMs);
        }
        for (final env in tombstoneEnvelopes) {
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

      return PersonaInitialSyncResult(
        queuedLiveEnvelopes: liveEnvelopes,
        queuedTombstoneEnvelopes: tombstoneEnvelopes,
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

  SyncEnvelope _buildPersonaEnvelope({
    required CharacterModel character,
    required String deviceId,
    required int baseVersion,
    required int newVersion,
    required String updatedAt,
    required bool isPrimaryCompanion,
    required Map<String, String?> lumenFields,
  }) {
    final payload = <String, dynamic>{
      'id': character.id,
      'name': character.name,
      'persona': character.persona,
      'tags': character.tags,
      'enabled': character.enabled,
      'avatar': sanitizeAvatarForSync(character.avatar),
      'is_primary_companion': isPrimaryCompanion,
      'interest_filter': character.interestFilter,
      'first_message': character.firstMessage,
      'system_prompt_override': character.systemPromptOverride,
      'post_history_instructions': character.postHistoryInstructions,
      'mes_example': character.mesExample,
      for (final key in personaLumenOnlyFields)
        if (lumenFields.containsKey(key)) key: lumenFields[key],
      'version': newVersion,
      'deleted_at': null,
    };
    return SyncEnvelope(
      contractVersion: todoSyncContractVersion,
      mutationId: _uuidGenerator(),
      deviceId: deviceId,
      originRole: LumenMailboxRole.phone.wireName,
      entityType: entityType,
      entityId: character.id,
      baseVersion: baseVersion,
      newVersion: newVersion,
      updatedAt: updatedAt,
      payload: payload,
    );
  }

  SyncEnvelope _buildTombstoneEnvelope({
    required PersonaTombstoneRecord tombstone,
    required String deviceId,
    required int baseVersion,
  }) =>
      SyncEnvelope(
        contractVersion: todoSyncContractVersion,
        mutationId: _uuidGenerator(),
        deviceId: deviceId,
        originRole: LumenMailboxRole.phone.wireName,
        entityType: entityType,
        entityId: tombstone.id,
        baseVersion: baseVersion,
        newVersion: tombstone.version,
        updatedAt: tombstone.deletedAt,
        payload: <String, dynamic>{
          'id': tombstone.id,
          'version': tombstone.version,
          'deleted_at': tombstone.deletedAt,
        },
      );
}
