import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/file_lock.dart';
import 'package:path/path.dart' as p;

/// Separate state file for sync v1.1 (`peer_info`, v1.1 outbox, 30-day TTL).
///
/// Kept outside `todo-sync-v1.json` so rolling back to an older app version
/// leaves v1 task sync state untouched and readable.
const String syncV11StateFileName = 'sync_v11_state.json';

const int syncV11SchemaVersion = 1;

/// Maximum pending v1.1 messages in flight for the peer (§9.3).
const int syncV11MaxPendingMessages = 200;

/// Maximum pending v1.1 payload bytes in flight for the peer (§9.3, 8 MiB).
const int syncV11MaxPendingBytes = 8 * 1024 * 1024;

/// A zero `/stats` pending count only confirms delivery before 30 days (§9.3).
const Duration syncV11DeliveryTtl = Duration(days: 30);

/// Entity types that require a phone-first initial sync before accepting PC
/// mutations after pairing (`CONTRATO-SYNC.md` §9.3).
const Set<String> syncV11FirstEncounterEntityTypes = {
  'preference',
  'persona',
};

/// Pending v1.1 envelope waiting in the local outbox.
class SyncV11OutboxEntry {
  final SyncEnvelope envelope;
  final int queuedAtMs;
  final int estimatedBytes;

  const SyncV11OutboxEntry({
    required this.envelope,
    required this.queuedAtMs,
    required this.estimatedBytes,
  });

  String get entityType => envelope.entityType;
  String get entityId => envelope.entityId;
  String get mutationId => envelope.mutationId;

  Map<String, dynamic> toJson() => {
        'envelope': envelope.toJson(),
        'queued_at_ms': queuedAtMs,
        'estimated_bytes': estimatedBytes,
      };

  static SyncV11OutboxEntry fromJson(Map<String, dynamic> json) {
    final env = SyncEnvelope.fromJson(
      (json['envelope'] as Map).cast<String, dynamic>(),
    );
    final rawBytes = json['estimated_bytes'];
    final estimatedBytes = rawBytes is num
        ? rawBytes.toInt()
        : utf8.encode(jsonEncode(env.toJson())).length;
    return SyncV11OutboxEntry(
      envelope: env,
      queuedAtMs: (json['queued_at_ms'] as num?)?.toInt() ?? 0,
      estimatedBytes: estimatedBytes,
    );
  }
}

/// A v1.1 envelope already POSTed to the relay, awaiting `/stats` confirmation.
class SyncV11InFlightEntry {
  final SyncEnvelope envelope;
  final int postedAtMs;
  final int estimatedBytes;

  const SyncV11InFlightEntry({
    required this.envelope,
    required this.postedAtMs,
    required this.estimatedBytes,
  });

  String get entityType => envelope.entityType;
  String get entityId => envelope.entityId;
  String get mutationId => envelope.mutationId;

  bool isExpiredAt(int nowMs) =>
      nowMs - postedAtMs >= syncV11DeliveryTtl.inMilliseconds;

  Map<String, dynamic> toJson() => {
        'envelope': envelope.toJson(),
        'posted_at_ms': postedAtMs,
        'estimated_bytes': estimatedBytes,
      };

  static SyncV11InFlightEntry fromJson(Map<String, dynamic> json) {
    final env = SyncEnvelope.fromJson(
      (json['envelope'] as Map).cast<String, dynamic>(),
    );
    final rawBytes = json['estimated_bytes'];
    final estimatedBytes = rawBytes is num
        ? rawBytes.toInt()
        : utf8.encode(jsonEncode(env.toJson())).length;
    return SyncV11InFlightEntry(
      envelope: env,
      postedAtMs: (json['posted_at_ms'] as num?)?.toInt() ?? 0,
      estimatedBytes: estimatedBytes,
    );
  }
}

/// Snapshot of the last `peer_info` payload we sent, used to detect changes.
class SyncLocalPeerInfoSnapshot {
  final List<String> entityTypes;
  final bool chunks;
  final bool initialSyncDone;
  final int version;

  const SyncLocalPeerInfoSnapshot({
    required this.entityTypes,
    required this.chunks,
    required this.initialSyncDone,
    required this.version,
  });

  bool matchesContent({
    required List<String> entityTypes,
    required bool chunks,
    required bool initialSyncDone,
  }) {
    if (this.chunks != chunks || this.initialSyncDone != initialSyncDone) {
      return false;
    }
    if (this.entityTypes.length != entityTypes.length) {
      return false;
    }
    for (var i = 0; i < entityTypes.length; i++) {
      if (this.entityTypes[i] != entityTypes[i]) {
        return false;
      }
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
        'entity_types': entityTypes,
        'chunks': chunks,
        'initial_sync_done': initialSyncDone,
        'version': version,
      };

  static SyncLocalPeerInfoSnapshot fromJson(Map<String, dynamic> json) =>
      SyncLocalPeerInfoSnapshot(
        entityTypes: [
          for (final item in (json['entity_types'] as List? ?? const []))
            if (item is String) item,
        ],
        chunks: json['chunks'] == true,
        initialSyncDone: json['initial_sync_done'] == true,
        version: (json['version'] as num?)?.toInt() ?? 1,
      );
}

/// In-memory representation of `sync_v11_state.json`.
class SyncV11State {
  int schemaVersion;
  String? pairedRoom;
  Map<String, dynamic>? peerInfoPayload;
  SyncLocalPeerInfoSnapshot? lastSentPeerInfo;
  bool initialSyncDone;
  final Set<String> completedInitialSyncTypes;
  final List<SyncV11OutboxEntry> outbox;
  final List<SyncV11InFlightEntry> inFlight;

  SyncV11State({
    this.schemaVersion = syncV11SchemaVersion,
    this.pairedRoom,
    this.peerInfoPayload,
    this.lastSentPeerInfo,
    this.initialSyncDone = false,
    Set<String>? completedInitialSyncTypes,
    List<SyncV11OutboxEntry>? outbox,
    List<SyncV11InFlightEntry>? inFlight,
  })  : completedInitialSyncTypes = completedInitialSyncTypes ?? {},
        outbox = outbox ?? [],
        inFlight = inFlight ?? [];

  SyncPeerInfo? get peerInfo {
    final raw = peerInfoPayload;
    if (raw == null) return null;
    try {
      return SyncPeerInfo.fromPayload(raw);
    } catch (_) {
      return null;
    }
  }

  int get inFlightBytes =>
      inFlight.fold<int>(0, (sum, entry) => sum + entry.estimatedBytes);

  bool canSendNext(int nextBytes) =>
      inFlight.length < syncV11MaxPendingMessages &&
      inFlightBytes + nextBytes <= syncV11MaxPendingBytes;

  void resetForNewRoom(String roomDigest) {
    pairedRoom = roomDigest;
    peerInfoPayload = null;
    lastSentPeerInfo = null;
    initialSyncDone = false;
    completedInitialSyncTypes.clear();
    outbox.clear();
    inFlight.clear();
  }

  /// Clears room-scoped sync state (e.g. after restoring a backup) without
  /// deleting user data or tombstones (§9.3).
  void clearPairingState() {
    pairedRoom = null;
    peerInfoPayload = null;
    lastSentPeerInfo = null;
    initialSyncDone = false;
    completedInitialSyncTypes.clear();
    outbox.clear();
    inFlight.clear();
  }

  /// Whether first-encounter initial sync is already complete for [entityType].
  ///
  /// Preserves backward compatibility with legacy `sync_v11_state.json` files
  /// where `initial_sync_done` is already `true` without per-type entries.
  bool isInitialSyncCompletedFor(String entityType) =>
      initialSyncDone || completedInitialSyncTypes.contains(entityType);

  /// Records that [entityType] finished its initial sync and promotes
  /// [initialSyncDone] to `true` only once all enabled first-encounter entity
  /// types advertised in [advertisedEntityTypes] have completed.
  bool markInitialSyncCompletedFor(
    String entityType, {
    required Iterable<String> advertisedEntityTypes,
  }) {
    completedInitialSyncTypes.add(entityType);
    final requiredTypes = <String>{
      for (final type in advertisedEntityTypes)
        if (syncV11FirstEncounterEntityTypes.contains(type)) type,
    };
    if (syncV11FirstEncounterEntityTypes.contains(entityType)) {
      requiredTypes.add(entityType);
    }
    if (requiredTypes.every(completedInitialSyncTypes.contains)) {
      initialSyncDone = true;
    }
    return initialSyncDone;
  }

  /// Records a received `peer_info` payload if its `version` is strictly newer.
  bool recordPeerInfo(SyncPeerInfo incoming) {
    final current = peerInfo;
    if (current != null && incoming.version <= current.version) {
      return false;
    }
    peerInfoPayload = incoming.toPayload();
    return true;
  }

  /// Enqueues or replaces the pending v1.1 envelope for `(entity_type, entity_id)`.
  ///
  /// Enforces a single pending version per entity in the outbox (§9.3), while
  /// keeping sibling parts of the same chunked `mutation_id` together (§9.2).
  void upsertOutbox(SyncEnvelope envelope, {required int queuedAtMs}) {
    final bytes = utf8.encode(jsonEncode(envelope.toJson())).length;
    final entry = SyncV11OutboxEntry(
      envelope: envelope,
      queuedAtMs: queuedAtMs,
      estimatedBytes: bytes,
    );
    final chunkIndex = envelope.chunk?['index'];
    if (chunkIndex is int) {
      outbox.removeWhere(
        (existing) =>
            existing.entityType == envelope.entityType &&
            existing.entityId == envelope.entityId &&
            existing.mutationId != envelope.mutationId,
      );
      final idx = outbox.indexWhere(
        (existing) =>
            existing.entityType == envelope.entityType &&
            existing.entityId == envelope.entityId &&
            existing.mutationId == envelope.mutationId &&
            existing.envelope.chunk?['index'] == chunkIndex,
      );
      if (idx >= 0) {
        outbox[idx] = entry;
      } else {
        outbox.add(entry);
      }
      return;
    }

    outbox.removeWhere(
      (existing) =>
          existing.entityType == envelope.entityType &&
          existing.entityId == envelope.entityId &&
          existing.envelope.chunk != null,
    );
    final idx = outbox.indexWhere(
      (existing) =>
          existing.entityType == envelope.entityType &&
          existing.entityId == envelope.entityId,
    );
    if (idx >= 0) {
      outbox[idx] = entry;
    } else {
      outbox.add(entry);
    }
  }

  /// Reconciles `inFlight` when `GET /stats` observes zero pending for the peer.
  ///
  /// Entries observed before 30 days are confirmed delivered and removed.
  /// Entries at or past 30 days may have expired on the relay without being
  /// read, so they are re-queued into [outbox] with a fresh `mutation_id` (§9.3).
  /// Chunked sets preserve their `chunk` metadata and share one new
  /// `mutation_id` across all parts of the same original set (§9.2).
  /// The original `updated_at` is kept and an entry followed by a newer mutation
  /// of the same entity is dropped: a resend must never beat a newer edit.
  int reconcileDeliveredOnZeroPending({
    required int nowMs,
    required String Function() uuidGenerator,
  }) {
    var requeued = 0;
    final newMutationIdsByOld = <String, String>{};
    for (final (i, entry) in inFlight.indexed) {
      final superseded = inFlight.skip(i + 1).any(
            (later) =>
                later.entityType == entry.entityType &&
                later.entityId == entry.entityId &&
                later.mutationId != entry.mutationId,
          );
      if (entry.isExpiredAt(nowMs) && !superseded) {
        final mappedNewId = newMutationIdsByOld[entry.mutationId];
        final hasNewerPending = outbox.any(
          (queued) =>
              queued.entityType == entry.entityType &&
              queued.entityId == entry.entityId &&
              (mappedNewId == null || queued.mutationId != mappedNewId),
        );
        if (!hasNewerPending) {
          final old = entry.envelope;
          final nextMutationId = old.chunk != null
              ? newMutationIdsByOld.putIfAbsent(old.mutationId, uuidGenerator)
              : uuidGenerator();
          final resent = SyncEnvelope(
            contractVersion: old.contractVersion,
            mutationId: nextMutationId,
            deviceId: old.deviceId,
            originRole: old.originRole,
            entityType: old.entityType,
            entityId: old.entityId,
            baseVersion: old.baseVersion,
            newVersion: old.newVersion,
            updatedAt: old.updatedAt,
            payload: old.payload,
            chunk: old.chunk == null
                ? null
                : Map<String, dynamic>.from(old.chunk!),
          );
          upsertOutbox(resent, queuedAtMs: nowMs);
          requeued++;
        }
      }
      // Confirmed (age < 30d) or handled above: remove from inFlight.
    }
    inFlight.clear();
    return requeued;
  }

  Map<String, dynamic> toJson() {
    final sortedCompleted = completedInitialSyncTypes.toList()..sort();
    return {
      'schema_version': schemaVersion,
      'paired_room': pairedRoom,
      'peer_info': peerInfoPayload,
      'last_sent_peer_info': lastSentPeerInfo?.toJson(),
      'initial_sync_done': initialSyncDone,
      if (sortedCompleted.isNotEmpty)
        'completed_initial_sync_types': sortedCompleted,
      'outbox': [for (final entry in outbox) entry.toJson()],
      'in_flight': [for (final entry in inFlight) entry.toJson()],
    };
  }

  static SyncV11State fromJson(Map<String, dynamic> json) {
    final outbox = <SyncV11OutboxEntry>[];
    final rawOutbox = json['outbox'];
    if (rawOutbox is List) {
      for (final raw in rawOutbox) {
        if (raw is Map) {
          outbox.add(
            SyncV11OutboxEntry.fromJson(raw.cast<String, dynamic>()),
          );
        }
      }
    }

    final inFlight = <SyncV11InFlightEntry>[];
    final rawInFlight = json['in_flight'];
    if (rawInFlight is List) {
      for (final raw in rawInFlight) {
        if (raw is Map) {
          inFlight.add(
            SyncV11InFlightEntry.fromJson(raw.cast<String, dynamic>()),
          );
        }
      }
    }

    final completedInitialSyncTypes = <String>{};
    final rawCompleted = json['completed_initial_sync_types'];
    if (rawCompleted is List) {
      for (final item in rawCompleted) {
        if (item is String && item.isNotEmpty) {
          completedInitialSyncTypes.add(item);
        }
      }
    }

    final rawPeerInfo = json['peer_info'];
    final rawLastSent = json['last_sent_peer_info'];

    return SyncV11State(
      schemaVersion:
          (json['schema_version'] as num?)?.toInt() ?? syncV11SchemaVersion,
      pairedRoom: json['paired_room']?.toString(),
      peerInfoPayload:
          rawPeerInfo is Map ? rawPeerInfo.cast<String, dynamic>() : null,
      lastSentPeerInfo: rawLastSent is Map
          ? SyncLocalPeerInfoSnapshot.fromJson(
              rawLastSent.cast<String, dynamic>(),
            )
          : null,
      initialSyncDone: json['initial_sync_done'] == true,
      completedInitialSyncTypes: completedInitialSyncTypes,
      outbox: outbox,
      inFlight: inFlight,
    );
  }
}

/// Generic atomic locked JSON persistence base class for sync state files.
abstract class JsonSyncStateStore<T> {
  const JsonSyncStateStore();

  T createEmpty();
  T fromJson(Map<String, dynamic> json);
  Map<String, dynamic> toJson(T state);

  Future<R> withLock<R>(
    String filePath,
    FutureOr<R> Function() action,
  ) =>
      withFileLock(p.normalize(filePath), action);

  Future<T> readOrInit(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            return fromJson(decoded);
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
    return createEmpty();
  }

  Future<void> writeAtomic(String filePath, T state) async {
    final dir = Directory(p.dirname(filePath));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final tmp = File('$filePath.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await tmp.writeAsString(jsonEncode(toJson(state)), flush: true);
    await tmp.rename(filePath);
  }
}

/// Atomic locked persistence helper for `sync_v11_state.json`.
class SyncV11StateStore extends JsonSyncStateStore<SyncV11State> {
  const SyncV11StateStore();

  String filePathForTodoDir(String todoDir) =>
      p.join(todoDir, syncV11StateFileName);

  @override
  SyncV11State createEmpty() => SyncV11State();

  @override
  SyncV11State fromJson(Map<String, dynamic> json) =>
      SyncV11State.fromJson(json);

  @override
  Map<String, dynamic> toJson(SyncV11State state) => state.toJson();

  /// Enqueues [envelope] into the v1.1 outbox under file lock, resetting
  /// room-scoped state first when [roomDigest] differs from `pairedRoom`.
  Future<void> enqueueEnvelope({
    required String filePath,
    required SyncEnvelope envelope,
    required int queuedAtMs,
    String? roomDigest,
  }) async {
    await withLock(filePath, () async {
      final v11State = await readOrInit(filePath);
      if (roomDigest != null && v11State.pairedRoom != roomDigest) {
        v11State.resetForNewRoom(roomDigest);
      }
      v11State.upsertOutbox(envelope, queuedAtMs: queuedAtMs);
      await writeAtomic(filePath, v11State);
    });
  }
}
