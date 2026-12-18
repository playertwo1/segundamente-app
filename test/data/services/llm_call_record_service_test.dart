import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/llm_call_record_service.dart';
import 'package:path/path.dart' as p;

const _userId = 'llm_record_test_user';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_llm_records_');
    await FileSystemService.init(tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String callsDirPath([String userId = _userId]) {
    return p.join(
      FileSystemService.instance.getWorkspacePath(userId),
      '_System',
      'llm_calls',
    );
  }

  Map<String, dynamic> buildCall({
    required String callId,
    required String agentName,
    required String model,
    required DateTime timestamp,
    required int promptTokens,
    required int completionTokens,
    int cachedTokens = 0,
    int thoughtTokens = 0,
    bool? cachedIncludedInPrompt,
  }) {
    return {
      'call_id': callId,
      'agent_name': agentName,
      'timestamp': timestamp.microsecondsSinceEpoch,
      'model': model,
      'usage': {
        'prompt_tokens': promptTokens,
        'completion_tokens': completionTokens,
        'total_tokens': promptTokens + completionTokens + thoughtTokens,
        'cached_tokens': cachedTokens,
        if (cachedIncludedInPrompt != null)
          'cache_tokens_included_in_prompt': cachedIncludedInPrompt,
        'thought_tokens': thoughtTokens,
      },
    };
  }

  Future<File> writeLegacyJsonRecord({
    required String userId,
    required String scene,
    required String sceneId,
    required DateTime createdAt,
    required DateTime updatedAt,
    required List<Map<String, dynamic>> calls,
    DateTime? mtime,
  }) async {
    final dir = Directory(callsDirPath(userId));
    await dir.create(recursive: true);
    final safeId = FileSystemService.instance.makeFactIdSafe(sceneId);
    final file = File(p.join(dir.path, '${scene}_$safeId.json'));
    await file.writeAsString(
      jsonEncode({
        'scene': scene,
        'scene_id': sceneId,
        'created_at': createdAt.microsecondsSinceEpoch,
        'updated_at': updatedAt.microsecondsSinceEpoch,
        'calls': calls,
      }),
    );
    if (mtime != null) {
      await file.setLastModified(mtime);
    }
    return file;
  }

  Future<File> writeJsonlRecord({
    required String userId,
    required String scene,
    required String sceneId,
    required List<Map<String, dynamic>> calls,
    DateTime? mtime,
  }) async {
    final dir = Directory(callsDirPath(userId));
    await dir.create(recursive: true);
    final safeId = FileSystemService.instance.makeFactIdSafe(sceneId);
    final file = File(p.join(dir.path, '${scene}_$safeId.jsonl'));
    final buffer = StringBuffer();
    for (final call in calls) {
      buffer.writeln(
        jsonEncode({
          'scene': scene,
          'scene_id': sceneId,
          'call': call,
        }),
      );
    }
    await file.writeAsString(buffer.toString());
    if (mtime != null) {
      await file.setLastModified(mtime);
    }
    return file;
  }

  test(
    'recordCall appends JSONL lines linearly under 60 KB across 200 calls and preserves getRecord schema',
    () async {
      final service = LLMCallRecordService.instance;
      const scene = 'input';
      const sceneId = '2026/05/18.md#ts_1';

      for (var i = 0; i < 200; i++) {
        await service.recordCall(
          userId: _userId,
          scene: scene,
          sceneId: sceneId,
          agentName: 'memex_agent',
          usage: ModelUsage(
            promptTokens: 100 + i,
            completionTokens: 50,
            totalTokens: 150 + i,
            cachedToken: 20,
            thoughtToken: 10,
          ),
          model: 'gemini-2.5-flash',
        );
      }

      final safeId = FileSystemService.instance.makeFactIdSafe(sceneId);
      final jsonlFile = File(p.join(callsDirPath(), '${scene}_$safeId.jsonl'));
      final legacyFile = File(p.join(callsDirPath(), '${scene}_$safeId.json'));

      expect(await jsonlFile.exists(), isTrue);
      expect(await legacyFile.exists(), isFalse);

      final bytes = await jsonlFile.length();
      expect(bytes, lessThan(60 * 1024));

      final lines = const LineSplitter()
          .convert(await jsonlFile.readAsString())
          .where((l) => l.trim().isNotEmpty)
          .toList();
      expect(lines, hasLength(200));

      final record = await service.getRecord(
        userId: _userId,
        scene: scene,
        sceneId: sceneId,
      );
      expect(record, isNotNull);
      expect(record!['scene'], scene);
      expect(record['scene_id'], sceneId);
      expect(record['created_at'], isA<int>());
      expect(record['updated_at'], isA<int>());
      expect(
        record['updated_at'] as int,
        greaterThanOrEqualTo(record['created_at'] as int),
      );
      final calls = record['calls'] as List;
      expect(calls, hasLength(200));
      expect(calls.first['agent_name'], 'memex_agent');
      expect(calls.first['usage']['prompt_tokens'], 100);
      expect(calls.last['usage']['prompt_tokens'], 299);
    },
  );

  test(
    'concurrent recordCall invocations serialize without corrupting lines',
    () async {
      final service = LLMCallRecordService.instance;
      const scene = 'chat';
      const sceneId = 'session-concurrent';

      await Future.wait(
        List.generate(
          40,
          (i) => service.recordCall(
            userId: _userId,
            scene: scene,
            sceneId: sceneId,
            agentName: 'agent_$i',
            usage: ModelUsage(
              promptTokens: 10 + i,
              completionTokens: 5,
              totalTokens: 15 + i,
            ),
            model: 'gpt-4o-mini',
          ),
        ),
      );

      final record = await service.getRecord(
        userId: _userId,
        scene: scene,
        sceneId: sceneId,
      );
      expect(record, isNotNull);
      final calls = record!['calls'] as List;
      expect(calls, hasLength(40));
    },
  );

  test(
    'mixed legacy .json and new .jsonl directories produce identical aggregated totals and date filtering',
    () async {
      final service = LLMCallRecordService.instance;
      const baselineUser = 'baseline_all_json_user';
      const mixedUser = 'mixed_json_and_jsonl_user';

      final oldTime = DateTime(2026, 4, 1, 10, 0);
      final recentTime1 = DateTime(2026, 5, 10, 9, 30);
      final recentTime2 = DateTime(2026, 5, 15, 14, 15);
      final futureTime = DateTime(2026, 5, 25, 18, 0);

      final oldCalls = [
        buildCall(
          callId: 'c-old',
          agentName: 'super_agent',
          model: 'gemini-2.5-flash',
          timestamp: oldTime,
          promptTokens: 500,
          completionTokens: 100,
          cachedTokens: 200,
          cachedIncludedInPrompt: true,
        ),
      ];
      final recentCalls1 = [
        buildCall(
          callId: 'c-1a',
          agentName: 'super_agent',
          model: 'gemini-2.5-flash',
          timestamp: recentTime1,
          promptTokens: 300,
          completionTokens: 80,
          cachedTokens: 100,
          thoughtTokens: 20,
          cachedIncludedInPrompt: true,
        ),
        buildCall(
          callId: 'c-1b',
          agentName: 'pkm_agent',
          model: 'gemini-2.5-pro',
          timestamp: recentTime1.add(const Duration(minutes: 2)),
          promptTokens: 400,
          completionTokens: 120,
          cachedTokens: 50,
          cachedIncludedInPrompt: true,
        ),
      ];
      final recentCalls2 = [
        buildCall(
          callId: 'c-2',
          agentName: 'card_agent',
          model: 'gemini-2.5-flash',
          timestamp: recentTime2,
          promptTokens: 250,
          completionTokens: 60,
          cachedTokens: 0,
          cachedIncludedInPrompt: true,
        ),
      ];
      final futureCalls = [
        buildCall(
          callId: 'c-future',
          agentName: 'super_agent',
          model: 'gemini-2.5-flash',
          timestamp: futureTime,
          promptTokens: 900,
          completionTokens: 300,
          cachedIncludedInPrompt: true,
        ),
      ];

      // Baseline user: all legacy .json files.
      await writeLegacyJsonRecord(
        userId: baselineUser,
        scene: 'input',
        sceneId: '2026/04/01.md#ts_1',
        createdAt: oldTime,
        updatedAt: oldTime,
        calls: oldCalls,
        mtime: oldTime,
      );
      await writeLegacyJsonRecord(
        userId: baselineUser,
        scene: 'chat',
        sceneId: 'session-1',
        createdAt: recentTime1,
        updatedAt: recentTime1.add(const Duration(minutes: 2)),
        calls: recentCalls1,
        mtime: recentTime1.add(const Duration(minutes: 2)),
      );
      await writeLegacyJsonRecord(
        userId: baselineUser,
        scene: 'insight',
        sceneId: 'insight-2',
        createdAt: recentTime2,
        updatedAt: recentTime2,
        calls: recentCalls2,
        mtime: recentTime2,
      );
      await writeLegacyJsonRecord(
        userId: baselineUser,
        scene: 'chat',
        sceneId: 'session-future',
        createdAt: futureTime,
        updatedAt: futureTime,
        calls: futureCalls,
        mtime: futureTime,
      );

      // Mixed user: some .json, some .jsonl.
      await writeLegacyJsonRecord(
        userId: mixedUser,
        scene: 'input',
        sceneId: '2026/04/01.md#ts_1',
        createdAt: oldTime,
        updatedAt: oldTime,
        calls: oldCalls,
        mtime: oldTime,
      );
      await writeJsonlRecord(
        userId: mixedUser,
        scene: 'chat',
        sceneId: 'session-1',
        calls: recentCalls1,
        mtime: recentTime1.add(const Duration(minutes: 2)),
      );
      await writeLegacyJsonRecord(
        userId: mixedUser,
        scene: 'insight',
        sceneId: 'insight-2',
        createdAt: recentTime2,
        updatedAt: recentTime2,
        calls: recentCalls2,
        mtime: recentTime2,
      );
      await writeJsonlRecord(
        userId: mixedUser,
        scene: 'chat',
        sceneId: 'session-future',
        calls: futureCalls,
        mtime: futureTime,
      );

      final startDate = DateTime(2026, 5, 1);
      final endDate = DateTime(2026, 5, 20);

      final baselineStats = await service.getAggregatedStatistics(
        userId: baselineUser,
        startDate: startDate,
        endDate: endDate,
      );
      final mixedStats = await service.getAggregatedStatistics(
        userId: mixedUser,
        startDate: startDate,
        endDate: endDate,
      );

      expect(mixedStats, equals(baselineStats));
      expect(mixedStats['total']['calls'], 3);
      expect(mixedStats['total']['prompt_tokens'], 950);
      expect(mixedStats['total']['completion_tokens'], 260);
      expect(mixedStats['total']['cached_tokens'], 150);
      expect(mixedStats['total']['thought_tokens'], 20);

      // Verify unfiltered stats also match across all records.
      final baselineAll = await service.getAggregatedStatistics(
        userId: baselineUser,
      );
      final mixedAll = await service.getAggregatedStatistics(
        userId: mixedUser,
      );
      expect(mixedAll, equals(baselineAll));
      expect(mixedAll['total']['calls'], 5);

      // Verify scene filtering matches.
      final mixedChat = await service.getAllRecords(
        userId: mixedUser,
        scene: 'chat',
      );
      expect(mixedChat, hasLength(2));
      expect(mixedChat.every((r) => r['scene'] == 'chat'), isTrue);
    },
  );

  test(
    'merges legacy .json and new .jsonl files transparently when both exist for the same scene',
    () async {
      final service = LLMCallRecordService.instance;
      const scene = 'input';
      const sceneId = '2026/05/18.md#ts_merge';
      final t1 = DateTime(2026, 5, 18, 9, 0);
      final t2 = DateTime(2026, 5, 18, 10, 0);

      await writeLegacyJsonRecord(
        userId: _userId,
        scene: scene,
        sceneId: sceneId,
        createdAt: t1,
        updatedAt: t1,
        calls: [
          buildCall(
            callId: 'legacy-call',
            agentName: 'old_agent',
            model: 'gemini-2.5-flash',
            timestamp: t1,
            promptTokens: 100,
            completionTokens: 20,
          ),
        ],
        mtime: t1,
      );

      await writeJsonlRecord(
        userId: _userId,
        scene: scene,
        sceneId: sceneId,
        calls: [
          buildCall(
            callId: 'new-call',
            agentName: 'new_agent',
            model: 'gemini-2.5-flash',
            timestamp: t2,
            promptTokens: 200,
            completionTokens: 40,
          ),
        ],
        mtime: t2,
      );

      final single = await service.getRecord(
        userId: _userId,
        scene: scene,
        sceneId: sceneId,
      );
      expect(single, isNotNull);
      expect(single!['created_at'], t1.microsecondsSinceEpoch);
      expect(single['updated_at'], t2.microsecondsSinceEpoch);
      expect((single['calls'] as List), hasLength(2));

      final all = await service.getAllRecords(userId: _userId);
      expect(all, hasLength(1));
      expect((all.first['calls'] as List), hasLength(2));
      expect(all.first['created_at'], t1.microsecondsSinceEpoch);
      expect(all.first['updated_at'], t2.microsecondsSinceEpoch);
    },
  );

  test(
    'getAllRecords skips files whose mtime precedes startDate before reading contents',
    () async {
      final service = LLMCallRecordService.instance;
      final startDate = DateTime(2026, 5, 10);

      // Write a file with created_at AFTER startDate, but set its filesystem
      // mtime BEFORE startDate. Because mtime pre-filtering runs before reading
      // file contents, this file must be skipped.
      await writeJsonlRecord(
        userId: _userId,
        scene: 'chat',
        sceneId: 'old-mtime-file',
        calls: [
          buildCall(
            callId: 'should-be-skipped',
            agentName: 'agent',
            model: 'gemini-2.5-flash',
            timestamp: DateTime(2026, 5, 12),
            promptTokens: 999,
            completionTokens: 1,
          ),
        ],
        mtime: DateTime(2026, 5, 1),
      );

      // Write a file with mtime AFTER startDate and created_at AFTER startDate.
      await writeJsonlRecord(
        userId: _userId,
        scene: 'chat',
        sceneId: 'recent-mtime-file',
        calls: [
          buildCall(
            callId: 'should-be-included',
            agentName: 'agent',
            model: 'gemini-2.5-flash',
            timestamp: DateTime(2026, 5, 15),
            promptTokens: 123,
            completionTokens: 45,
          ),
        ],
        mtime: DateTime(2026, 5, 15),
      );

      final records = await service.getAllRecords(
        userId: _userId,
        startDate: startDate,
      );
      expect(records, hasLength(1));
      expect(records.first['scene_id'], 'recent-mtime-file');
    },
  );

  test(
    'recovers valid JSONL lines when trailing line is truncated or malformed',
    () async {
      final service = LLMCallRecordService.instance;
      final dir = Directory(callsDirPath());
      await dir.create(recursive: true);

      final file = File(p.join(dir.path, 'chat_partial.jsonl'));
      final validEntry = jsonEncode({
        'scene': 'chat',
        'scene_id': 'partial',
        'call': buildCall(
          callId: 'valid-1',
          agentName: 'memex_agent',
          model: 'gemini-2.5-flash',
          timestamp: DateTime(2026, 5, 18),
          promptTokens: 150,
          completionTokens: 30,
        ),
      });
      await file.writeAsString('$validEntry\n{"scene":"chat","call":{"broken');

      final record = await service.getRecord(
        userId: _userId,
        scene: 'chat',
        sceneId: 'partial',
      );
      expect(record, isNotNull);
      final calls = record!['calls'] as List;
      expect(calls, hasLength(1));
      expect(calls.first['call_id'], 'valid-1');
    },
  );

  test(
    'loads 30-day window across 600+ history files via background isolate',
    () async {
      final service = LLMCallRecordService.instance;
      final now = DateTime(2026, 5, 30, 12, 0);
      final windowStart = now.subtract(const Duration(days: 30));

      // 550 old files (>30 days ago) + 60 recent files (within 30 days) = 610 files.
      final dir = Directory(callsDirPath());
      await dir.create(recursive: true);

      final oldMtime = windowStart.subtract(const Duration(days: 10));
      final recentTime = now.subtract(const Duration(days: 5));

      for (var i = 0; i < 550; i++) {
        final isJsonl = i.isEven;
        if (isJsonl) {
          await writeJsonlRecord(
            userId: _userId,
            scene: 'input',
            sceneId: 'old_$i',
            calls: [
              buildCall(
                callId: 'old_$i',
                agentName: 'agent',
                model: 'gemini-2.5-flash',
                timestamp: oldMtime,
                promptTokens: 100,
                completionTokens: 20,
              ),
            ],
            mtime: oldMtime,
          );
        } else {
          await writeLegacyJsonRecord(
            userId: _userId,
            scene: 'input',
            sceneId: 'old_$i',
            createdAt: oldMtime,
            updatedAt: oldMtime,
            calls: [
              buildCall(
                callId: 'old_$i',
                agentName: 'agent',
                model: 'gemini-2.5-flash',
                timestamp: oldMtime,
                promptTokens: 100,
                completionTokens: 20,
              ),
            ],
            mtime: oldMtime,
          );
        }
      }

      for (var i = 0; i < 60; i++) {
        await writeJsonlRecord(
          userId: _userId,
          scene: 'chat',
          sceneId: 'recent_$i',
          calls: [
            buildCall(
              callId: 'recent_$i',
              agentName: 'agent',
              model: 'gemini-2.5-flash',
              timestamp: recentTime,
              promptTokens: 50,
              completionTokens: 10,
            ),
          ],
          mtime: recentTime,
        );
      }

      final records = await service.getAllRecords(
        userId: _userId,
        startDate: windowStart,
        endDate: now,
      );
      expect(records, hasLength(60));
      expect(records.every((r) => r['scene'] == 'chat'), isTrue);
    },
  );
}
