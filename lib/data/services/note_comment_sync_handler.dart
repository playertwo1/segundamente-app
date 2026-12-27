import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/note_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/file_lock.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Separate state file for synced note comments (`sync_note_comments_state.json`).
///
/// Kept inside `workspace/_<userId>/LumenNotes/`, outside `Cards/`, `Facts/`,
/// Timeline and `todo-sync-v1.json`.
const String noteCommentSyncStateFileName = 'sync_note_comments_state.json';

const int noteCommentSyncStateSchemaVersion = 1;

/// Minimum retention for comment tombstones (`CONTRATO-SYNC.md` §5, §9.3).
const Duration noteCommentTombstoneRetention = Duration(days: 90);

/// Maximum lifetime for orphan comments waiting for their note (§9.7).
const Duration noteCommentOrphanRetention = Duration(days: 30);

/// Short tombstone record for a deleted comment (`CONTRATO-SYNC.md` §9.3, §9.7).
class NoteCommentTombstoneRecord {
  final String id;
  final String noteId;
  final int version;
  final String deletedAt;

  const NoteCommentTombstoneRecord({
    required this.id,
    required this.noteId,
    required this.version,
    required this.deletedAt,
  });

  bool isExpiredAt(int nowMs) {
    final deleted = DateTime.tryParse(deletedAt)?.toUtc();
    if (deleted == null) return false;
    return nowMs - deleted.millisecondsSinceEpoch >
        noteCommentTombstoneRetention.inMilliseconds;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'note_id': noteId,
        'version': version,
        'deleted_at': deletedAt,
      };

  static NoteCommentTombstoneRecord fromJson(Map<String, dynamic> json) =>
      NoteCommentTombstoneRecord(
        id: json['id']?.toString() ?? '',
        noteId: json['note_id']?.toString() ?? '',
        version: (json['version'] as num?)?.toInt() ?? 2,
        deletedAt: json['deleted_at']?.toString() ?? '',
      );
}

/// Orphan comment queued while waiting for its parent note to arrive (§9.7).
class NoteCommentOrphanRecord {
  final Map<String, dynamic> payload;
  final int receivedAtMs;

  const NoteCommentOrphanRecord({
    required this.payload,
    required this.receivedAtMs,
  });

  String get id => payload['id']?.toString() ?? '';
  String get noteId => payload['note_id']?.toString() ?? '';

  bool isExpiredAt(int nowMs) =>
      nowMs - receivedAtMs > noteCommentOrphanRetention.inMilliseconds;

  Map<String, dynamic> toJson() => {
        'payload': payload,
        'received_at_ms': receivedAtMs,
      };

  static NoteCommentOrphanRecord fromJson(Map<String, dynamic> json) =>
      NoteCommentOrphanRecord(
        payload: json['payload'] is Map
            ? (json['payload'] as Map).cast<String, dynamic>()
            : const {},
        receivedAtMs: (json['received_at_ms'] as num?)?.toInt() ?? 0,
      );
}

/// Persisted state in `sync_note_comments_state.json`.
class NoteCommentSyncState {
  int schemaVersion;

  /// Live comments grouped by `note_id` -> `comment_id` -> exact payload JSON.
  final Map<String, Map<String, Map<String, dynamic>>> commentsByNote;

  /// Comments received before their parent note, keyed by `comment_id`.
  final Map<String, NoteCommentOrphanRecord> pendingOrphans;

  /// Deletion tombstones keyed by `comment_id`.
  final Map<String, NoteCommentTombstoneRecord> tombstones;

  NoteCommentSyncState({
    this.schemaVersion = noteCommentSyncStateSchemaVersion,
    Map<String, Map<String, Map<String, dynamic>>>? commentsByNote,
    Map<String, NoteCommentOrphanRecord>? pendingOrphans,
    Map<String, NoteCommentTombstoneRecord>? tombstones,
  })  : commentsByNote = commentsByNote ?? {},
        pendingOrphans = pendingOrphans ?? {},
        tombstones = tombstones ?? {};

  bool hasCommentId(String commentId) {
    if (pendingOrphans.containsKey(commentId)) return true;
    for (final bucket in commentsByNote.values) {
      if (bucket.containsKey(commentId)) return true;
    }
    return false;
  }

  void putComment(String noteId, String commentId, Map<String, dynamic> data) {
    final bucket = commentsByNote.putIfAbsent(noteId, () => {});
    bucket[commentId] = data;
  }

  bool removeComment(String noteId, String commentId) {
    final bucket = commentsByNote[noteId];
    if (bucket == null) return false;
    final removed = bucket.remove(commentId) != null;
    if (bucket.isEmpty) {
      commentsByNote.remove(noteId);
    }
    return removed;
  }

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

    final expiredOrphans = [
      for (final entry in pendingOrphans.entries)
        if (entry.value.isExpiredAt(nowMs)) entry.key,
    ];
    for (final id in expiredOrphans) {
      pendingOrphans.remove(id);
      changed = true;
    }

    return changed;
  }

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'comments_by_note': {
          for (final noteEntry in commentsByNote.entries)
            noteEntry.key: {
              for (final commentEntry in noteEntry.value.entries)
                commentEntry.key: commentEntry.value,
            },
        },
        'pending_orphans': {
          for (final entry in pendingOrphans.entries)
            entry.key: entry.value.toJson(),
        },
        'tombstones': {
          for (final entry in tombstones.entries)
            entry.key: entry.value.toJson(),
        },
      };

  static NoteCommentSyncState fromJson(Map<String, dynamic> json) {
    final commentsByNote = <String, Map<String, Map<String, dynamic>>>{};
    final rawByNote = json['comments_by_note'];
    if (rawByNote is Map) {
      for (final noteEntry in rawByNote.entries) {
        final noteId = noteEntry.key;
        final rawBucket = noteEntry.value;
        if (noteId is String && rawBucket is Map) {
          final bucket = <String, Map<String, dynamic>>{};
          for (final commentEntry in rawBucket.entries) {
            if (commentEntry.key is String && commentEntry.value is Map) {
              bucket[commentEntry.key as String] =
                  (commentEntry.value as Map).cast<String, dynamic>();
            }
          }
          if (bucket.isNotEmpty) {
            commentsByNote[noteId] = bucket;
          }
        }
      }
    }

    final pendingOrphans = <String, NoteCommentOrphanRecord>{};
    final rawOrphans = json['pending_orphans'];
    if (rawOrphans is Map) {
      for (final entry in rawOrphans.entries) {
        if (entry.key is String && entry.value is Map) {
          pendingOrphans[entry.key as String] =
              NoteCommentOrphanRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    final tombstones = <String, NoteCommentTombstoneRecord>{};
    final rawTombstones = json['tombstones'];
    if (rawTombstones is Map) {
      for (final entry in rawTombstones.entries) {
        if (entry.key is String && entry.value is Map) {
          tombstones[entry.key as String] = NoteCommentTombstoneRecord.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          );
        }
      }
    }

    return NoteCommentSyncState(
      schemaVersion: (json['schema_version'] as num?)?.toInt() ??
          noteCommentSyncStateSchemaVersion,
      commentsByNote: commentsByNote,
      pendingOrphans: pendingOrphans,
      tombstones: tombstones,
    );
  }
}

/// Atomic locked persistence helper for `sync_note_comments_state.json`.
class NoteCommentSyncStateStore {
  const NoteCommentSyncStateStore();

  String filePathForNotesDir(String notesDir) =>
      p.join(notesDir, noteCommentSyncStateFileName);

  Future<T> withLock<T>(
    String filePath,
    FutureOr<T> Function() action,
  ) =>
      withFileLock(p.normalize(filePath), action);

  Future<NoteCommentSyncState> readOrInit(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            return NoteCommentSyncState.fromJson(decoded);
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
    return NoteCommentSyncState();
  }

  Future<void> writeAtomic(String filePath, NoteCommentSyncState state) async {
    final dir = Directory(p.dirname(filePath));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final tmp = File('$filePath.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
    await tmp.rename(filePath);
  }
}

/// Sync handler for `note_comment` entities (`CONTRATO-SYNC.md` §9.3, §9.6, §9.7).
///
/// Rules:
/// - No edits: `version == 1` on create, `version == 2` on delete.
/// - Duplicate `id` is ignored.
/// - Receiving a comment never invokes AI (D-097).
/// - Replies from the phone always use `author_kind: "user"`.
/// - Comments arriving before their note wait in `pending_orphans` (30-day TTL)
///   and are promoted when [flushOrphansForNote] is called.
/// - Comments targeting a tombstoned note are ignored.
/// - Deleting a note calls [deleteAllForNote] without generating mutations.
class NoteCommentSyncHandler implements SyncEntityHandler {
  static final Logger _logger = getLogger('NoteCommentSyncHandler');
  static const Uuid _uuid = Uuid();

  final FileSystemService? _fileServiceOverride;
  final NoteSyncHandler _noteSyncHandler;
  final NoteCommentSyncStateStore _stateStore;

  /// Optional callback invoked to enqueue outgoing user-reply or delete
  /// envelopes into the v1.1 outbox.
  final FutureOr<void> Function(SyncEnvelope envelope)? onEnqueueEnvelope;

  /// Optional user-scoped variant invoked alongside [onEnqueueEnvelope].
  final FutureOr<void> Function(String userId, SyncEnvelope envelope)?
      onEnqueueEnvelopeWithUser;

  NoteCommentSyncHandler({
    FileSystemService? fileService,
    required NoteSyncHandler noteSyncHandler,
    NoteCommentSyncStateStore? stateStore,
    this.onEnqueueEnvelope,
    this.onEnqueueEnvelopeWithUser,
  })  : _fileServiceOverride = fileService,
        _noteSyncHandler = noteSyncHandler,
        _stateStore = stateStore ?? const NoteCommentSyncStateStore();

  FileSystemService get _fileService =>
      _fileServiceOverride ?? FileSystemService.instance;

  @override
  String get entityType => 'note_comment';

  String _stateFilePath(String userId) =>
      _stateStore.filePathForNotesDir(_fileService.getLumenNotesPath(userId));

  /// Formats a [DateTime] as ISO-8601 UTC with exact millisecond precision
  /// (e.g. `2026-12-25T12:34:56.789Z`), as required by §9.7.
  static String formatUtcIsoWithMillis(DateTime dt) {
    final utc = dt.toUtc();
    final y = utc.year.toString().padLeft(4, '0');
    final mo = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    final h = utc.hour.toString().padLeft(2, '0');
    final mi = utc.minute.toString().padLeft(2, '0');
    final s = utc.second.toString().padLeft(2, '0');
    final ms = utc.millisecond.toString().padLeft(3, '0');
    return '$y-$mo-${d}T$h:$mi:$s.${ms}Z';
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

    final payload = envelope.payload;
    if (payload['id'] != envelope.entityId ||
        payload['version'] != envelope.newVersion) {
      _logger.warning(
        'Note comment envelope rejected due to id/version mismatch '
        '(mutation=${envelope.mutationId}, entity=${envelope.entityId})',
      );
      return SyncDispatchOutcome.poison;
    }

    final statePath = _stateFilePath(context.userId);
    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final pruned = state.pruneExpired(context.nowMs);

      if (payload['deleted_at'] != null) {
        final SyncTombstone tombstone;
        try {
          tombstone = SyncTombstone.fromPayload(entityType, payload);
        } on FormatException catch (e) {
          _logger.warning(
            'Note comment tombstone rejected (entity=${envelope.entityId}, '
            'error=${e.runtimeType})',
          );
          if (pruned) {
            await _stateStore.writeAtomic(statePath, state);
          }
          return SyncDispatchOutcome.poison;
        }

        if (state.tombstones.containsKey(tombstone.id)) {
          if (pruned) {
            await _stateStore.writeAtomic(statePath, state);
          }
          return SyncDispatchOutcome.ignored;
        }

        final noteId = tombstone.noteId!;
        state.removeComment(noteId, tombstone.id);
        state.pendingOrphans.remove(tombstone.id);
        state.tombstones[tombstone.id] = NoteCommentTombstoneRecord(
          id: tombstone.id,
          noteId: noteId,
          version: tombstone.version,
          deletedAt: tombstone.deletedAt,
        );
        await _stateStore.writeAtomic(statePath, state);
        return SyncDispatchOutcome.applied;
      }

      final SyncNoteComment comment;
      try {
        comment = SyncNoteComment.fromPayload(payload);
      } on FormatException catch (e) {
        _logger.warning(
          'Note comment payload rejected (entity=${envelope.entityId}, '
          'error=${e.runtimeType})',
        );
        if (pruned) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return SyncDispatchOutcome.poison;
      }

      // Dedup by id and respect definitive tombstones (§9.3, §9.7).
      if (state.tombstones.containsKey(comment.id) ||
          state.hasCommentId(comment.id)) {
        if (pruned) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return SyncDispatchOutcome.ignored;
      }

      // Check parent note state without acquiring locks in reverse order.
      final noteState = await _noteSyncHandler.loadState(context.userId);
      if (noteState.tombstones.containsKey(comment.noteId)) {
        if (pruned) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return SyncDispatchOutcome.ignored;
      }

      if (!noteState.records.containsKey(comment.noteId)) {
        // Parent note has not arrived yet: hold in pending_orphans (§9.7).
        state.pendingOrphans[comment.id] = NoteCommentOrphanRecord(
          payload: comment.toPayload(),
          receivedAtMs: context.nowMs,
        );
        await _stateStore.writeAtomic(statePath, state);
        return SyncDispatchOutcome.applied;
      }

      state.putComment(comment.noteId, comment.id, comment.toPayload());
      await _stateStore.writeAtomic(statePath, state);
      return SyncDispatchOutcome.applied;
    });
  }

  /// Creates and stores a reply from the phone owner (`author_kind: "user"`),
  /// returning the outgoing [SyncEnvelope] and invoking [onEnqueueEnvelope].
  Future<SyncEnvelope> createUserReply({
    required String userId,
    required String deviceId,
    required String noteId,
    required String content,
    String characterName = 'Você',
    String? replyToId,
    String? commentId,
    String? mutationId,
    DateTime? now,
  }) async {
    if (content.trim().isEmpty) {
      throw ArgumentError.value(content, 'content', 'must not be empty');
    }
    final resolvedNow = (now ?? DateTime.now()).toUtc();
    final createdAt = formatUtcIsoWithMillis(resolvedNow);
    final id = commentId ?? _uuid.v4();
    final mutId = mutationId ?? _uuid.v4();

    final payload = <String, dynamic>{
      'id': id,
      'note_id': noteId,
      'character_id': 'user',
      'character_name': characterName,
      'author_kind': 'user',
      'content': content,
      'reply_to_id': replyToId,
      'created_at': createdAt,
      'version': 1,
      'deleted_at': null,
    };

    // Validate against the v1.1 contract model before persisting/sending.
    final comment = SyncNoteComment.fromPayload(payload);

    final statePath = _stateFilePath(userId);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpired(resolvedNow.millisecondsSinceEpoch);
      state.putComment(noteId, comment.id, comment.toPayload());
      await _stateStore.writeAtomic(statePath, state);
    });

    final envelope = SyncEnvelope(
      contractVersion: syncContractVersion,
      mutationId: mutId,
      deviceId: deviceId,
      originRole: 'phone',
      entityType: entityType,
      entityId: comment.id,
      baseVersion: 0,
      newVersion: 1,
      updatedAt: createdAt,
      payload: comment.toPayload(),
    );

    await onEnqueueEnvelope?.call(envelope);
    await onEnqueueEnvelopeWithUser?.call(userId, envelope);
    return envelope;
  }

  /// First exchange after a pairing (§9.1): queues every owner reply and every
  /// comment tombstone again. The peer ignores the IDs it already knows.
  Future<void> queueInitialSync({
    required String userId,
    required String deviceId,
  }) async {
    final state = await loadState(userId);
    final envelopes = <SyncEnvelope>[
      for (final bucket in state.commentsByNote.values)
        for (final payload in bucket.values)
          if (payload['author_kind'] == 'user')
            SyncEnvelope(
              contractVersion: syncContractVersion,
              mutationId: _uuid.v4(),
              deviceId: deviceId,
              originRole: 'phone',
              entityType: entityType,
              entityId: payload['id'] as String,
              baseVersion: 0,
              newVersion: 1,
              updatedAt: payload['created_at'] as String,
              payload: payload,
            ),
      for (final tombstone in state.tombstones.values)
        SyncEnvelope(
          contractVersion: syncContractVersion,
          mutationId: _uuid.v4(),
          deviceId: deviceId,
          originRole: 'phone',
          entityType: entityType,
          entityId: tombstone.id,
          baseVersion: tombstone.version - 1,
          newVersion: tombstone.version,
          updatedAt: tombstone.deletedAt,
          payload: {
            'id': tombstone.id,
            'note_id': tombstone.noteId,
            'version': tombstone.version,
            'deleted_at': tombstone.deletedAt,
          },
        ),
    ];
    for (final envelope in envelopes) {
      await onEnqueueEnvelope?.call(envelope);
      await onEnqueueEnvelopeWithUser?.call(userId, envelope);
    }
  }

  /// Deletes any comment locally and returns a short tombstone [SyncEnvelope]
  /// (`id`, `note_id`, `version: 2`, `deleted_at`) for the peer (§9.3, §9.7).
  Future<SyncEnvelope> deleteComment({
    required String userId,
    required String deviceId,
    required String noteId,
    required String commentId,
    String? mutationId,
    DateTime? now,
  }) async {
    final resolvedNow = (now ?? DateTime.now()).toUtc();
    final deletedAt = formatUtcIsoWithMillis(resolvedNow);
    final mutId = mutationId ?? _uuid.v4();

    final payload = <String, dynamic>{
      'id': commentId,
      'note_id': noteId,
      'version': 2,
      'deleted_at': deletedAt,
    };

    final statePath = _stateFilePath(userId);
    await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      state.pruneExpired(resolvedNow.millisecondsSinceEpoch);
      state.removeComment(noteId, commentId);
      state.pendingOrphans.remove(commentId);
      state.tombstones[commentId] = NoteCommentTombstoneRecord(
        id: commentId,
        noteId: noteId,
        version: 2,
        deletedAt: deletedAt,
      );
      await _stateStore.writeAtomic(statePath, state);
    });

    final envelope = SyncEnvelope(
      contractVersion: syncContractVersion,
      mutationId: mutId,
      deviceId: deviceId,
      originRole: 'phone',
      entityType: entityType,
      entityId: commentId,
      baseVersion: 1,
      newVersion: 2,
      updatedAt: deletedAt,
      payload: payload,
    );

    await onEnqueueEnvelope?.call(envelope);
    await onEnqueueEnvelopeWithUser?.call(userId, envelope);
    return envelope;
  }

  /// Promotes queued orphan comments for [noteId] once the note is stored.
  ///
  /// Expired orphans (> 30 days) are discarded. If [noteId] has a tombstone,
  /// its queued orphans are dropped without promoting.
  Future<int> flushOrphansForNote(
    String userId,
    String noteId, {
    int? nowMs,
  }) async {
    final resolvedNowMs =
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final statePath = _stateFilePath(userId);

    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      var changed = state.pruneExpired(resolvedNowMs);

      final matchingIds = [
        for (final entry in state.pendingOrphans.entries)
          if (entry.value.noteId == noteId) entry.key,
      ];
      if (matchingIds.isEmpty) {
        if (changed) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return 0;
      }

      final noteState = await _noteSyncHandler.loadState(userId);
      if (noteState.tombstones.containsKey(noteId)) {
        for (final id in matchingIds) {
          state.pendingOrphans.remove(id);
        }
        await _stateStore.writeAtomic(statePath, state);
        return 0;
      }

      if (!noteState.records.containsKey(noteId)) {
        if (changed) {
          await _stateStore.writeAtomic(statePath, state);
        }
        return 0;
      }

      var promoted = 0;
      for (final id in matchingIds) {
        final orphan = state.pendingOrphans.remove(id);
        if (orphan == null) continue;
        changed = true;
        if (state.tombstones.containsKey(id) || state.hasCommentId(id)) {
          continue;
        }
        state.putComment(noteId, id, orphan.payload);
        promoted++;
      }

      if (changed) {
        await _stateStore.writeAtomic(statePath, state);
      }
      return promoted;
    });
  }

  /// Deletes all comments and pending orphans belonging to [noteId] without
  /// generating per-comment sync mutations (§9.6).
  Future<void> deleteAllForNote(String userId, String noteId) {
    final statePath = _stateFilePath(userId);
    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final removedBucket = state.commentsByNote.remove(noteId) != null;
      final orphanIds = [
        for (final entry in state.pendingOrphans.entries)
          if (entry.value.noteId == noteId) entry.key,
      ];
      for (final id in orphanIds) {
        state.pendingOrphans.remove(id);
      }
      if (removedBucket || orphanIds.isNotEmpty) {
        await _stateStore.writeAtomic(statePath, state);
      }
    });
  }

  /// Number of non-expired orphan comments currently waiting for their note.
  Future<int> pendingOrphanCount(String userId, {int? nowMs}) {
    final resolvedNowMs =
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final statePath = _stateFilePath(userId);
    return _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      if (state.pruneExpired(resolvedNowMs)) {
        await _stateStore.writeAtomic(statePath, state);
      }
      return state.pendingOrphans.length;
    });
  }

  /// Returns all live comments for [noteId], sorted chronologically.
  Future<List<SyncNoteComment>> listCommentsForNote(
    String userId,
    String noteId,
  ) async {
    final statePath = _stateFilePath(userId);
    final rawComments = await _stateStore.withLock(statePath, () async {
      final state = await _stateStore.readOrInit(statePath);
      final bucket = state.commentsByNote[noteId];
      if (bucket == null || bucket.isEmpty) {
        return const <Map<String, dynamic>>[];
      }
      return bucket.values.toList(growable: false);
    });

    final comments = <SyncNoteComment>[];
    for (final raw in rawComments) {
      try {
        comments.add(SyncNoteComment.fromPayload(raw));
      } catch (_) {
        // Ignore corrupt comment entries without leaking contents.
      }
    }

    comments.sort((a, b) {
      final ta = DateTime.tryParse(a.createdAt)?.toUtc();
      final tb = DateTime.tryParse(b.createdAt)?.toUtc();
      if (ta != null && tb != null) {
        final cmp = ta.compareTo(tb);
        if (cmp != 0) return cmp;
      } else {
        final cmp = a.createdAt.compareTo(b.createdAt);
        if (cmp != 0) return cmp;
      }
      return a.id.compareTo(b.id);
    });
    return comments;
  }

  /// Loads `sync_note_comments_state.json` (used for diagnostics and tests).
  Future<NoteCommentSyncState> loadState(String userId) {
    final statePath = _stateFilePath(userId);
    return _stateStore.withLock(
      statePath,
      () => _stateStore.readOrInit(statePath),
    );
  }

  /// Removes expired tombstones (>= 90d) and expired orphans (> 30d).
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
