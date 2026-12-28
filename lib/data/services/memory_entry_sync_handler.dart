import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// Separate state file for synced memory entries (`F12-08`).
const String memoryEntrySyncStateFileName = 'sync_memory_entries_state.json';

const int memoryEntrySyncStateSchemaVersion = 1;

/// Synced memory entry payload (`CONTRATO-SYNC.md` §9, F12-08).
///
/// The phone is the source of truth; Lumen is read-only.
class SyncedMemoryEntry {
  final String id;
  final String? characterId;
  final String label;
  final String content;
  final double salience;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  const SyncedMemoryEntry({
    required this.id,
    required this.characterId,
    required this.label,
    required this.content,
    required this.salience,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  static String buildId({String? characterId, required String label}) {
    final trimmedLabel = label.trim();
    final trimmedChar = characterId?.trim() ?? '';
    if (trimmedChar.isEmpty) {
      return 'user:$trimmedLabel';
    }
    return '$trimmedChar:$trimmedLabel';
  }

  Map<String, dynamic> toPayload() => {
        'id': id,
        if (characterId != null) 'character_id': characterId,
        'label': label,
        'content': content,
        'salience': salience,
        'created_at': createdAt,
        'updated_at': updatedAt,
        if (deletedAt != null) 'deleted_at': deletedAt,
      };
}

/// Sync handler for `memory_entry` (`CONTRATO-SYNC.md` §9, F12-08).
///
/// Mirrors the phone's memory entries to Lumen. Because Lumen is read-only
/// for `memory_entry`, any incoming `memory_entry` envelope from Lumen is
/// safely ignored.
class MemoryEntrySyncHandler implements SyncEntityHandler {
  static final Logger _logger = getLogger('MemoryEntrySyncHandler');
  static const Uuid _uuid = Uuid();

  final FileSystemService? _fileServiceOverride;
  final FutureOr<void> Function(SyncEnvelope envelope)? onEnqueueEnvelope;

  MemoryEntrySyncHandler({
    FileSystemService? fileService,
    this.onEnqueueEnvelope,
  }) : _fileServiceOverride = fileService;

  FileSystemService get _fileService =>
      _fileServiceOverride ?? FileSystemService.instance;

  @override
  String get entityType => 'memory_entry';

  String _stateFilePath(String userId) => p.join(
        _fileService.getLumenNotesPath(userId),
        memoryEntrySyncStateFileName,
      );

  Future<Map<String, int>> _loadVersions(String userId) async {
    final file = File(_stateFilePath(userId));
    if (!await file.exists()) return {};
    try {
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return {};
      final versions = raw['versions'];
      if (versions is! Map) return {};
      final out = <String, int>{};
      versions.forEach((key, value) {
        if (value is num) {
          out[key.toString()] = value.toInt();
        }
      });
      return out;
    } catch (e) {
      _logger.warning('Failed to read memory entry sync state: $e');
      return {};
    }
  }

  Future<void> _saveVersions(String userId, Map<String, int> versions) async {
    final file = File(_stateFilePath(userId));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({
        'schema_version': memoryEntrySyncStateSchemaVersion,
        'versions': versions,
      }),
    );
  }

  /// Enqueues an upsert of a memory entry (persona entry or user summary).
  Future<SyncEnvelope?> enqueueMemoryEntry({
    required String userId,
    required String deviceId,
    String? characterId,
    required String label,
    required String content,
    double salience = 1.0,
    String? createdAtIso,
    String? updatedAtIso,
  }) async {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty || content.trim().isEmpty) {
      _logger.warning('Skipping invalid memory_entry (empty label or content)');
      return null;
    }
    final nowIso = updatedAtIso ?? DateTime.now().toUtc().toIso8601String();
    final createdIso = createdAtIso ?? nowIso;
    final id = SyncedMemoryEntry.buildId(
      characterId: characterId,
      label: trimmedLabel,
    );

    final versions = await _loadVersions(userId);
    final prevVersion = versions[id] ?? 0;
    final nextVersion = prevVersion + 1;
    versions[id] = nextVersion;
    await _saveVersions(userId, versions);

    final entry = SyncedMemoryEntry(
      id: id,
      characterId:
          characterId?.trim().isEmpty == true ? null : characterId?.trim(),
      label: trimmedLabel,
      content: content,
      salience: salience.clamp(0.0, 1.0),
      createdAt: createdIso,
      updatedAt: nowIso,
    );

    final envelope = SyncEnvelope(
      contractVersion: 1,
      mutationId: _uuid.v4().replaceAll('-', '').substring(0, 24),
      deviceId: deviceId,
      originRole: 'phone',
      entityType: entityType,
      entityId: id,
      baseVersion: prevVersion,
      newVersion: nextVersion,
      updatedAt: nowIso,
      payload: entry.toPayload(),
    );
    await onEnqueueEnvelope?.call(envelope);
    return envelope;
  }

  /// Enqueues a delete tombstone for a memory entry.
  Future<SyncEnvelope?> enqueueMemoryDelete({
    required String userId,
    required String deviceId,
    String? characterId,
    required String label,
    String? deletedAtIso,
  }) async {
    final trimmedLabel = label.trim();
    if (trimmedLabel.isEmpty) return null;
    final nowIso = deletedAtIso ?? DateTime.now().toUtc().toIso8601String();
    final id = SyncedMemoryEntry.buildId(
      characterId: characterId,
      label: trimmedLabel,
    );

    final versions = await _loadVersions(userId);
    final prevVersion = versions[id] ?? 0;
    final nextVersion = prevVersion + 1;
    versions[id] = nextVersion;
    await _saveVersions(userId, versions);

    final envelope = SyncEnvelope(
      contractVersion: 1,
      mutationId: _uuid.v4().replaceAll('-', '').substring(0, 24),
      deviceId: deviceId,
      originRole: 'phone',
      entityType: entityType,
      entityId: id,
      baseVersion: prevVersion,
      newVersion: nextVersion,
      updatedAt: nowIso,
      payload: {
        'id': id,
        'deleted_at': nowIso,
      },
    );
    await onEnqueueEnvelope?.call(envelope);
    return envelope;
  }

  @override
  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    // Phone is the source of truth for memory_entry; Lumen is read-only (§9).
    return SyncDispatchOutcome.ignored;
  }
}
