import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/data/model/chat_artifact.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/jsonl_file_store.dart';
import 'package:memex/data/services/migration_state_service.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/time_context.dart';
import 'package:path/path.dart' as p;
import 'package:synchronized/synchronized.dart';
import 'package:yaml/yaml.dart';

class ChatSessionStorage {
  ChatSessionStorage._({
    FileSystemService? fileService,
    JsonlFileStore? jsonl,
  })  : _injectedFileService = fileService,
        _jsonl = jsonl ?? JsonlFileStore(loggerName: 'ChatSessionJsonl');

  factory ChatSessionStorage.forTesting({
    required FileSystemService fileService,
    JsonlFileStore? jsonl,
  }) {
    return ChatSessionStorage._(
      fileService: fileService,
      jsonl: jsonl,
    );
  }

  static final ChatSessionStorage instance = ChatSessionStorage._();

  static const int storageSchemaVersion = 1;
  static const String metadataFileName = 'metadata.json';
  static const String messagesFileName = 'messages.jsonl';
  static const String legacyArchiveDirName = '_legacy_yaml';
  static const String participantsKey = 'participants';
  static const int _maxParticipants = 4;
  static const String storageSchemaVersionKey = 'storage_schema_version';
  static const String storageMigrationKey = 'chat_sessions_jsonl_v1';
  static const String legacyMessageCountKey =
      'chat_sessions_drop_message_count_v1';

  final _logger = getLogger('ChatSessionStorage');
  final FileSystemService? _injectedFileService;
  final JsonlFileStore _jsonl;
  final Map<String, Future<void>> _migrationFutures = {};
  final Map<String, Lock> _sessionLocks = {};
  final Map<String, Lock> _legacyMigrationLocks = {};
  final Lock _lockMapLock = Lock();

  FileSystemService get _fileService =>
      _injectedFileService ?? FileSystemService.instance;

  Future<void> ensureMigrated(String userId) {
    final rootPath = _sessionsPath(userId);
    final migrationFutureKey = '$userId:$rootPath';
    return _migrationFutures.putIfAbsent(
      migrationFutureKey,
      () async {
        var migrationStateSatisfied = false;
        try {
          migrationStateSatisfied =
              await MigrationStateService.instance.runOnce(
            userId: userId,
            key: storageMigrationKey,
            migrate: () => _scanLegacyYamlSessions(userId),
          );
        } finally {
          if (!migrationStateSatisfied) {
            _migrationFutures.remove(migrationFutureKey);
          }
        }
      },
    );
  }

  Future<bool> sessionExists(String userId, String sessionId) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    return _recoverLegacySessionIfNeeded(userId, sessionId);
  }

  Future<List<Map<String, dynamic>>> listSessionMetadata(String userId) async {
    await ensureMigrated(userId);
    // A one-time migration marker cannot prove that iCloud had materialized
    // every legacy file during the first scan. Re-scan on the comparatively
    // rare session-list path so late YAML files remain recoverable.
    await _scanLegacyYamlSessions(userId);
    await MigrationStateService.instance.runOnce(
      userId: userId,
      key: legacyMessageCountKey,
      migrate: () async {
        final sessionsRoot = Directory(_sessionsPath(userId));
        if (!await sessionsRoot.exists()) return true;
        return _removeLegacyMessageCounts(userId, sessionsRoot);
      },
    );
    final root = Directory(_sessionsPath(userId));
    if (!await root.exists()) return const [];

    final rootPath = root.path;
    final scanResult = await _runSessionMetadataScanInIsolate(rootPath);

    for (final (path, error, stackTrace) in scanResult.warnings) {
      _logger.warning(
        'Failed to load chat session metadata: $path',
        error,
        stackTrace.isEmpty ? null : StackTrace.fromString(stackTrace),
      );
    }

    final result = scanResult.sessions;
    if (scanResult.missingPreviewSessionIds.isNotEmpty) {
      final sessionsById = {
        for (final metadata in result)
          metadata['session_id'] as String: metadata,
      };
      const maxPreviewConcurrency = 8;
      final missingIds = scanResult.missingPreviewSessionIds;
      for (var i = 0; i < missingIds.length; i += maxPreviewConcurrency) {
        final end = i + maxPreviewConcurrency > missingIds.length
            ? missingIds.length
            : i + maxPreviewConcurrency;
        final batch = missingIds.sublist(i, end);
        await Future.wait(
          batch.map((sessionId) async {
            try {
              final preview = await lastMessagePreview(userId, sessionId);
              if (preview != null) {
                sessionsById[sessionId]?['last_message_preview'] = preview;
              }
            } catch (e, st) {
              _logger.warning(
                'Failed to load last message preview for chat session: $sessionId',
                e,
                st,
              );
            }
          }),
        );
      }
    }

    return result;
  }

  Future<Map<String, dynamic>> loadMetadata(
    String userId,
    String sessionId,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final file = _metadataFile(userId, sessionId);
    if (!await _recoverLegacySessionIfNeeded(userId, sessionId)) {
      throw StateError('Session not found: $sessionId');
    }
    return _readMetadataFile(file);
  }

  Future<List<Map<String, dynamic>>> loadMessages(
    String userId,
    String sessionId,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(
      () => _readMessagesFile(_messagesFile(userId, sessionId)),
    );
  }

  Future<ChatSessionMessagePage> loadMessagePage(
    String userId,
    String sessionId, {
    int? limit,
    String? beforeCursor,
  }) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final messagesFile = _messagesFile(userId, sessionId);

      if (limit == null || limit <= 0) {
        final messages = await _readMessagesFile(messagesFile);
        return ChatSessionMessagePage(
          messages: messages,
          olderCursor: null,
          limit: limit,
          beforeCursor: beforeCursor,
        );
      }

      final linePage = await _readMessageTurnGroupsBefore(
        messagesFile,
        limit: limit,
        beforeCursor: beforeCursor,
      );
      final messages = linePage.lines.map((line) => line.message).toList();

      return ChatSessionMessagePage(
        messages: messages,
        olderCursor: linePage.olderCursor,
        limit: limit,
        beforeCursor: beforeCursor,
      );
    });
  }

  Future<Map<String, dynamic>> loadSessionData(
    String userId,
    String sessionId,
  ) async {
    final metadata = await loadMetadata(userId, sessionId);
    final messages = await loadMessages(userId, sessionId);
    return {
      ...metadata,
      'messages': messages,
    };
  }

  Future<void> createSession({
    required String userId,
    required String sessionId,
    required Map<String, dynamic> metadata,
    List<Map<String, dynamic>> messages = const [],
    bool overwrite = false,
  }) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    await lock.synchronized(() async {
      final dir = _sessionDir(userId, sessionId);
      final metadataFile = _metadataFile(userId, sessionId);
      if (!overwrite && await metadataFile.exists()) {
        throw StateError('Session already exists: $sessionId');
      }

      await dir.create(recursive: true);
      final normalizedMessages = messages.map(_normalizeMessage).toList();
      await _writeMessagesFile(
        _messagesFile(userId, sessionId),
        normalizedMessages,
      );
      final nextMetadata = _normalizeMetadataForWrite(
        metadata,
        sessionId: sessionId,
        messages: normalizedMessages,
      );
      await _writeJsonFile(metadataFile, nextMetadata);
    });
  }

  Future<Map<String, dynamic>> updateMetadata(
    String userId,
    String sessionId,
    Map<String, dynamic> Function(Map<String, dynamic> metadata) update,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final metadataFile = _metadataFile(userId, sessionId);
      if (!await metadataFile.exists()) {
        throw StateError('Session not found: $sessionId');
      }
      final current = await _readMetadataFile(metadataFile);
      final next = _normalizeMetadataForWrite(
        update(Map<String, dynamic>.from(current)),
        sessionId: sessionId,
      );
      await _writeJsonFile(metadataFile, next);
      return next;
    });
  }

  Future<Map<String, dynamic>?> appendMessage({
    required String userId,
    required String sessionId,
    required Map<String, dynamic> message,
    Map<String, dynamic>? usage,
    bool? isQuickQuery,
    bool skipIfTurnRoleExists = false,
  }) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final metadataFile = _metadataFile(userId, sessionId);
      if (!await metadataFile.exists()) return null;

      final normalizedMessage = _normalizeMessage(message);
      if (skipIfTurnRoleExists) {
        final role = normalizedMessage['role']?.toString();
        final turnId = normalizedMessage['turn_id']?.toString();
        if (role != null &&
            role.isNotEmpty &&
            turnId != null &&
            turnId.isNotEmpty &&
            await _hasMessageForTurnLocked(
              userId,
              sessionId,
              role: role,
              turnId: turnId,
            )) {
          final metadata = await _readMetadataFile(metadataFile);
          return metadata['total_usage'] as Map<String, dynamic>?;
        }
      }

      final messagesFile = _messagesFile(userId, sessionId);
      final insertedBefore = await _insertReplyBeforeNewerQuestion(
        messagesFile,
        normalizedMessage,
      );
      if (!insertedBefore) {
        await _jsonl.append(messagesFile, [normalizedMessage]);
      }

      final metadata = await _readMetadataFile(metadataFile);
      if (!insertedBefore) {
        metadata['last_message_preview'] = previewForMessage(normalizedMessage);
        metadata['last_message_role'] = normalizedMessage['role'];
        metadata['last_message_at'] = normalizedMessage['timestamp'];
      }

      _rememberParticipants(metadata, normalizedMessage);

      if (usage != null) {
        metadata['total_usage'] = _addUsage(metadata['total_usage'], usage);
      }

      if (isQuickQuery != null) {
        metadata['is_quick_query'] = isQuickQuery;
      }

      final updatedAt = DateTime.now();
      metadata['updated_at'] = updatedAt.toIso8601String();
      metadata['updated_at_local'] = formatLocalDateTimeWithZone(updatedAt);
      metadata['updated_at_unix_seconds'] = unixSecondsFromDateTime(updatedAt);

      final nextMetadata = _normalizeMetadataForWrite(
        metadata,
        sessionId: sessionId,
      );
      await _writeJsonFile(metadataFile, nextMetadata);
      return nextMetadata['total_usage'] as Map<String, dynamic>?;
    });
  }

  /// Stores an assistant [reply] right after its own turn when the user sent
  /// another message while it was being written. Returns false when there is no
  /// newer question, so the caller appends as usual.
  Future<bool> _insertReplyBeforeNewerQuestion(
    File messagesFile,
    Map<String, dynamic> reply,
  ) async {
    final turnId = reply['turn_id']?.toString() ?? '';
    if (reply['role'] != 'ai' || turnId.isEmpty) return false;
    if (!await messagesFile.exists()) return false;

    final lines = const LineSplitter().convert(
      await messagesFile.readAsString(),
    );
    int? newerQuestion;
    var foundTurn = false;
    for (var i = lines.length - 1; i >= 0 && !foundTurn; i--) {
      final Map<String, dynamic> row;
      try {
        row = Map<String, dynamic>.from(jsonDecode(lines[i]) as Map);
      } catch (_) {
        continue; // Unreadable rows are kept as they are.
      }
      if (row['role'] != 'user') continue;
      if (row['turn_id']?.toString() == turnId) {
        foundTurn = true;
      } else {
        newerQuestion = i;
      }
    }
    if (!foundTurn || newerQuestion == null) return false;

    lines.insert(newerQuestion, jsonEncode(reply));
    await _replaceLines(messagesFile, lines);
    return true;
  }

  /// Temp file plus rename: a crash never leaves half a conversation.
  Future<void> _replaceLines(File file, List<String> lines) async {
    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsString('${lines.join('\n')}\n', flush: true);
    await tempFile.rename(file.path);
  }

  /// Rewrites the saved assistant reply of [turnId] in place with [changes],
  /// keeping its position, so a message sent meanwhile stays after it. [usage]
  /// is the whole turn's usage and replaces what the row had counted. Returns
  /// the session usage, or null when the turn has no saved reply.
  Future<Map<String, dynamic>?> updateAssistantMessage({
    required String userId,
    required String sessionId,
    required String turnId,
    required Map<String, dynamic> changes,
    required Map<String, dynamic> usage,
  }) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final metadataFile = _metadataFile(userId, sessionId);
      final messagesFile = _messagesFile(userId, sessionId);
      if (!await metadataFile.exists() || !await messagesFile.exists()) {
        return null;
      }

      final lines = const LineSplitter().convert(
        await messagesFile.readAsString(),
      );
      for (var i = lines.length - 1; i >= 0; i--) {
        final Map<String, dynamic> row;
        try {
          row = Map<String, dynamic>.from(jsonDecode(lines[i]) as Map);
        } catch (_) {
          continue; // Unreadable rows are kept as they are.
        }
        if (row['role'] != 'ai' || row['turn_id']?.toString() != turnId) {
          continue;
        }

        final updated = _normalizeMessage({...row, ...changes, 'usage': usage});
        lines[i] = jsonEncode(updated);
        await _replaceLines(messagesFile, lines);

        final metadata = await _readMetadataFile(metadataFile);
        metadata['total_usage'] = _addUsage(
          _addUsage(metadata['total_usage'], row['usage'], sign: -1),
          usage,
        );
        if (i == lines.length - 1) {
          metadata['last_message_preview'] = previewForMessage(updated);
        }
        _rememberParticipants(metadata, updated);
        final nextMetadata = _normalizeMetadataForWrite(
          metadata,
          sessionId: sessionId,
        );
        await _writeJsonFile(metadataFile, nextMetadata);
        return nextMetadata['total_usage'] as Map<String, dynamic>?;
      }
      return null;
    });
  }

  static Map<String, dynamic> _addUsage(
    dynamic total,
    dynamic usage, {
    int sign = 1,
  }) {
    final base = total is Map ? total : const {};
    final added = usage is Map ? usage : const {};
    return {
      for (final key in const [
        'prompt_tokens',
        'completion_tokens',
        'cached_tokens',
        // Same base as the totals above, or the cache rate shown would be the
        // last turn's over the whole conversation's tokens.
        'effective_prompt_tokens',
        'cached_tokens_for_rate',
        'total_tokens',
      ])
        key: _intValue(base[key]) + sign * _intValue(added[key]),
      'total_cost': _doubleValue(base['total_cost']) +
          sign * _doubleValue(added['total_cost']),
    };
  }

  Future<bool> hasUserMessageForTurn(
    String userId,
    String sessionId,
    String turnId,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(
      () => _hasMessageForTurnLocked(
        userId,
        sessionId,
        role: 'user',
        turnId: turnId,
      ),
    );
  }

  Future<bool> hasAssistantMessageForTurn(
    String userId,
    String sessionId,
    String turnId,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(
      () => _hasMessageForTurnLocked(
        userId,
        sessionId,
        role: 'ai',
        turnId: turnId,
      ),
    );
  }

  Future<bool> _hasMessageForTurnLocked(
    String userId,
    String sessionId, {
    required String role,
    required String turnId,
  }) async {
    if (turnId.isEmpty) return false;
    const batchSize = 100;
    final file = _messagesFile(userId, sessionId);
    String? cursor;

    while (true) {
      final page = await _readMessageTurnGroupsBefore(
        file,
        limit: batchSize,
        beforeCursor: cursor,
      );
      final lines = page.lines;
      if (lines.isEmpty) return false;
      for (final line in lines.reversed) {
        final decoded = line.message;
        if (decoded['role'] == role &&
            decoded['turn_id']?.toString() == turnId) {
          return true;
        }
      }
      if (!page.hasMore) return false;
      cursor = page.olderCursor;
    }
  }

  /// Loads the latest persisted revision of every artifact produced by a turn.
  ///
  /// Artifact messages are append-only, so this projection also repairs
  /// legacy sessions that contain duplicate revisions when they are reopened.
  Future<List<ChatArtifact>> loadArtifactsForTurn(
    String userId,
    String sessionId,
    String turnId,
  ) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final messages =
          await _readMessagesFile(_messagesFile(userId, sessionId));
      final latestByIdentity = <String, ChatArtifact>{};
      for (final message in messages) {
        if (message['turn_id']?.toString() != turnId) continue;
        final rawArtifacts = message['artifacts'];
        if (rawArtifacts is! List) continue;
        for (final rawArtifact in rawArtifacts) {
          if (rawArtifact is! Map) continue;
          final artifact = ChatArtifact.fromJson(
            Map<String, dynamic>.from(rawArtifact),
          );
          if (artifact == null) continue;
          latestByIdentity[artifact.identityKey] = artifact;
        }
      }
      return List<ChatArtifact>.unmodifiable(latestByIdentity.values);
    });
  }

  Future<String?> lastMessagePreview(String userId, String sessionId) async {
    _validateSessionId(sessionId);
    final lock = await _lockFor(userId, sessionId);
    return lock.synchronized(() async {
      final messagesFile = _messagesFile(userId, sessionId);
      final page = await _readMessageTurnGroupsBefore(messagesFile, limit: 1);
      if (page.lines.isEmpty) return null;
      return previewForMessage(page.lines.last.message);
    });
  }

  Future<void> deleteSession(String userId, String sessionId) async {
    await ensureMigrated(userId);
    _validateSessionId(sessionId);
    final dir = _sessionDir(userId, sessionId);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  String sessionDirectoryPath(String userId, String sessionId) {
    _validateSessionId(sessionId);
    return _sessionDir(userId, sessionId).path;
  }

  String metadataPath(String userId, String sessionId) {
    _validateSessionId(sessionId);
    return _metadataFile(userId, sessionId).path;
  }

  String messagesPath(String userId, String sessionId) {
    _validateSessionId(sessionId);
    return _messagesFile(userId, sessionId).path;
  }

  String legacyYamlPath(String userId, String sessionId) {
    _validateSessionId(sessionId);
    return p.join(_sessionsPath(userId), '$sessionId.yaml');
  }

  static String? previewForMessage(Map<String, dynamic> message) {
    final contentList = message['content'] as List<dynamic>? ?? [];
    final textParts = <String>[];
    var imageCount = 0;
    for (final item in contentList) {
      if (item is Map<String, dynamic> &&
          item['type'] == 'text' &&
          item['text'] != null) {
        textParts.add(item['text'] as String);
      } else if (item is Map<String, dynamic> && item['type'] == 'image_url') {
        imageCount += 1;
      }
    }
    if (textParts.isNotEmpty) {
      final preview = textParts.join(' ');
      return preview.length > 100 ? preview.substring(0, 100) : preview;
    }
    if (imageCount > 0) {
      return 'Sent $imageCount image(s)';
    }
    return null;
  }

  Future<bool> _migrateLegacyYamlSessions(String userId) async {
    final root = Directory(_sessionsPath(userId));
    if (!await root.exists()) {
      await root.create(recursive: true);
      return true;
    }

    var hadFailures = false;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.yaml')) continue;
      try {
        await _migrateLegacyYamlSessionFile(userId, entity);
      } catch (e, st) {
        hadFailures = true;
        _logger.warning(
          'Failed to migrate legacy chat session YAML: ${entity.path}',
          e,
          st,
        );
      }
    }

    return !hadFailures;
  }

  Future<bool> _scanLegacyYamlSessions(String userId) async {
    final lock = await _legacyMigrationLockFor(userId);
    return lock.synchronized(() => _migrateLegacyYamlSessions(userId));
  }

  Future<bool> _recoverLegacySessionIfNeeded(
    String userId,
    String sessionId,
  ) async {
    final metadataFile = _metadataFile(userId, sessionId);
    if (await metadataFile.exists()) return true;

    final lock = await _legacyMigrationLockFor(userId);
    return lock.synchronized(() async {
      if (await metadataFile.exists()) return true;

      final legacyFile = File(legacyYamlPath(userId, sessionId));
      if (!await legacyFile.exists()) return false;

      await _migrateLegacyYamlSessionFile(userId, legacyFile);
      return metadataFile.exists();
    });
  }

  Future<bool> _removeLegacyMessageCounts(String userId, Directory root) async {
    var succeeded = true;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final sessionId = p.basename(entity.path);
      if (sessionId.startsWith('_') || !_isSafeSessionId(sessionId)) continue;
      final metadataFile = File(p.join(entity.path, metadataFileName));
      if (!await metadataFile.exists()) continue;
      try {
        final metadata = await _readMetadataFile(metadataFile);
        if (!metadata.containsKey('message_count')) continue;
        metadata.remove('message_count');
        await _writeJsonFile(
          metadataFile,
          _normalizeMetadataForWrite(metadata, sessionId: sessionId),
        );
      } catch (e, st) {
        succeeded = false;
        _logger.warning(
          'Failed to remove legacy chat message count for $userId/$sessionId',
          e,
          st,
        );
      }
    }
    return succeeded;
  }

  Future<void> _migrateLegacyYamlSessionFile(
    String userId,
    File legacyFile,
  ) async {
    final rawContent = await legacyFile.readAsString();
    final doc = loadYaml(rawContent);
    final decoded = jsonDecode(jsonEncode(doc));
    if (decoded is! Map) {
      throw const FormatException('Legacy chat session YAML is not a map');
    }

    final sessionData = Map<String, dynamic>.from(decoded);
    final fileSessionId = p.basenameWithoutExtension(legacyFile.path);
    final rawSessionId = _stringOrNull(sessionData['session_id']);
    final sessionId =
        _isSafeSessionId(rawSessionId) ? rawSessionId! : fileSessionId;
    _validateSessionId(sessionId);
    sessionData['session_id'] = sessionId;
    ChatArtifactSessionMigration.migrateSessionData(sessionData);
    _backfillSessionTimeContext(sessionData);

    final rawMessages = sessionData['messages'];
    final messages = <Map<String, dynamic>>[];
    if (rawMessages is List) {
      for (final raw in rawMessages) {
        if (raw is Map) {
          messages.add(_normalizeMessage(Map<String, dynamic>.from(raw)));
        }
      }
    }

    final metadata = Map<String, dynamic>.from(sessionData)..remove('messages');
    final dir = _sessionDir(userId, sessionId);
    final metadataFile = _metadataFile(userId, sessionId);
    if (!await metadataFile.exists()) {
      await dir.create(recursive: true);
      await _writeMessagesFile(_messagesFile(userId, sessionId), messages);
      await _writeJsonFile(
        metadataFile,
        _normalizeMetadataForWrite(
          metadata,
          sessionId: sessionId,
          messages: messages,
        ),
      );
    }

    await _archiveLegacyYaml(userId, legacyFile);
    _logger.info('Recovered legacy chat session $userId/$sessionId');
  }

  Future<void> _archiveLegacyYaml(String userId, File legacyFile) async {
    final archiveDir =
        Directory(p.join(_sessionsPath(userId), legacyArchiveDirName));
    await archiveDir.create(recursive: true);
    var target = File(p.join(archiveDir.path, p.basename(legacyFile.path)));
    if (await target.exists()) {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      target = File(p.join(
        archiveDir.path,
        '${p.basenameWithoutExtension(legacyFile.path)}.$stamp.yaml',
      ));
    }
    try {
      await legacyFile.rename(target.path);
    } catch (_) {
      await legacyFile.copy(target.path);
      await legacyFile.delete();
    }
  }

  Future<List<Map<String, dynamic>>> _readMessagesFile(File file) async {
    // Tail recovery may truncate an interrupted append. Public callers hold
    // the session lock so a live append can never be mistaken for crash debris.
    return _jsonl.readAllRecoveringTail(file);
  }

  Future<_MessageLinePage> _readMessageTurnGroupsBefore(
    File file, {
    required int limit,
    String? beforeCursor,
  }) async {
    if (limit <= 0) {
      return const _MessageLinePage(lines: [], olderCursor: null);
    }

    final parsedCursor = int.tryParse(beforeCursor ?? '');
    if (parsedCursor != null && parsedCursor <= 0) {
      return const _MessageLinePage(lines: [], olderCursor: null);
    }

    final collectedReversed = <_MessageLineRecord>[];
    var groupCount = 0;
    String? currentGroupKey;
    var hasOlderGroup = false;

    await _jsonl.scanLinesBackwards(
      file,
      beforeOffset: parsedCursor,
      onLine: (startOffset, lineBytes) {
        final end = lineBytes.isNotEmpty && lineBytes.last == 0x0D
            ? lineBytes.length - 1
            : lineBytes.length;
        if (end <= 0) return true;

        final Map<String, dynamic> message;
        try {
          final text = utf8.decode(
            end == lineBytes.length ? lineBytes : lineBytes.sublist(0, end),
          );
          if (text.trim().isEmpty) return true;
          final decoded = jsonDecode(text);
          if (decoded is! Map) {
            _logger.warning(
              'Skipping non-object chat message JSONL page line at $startOffset',
            );
            return true;
          }
          message = Map<String, dynamic>.from(decoded);
        } catch (e) {
          _logger.warning('Failed to parse chat message JSONL page line: $e');
          return true;
        }

        final turnId = _stringOrNull(message['turn_id']);
        final groupKey = turnId != null ? 'turn:$turnId' : 'line:$startOffset';

        if (currentGroupKey != groupKey) {
          if (groupCount == limit) {
            hasOlderGroup = true;
            return false;
          }
          groupCount++;
          currentGroupKey = groupKey;
        }

        collectedReversed.add(
          _MessageLineRecord(startOffset: startOffset, message: message),
        );
        return true;
      },
    );

    if (collectedReversed.isEmpty) {
      return const _MessageLinePage(lines: [], olderCursor: null);
    }

    final lines = collectedReversed.reversed.toList(growable: false);
    final olderCursor = hasOlderGroup && lines.first.startOffset > 0
        ? lines.first.startOffset.toString()
        : null;
    return _MessageLinePage(lines: lines, olderCursor: olderCursor);
  }

  Future<void> _writeMessagesFile(
    File file,
    List<Map<String, dynamic>> messages,
  ) async {
    await file.parent.create(recursive: true);
    final content =
        messages.isEmpty ? '' : '${messages.map(jsonEncode).join('\n')}\n';
    await file.writeAsString(content, encoding: utf8, flush: true);
  }

  Future<Map<String, dynamic>> _readMetadataFile(File file) async {
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw FormatException('Chat session metadata is not a map: ${file.path}');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _writeJsonFile(File file, Map<String, dynamic> data) async {
    await file.parent.create(recursive: true);
    final tempFile = File('${file.path}.tmp');
    const encoder = JsonEncoder.withIndent('  ');
    await tempFile.writeAsString(
      '${encoder.convert(_jsonSafe(data))}\n',
      encoding: utf8,
      flush: true,
    );
    await tempFile.rename(file.path);
  }

  /// Keeps which personas spoke, latest first, so the conversation list can
  /// show their portraits without reading the messages.
  static void _rememberParticipants(
    Map<String, dynamic> metadata,
    Map<String, dynamic> message,
  ) {
    final segments = DiscussionSegment.listFromJson(
      message[DiscussionSegment.storageKey],
    );
    if (segments == null) return;
    final ids = <String>{
      for (final segment in segments.reversed)
        if (segment.authorId?.isNotEmpty ?? false) segment.authorId!,
      ...?(metadata[participantsKey] as List?)?.whereType<String>(),
    };
    if (ids.isNotEmpty) {
      metadata[participantsKey] = ids.take(_maxParticipants).toList();
    }
  }

  Map<String, dynamic> _normalizeMetadataForWrite(
    Map<String, dynamic> metadata, {
    required String sessionId,
    List<Map<String, dynamic>>? messages,
  }) {
    final next = Map<String, dynamic>.from(metadata)
      ..remove('messages')
      ..remove('message_count')
      ..['session_id'] = sessionId
      ..[storageSchemaVersionKey] = storageSchemaVersion
      ..['messages_file'] = messagesFileName
      ..[ChatArtifactSessionMigration.schemaVersionKey] =
          ChatArtifact.schemaVersion;

    final now = DateTime.now().toIso8601String();
    next['created_at'] ??= now;
    next['updated_at'] ??= next['created_at'];
    _backfillSessionTimeContext(next);
    if (messages != null) {
      final preview =
          messages.isEmpty ? null : previewForMessage(messages.last);
      if (preview == null) {
        next.remove('last_message_preview');
      } else {
        next['last_message_preview'] = preview;
      }
      if (messages.isNotEmpty) {
        next['last_message_role'] = messages.last['role'];
        next['last_message_at'] = messages.last['timestamp'];
      }
    }
    return Map<String, dynamic>.from(_jsonSafe(next) as Map);
  }

  static Map<String, dynamic> _normalizeMessage(Map<String, dynamic> message) {
    final next = Map<String, dynamic>.from(message);
    final parsed = tryParseDateTime(next['timestamp']);
    if (parsed != null) {
      next['local_time'] ??= formatLocalDateTimeWithZone(parsed);
      next['unix_seconds'] ??= unixSecondsFromDateTime(parsed);
    }
    return Map<String, dynamic>.from(_jsonSafe(next) as Map);
  }

  static void _backfillSessionTimeContext(Map<String, dynamic> sessionData) {
    final createdAt = tryParseDateTime(sessionData['created_at']);
    if (createdAt != null) {
      sessionData['created_at_local'] ??= formatLocalDateTimeWithZone(
        createdAt,
      );
      sessionData['created_at_unix_seconds'] ??= unixSecondsFromDateTime(
        createdAt,
      );
    }

    final updatedAt = tryParseDateTime(sessionData['updated_at']);
    if (updatedAt != null) {
      sessionData['updated_at_local'] ??= formatLocalDateTimeWithZone(
        updatedAt,
      );
      sessionData['updated_at_unix_seconds'] ??= unixSecondsFromDateTime(
        updatedAt,
      );
    }
  }

  Future<Lock> _lockFor(String userId, String sessionId) async {
    final rootPath = _sessionsPath(userId);
    return _lockMapLock.synchronized(() {
      return _sessionLocks.putIfAbsent('$rootPath:$sessionId', () => Lock());
    });
  }

  Future<Lock> _legacyMigrationLockFor(String userId) async {
    final rootPath = _sessionsPath(userId);
    return _lockMapLock.synchronized(() {
      return _legacyMigrationLocks.putIfAbsent(rootPath, () => Lock());
    });
  }

  static int _sortTime(Map<String, dynamic> metadata) {
    final unix = metadata['updated_at_unix_seconds'];
    if (unix is num) return unix.toInt();
    final parsed = tryParseDateTime(metadata['updated_at']);
    if (parsed != null) return unixSecondsFromDateTime(parsed);
    return 0;
  }

  String _sessionsPath(String userId) =>
      _fileService.getChatSessionsPath(userId);

  Directory _sessionDir(String userId, String sessionId) {
    return Directory(p.join(_sessionsPath(userId), sessionId));
  }

  File _metadataFile(String userId, String sessionId) {
    return File(p.join(_sessionDir(userId, sessionId).path, metadataFileName));
  }

  File _messagesFile(String userId, String sessionId) {
    return File(p.join(_sessionDir(userId, sessionId).path, messagesFileName));
  }

  static dynamic _jsonSafe(dynamic value) {
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    if (value is DateTime) return value.toIso8601String();
    if (value is List) return value.map(_jsonSafe).toList();
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _jsonSafe(entry.value),
      };
    }
    return value.toString();
  }

  static String? _stringOrNull(dynamic value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  static bool _isSafeSessionId(String? sessionId) {
    if (sessionId == null || sessionId.isEmpty) return false;
    if (sessionId.contains('/') || sessionId.contains('\\')) return false;
    if (sessionId == '.' || sessionId == '..') return false;
    return true;
  }

  static void _validateSessionId(String sessionId) {
    if (!_isSafeSessionId(sessionId)) {
      throw ArgumentError.value(sessionId, 'sessionId', 'invalid session id');
    }
  }

  static int _intValue(dynamic value) {
    return value is num ? value.toInt() : 0;
  }

  static double _doubleValue(dynamic value) {
    return value is num ? value.toDouble() : 0.0;
  }
}

class ChatSessionMessagePage {
  const ChatSessionMessagePage({
    required this.messages,
    required this.olderCursor,
    required this.limit,
    required this.beforeCursor,
  });

  final List<Map<String, dynamic>> messages;
  final String? olderCursor;
  final int? limit;
  final String? beforeCursor;

  bool get hasMoreMessages => olderCursor != null;
}

class _MessageLinePage {
  const _MessageLinePage({
    required this.lines,
    required this.olderCursor,
  });

  final List<_MessageLineRecord> lines;
  final String? olderCursor;

  bool get hasMore => olderCursor != null;
}

class _MessageLineRecord {
  const _MessageLineRecord({
    required this.startOffset,
    required this.message,
  });

  final int startOffset;
  final Map<String, dynamic> message;
}

typedef _SessionMetadataScanResult = ({
  List<Map<String, dynamic>> sessions,
  List<String> missingPreviewSessionIds,
  List<(String path, String error, String stackTrace)> warnings,
});

Future<_SessionMetadataScanResult> _runSessionMetadataScanInIsolate(
  String rootPath,
) {
  return Isolate.run(() => _scanSessionMetadataInIsolate(rootPath));
}

_SessionMetadataScanResult _scanSessionMetadataInIsolate(String rootPath) {
  final root = Directory(rootPath);
  if (!root.existsSync()) {
    return (
      sessions: const <Map<String, dynamic>>[],
      missingPreviewSessionIds: const <String>[],
      warnings: const <(String, String, String)>[],
    );
  }

  final sessions = <Map<String, dynamic>>[];
  final missingPreviewSessionIds = <String>[];
  final warnings = <(String, String, String)>[];

  final List<FileSystemEntity> entities;
  try {
    entities = root.listSync(followLinks: false);
  } on FileSystemException catch (e, st) {
    warnings.add((rootPath, e.toString(), st.toString()));
    return (
      sessions: sessions,
      missingPreviewSessionIds: missingPreviewSessionIds,
      warnings: warnings,
    );
  }

  for (final entity in entities) {
    if (entity is! Directory) continue;
    final name = p.basename(entity.path);
    if (name.startsWith('_')) continue;
    if (!ChatSessionStorage._isSafeSessionId(name)) continue;
    final metadataFile =
        File(p.join(entity.path, ChatSessionStorage.metadataFileName));
    if (!metadataFile.existsSync()) continue;
    try {
      final decoded = jsonDecode(metadataFile.readAsStringSync());
      if (decoded is! Map) {
        throw FormatException(
          'Chat session metadata is not a map: ${metadataFile.path}',
        );
      }
      final metadata = Map<String, dynamic>.from(decoded);
      final sessionId = ChatSessionStorage._stringOrNull(
        metadata['session_id'],
      );
      if (sessionId != name) {
        metadata['session_id'] = name;
      }
      if (metadata['last_message_preview'] == null) {
        missingPreviewSessionIds.add(name);
      }
      sessions.add(metadata);
    } on FormatException catch (e, st) {
      warnings.add((metadataFile.path, e.toString(), st.toString()));
    } on FileSystemException catch (e, st) {
      warnings.add((metadataFile.path, e.toString(), st.toString()));
    } catch (e, st) {
      warnings.add((metadataFile.path, e.toString(), st.toString()));
    }
  }

  sessions.sort((a, b) {
    final bTime = ChatSessionStorage._sortTime(b);
    final aTime = ChatSessionStorage._sortTime(a);
    return bTime.compareTo(aTime);
  });

  return (
    sessions: sessions,
    missingPreviewSessionIds: missingPreviewSessionIds,
    warnings: warnings,
  );
}
