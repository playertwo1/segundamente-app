import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:synchronized/synchronized.dart';
import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:uuid/uuid.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/token_usage_utils.dart';
import 'file_system_service.dart';

const int _defaultReadBatchSize = 32;

typedef _ParsedRecordFile = ({
  String baseName,
  String scene,
  String fallbackSceneId,
  bool isJsonl,
});

typedef _CandidateRecordFile = ({
  File file,
  _ParsedRecordFile parsed,
});

_ParsedRecordFile? _parseRecordFileName(String fileName) {
  final bool isJsonl;
  final String baseName;
  if (fileName.endsWith('.jsonl')) {
    isJsonl = true;
    baseName = fileName.substring(0, fileName.length - '.jsonl'.length);
  } else if (fileName.endsWith('.json')) {
    isJsonl = false;
    baseName = fileName.substring(0, fileName.length - '.json'.length);
  } else {
    return null;
  }

  final underscoreIndex = baseName.indexOf('_');
  if (underscoreIndex <= 0 || underscoreIndex >= baseName.length - 1) {
    return null;
  }

  return (
    baseName: baseName,
    scene: baseName.substring(0, underscoreIndex),
    fallbackSceneId: baseName.substring(underscoreIndex + 1),
    isJsonl: isJsonl,
  );
}

Future<Map<String, dynamic>?> _readLegacyJsonRecord(File file) async {
  try {
    final content = await file.readAsString(encoding: utf8);
    final decoded = jsonDecode(content);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(decoded);
  } catch (_) {
    return null;
  }
}

Map<String, dynamic>? _parseJsonlContent(
  String content, {
  required String fallbackScene,
  required String fallbackSceneId,
}) {
  if (content.trim().isEmpty) return null;

  String? scene;
  String? sceneId;
  int? createdAt;
  int? updatedAt;
  final calls = <Map<String, dynamic>>[];

  for (final rawLine in const LineSplitter().convert(content)) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map) continue;
      final map = Map<String, dynamic>.from(decoded);

      scene ??= map['scene'] as String?;
      sceneId ??= map['scene_id'] as String?;

      final rawCall = map['call'];
      final Map<String, dynamic> call;
      if (rawCall is Map) {
        call = Map<String, dynamic>.from(rawCall);
      } else if (map.containsKey('usage') && map.containsKey('agent_name')) {
        call = Map<String, dynamic>.from(map)
          ..remove('scene')
          ..remove('scene_id');
      } else {
        continue;
      }

      calls.add(call);
      final ts = call['timestamp'] as int?;
      if (ts != null) {
        if (createdAt == null || ts < createdAt) createdAt = ts;
        if (updatedAt == null || ts > updatedAt) updatedAt = ts;
      }
    } catch (_) {
      // Skip malformed or truncated line.
    }
  }

  if (calls.isEmpty) return null;

  final nowMicros = DateTime.now().microsecondsSinceEpoch;
  return {
    'scene': scene ?? fallbackScene,
    'scene_id': sceneId ?? fallbackSceneId,
    'created_at': createdAt ?? nowMicros,
    'updated_at': updatedAt ?? createdAt ?? nowMicros,
    'calls': calls,
  };
}

Future<Map<String, dynamic>?> _readJsonlRecord(
  File file, {
  required String fallbackScene,
  required String fallbackSceneId,
}) async {
  try {
    final content = await file.readAsString(encoding: utf8);
    return _parseJsonlContent(
      content,
      fallbackScene: fallbackScene,
      fallbackSceneId: fallbackSceneId,
    );
  } catch (_) {
    return null;
  }
}

Map<String, dynamic> _mergeRecords(
  Map<String, dynamic> first,
  Map<String, dynamic> second,
) {
  final firstCalls = (first['calls'] as List? ?? const [])
      .whereType<Map>()
      .map((c) => Map<String, dynamic>.from(c))
      .toList();
  final secondCalls = (second['calls'] as List? ?? const [])
      .whereType<Map>()
      .map((c) => Map<String, dynamic>.from(c))
      .toList();

  final firstCreated = first['created_at'] as int?;
  final secondCreated = second['created_at'] as int?;
  final int createdAt;
  if (firstCreated != null && secondCreated != null) {
    createdAt = firstCreated < secondCreated ? firstCreated : secondCreated;
  } else {
    createdAt =
        firstCreated ?? secondCreated ?? DateTime.now().microsecondsSinceEpoch;
  }

  final firstUpdated = first['updated_at'] as int?;
  final secondUpdated = second['updated_at'] as int?;
  final int updatedAt;
  if (firstUpdated != null && secondUpdated != null) {
    updatedAt = firstUpdated > secondUpdated ? firstUpdated : secondUpdated;
  } else {
    updatedAt = firstUpdated ?? secondUpdated ?? createdAt;
  }

  return {
    'scene': first['scene'] ?? second['scene'],
    'scene_id': first['scene_id'] ?? second['scene_id'],
    'created_at': createdAt,
    'updated_at': updatedAt,
    'calls': [...firstCalls, ...secondCalls],
  };
}

Future<List<Map<String, dynamic>>> _loadAllRecordsInWorker({
  required String callsDir,
  int? startDateMicros,
  int? endDateMicros,
  String? scene,
  int batchSize = _defaultReadBatchSize,
}) async {
  final dir = Directory(callsDir);
  if (!await dir.exists()) {
    return [];
  }

  final rawCandidates = <_CandidateRecordFile>[];
  await for (final entity in dir.list(recursive: false, followLinks: false)) {
    final fileName = path.basename(entity.path);
    if (fileName.startsWith('.')) continue;

    final parsed = _parseRecordFileName(fileName);
    if (parsed == null) continue;
    if (scene != null && parsed.scene != scene) continue;

    if (entity is File) {
      rawCandidates.add((file: entity, parsed: parsed));
    }
  }

  if (rawCandidates.isEmpty) {
    return [];
  }

  final startDate = startDateMicros != null
      ? DateTime.fromMicrosecondsSinceEpoch(startDateMicros)
      : null;
  final endDate = endDateMicros != null
      ? DateTime.fromMicrosecondsSinceEpoch(endDateMicros)
      : null;

  final filteredCandidates = <_CandidateRecordFile>[];
  if (startDate != null) {
    for (var i = 0; i < rawCandidates.length; i += batchSize) {
      final end = (i + batchSize < rawCandidates.length)
          ? i + batchSize
          : rawCandidates.length;
      final batch = rawCandidates.sublist(i, end);
      final stats = await Future.wait(
        batch.map((candidate) async {
          try {
            return await candidate.file.stat();
          } catch (_) {
            return null;
          }
        }),
      );
      for (var j = 0; j < batch.length; j++) {
        final stat = stats[j];
        if (stat == null || stat.type != FileSystemEntityType.file) continue;
        if (stat.modified.isBefore(startDate)) continue;
        filteredCandidates.add(batch[j]);
      }
    }
  } else {
    filteredCandidates.addAll(rawCandidates);
  }

  if (filteredCandidates.isEmpty) {
    return [];
  }

  final legacyByBaseName = <String, Map<String, dynamic>>{};
  final jsonlByBaseName = <String, Map<String, dynamic>>{};

  for (var i = 0; i < filteredCandidates.length; i += batchSize) {
    final end = (i + batchSize < filteredCandidates.length)
        ? i + batchSize
        : filteredCandidates.length;
    final batch = filteredCandidates.sublist(i, end);

    final loaded = await Future.wait(
      batch.map((candidate) async {
        if (candidate.parsed.isJsonl) {
          return _readJsonlRecord(
            candidate.file,
            fallbackScene: candidate.parsed.scene,
            fallbackSceneId: candidate.parsed.fallbackSceneId,
          );
        } else {
          return _readLegacyJsonRecord(candidate.file);
        }
      }),
    );

    for (var j = 0; j < batch.length; j++) {
      final record = loaded[j];
      if (record == null) continue;
      final candidate = batch[j];
      if (candidate.parsed.isJsonl) {
        jsonlByBaseName[candidate.parsed.baseName] = record;
      } else {
        legacyByBaseName[candidate.parsed.baseName] = record;
      }
    }
  }

  final allBaseNames = <String>{
    ...legacyByBaseName.keys,
    ...jsonlByBaseName.keys,
  };

  final records = <Map<String, dynamic>>[];
  for (final baseName in allBaseNames) {
    final legacyRecord = legacyByBaseName[baseName];
    final jsonlRecord = jsonlByBaseName[baseName];

    final Map<String, dynamic> record;
    if (legacyRecord != null && jsonlRecord != null) {
      record = _mergeRecords(legacyRecord, jsonlRecord);
    } else {
      record = (jsonlRecord ?? legacyRecord)!;
    }

    if (startDate != null || endDate != null) {
      final createdAtMicros = record['created_at'];
      if (createdAtMicros is! int) continue;
      final createdAt = DateTime.fromMicrosecondsSinceEpoch(createdAtMicros);
      if (startDate != null && createdAt.isBefore(startDate)) continue;
      if (endDate != null && createdAt.isAfter(endDate)) continue;
    }

    records.add(record);
  }

  return records;
}

/// LLM call record service.
///
/// Records token usage and related info for all LLM calls.
/// Supports storage by scene (raw input, insight generation, discovery generation, etc.).
class LLMCallRecordService {
  final Logger _logger = getLogger('LLMCallRecordService');
  final _lock = Lock();
  final _uuid = const Uuid();
  FileSystemService get _fileSystem => FileSystemService.instance;

  static LLMCallRecordService? _instance;
  static LLMCallRecordService get instance {
    _instance ??= LLMCallRecordService._();
    return _instance!;
  }

  LLMCallRecordService._();

  /// Returns the directory path for LLM call records.
  String _getLLMCallsPath(String userId) {
    return path.join(
        _fileSystem.getWorkspacePath(userId), '_System', 'llm_calls');
  }

  /// Ensures the directory exists, creating it if necessary.
  Future<void> _ensureDirectory(String dirPath) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
  }

  /// Records a single LLM call (invoked from StatefulAgent's afterLLMResponse callback).
  /// [state] must be passed in because the afterLLMResponse callback runs outside the tool-execution zone.
  ///
  /// ============================================================
  /// Why does AgentCallToolContext.current not work inside afterLLMResponse?
  /// ============================================================
  ///
  /// AgentCallToolContext is implemented via Dart's Zone mechanism and is only available
  /// within the specific execution context where tools run.
  ///
  /// StatefulAgent execution flow:
  /// 1. _runStream() main loop
  /// 2.   -> client.stream() calls the LLM
  /// 3.   -> aggregates response messages
  /// 4.   -> afterLLMResponse() callback ← [not inside a zone; current is null here]
  /// 5.   -> If there are function calls, execute tools:
  /// 6.     -> _executeTools()
  /// 7.       -> runZoned(() => tool.executable()) ← [inside zone here; current is available]
  /// 8.       -> tool execution completes, returns result
  /// 9.   -> continue loop or end
  ///
  /// Key points:
  /// - runZoned is only created when executing tools (see stateful_agent.dart lines 793-803)
  /// - afterLLMResponse is called at line 553, at which point we are not inside any runZoned
  /// - Hence AgentCallToolContext.current returns null inside afterLLMResponse
  ///
  /// ============================================================
  /// When can AgentCallToolContext.current be used?
  /// ============================================================
  ///
  /// ✅ Usable in:
  /// 1. Inside a Tool's executable function
  ///    - e.g. SaveCardTool.tool(), file operation tools
  ///    - e.g. UpdateCardInsight tool, file operation tools, etc.
  ///    - These run inside runZoned when the agent invokes the tool
  ///
  /// ❌ Not usable in:
  /// 1. afterLLMResponse callback (not inside a zone)
  /// 2. beforeCallLLM callback (not inside a zone)
  /// 3. beforeRunAgent / afterRunAgent callbacks (not inside a zone)
  /// 4. Handlers that call tools directly
  ///    - because the handler is not in the agent's tool-execution context
  ///
  /// Workaround:
  /// - In callbacks: use the passed-in parameter (e.g. state) directly.
  /// - In handlers: pass userId and factId explicitly, or use instance.recordCall().
  static Future<void> recordAgentCall({
    required String scene,
    required String agentName,
    String? handlerName,
    required ModelMessage message,
    required AgentState state,
    Object? client,
  }) async {
    if (message.usage == null) {
      return; // No usage data, skip recording
    }

    final metadata = state.metadata;
    final userId = metadata['userId'] as String?;
    final factId = metadata['factId'] as String?;

    if (userId == null || factId == null) {
      return; // Missing required context, skip recording
    }

    await instance.recordCall(
      userId: userId,
      scene: scene,
      sceneId: factId,
      agentName: agentName,
      handlerName: handlerName,
      usage: message.usage!,
      model: message.model,
      client: client,
    );
  }

  /// Records a single LLM call.
  ///
  /// [userId] User ID.
  /// [scene] Scene type: 'input' (raw input), 'insight' (insight generation), 'discovery' (discovery generation), etc.
  /// [sceneId] Scene ID: fact_id, insight_id, discovery_id, etc.
  /// [agentName] Agent name, e.g. 'comment_agent' or 'memex_agent'.
  /// [handlerName] Optional handler name, e.g. 'comment_agent_handler'.
  /// [usage] Token usage for the call.
  /// [model] Model name.
  /// [metadata] Optional extra data (e.g. input/output, call time).
  Future<void> recordCall({
    required String userId,
    required String scene,
    required String sceneId,
    required String agentName,
    String? handlerName,
    required ModelUsage usage,
    required String model,
    Object? client,
    Map<String, dynamic>? metadata,
  }) async {
    return _lock.synchronized(() async {
      try {
        final callsDir = _getLLMCallsPath(userId);
        await _ensureDirectory(callsDir);

        // Generate a safe filename for the append-only JSONL log.
        final safeSceneId = _fileSystem.makeFactIdSafe(sceneId);
        final fileName = '${scene}_$safeSceneId.jsonl';
        final filePath = path.join(callsDir, fileName);

        // Resolve cache semantics from client + original usage.
        final cachedTokensIncludedInPrompt =
            TokenUsageUtils.cachedTokensIncludedInPrompt(
          client: client,
          originalUsage: usage.originalUsage,
        );

        // Append a single JSON line without reading prior calls from disk.
        final callId = _uuid.v4();
        final call = {
          'call_id': callId,
          'agent_name': agentName,
          if (handlerName != null) 'handler_name': handlerName,
          'timestamp': DateTime.now().microsecondsSinceEpoch,
          'model': model,
          'usage': {
            'prompt_tokens': usage.promptTokens,
            'completion_tokens': usage.completionTokens,
            'total_tokens': usage.totalTokens,
            if (usage.model != null) 'model': usage.model,
            'cached_tokens': usage.cachedToken,
            if (cachedTokensIncludedInPrompt != null)
              'cache_tokens_included_in_prompt': cachedTokensIncludedInPrompt,
            'thought_tokens': usage.thoughtToken,
            if (usage.originalUsage != null)
              'original_usage': usage.originalUsage,
          },
          if (metadata != null) 'metadata': metadata,
        };

        final entry = {
          'scene': scene,
          'scene_id': sceneId,
          'call': call,
        };

        await File(filePath).writeAsString(
          '${jsonEncode(entry)}\n',
          mode: FileMode.append,
          encoding: utf8,
          flush: true,
        );

        _logger.fine('Recorded LLM call: $agentName for $scene/$sceneId');
      } catch (e, stack) {
        _logger.severe('Failed to record LLM call: $e', e, stack);
        // Do not rethrow; avoid affecting the main flow.
      }
    });
  }

  /// Returns the LLM call record for the given scene.
  ///
  /// Supports both legacy `.json` scene files and new `.jsonl` logs, merging
  /// them transparently if both exist for the same scene.
  Future<Map<String, dynamic>?> getRecord({
    required String userId,
    required String scene,
    required String sceneId,
  }) async {
    try {
      final callsDir = _getLLMCallsPath(userId);
      final safeSceneId = _fileSystem.makeFactIdSafe(sceneId);
      final basePath = path.join(callsDir, '${scene}_$safeSceneId');
      final jsonFile = File('$basePath.json');
      final jsonlFile = File('$basePath.jsonl');

      final hasJson = await jsonFile.exists();
      final hasJsonl = await jsonlFile.exists();

      if (!hasJson && !hasJsonl) {
        return null;
      }

      final jsonRecord = hasJson ? await _readLegacyJsonRecord(jsonFile) : null;
      final jsonlRecord = hasJsonl
          ? await _readJsonlRecord(
              jsonlFile,
              fallbackScene: scene,
              fallbackSceneId: sceneId,
            )
          : null;

      if (jsonRecord != null && jsonlRecord != null) {
        return _mergeRecords(jsonRecord, jsonlRecord);
      }
      return jsonlRecord ?? jsonRecord;
    } catch (e) {
      _logger.warning('Failed to get LLM call record: $e');
      return null;
    }
  }

  /// Returns all LLM call records for the user (for aggregated statistics).
  ///
  /// Executes directory scanning, modification-time pre-filtering, bounded
  /// concurrent batched reads, and JSON/JSONL decoding on a background isolate.
  ///
  /// [startDate] Optional start date filter.
  /// [endDate] Optional end date filter.
  /// [scene] Optional scene filter.
  Future<List<Map<String, dynamic>>> getAllRecords({
    required String userId,
    DateTime? startDate,
    DateTime? endDate,
    String? scene,
  }) async {
    try {
      final callsDir = _getLLMCallsPath(userId);
      final startDateMicros = startDate?.microsecondsSinceEpoch;
      final endDateMicros = endDate?.microsecondsSinceEpoch;

      return await Isolate.run(
        () => _loadAllRecordsInWorker(
          callsDir: callsDir,
          startDateMicros: startDateMicros,
          endDateMicros: endDateMicros,
          scene: scene,
        ),
      );
    } catch (e) {
      _logger.warning('Failed to get all LLM call records: $e');
      return [];
    }
  }

  /// Returns aggregated statistics.
  ///
  /// Aggregates by day, month, agent, scene, etc.
  Future<Map<String, dynamic>> getAggregatedStatistics({
    required String userId,
    DateTime? startDate,
    DateTime? endDate,
    String? scene,
  }) async {
    final records = await getAllRecords(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
      scene: scene,
    );

    final dailyStats = <String, Map<String, dynamic>>{};
    final monthlyStats = <String, Map<String, dynamic>>{};
    final agentStats = <String, Map<String, dynamic>>{};
    final sceneStats = <String, Map<String, dynamic>>{};

    int totalCalls = 0;
    int totalPromptTokens = 0;
    int totalCompletionTokens = 0;
    int totalCachedTokens = 0;
    int totalEffectivePromptTokens = 0;
    int totalCachedForRate = 0;
    int totalThoughtTokens = 0;
    int totalTokens = 0;

    // Aggregate directly from the calls in each record.
    for (final record in records) {
      final calls = record['calls'] as List? ?? [];
      final sceneType = record['scene'] as String;

      for (final call in calls) {
        final usage = call['usage'] as Map<String, dynamic>;
        final promptTokens = usage['prompt_tokens'] as int? ?? 0;
        final completionTokens = usage['completion_tokens'] as int? ?? 0;
        final cachedTokens = usage['cached_tokens'] as int? ?? 0;
        final sem = TokenUsageUtils.resolveFromUsageRecord(usage);
        final effPrompt = TokenUsageUtils.effectivePromptTokensOrNull(
            promptTokens: promptTokens,
            cachedTokens: cachedTokens,
            cachedTokensIncludedInPrompt: sem);
        final thoughtTokens = usage['thought_tokens'] as int? ?? 0;
        final tokens = usage['total_tokens'] as int? ?? 0;
        final agentName = call['agent_name'] as String;
        final timestamp = call['timestamp'] as int?;
        final callCreatedAt = timestamp != null
            ? DateTime.fromMicrosecondsSinceEpoch(timestamp)
            : DateTime.fromMicrosecondsSinceEpoch(record['created_at'] as int);

        // Helper to create empty stat bucket.
        Map<String, dynamic> emptyStat() => {
              'calls': 0,
              'prompt_tokens': 0,
              'completion_tokens': 0,
              'cached_tokens': 0,
              'effective_prompt_tokens': 0,
              'cached_tokens_for_rate': 0,
              'thought_tokens': 0,
              'total_tokens': 0,
            };

        // Helper to accumulate into a stat bucket.
        void accumulate(Map<String, dynamic> stat) {
          stat['calls'] = (stat['calls'] as int) + 1;
          stat['prompt_tokens'] = (stat['prompt_tokens'] as int) + promptTokens;
          stat['completion_tokens'] =
              (stat['completion_tokens'] as int) + completionTokens;
          stat['cached_tokens'] = (stat['cached_tokens'] as int) + cachedTokens;
          if (effPrompt != null) {
            stat['effective_prompt_tokens'] =
                (stat['effective_prompt_tokens'] as int) + effPrompt;
            stat['cached_tokens_for_rate'] =
                (stat['cached_tokens_for_rate'] as int) + cachedTokens;
          }
          stat['thought_tokens'] =
              (stat['thought_tokens'] as int) + thoughtTokens;
          stat['total_tokens'] = (stat['total_tokens'] as int) + tokens;
        }

        // Aggregate by day.
        final dayKey =
            '${callCreatedAt.year}-${callCreatedAt.month.toString().padLeft(2, '0')}-${callCreatedAt.day.toString().padLeft(2, '0')}';
        dailyStats.putIfAbsent(dayKey, emptyStat);
        accumulate(dailyStats[dayKey]!);

        // Aggregate by month.
        final monthKey =
            '${callCreatedAt.year}-${callCreatedAt.month.toString().padLeft(2, '0')}';
        monthlyStats.putIfAbsent(monthKey, emptyStat);
        accumulate(monthlyStats[monthKey]!);

        // Aggregate by scene.
        sceneStats.putIfAbsent(sceneType, emptyStat);
        accumulate(sceneStats[sceneType]!);

        // Aggregate by agent.
        agentStats.putIfAbsent(agentName, emptyStat);
        accumulate(agentStats[agentName]!);

        // Totals.
        totalCalls++;
        totalPromptTokens += promptTokens;
        totalCompletionTokens += completionTokens;
        totalCachedTokens += cachedTokens;
        if (effPrompt != null) {
          totalEffectivePromptTokens += effPrompt;
          totalCachedForRate += cachedTokens;
        }
        totalThoughtTokens += thoughtTokens;
        totalTokens += tokens;
      }
    }

    return {
      'total': {
        'calls': totalCalls,
        'prompt_tokens': totalPromptTokens,
        'completion_tokens': totalCompletionTokens,
        'cached_tokens': totalCachedTokens,
        'effective_prompt_tokens': totalEffectivePromptTokens,
        'cached_tokens_for_rate': totalCachedForRate,
        'thought_tokens': totalThoughtTokens,
        'total_tokens': totalTokens,
      },
      'by_day': dailyStats,
      'by_month': monthlyStats,
      'by_agent': agentStats,
      'by_scene': sceneStats,
    };
  }
}
