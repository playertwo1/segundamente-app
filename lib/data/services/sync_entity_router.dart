import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';

/// Result of dispatching a decoded envelope to an entity handler.
enum SyncDispatchOutcome {
  /// Applied (or updated local state) successfully; record `mutation_id`.
  applied,

  /// Intentionally skipped (e.g. older version or duplicate id); record `mutation_id`.
  ignored,

  /// Valid chunk persisted to disk; waiting for remaining parts before
  /// recording `mutation_id` in `applied_mutations` (§9.2).
  incompleteChunk,

  /// Cannot be applied yet; keep in quarantine without recording `mutation_id`.
  quarantine,

  /// Malformed payload for this handler; treat as poison envelope.
  poison,
}

/// Execution context passed to each [SyncEntityHandler] invocation.
class SyncEntityHandlerContext {
  final String userId;
  final String deviceId;
  final int nowMs;
  final String nowIso;

  const SyncEntityHandlerContext({
    required this.userId,
    required this.deviceId,
    required this.nowMs,
    required this.nowIso,
  });
}

/// Contract implemented by each entity type plugged into the common sync motor.
abstract interface class SyncEntityHandler {
  String get entityType;

  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  );
}

/// Central dispatch registry for sync entity types (`CONTRATO-SYNC.md` §9.1).
///
/// `task` is handled by [TodoSyncService] directly so v1 behavior stays
/// unchanged. New v1.1 types register a [SyncEntityHandler] and must also be
/// present in [enabledEntityTypes] to be advertised or applied.
class SyncEntityRouter {
  final Set<String> enabledEntityTypes;
  final bool chunksSupported;
  final String appName;
  String _appVersion;
  final Map<String, SyncEntityHandler> _handlers = {};

  SyncEntityRouter({
    Set<String> enabledEntityTypes = const {'task'},
    this.chunksSupported = false,
    this.appName = 'segundamente',
    String appVersion = '1.0.0',
    Iterable<SyncEntityHandler> handlers = const [],
  })  : _appVersion = appVersion,
        enabledEntityTypes = Set.unmodifiable({
          'task',
          ...enabledEntityTypes,
        }) {
    for (final handler in handlers) {
      registerHandler(handler);
    }
  }

  /// App version advertised in `peer_info` (§9.1, diagnostic only).
  String get appVersion => _appVersion;

  /// Updates the advertised [appVersion] after asynchronous package lookup.
  void updateAppVersion(String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      _appVersion = trimmed;
    }
  }

  /// Registers or replaces the handler for its [SyncEntityHandler.entityType].
  void registerHandler(SyncEntityHandler handler) {
    _handlers[handler.entityType] = handler;
  }

  /// Whether [entityType] is enabled by its internal feature flag.
  bool isEnabled(String entityType) => enabledEntityTypes.contains(entityType);

  /// Whether any entity type beyond v1 `task` is enabled.
  bool get hasV11TypesEnabled =>
      enabledEntityTypes.any((type) => type != 'task');

  /// Whether [entityType] can be dispatched right now (enabled + handler).
  bool canHandle(String entityType) =>
      entityType != 'task' &&
      isEnabled(entityType) &&
      _handlers.containsKey(entityType);

  /// Returns the registered handler if [entityType] is enabled.
  SyncEntityHandler? handlerFor(String entityType) {
    if (!canHandle(entityType)) return null;
    return _handlers[entityType];
  }

  /// Returns the sorted list of entity types to advertise in `peer_info`.
  ///
  /// Always includes `task`, plus every other enabled type that has a handler
  /// (excluding `peer_info` itself, which is the control envelope).
  List<String> advertisedEntityTypes() {
    final types = <String>{'task'};
    for (final type in enabledEntityTypes) {
      if (type == 'task' || type == 'peer_info') continue;
      if (_handlers.containsKey(type)) {
        types.add(type);
      }
    }
    final sorted = types.toList()..sort();
    return sorted;
  }

  /// Whether an outgoing envelope of [entityType] may be sent to the peer.
  ///
  /// Per `CONTRATO-SYNC.md` §9.1:
  /// - `task` and `peer_info` may always be sent to any app version.
  /// - Without [peerInfo] (old app), v1.1 types wait locally.
  /// - With [peerInfo], only types enabled here and listed in
  ///   [SyncPeerInfo.supportedEntityTypes] may leave.
  bool shouldSendToPeer(String entityType, SyncPeerInfo? peerInfo) {
    if (entityType == 'task' || entityType == 'peer_info') {
      return true;
    }
    if (!isEnabled(entityType)) {
      return false;
    }
    if (peerInfo == null) {
      return false;
    }
    return peerInfo.supportedEntityTypes.contains(entityType);
  }
}
