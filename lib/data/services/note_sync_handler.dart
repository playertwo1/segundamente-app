import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as p;

/// Separate state file for synced Lumen notes (`sync_notes_state.json`).
///
/// Kept inside `workspace/_<userId>/LumenNotes/`, outside `Cards/`, `Facts/`,
/// Timeline and `todo-sync-v1.json`.
const String noteSyncStateFileName = 'sync_notes_state.json';

const int noteSyncStateSchemaVersion = 1;

/// Minimum retention for note tombstones (`CONTRATO-SYNC.md` §5, §9.3).
const Duration noteTombstoneRetention = Duration(days: 90);

/// Maximum lifetime for incomplete chunk sets (`CONTRATO-SYNC.md` §9.2).
const Duration noteChunkRetention = Duration(days: 30);

/// Metadata for a live note currently stored on disk.
class NoteSyncRecord {
  final String id;
  final int version;
  final String updatedAt;

  const NoteSyncRecord({
    required this.id,
    required this.version,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'version': version,
        'updated_at': updatedAt,
      };

  static NoteSyncRecord fromJson(Map<String, dynamic> json) => NoteSyncRecord(
        id: json['id']?.toString() ?? '',
        version: (json['version'] as num?)?.toInt() ?? 0,
        updatedAt: json['updated_at']?.toString() ?? '',
      );
}

/// Short tombstone record for a deleted note (`CONTRATO-SYNC.md` §9.3, §9.6).
class NoteTombstoneRecord {
  final String id;
  final int version;
  final String deletedAt;

  const NoteTombstoneRecord({
    required this.id,
    required this.version,
    required this.deletedAt,
  });

  bool isExpiredAt(int nowMs) {
    final deleted = DateTime.tryParse(deletedAt)?.toUtc();
    if (deleted == null) return false;
    return nowMs - deleted.millisecondsSinceEpoch >
        noteTombstoneRetention.inMilliseconds;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'version': version,
        'deleted_at': deletedAt,
      };

  static NoteTombstoneRecord fromJson(Map<String, dynamic> json) =>
      NoteTombstoneRecord(
        id: json['id']?.toString() ?? '',
        version: (json['version'] as num?)?.toInt() ?? 0,
        deletedAt: json['deleted_at']?.toString() ?? '',
      );
}

/// Durable buffer of incoming chunk parts for a single `mutation_id` (§9.2).
class NoteChunkBuffer {
  final int contractVersion;
  final String mutationId;
  final String deviceId;
  final String originRole;
  final String entityId;
  final int baseVersion;
  final int newVersion;
  final String updatedAt;
  final int count;
  final String sha256Hex;
  final int firstReceivedAtMs;

  /// Received base64 slices keyed by decimal index string (`"0"`, `"1"`, ...).
  final Map<String, String> parts;

  NoteChunkBuffer({
    required this.contractVersion,
    required this.mutationId,
    required this.deviceId,
    required this.originRole,
    required this.entityId,
    required this.baseVersion,
    required this.newVersion,
    required this.updatedAt,
    required this.count,
    required this.sha256Hex,
    required this.firstReceivedAtMs,
    Map<String, String>? parts,
  }) : parts = parts ?? {};

  bool get isComplete => parts.length == count;

  bool isExpiredAt(int nowMs) =>
      nowMs - firstReceivedAtMs >= noteChunkRetention.inMilliseconds;

  bool matchesEnvelope(SyncEnvelopeV11 envelope, SyncChunk chunk) =>
      contractVersion == envelope.contractVersion &&
      mutationId == envelope.mutationId &&
      deviceId == envelope.deviceId &&
      originRole == envelope.originRole &&
      entityId == envelope.entityId &&
      baseVersion == envelope.baseVersion &&
      newVersion == envelope.newVersion &&
      updatedAt == envelope.updatedAt &&
      count == chunk.count &&
      sha256Hex == chunk.sha256Hex;

  List<SyncEnvelopeV11> toPartEnvelopes() => [
        for (var i = 0; i < count; i++)
          SyncEnvelopeV11.fromJson({
            'contract_version': contractVersion,
            'mutation_id': mutationId,
            'device_id': deviceId,
            'origin_role': originRole,
            'entity_type': 'note',
            'entity_id': entityId,
            'base_version': baseVersion,
            'new_version': newVersion,
            'updated_at': updatedAt,
            'payload': {'part': parts['$i']},
            'chunk': {
              'index': i,
              'count': count,
              'sha256': sha256Hex,
            },
          }),
      ];

  Map<String, dynamic> toJson() => {
        'contract_version': contractVersion,
        'mutation_id': mutationId,
        'device_id': deviceId,
        'origin_role': originRole,
        'entity_id': entityId,
        'base_version': baseVersion,
        'new_version': newVersion,
        'updated_at': updatedAt,
        'count': count,
        'sha256': sha256Hex,
        'first_received_at_ms': firstReceivedAtMs,
        'parts': parts,
      };

  static NoteChunkBuffer fromJson(Map<String, dynamic> json) {
    final parts = <String, String>{};
    final rawParts = json['parts'];
    if (rawParts is Map) {
      for (final entry in rawParts.entries) {
        if (entry.key is String && entry.value is String) {
          parts[entry.key as String] = entry.value as String;
        }
      }
    }
    return NoteChunkBuffer(
      contractVersion: (json['contract_version'] as num?)?.toInt() ?? 1,
      mutationId: json['mutation_id']?.toString() ?? '',
      deviceId: json['device_id']?.toString() ?? '',
      originRole: json['origin_role']?.toString() ?? 'pc',
      entityId: json['entity_id']?.toString() ?? '',
      baseVersion: (json['base_version'] as num?)?.toInt() ?? 0,
      newVersion: (json['new_version'] as num?)?.toInt() ?? 1,
      updatedAt: json['updated_at']?.toString() ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
      sha256Hex: json['sha256']?.toString() ?? '',
      firstReceivedAtMs: (json['first_received_at_ms'] as num?)?.toInt() ?? 0,
      parts: parts,
    );
  }
}

/// Persisted state in `sync_notes_state.json`.
class NoteSyncState {
  int schemaVersion;

  /// Digest of the pairing room the known versions belong to.
  String? pairedRoom;
  final Map<String, NoteSyncRecord> records;
  final Map<String, NoteTombstoneRecord> tombstones;
  final Map<String, NoteChunkBuffer> pendingChunks;

  NoteSyncState({
    this.schemaVersion = noteSyncStateSchemaVersion,
    this.pairedRoom,
    Map<String, NoteSyncRecord>? records,
    Map<String, NoteTombstoneRecord>? tombstones,
    Map<String, NoteChunkBuffer>? pendingChunks,
  })  : records = records ?? {},
        tombstones = tombstones ?? {},
        pendingChunks = pendingChunks ?? {};

  bool pruneExpired(int nowMs) {
    var changed = false;
    final expiredTombstones = [
      for (final entry in tombstones.entries)
        if (entry.value.isExpiredAt(nowMs)) entry.key,
    ];
    for (final id in expiredTombstones) {
      tombstones.remove(id);
      changed = true;
    }

    final expiredChunks = [
      for (final entry in pendingChunks.entries)
        if (entry.value.isExpiredAt(nowMs)) entry.key,
    ];
    for (final mutationId in expiredChunks) {
      pendingChunks.remove(mutationId);
      changed = true;
    }
    return changed;
  }

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'paired_room': pairedRoom,
        'records': {
          for (final entry in records.entries) entry.key: entry.value.toJson(),
        },
        'tombstones': {
          for (final entry in tombstones.entries)
            entry.key: entry.value.toJson(),
        },
        'pending_chunks': {
          for (final entry in pendingChunks.entries)
            entry.key: entry.value.toJson(),
        },
      };

  static NoteSyncState fromJson(Map<String, dynamic> json) {
    final records = <String, NoteSyncRecord>{};
    final rawRecords = json['records'];
    if (rawRecords is Map) {
      for (final entry in rawRecords.entries) {
        if (entry.key is String && entry.value is Map) {
          records[entry.key as String] = NoteSyncRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    final tombstones = <String, NoteTombstoneRecord>{};
    final rawTombstones = json['tombstones'];
    if (rawTombstones is Map) {
      for (final entry in rawTombstones.entries) {
        if (entry.key is String && entry.value is Map) {
          tombstones[entry.key as String] = NoteTombstoneRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    final pendingChunks = <String, NoteChunkBuffer>{};
    final rawChunks = json['pending_chunks'];
    if (rawChunks is Map) {
      for (final entry in rawChunks.entries) {
        if (entry.key is String && entry.value is Map) {
          pendingChunks[entry.key as String] = NoteChunkBuffer.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    return NoteSyncState(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ??
          noteSyncStateSchemaVersion,
      pairedRoom: json['paired_room'] as String?,
      records: records,
      tombstones: tombstones,
      pendingChunks: pendingChunks,
    );
  }
}

/// Atomic locked persistence helper for `sync_notes_state.json`.
class NoteSyncStateStore extends JsonSyncStateStore<NoteSyncState> {
  const NoteSyncStateStore();

  String filePathForNotesDir(String notesDir) =>
      p.join(notesDir, noteSyncStateFileName);

  @override
  NoteSyncState createEmpty() => NoteSyncState();

  @override
  NoteSyncState fromJson(Map<String, dynamic> json) =>
      NoteSyncState.fromJson(json);

  @override
  Map<String, dynamic> toJson(NoteSyncState state) => state.toJson();
}

/// Sync handler for read-only Lumen `note` entities (`CONTRATO-SYNC.md` §9.2,
/// §9.3 and §9.6).
///
/// Notes live exclusively under `FileSystemService.getLumenNotesPath(userId)`:
/// they never enter `Cards/`, `Facts/` or the Timeline, their `todos` never
/// become tasks automatically, and receiving never invokes AI.
class NoteSyncHandler implements SyncEntityHandler {
  static final Logger _logger = getLogger('NoteSyncHandler');

  final FileSystemService? _fileServiceOverride;
  final NoteSyncStateStore _stateStore;

  /// Optional callback invoked after a live note is stored on disk
  /// (used by F12-06f to promote queued orphan comments for that note).
  final FutureOr<void> Function(String noteId)? onNoteStored;

  /// Optional callback invoked after a note tombstone deletes the note file
  /// (used by F12-06f to cascade-delete comments without per-comment mutations).
  final FutureOr<void> Function(String noteId)? onNoteDeleted;

  /// Optional user-scoped variants invoked alongside [onNoteStored] /
  /// [onNoteDeleted] for production wiring across arbitrary user IDs.
  final FutureOr<void> Function(String userId, String noteId)?
      onNoteStoredWithUser;
  final FutureOr<void> Function(String userId, String noteId)?
      onNoteDeletedWithUser;

  NoteSyncHandler({
    FileSystemService? fileService,
    NoteSyncStateStore? stateStore,
    this.onNoteStored,
    this.onNoteDeleted,
    this.onNoteStoredWithUser,
    this.onNoteDeletedWithUser,
  })  : _fileServiceOverride = fileService,
        _stateStore = stateStore ?? const NoteSyncStateStore();

  FileSystemService get _fileService =>
      _fileServiceOverride ?? FileSystemService.instance;

  @override
  String get entityType => 'note';

  String _notesDir(String userId) => _fileService.getLumenNotesPath(userId);

  String _stateFilePath(String userId) =>
      _stateStore.filePathForNotesDir(_notesDir(userId));

  String _noteFilePath(String userId, String noteId) =>
      p.join(_notesDir(userId), _noteFileName(noteId));

  static String _noteFileName(String noteId) {
    final digest = sha256.convert(utf8.encode(noteId)).toString();
    final safePrefix = noteId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final trimmed =
        safePrefix.length > 48 ? safePrefix.substring(0, 48) : safePrefix;
    if (trimmed == noteId && trimmed.isNotEmpty) {
      return '$trimmed.json';
    }
    return '${trimmed}_${digest.substring(0, 12)}.json';
  }

  @override
  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    if (envelope.entityType != entityType) {
      return SyncDispatchOutcome.quarantine;
    }
    if (envelope.contractVersion > syncContractVersion) {
      return SyncDispatchOutcome.quarantine;
    }

    if (envelope.chunk != null) {
      return _applyChunkPart(envelope, context);
    }

    final statePath = _stateFilePath(context.userId);
    String? storedNoteId;
    String? deletedNoteId;
    final outcome = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final pruned = state.pruneExpired(context.nowMs);
      final result = await _applyWholePayloadLocked(
        state: state,
        statePath: statePath,
        userId: context.userId,
        envelope: envelope,
        nowMs: context.nowMs,
        onStored: (noteId) => storedNoteId = noteId,
        onDeleted: (noteId) => deletedNoteId = noteId,
      );
      if (result == SyncDispatchOutcome.ignored && pruned) {
        await _stateStore.writeAtomic(statePath, state);
      }
      return result;
    });

    if (storedNoteId != null) {
      await onNoteStored?.call(storedNoteId!);
      await onNoteStoredWithUser?.call(context.userId, storedNoteId!);
    }
    if (deletedNoteId != null) {
      await onNoteDeleted?.call(deletedNoteId!);
      await onNoteDeletedWithUser?.call(context.userId, deletedNoteId!);
    }
    return outcome;
  }

  Future<SyncDispatchOutcome> _applyChunkPart(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    final SyncEnvelopeV11 partEnvelope;
    try {
      partEnvelope = SyncEnvelopeV11.fromJson(envelope.toJson());
    } on FormatException catch (e) {
      _logger.warning(
        'Note chunk rejected (mutation=${envelope.mutationId}, '
        'entity=${envelope.entityId}): ${e.runtimeType}',
      );
      return SyncDispatchOutcome.poison;
    }

    final chunk = partEnvelope.chunk;
    if (chunk == null) {
      return SyncDispatchOutcome.poison;
    }
    final partB64 = partEnvelope.payload['part'];
    if (partB64 is! String) {
      return SyncDispatchOutcome.poison;
    }

    final statePath = _stateFilePath(context.userId);
    String? storedNoteId;
    String? deletedNoteId;
    final outcome = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final pruned = state.pruneExpired(context.nowMs);

      final existingTombstone = state.tombstones[partEnvelope.entityId];
      if (existingTombstone != null) {
        final removed = state.pendingChunks.remove(partEnvelope.mutationId);
        if (pruned || removed != null) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return SyncDispatchOutcome.ignored;
      }

      final existingRecord = state.records[partEnvelope.entityId];
      if (existingRecord != null &&
          partEnvelope.newVersion <= existingRecord.version) {
        final removed = state.pendingChunks.remove(partEnvelope.mutationId);
        if (pruned || removed != null) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return SyncDispatchOutcome.ignored;
      }

      var buffer = state.pendingChunks[partEnvelope.mutationId];
      if (buffer == null) {
        buffer = NoteChunkBuffer(
          contractVersion: partEnvelope.contractVersion,
          mutationId: partEnvelope.mutationId,
          deviceId: partEnvelope.deviceId,
          originRole: partEnvelope.originRole,
          entityId: partEnvelope.entityId,
          baseVersion: partEnvelope.baseVersion,
          newVersion: partEnvelope.newVersion,
          updatedAt: partEnvelope.updatedAt,
          count: chunk.count,
          sha256Hex: chunk.sha256Hex,
          firstReceivedAtMs: context.nowMs,
        );
        state.pendingChunks[partEnvelope.mutationId] = buffer;
      } else {
        if (!buffer.matchesEnvelope(partEnvelope, chunk)) {
          state.pendingChunks.remove(partEnvelope.mutationId);
          await _stateStore.writeAtomic(statePath, state);
          _logger.warning(
            'Note chunk set discarded due to header/metadata mismatch '
            '(mutation=${partEnvelope.mutationId}, entity=${partEnvelope.entityId})',
          );
          return SyncDispatchOutcome.poison;
        }
        final existingPart = buffer.parts['${chunk.index}'];
        if (existingPart != null) {
          if (existingPart == partB64) {
            if (pruned) {
              await _stateStore.writeAtomic(statePath, state);
            }
            return SyncDispatchOutcome.incompleteChunk;
          }
          state.pendingChunks.remove(partEnvelope.mutationId);
          await _stateStore.writeAtomic(statePath, state);
          _logger.warning(
            'Note chunk set discarded due to conflicting duplicate index '
            '(mutation=${partEnvelope.mutationId}, index=${chunk.index})',
          );
          return SyncDispatchOutcome.poison;
        }
      }

      buffer.parts['${chunk.index}'] = partB64;

      if (!buffer.isComplete) {
        // Persist durably before returning so a crash before the remaining
        // parts or before ack does not lose received parts (§9.2).
        await _stateStore.writeAtomic(statePath, state);
        return SyncDispatchOutcome.incompleteChunk;
      }

      final SyncEnvelopeV11? joined;
      try {
        joined = joinSyncParts(buffer.toPartEnvelopes());
      } on FormatException catch (e) {
        state.pendingChunks.remove(partEnvelope.mutationId);
        await _stateStore.writeAtomic(statePath, state);
        _logger.warning(
          'Note chunk set discarded on reassembly failure '
          '(mutation=${partEnvelope.mutationId}, error=${e.runtimeType})',
        );
        return SyncDispatchOutcome.poison;
      }

      if (joined == null) {
        await _stateStore.writeAtomic(statePath, state);
        return SyncDispatchOutcome.incompleteChunk;
      }

      state.pendingChunks.remove(partEnvelope.mutationId);

      final wholeEnvelope = SyncEnvelope(
        contractVersion: joined.contractVersion,
        mutationId: joined.mutationId,
        deviceId: joined.deviceId,
        originRole: joined.originRole,
        entityType: joined.entityType,
        entityId: joined.entityId,
        baseVersion: joined.baseVersion,
        newVersion: joined.newVersion,
        updatedAt: joined.updatedAt,
        payload: joined.payload,
      );

      final result = await _applyWholePayloadLocked(
        state: state,
        statePath: statePath,
        userId: context.userId,
        envelope: wholeEnvelope,
        nowMs: context.nowMs,
        onStored: (noteId) => storedNoteId = noteId,
        onDeleted: (noteId) => deletedNoteId = noteId,
      );
      if (result == SyncDispatchOutcome.ignored ||
          result == SyncDispatchOutcome.poison) {
        await _stateStore.writeAtomic(statePath, state);
      }
      return result;
    });

    if (storedNoteId != null) {
      await onNoteStored?.call(storedNoteId!);
      await onNoteStoredWithUser?.call(context.userId, storedNoteId!);
    }
    if (deletedNoteId != null) {
      await onNoteDeleted?.call(deletedNoteId!);
      await onNoteDeletedWithUser?.call(context.userId, deletedNoteId!);
    }
    return outcome;
  }

  Future<SyncDispatchOutcome> _applyWholePayloadLocked({
    required NoteSyncState state,
    required String statePath,
    required String userId,
    required SyncEnvelope envelope,
    required int nowMs,
    required void Function(String noteId) onStored,
    required void Function(String noteId) onDeleted,
  }) async {
    final payload = envelope.payload;
    if (payload['id'] != envelope.entityId ||
        payload['version'] != envelope.newVersion) {
      _logger.warning(
        'Note envelope rejected due to id/version mismatch '
        '(mutation=${envelope.mutationId}, entity=${envelope.entityId})',
      );
      return SyncDispatchOutcome.poison;
    }

    if (payload['deleted_at'] != null) {
      final SyncTombstone tombstone;
      try {
        tombstone = SyncTombstone.fromPayload(entityType, payload);
      } on FormatException catch (e) {
        _logger.warning(
          'Note tombstone rejected (entity=${envelope.entityId}, '
          'error=${e.runtimeType})',
        );
        return SyncDispatchOutcome.poison;
      }

      final existingTombstone = state.tombstones[tombstone.id];
      if (existingTombstone != null &&
          tombstone.version <= existingTombstone.version) {
        return SyncDispatchOutcome.ignored;
      }

      final noteFile = File(_noteFilePath(userId, tombstone.id));
      if (await noteFile.exists()) {
        await noteFile.delete();
      }
      state.records.remove(tombstone.id);
      state.tombstones[tombstone.id] = NoteTombstoneRecord(
        id: tombstone.id,
        version: tombstone.version,
        deletedAt: tombstone.deletedAt,
      );
      state.pendingChunks.removeWhere(
        (_, buffer) => buffer.entityId == tombstone.id,
      );
      await _stateStore.writeAtomic(statePath, state);
      onDeleted(tombstone.id);
      return SyncDispatchOutcome.applied;
    }

    final SyncNote note;
    try {
      note = SyncNote.fromPayload(payload);
    } on FormatException catch (e) {
      _logger.warning(
        'Note payload rejected (entity=${envelope.entityId}, '
        'error=${e.runtimeType})',
      );
      return SyncDispatchOutcome.poison;
    }

    if (state.tombstones.containsKey(note.id)) {
      return SyncDispatchOutcome.ignored;
    }

    final existingRecord = state.records[note.id];
    if (existingRecord != null &&
        envelope.newVersion <= existingRecord.version) {
      return SyncDispatchOutcome.ignored;
    }

    await _writeNoteAtomic(userId, note);
    state.records[note.id] = NoteSyncRecord(
      id: note.id,
      version: note.version,
      updatedAt: envelope.updatedAt,
    );
    state.pendingChunks.removeWhere(
      (_, buffer) =>
          buffer.entityId == note.id && buffer.newVersion <= note.version,
    );
    await _stateStore.writeAtomic(statePath, state);
    onStored(note.id);
    return SyncDispatchOutcome.applied;
  }

  Future<void> _writeNoteAtomic(String userId, SyncNote note) async {
    final notesDir = Directory(_notesDir(userId));
    if (!await notesDir.exists()) {
      await notesDir.create(recursive: true);
    }
    final targetPath = _noteFilePath(userId, note.id);
    final tmp =
        File('$targetPath.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsString(jsonEncode(note.toPayload()), flush: true);
    await tmp.rename(targetPath);
  }

  /// Forgets known versions and partial chunks when the pairing room changes.
  ///
  /// Lumen restarts note versions at 1 after each pairing, so stale versions
  /// would make every edit look old (§9.3). Notes and tombstones stay.
  Future<void> resetForNewRoom({
    required String userId,
    required String roomDigest,
  }) async {
    final statePath = _stateFilePath(userId);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pairedRoom == roomDigest) return;
      state.pairedRoom = roomDigest;
      state.records.clear();
      state.pendingChunks.clear();
      await _stateStore.writeAtomic(statePath, state);
    });
  }

  /// Returns the count of complete, non-deleted Lumen notes without decoding
  /// full note payloads when `sync_notes_state.json` tracks live records.
  ///
  /// Falls back to scanning `LumenNotes/` in a background isolate when
  /// `state.records` is empty (for example right after [resetForNewRoom]).
  Future<int> countNotes(String userId) async {
    final notesDirPath = _notesDir(userId);
    final notesDir = Directory(notesDirPath);
    if (!await notesDir.exists()) {
      return 0;
    }

    final statePath = _stateFilePath(userId);
    final snapshot = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final tombstonedIds = state.tombstones.keys.toSet();
      final liveRecordCount =
          state.records.keys.where((id) => !tombstonedIds.contains(id)).length;
      return (
        hasRecords: state.records.isNotEmpty,
        liveRecordCount: liveRecordCount,
        tombstonedIds: tombstonedIds,
      );
    });

    if (snapshot.hasRecords) {
      return snapshot.liveRecordCount;
    }

    final loaded = await Isolate.run(
      () => _loadNotesInIsolate(notesDirPath, snapshot.tombstonedIds),
    );
    return loaded.length;
  }

  /// Reads all complete, non-deleted Lumen notes sorted by `start` descending.
  ///
  /// Incomplete chunk sets live only in `pending_chunks` and never appear here.
  Future<List<SyncNote>> listNotes(String userId) async {
    final notesDirPath = _notesDir(userId);
    final notesDir = Directory(notesDirPath);
    if (!await notesDir.exists()) {
      return const [];
    }

    final statePath = _stateFilePath(userId);
    final tombstonedIds = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      return state.tombstones.keys.toSet();
    });

    return Isolate.run(() => _loadNotesInIsolate(notesDirPath, tombstonedIds));
  }

  /// Reads a single complete Lumen note by [noteId], or null if missing/deleted.
  Future<SyncNote?> getNote(String userId, String noteId) async {
    final statePath = _stateFilePath(userId);
    final isDeleted = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      return state.tombstones.containsKey(noteId);
    });
    if (isDeleted) return null;

    final file = File(_noteFilePath(userId, noteId));
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      return SyncNote.fromPayload(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Loads `sync_notes_state.json` (used for diagnostics and tests).
  Future<NoteSyncState> loadState(String userId) {
    final statePath = _stateFilePath(userId);
    return _stateStore.withLock(
      statePath,
      () => _stateStore.readOrInit(statePath),
    );
  }

  /// Removes expired tombstones (>= 90d) and incomplete chunk buffers (>= 30d).
  Future<void> pruneExpired(String userId, {int? nowMs}) {
    final resolvedNowMs =
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final statePath = _stateFilePath(userId);
    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pruneExpired(resolvedNowMs)) {
        await _stateStore.writeAtomic(statePath, state);
      }
    });
  }
}

Future<List<SyncNote>> _loadNotesInIsolate(
  String notesDirPath,
  Set<String> tombstonedIds,
) async {
  final notesDir = Directory(notesDirPath);
  if (!await notesDir.exists()) {
    return const [];
  }

  final files = <File>[];
  await for (final entity in notesDir.list(followLinks: false)) {
    if (entity is! File) continue;
    final name = p.basename(entity.path);
    if (name == noteSyncStateFileName ||
        !name.endsWith('.json') ||
        name.contains('.tmp-') ||
        name.contains('.corrupt-')) {
      continue;
    }
    files.add(entity);
  }

  const batchSize = 16;
  final notes = <SyncNote>[];
  for (var i = 0; i < files.length; i += batchSize) {
    final end = (i + batchSize < files.length) ? i + batchSize : files.length;
    final batch = files.sublist(i, end);
    final decodedBatch = await Future.wait(
      batch.map((file) async {
        try {
          final raw = await file.readAsString();
          final decoded = jsonDecode(raw);
          if (decoded is! Map<String, dynamic>) return null;
          final note = SyncNote.fromPayload(decoded);
          if (tombstonedIds.contains(note.id)) return null;
          return note;
        } catch (_) {
          // Ignore corrupt or non-note files without leaking contents.
          return null;
        }
      }),
    );
    for (final note in decodedBatch) {
      if (note != null) {
        notes.add(note);
      }
    }
  }

  notes.sort((a, b) {
    final cmp = b.start.compareTo(a.start);
    if (cmp != 0) return cmp;
    return a.id.compareTo(b.id);
  });
  return notes;
}
