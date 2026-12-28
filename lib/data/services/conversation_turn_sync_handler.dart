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

/// Separate state file for synced persona conversation turns (`F12-08`).
const String conversationTurnSyncStateFileName =
    'sync_conversation_turns_state.json';

const int conversationTurnSyncStateSchemaVersion = 1;

const Set<String> _validSenders = {'user', 'persona'};
const Set<String> _validMessageTypes = {'chat', 'emoji', 'action'};

/// A single append-only conversation turn (`CONTRATO-SYNC.md` §9).
class SyncedConversationTurn {
  final String id;
  final String threadId;
  final String characterId;
  final String sender;
  final String messageType;
  final String content;
  final String createdAt;

  const SyncedConversationTurn({
    required this.id,
    required this.threadId,
    required this.characterId,
    required this.sender,
    required this.messageType,
    required this.content,
    required this.createdAt,
  });

  Map<String, dynamic> toPayload() => {
        'id': id,
        'thread_id': threadId,
        'character_id': characterId,
        'sender': sender,
        'message_type': messageType,
        'content': content,
        'created_at': createdAt,
      };

  static SyncedConversationTurn? fromPayload(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    final threadId = json['thread_id']?.toString().trim() ?? '';
    final characterId = json['character_id']?.toString().trim() ?? '';
    final sender = json['sender']?.toString().trim() ?? '';
    final messageType = json['message_type']?.toString().trim() ?? '';
    final content = json['content']?.toString() ?? '';
    final createdAt = json['created_at']?.toString().trim() ?? '';

    if (id.isEmpty ||
        characterId.isEmpty ||
        threadId != 'chat:$characterId' ||
        !_validSenders.contains(sender) ||
        !_validMessageTypes.contains(messageType) ||
        content.trim().isEmpty ||
        DateTime.tryParse(createdAt) == null) {
      return null;
    }

    return SyncedConversationTurn(
      id: id,
      threadId: threadId,
      characterId: characterId,
      sender: sender,
      messageType: messageType,
      content: content,
      createdAt: createdAt,
    );
  }
}

/// Sync handler for `conversation_turn` (`CONTRATO-SYNC.md` §9, F12-08).
///
/// Append-only, deduplicated by `id` (UUID). Never triggers any LLM/AI call
/// when receiving turns from the Lumen.
class ConversationTurnSyncHandler implements SyncEntityHandler {
  static final Logger _logger = getLogger('ConversationTurnSyncHandler');
  static const Uuid _uuid = Uuid();

  final FileSystemService? _fileServiceOverride;
  final FutureOr<void> Function(SyncEnvelope envelope)? onEnqueueEnvelope;
  final FutureOr<void> Function(SyncedConversationTurn turn)? onTurnReceived;

  ConversationTurnSyncHandler({
    FileSystemService? fileService,
    this.onEnqueueEnvelope,
    this.onTurnReceived,
  }) : _fileServiceOverride = fileService;

  FileSystemService get _fileService =>
      _fileServiceOverride ?? FileSystemService.instance;

  @override
  String get entityType => 'conversation_turn';

  String _stateFilePath(String userId) => p.join(
        _fileService.getLumenNotesPath(userId),
        conversationTurnSyncStateFileName,
      );

  Future<Map<String, SyncedConversationTurn>> _loadTurns(String userId) async {
    final file = File(_stateFilePath(userId));
    if (!await file.exists()) return {};
    try {
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) return {};
      final list = raw['turns'];
      if (list is! List) return {};
      final out = <String, SyncedConversationTurn>{};
      for (final item in list) {
        if (item is Map) {
          final parsed =
              SyncedConversationTurn.fromPayload(item.cast<String, dynamic>());
          if (parsed != null) {
            out[parsed.id] = parsed;
          }
        }
      }
      return out;
    } catch (e) {
      _logger.warning('Failed to read conversation turns state: $e');
      return {};
    }
  }

  Future<void> _saveTurns(
    String userId,
    Map<String, SyncedConversationTurn> turns,
  ) async {
    final file = File(_stateFilePath(userId));
    await file.parent.create(recursive: true);
    final sorted = turns.values.toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    await file.writeAsString(
      jsonEncode({
        'schema_version': conversationTurnSyncStateSchemaVersion,
        'turns': sorted.map((t) => t.toPayload()).toList(),
      }),
    );
  }

  /// Returns all synced turns for [characterId] ordered by `created_at`.
  Future<List<SyncedConversationTurn>> listTurnsForCharacter(
    String userId,
    String characterId,
  ) async {
    final turns = await _loadTurns(userId);
    final filtered = turns.values
        .where((t) => t.characterId == characterId)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return filtered;
  }

  /// Records a local turn and enqueues it for sync to Lumen.
  Future<SyncEnvelope?> enqueueLocalTurn({
    required String userId,
    required String deviceId,
    required String characterId,
    required String sender,
    String messageType = 'chat',
    required String content,
    String? id,
    String? createdAtIso,
  }) async {
    final nowIso = createdAtIso ?? DateTime.now().toUtc().toIso8601String();
    final turnId =
        (id != null && id.trim().isNotEmpty) ? id.trim() : _uuid.v4();
    final turn = SyncedConversationTurn.fromPayload({
      'id': turnId,
      'thread_id': 'chat:$characterId',
      'character_id': characterId,
      'sender': sender,
      'message_type': messageType,
      'content': content,
      'created_at': nowIso,
    });
    if (turn == null) {
      _logger.warning('Invalid local conversation_turn skipped');
      return null;
    }

    final turns = await _loadTurns(userId);
    if (turns.containsKey(turn.id)) {
      return null;
    }
    turns[turn.id] = turn;
    await _saveTurns(userId, turns);

    final envelope = SyncEnvelope(
      contractVersion: 1,
      mutationId: _uuid.v4().replaceAll('-', '').substring(0, 24),
      deviceId: deviceId,
      originRole: 'phone',
      entityType: entityType,
      entityId: turn.id,
      baseVersion: 0,
      newVersion: 1,
      updatedAt: nowIso,
      payload: turn.toPayload(),
    );
    await onEnqueueEnvelope?.call(envelope);
    return envelope;
  }

  @override
  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    if (envelope.payload.containsKey('deleted_at') &&
        envelope.payload['deleted_at'] != null) {
      // Append-only: deletes are not part of conversation_turn.
      return SyncDispatchOutcome.ignored;
    }
    final turn = SyncedConversationTurn.fromPayload(envelope.payload);
    if (turn == null || turn.id != envelope.entityId) {
      return SyncDispatchOutcome.poison;
    }

    final turns = await _loadTurns(context.userId);
    if (turns.containsKey(turn.id)) {
      return SyncDispatchOutcome.ignored;
    }

    turns[turn.id] = turn;
    await _saveTurns(context.userId, turns);
    await onTurnReceived?.call(turn);
    return SyncDispatchOutcome.applied;
  }
}
