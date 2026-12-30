import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/model/chat_artifact.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/domain/use_cases/persona_reply_segments.dart';
import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/jsonl_file_store.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/migration_state_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ChatSessionStorage', () {
    const userId = 'chat-storage-test-user';
    late Directory tempDir;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await UserStorage.initL10n();
      await UserStorage.saveUser(userId);
      tempDir = await Directory.systemTemp.createTemp(
        'memex_chat_session_storage_test_',
      );
      await FileSystemService.init(tempDir.path);
    });

    tearDown(() async {
      await LocalAssetServer.stopServer();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('the cache rate adds up over the conversation', () async {
      const sessionId = 'memex_agent_usage';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {'agent_name': 'memex_agent', 'title': 'Uso'},
      );

      Map<String, dynamic>? total;
      for (var turn = 1; turn <= 2; turn++) {
        total = await storage.appendMessage(
          userId: userId,
          sessionId: sessionId,
          message: {
            'role': 'ai',
            'turn_id': 'turn-$turn',
            'content': [
              {'type': 'text', 'text': 'ok'},
            ],
          },
          usage: {
            'prompt_tokens': 100,
            'effective_prompt_tokens': 120,
            'cached_tokens_for_rate': 30 * turn,
          },
        );
      }

      expect(total?['prompt_tokens'], 200);
      expect(total?['effective_prompt_tokens'], 240);
      expect(total?['cached_tokens_for_rate'], 90);
    });

    test('a reply finished after a newer question is stored before it',
        () async {
      const sessionId = 'memex_agent_reply_order';
      Map<String, dynamic> row(String role, String turn, String text) => {
            'role': role,
            'turn_id': turn,
            'content': [
              {'type': 'text', 'text': text},
            ],
          };
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {'session_id': sessionId, 'title': 'Ordem'},
        messages: [row('user', 'a', 'A?')],
      );
      Future<void> append(Map<String, dynamic> message) =>
          storage.appendMessage(
            userId: userId,
            sessionId: sessionId,
            message: message,
            usage: message['role'] == 'ai' ? {'prompt_tokens': 10} : null,
          );
      await append(row('user', 'b', 'B?'));
      await append(row('user', 'c', 'C?'));
      await append(row('ai', 'a', 'Resposta A.'));
      expect(
        (await storage.loadMetadata(userId, sessionId))['last_message_preview'],
        'C?',
      );
      await append(row('ai', 'b', 'Resposta B.'));
      await append(row('ai', 'c', 'Resposta C.'));

      final messages = await storage.loadMessages(userId, sessionId);
      expect(
        [for (final m in messages) '${m['role']} ${m['turn_id']}'],
        ['user a', 'ai a', 'user b', 'ai b', 'user c', 'ai c'],
      );
      final metadata = await storage.loadMetadata(userId, sessionId);
      expect(metadata['last_message_preview'], 'Resposta C.');
      expect((metadata['total_usage'] as Map)['prompt_tokens'], 30);
    });

    test('remembers which personas spoke, latest first', () async {
      const userId = 'participants_user';
      const sessionId = 'participants_session';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {'session_id': sessionId, 'title': 'Vozes'},
        messages: const [],
      );
      Map<String, dynamic> reply(List<String?> authors) => {
            'role': 'ai',
            'content': [
              {'type': 'text', 'text': 'Oi'}
            ],
            'persona_segments_v1': [
              for (final (i, author) in authors.indexed)
                {
                  'id': 's$i',
                  'text': 'Oi',
                  if (author != null) 'author_id': author,
                  if (author != null) 'author_name': author.toUpperCase(),
                },
            ],
          };
      Future<void> append(Map<String, dynamic> message) =>
          storage.appendMessage(
            userId: userId,
            sessionId: sessionId,
            message: message,
          );
      Future<Object?> participants() async => (await storage.loadMetadata(
            userId,
            sessionId,
          ))[ChatSessionStorage.participantsKey];

      await append(reply([null]));
      expect(await participants(), isNull);
      await append(reply([null, 'ana', 'bia']));
      expect(await participants(), ['bia', 'ana']);
      await append(reply(['ana', 'caio', 'davi', 'eva']));
      expect(await participants(), ['eva', 'davi', 'caio', 'ana']);
    });

    test('migrates legacy YAML to metadata JSON and message JSONL', () async {
      const sessionId = 'memex_agent_legacy_storage';
      await _writeLegacyYaml(
        userId: userId,
        sessionId: sessionId,
        data: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Legacy Storage',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:01:00.000',
          'messages': [
            {
              'role': 'ai',
              'turn_id': 'turn-1',
              'timestamp': '2026-06-22T12:01:00.000',
              'content': [
                {'type': 'text', 'text': 'done'},
              ],
              'artifacts': [
                {
                  'type': 'card',
                  'id': '2026/06/22.md#ts_1',
                  'title': 'Legacy card',
                },
              ],
            },
          ],
        },
      );

      final storage = ChatSessionStorage.instance;
      await storage.ensureMigrated(userId);

      expect(await File(storage.legacyYamlPath(userId, sessionId)).exists(),
          isFalse);
      expect(
          await File(storage.metadataPath(userId, sessionId)).exists(), isTrue);
      expect(
          await File(storage.messagesPath(userId, sessionId)).exists(), isTrue);

      final metadata = jsonDecode(
        await File(storage.metadataPath(userId, sessionId)).readAsString(),
      ) as Map<String, dynamic>;
      expect(metadata.containsKey('messages'), isFalse);
      expect(metadata.containsKey('message_count'), isFalse);
      expect(metadata[ChatSessionStorage.storageSchemaVersionKey],
          ChatSessionStorage.storageSchemaVersion);
      final migrationState = await _readMigrationState(userId);
      expect(
        migrationState[ChatSessionStorage.storageMigrationKey],
        isTrue,
      );

      final messages =
          await File(storage.messagesPath(userId, sessionId)).readAsLines();
      expect(messages, hasLength(1));
      final message = jsonDecode(messages.single) as Map<String, dynamic>;
      final artifact = ChatArtifact.fromJson(
        Map<String, dynamic>.from((message['artifacts'] as List).single as Map),
      );
      expect(artifact?.kind, ChatArtifact.kindTimelineCard);
    });

    test('recovers a legacy session after the migration marker was completed',
        () async {
      const sessionId = 'memex_agent_late_legacy_session';
      final storage = ChatSessionStorage.instance;

      await MigrationStateService.instance.markCompleted(
        userId,
        ChatSessionStorage.storageMigrationKey,
      );
      await storage.ensureMigrated(userId);

      // Models an iCloud YAML file becoming visible after the initial scan.
      await _writeLegacyYaml(
        userId: userId,
        sessionId: sessionId,
        data: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'assistant',
          'title': 'Late legacy session',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:01:00.000',
          'messages': [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': 'still here'},
              ],
              'timestamp': '2026-06-22T12:00:00.000',
            },
          ],
        },
      );

      expect(await storage.sessionExists(userId, sessionId), isTrue);
      expect(
        await File(storage.metadataPath(userId, sessionId)).exists(),
        isTrue,
      );
      expect(
        await File(storage.legacyYamlPath(userId, sessionId)).exists(),
        isFalse,
      );
      expect(
        _messageText((await storage.loadMessages(userId, sessionId)).single),
        'still here',
      );
    });

    test('session listing rescans legacy YAML after migration completion',
        () async {
      const sessionId = 'memex_agent_late_listed_session';
      final storage = ChatSessionStorage.instance;

      await MigrationStateService.instance.markCompleted(
        userId,
        ChatSessionStorage.storageMigrationKey,
      );
      await storage.ensureMigrated(userId);
      await _writeLegacyYaml(
        userId: userId,
        sessionId: sessionId,
        data: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'assistant',
          'title': 'Late listed session',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:01:00.000',
          'messages': const [],
        },
      );

      final sessions = await storage.listSessionMetadata(userId);

      expect(
        sessions.map((session) => session['session_id']),
        contains(sessionId),
      );
    });

    test('legacy message_count cleanup does not rewrite metadata again',
        () async {
      const sessionId = 'memex_agent_count_cleanup';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Count cleanup',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
      );
      final metadataFile = File(storage.metadataPath(userId, sessionId));
      final metadata =
          jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>;
      metadata['message_count'] = 3;
      await metadataFile.writeAsString(jsonEncode(metadata));

      await storage.listSessionMetadata(userId);

      final cleaned =
          jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>;
      expect(cleaned.containsKey('message_count'), isFalse);

      cleaned['message_count'] = 9;
      await metadataFile.writeAsString(jsonEncode(cleaned));
      await storage.listSessionMetadata(userId);

      final second =
          jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>;
      expect(second['message_count'], 9);
    });

    test('appends messages to JSONL and updates metadata only', () async {
      const sessionId = 'memex_agent_new_storage';
      final storage = ChatSessionStorage.instance;

      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'New Storage',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
      );

      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'hello jsonl'},
          ],
          'timestamp': '2026-06-22T12:01:00.000',
        },
      );

      final metadata = jsonDecode(
        await File(storage.metadataPath(userId, sessionId)).readAsString(),
      ) as Map<String, dynamic>;
      final lines =
          await File(storage.messagesPath(userId, sessionId)).readAsLines();

      expect(metadata.containsKey('messages'), isFalse);
      expect(metadata.containsKey('message_count'), isFalse);
      expect(metadata['last_message_preview'], 'hello jsonl');
      expect(lines, hasLength(1));
      expect(jsonDecode(lines.single)['role'], 'user');
    });

    test('keeps the conversation after the active model config changes',
        () async {
      const sessionId = 'memex_agent_model_switch';
      const kept = 'conversa antes da troca';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Model switch',
          'created_at': '2026-11-02T12:00:00.000',
          'updated_at': '2026-11-02T12:00:00.000',
        },
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': kept},
          ],
          'timestamp': '2026-11-02T12:01:00.000',
        },
      );

      final messagesFile = File(storage.messagesPath(userId, sessionId));
      final before = await messagesFile.readAsBytes();
      await UserStorage.saveLLMConfigs(const [
        LLMConfig(
          key: 'openai-switch',
          type: LLMConfig.typeChatCompletion,
          modelId: 'gpt-5.6-sol',
          apiKey: 'sk-test',
          baseUrl: 'https://api.openai.com/v1',
        ),
        LLMConfig(
          key: 'gemini-switch',
          type: LLMConfig.typeGemini,
          modelId: 'gemini-3.6-flash',
          apiKey: 'gk-test',
          baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
        ),
      ]);
      await UserStorage.setDefaultLLMConfigKey('openai-switch');
      await UserStorage.setDefaultLLMConfigKey('gemini-switch');

      expect(await messagesFile.readAsBytes(), before);
      expect(await UserStorage.getDefaultLLMConfigKey(), 'gemini-switch');
      final messages = await storage.loadMessages(userId, sessionId);
      expect(messages, hasLength(1));
      final content = messages.single['content'] as List;
      expect(content.single['text'], kept);
      final metadata = jsonDecode(
        await File(storage.metadataPath(userId, sessionId)).readAsString(),
      ) as Map<String, dynamic>;
      expect(metadata.containsKey('modelId'), isFalse);
      expect(metadata.containsKey('provider'), isFalse);
    });

    test('a second storage instance reads the same conversation files',
        () async {
      const sessionId = 'memex_agent_restart_instance';
      const kept = 'conversa que sobrevive';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Restart',
          'created_at': '2026-11-02T12:00:00.000',
          'updated_at': '2026-11-02T12:00:00.000',
        },
        messages: [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': kept},
            ],
            'timestamp': '2026-11-02T12:01:00.000',
          },
        ],
      );

      final restarted = ChatSessionStorage.forTesting(
        fileService: FileSystemService.instance,
      );
      final messages = await restarted.loadMessages(userId, sessionId);
      final content = messages.single['content'] as List;
      expect(content.single['text'], kept);
    });

    test('recovers valid messages from an incomplete UTF-8 tail', () async {
      const sessionId = 'memex_agent_truncated_tail';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Tail recovery',
        },
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': '保留这句'},
          ],
          'timestamp': '2026-06-22T12:01:00.000',
        },
      );
      final file = File(storage.messagesPath(userId, sessionId));
      await file.writeAsBytes(
        [...await file.readAsBytes(), 0xF0, 0x9F],
        flush: true,
      );

      final messages = await storage.loadMessages(userId, sessionId);
      expect(_messageText(messages.single), '保留这句');
      expect(await storage.loadMessages(userId, sessionId), hasLength(1));
    });

    test('does not repair a tail while the same session is still appending',
        () async {
      const sessionId = 'memex_agent_concurrent_tail';
      final jsonl = _BlockingJsonlFileStore();
      final storage = ChatSessionStorage.forTesting(
        fileService: FileSystemService.instance,
        jsonl: jsonl,
      );
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Concurrent tail',
        },
      );

      jsonl.blockNextAppend();
      final append = storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'ai',
          'content': [
            {'type': 'text', 'text': '完整回复'},
          ],
          'timestamp': '2026-06-22T12:01:00.000',
        },
      );
      await jsonl.partialWritten;

      var readCompleted = false;
      final read = storage.loadMessages(userId, sessionId).then((messages) {
        readCompleted = true;
        return messages;
      });
      await Future<void>.delayed(Duration.zero);
      expect(readCompleted, isFalse);

      jsonl.finishAppend();
      await append;
      final messages = await read;
      expect(messages, hasLength(1));
      expect(_messageText(messages.single), '完整回复');
    });

    test('loads paged messages from newest backwards', () async {
      const sessionId = 'memex_agent_paged_storage';
      final storage = ChatSessionStorage.instance;

      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Paged Storage',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
        messages: [
          for (var i = 1; i <= 50; i++)
            {
              'role': i.isOdd ? 'user' : 'ai',
              'content': [
                {'type': 'text', 'text': 'message $i ${'x' * 600}'},
              ],
              'timestamp':
                  '2026-06-22T12:${(i % 60).toString().padLeft(2, '0')}:00.000',
            },
        ],
      );

      final latest = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 3,
      );
      final older = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 3,
        beforeCursor: latest.olderCursor,
      );

      expect(latest.hasMoreMessages, isTrue);
      expect(latest.olderCursor, isNotNull);
      expect(_messageText(latest.messages[0]), startsWith('message 48 '));
      expect(_messageText(latest.messages[1]), startsWith('message 49 '));
      expect(_messageText(latest.messages[2]), startsWith('message 50 '));
      expect(older.hasMoreMessages, isTrue);
      expect(_messageText(older.messages[0]), startsWith('message 45 '));
      expect(_messageText(older.messages[1]), startsWith('message 46 '));
      expect(_messageText(older.messages[2]), startsWith('message 47 '));
    });

    test('loads paged messages by complete turn groups', () async {
      const sessionId = 'memex_agent_turn_paged_storage';
      final storage = ChatSessionStorage.instance;

      Map<String, dynamic> message(
        String role,
        String turnId,
        String text, {
        List<Map<String, dynamic>> artifacts = const [],
      }) {
        return {
          'role': role,
          'turn_id': turnId,
          'content': [
            if (text.isNotEmpty) {'type': 'text', 'text': text},
          ],
          if (artifacts.isNotEmpty) 'artifacts': artifacts,
          'timestamp': '2026-06-22T12:00:00.000',
        };
      }

      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Turn Paged Storage',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
        messages: [
          message('user', 'turn-1', 'user 1'),
          message('artifact', 'turn-1', '', artifacts: [
            {'version': 2, 'kind': 'schedule', 'operation': 'update'},
          ]),
          message('ai', 'turn-1', 'ai 1'),
          message('user', 'turn-2', 'user 2'),
          message('artifact', 'turn-2', '', artifacts: [
            {'version': 2, 'kind': 'schedule', 'operation': 'update'},
          ]),
          message('ai', 'turn-2', 'ai 2'),
          message('user', 'turn-3', 'user 3'),
          message('artifact', 'turn-3', '', artifacts: [
            {'version': 2, 'kind': 'schedule', 'operation': 'update'},
          ]),
          message('ai', 'turn-3', 'ai 3'),
        ],
      );

      final latest = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 2,
      );
      final older = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 2,
        beforeCursor: latest.olderCursor,
      );

      expect(latest.messages.map((m) => m['turn_id']), [
        'turn-2',
        'turn-2',
        'turn-2',
        'turn-3',
        'turn-3',
        'turn-3',
      ]);
      expect(latest.messages.map((m) => m['role']), [
        'user',
        'artifact',
        'ai',
        'user',
        'artifact',
        'ai',
      ]);
      expect(latest.hasMoreMessages, isTrue);
      expect(older.messages.map((m) => m['turn_id']), [
        'turn-1',
        'turn-1',
        'turn-1',
      ]);
      expect(older.hasMoreMessages, isFalse);
    });

    test(
        'paginates multi-chunk (>64 KiB) turn groups and UTF-8 split across chunk boundaries',
        () async {
      const sessionId = 'memex_agent_large_chunk_turns';
      final storage = ChatSessionStorage.instance;
      const chunkSize = JsonlFileStore.backwardReadChunkSize;

      // Build a multi-chunk payload with multi-byte UTF-8 positioned across
      // the 64 KiB boundary so partial-byte buffering is exercised.
      final hugeToolOutput = '${'a' * 40000}🚀中文边界${'b' * (chunkSize + 5000)}';
      final olderHugeOutput = '${'c' * (chunkSize + 12000)}🎉结束';

      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Large Chunk Turns',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
        messages: [
          {
            'role': 'user',
            'turn_id': 'turn-1',
            'content': [
              {'type': 'text', 'text': 'first question'},
            ],
            'timestamp': '2026-06-22T12:00:00.000',
          },
          {
            'role': 'ai',
            'turn_id': 'turn-1',
            'content': [
              {'type': 'text', 'text': olderHugeOutput},
            ],
            'timestamp': '2026-06-22T12:00:01.000',
          },
          {
            'role': 'user',
            'turn_id': 'turn-2',
            'content': [
              {'type': 'text', 'text': 'second question'},
            ],
            'timestamp': '2026-06-22T12:01:00.000',
          },
          {
            'role': 'ai',
            'turn_id': 'turn-2',
            'content': [
              {'type': 'text', 'text': hugeToolOutput},
            ],
            'timestamp': '2026-06-22T12:01:01.000',
          },
          {
            'role': 'ai',
            'turn_id': 'turn-2',
            'content': [
              {'type': 'text', 'text': 'turn 2 summary'},
            ],
            'timestamp': '2026-06-22T12:01:02.000',
          },
        ],
      );

      final page1 = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 1,
      );
      expect(page1.hasMoreMessages, isTrue);
      expect(page1.messages.map((m) => m['turn_id']), [
        'turn-2',
        'turn-2',
        'turn-2',
      ]);
      expect(_messageText(page1.messages[0]), 'second question');
      expect(_messageText(page1.messages[1]), hugeToolOutput);
      expect(_messageText(page1.messages[2]), 'turn 2 summary');

      final page2 = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 1,
        beforeCursor: page1.olderCursor,
      );
      expect(page2.hasMoreMessages, isFalse);
      expect(page2.olderCursor, isNull);
      expect(page2.messages.map((m) => m['turn_id']), [
        'turn-1',
        'turn-1',
      ]);
      expect(_messageText(page2.messages[0]), 'first question');
      expect(_messageText(page2.messages[1]), olderHugeOutput);
    });

    test(
        'skips malformed JSON, invalid UTF-8, and blank/CRLF lines when paginating turns',
        () async {
      const sessionId = 'memex_agent_corrupt_paged_turns';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Corrupt Paged Turns',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
      );

      final messagesFile = File(storage.messagesPath(userId, sessionId));
      final m1 = jsonEncode({
        'role': 'user',
        'turn_id': 'turn-1',
        'content': [
          {'type': 'text', 'text': 'hello 1'},
        ],
      });
      final m2 = jsonEncode({
        'role': 'ai',
        'turn_id': 'turn-1',
        'content': [
          {'type': 'text', 'text': 'reply 1'},
        ],
      });
      final m3 = jsonEncode({
        'role': 'user',
        'turn_id': 'turn-2',
        'content': [
          {'type': 'text', 'text': 'hello 2'},
        ],
      });
      await messagesFile.writeAsBytes(
        [
          ...utf8.encode('$m1\r\n'),
          ...utf8.encode('\r\n'),
          ...utf8.encode('{corrupt json\n'),
          ...utf8.encode('$m2\n'),
          0xFF, 0xFE, 0x0A, // invalid UTF-8
          ...utf8.encode('[1, 2, 3]\n'),
          ...utf8.encode('$m3\r\n'),
        ],
        flush: true,
      );

      final page1 = await storage.loadMessagePage(userId, sessionId, limit: 1);
      expect(page1.hasMoreMessages, isTrue);
      expect(page1.messages.map(_messageText), ['hello 2']);

      final page2 = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 1,
        beforeCursor: page1.olderCursor,
      );
      expect(page2.hasMoreMessages, isFalse);
      expect(page2.messages.map(_messageText), ['hello 1', 'reply 1']);
    });

    test('loads only the latest artifact revision for a recovered turn',
        () async {
      const sessionId = 'memex_agent_artifact_recovery';
      const turnId = 'turn-recovered';
      final storage = ChatSessionStorage.instance;
      final draft = ChatArtifact.timelineCard(
        cardId: '2026/08/29.md#xinjiang',
        title: '新疆草稿',
        updated: false,
      );
      final finalRevision = ChatArtifact.timelineCard(
        cardId: '2026/08/29.md#xinjiang',
        title: '新疆记录',
        updated: true,
      );

      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Artifact recovery',
          'created_at': '2026-08-29T12:00:00.000',
          'updated_at': '2026-08-29T12:00:00.000',
        },
        messages: [
          {
            'role': 'artifact',
            'turn_id': turnId,
            'content': const [],
            'artifacts': [draft.toJson()],
            'timestamp': '2026-08-29T12:00:01.000',
          },
          {
            'role': 'artifact',
            'turn_id': turnId,
            'content': const [],
            'artifacts': [finalRevision.toJson()],
            'timestamp': '2026-08-29T12:00:02.000',
          },
        ],
      );

      final artifacts = await storage.loadArtifactsForTurn(
        userId,
        sessionId,
        turnId,
      );

      expect(artifacts, hasLength(1));
      expect(artifacts.single.title, '新疆记录');
      expect(artifacts.single.updated, isTrue);
    });

    test(
        'appendMessage with skipIfTurnRoleExists deduplicates user rows by turn_id while preserving ai rows and other turns',
        () async {
      const sessionId = 'memex_agent_idempotent_retry_session';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'super_agent_home',
          'title': 'Retry idempotency',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
      );

      expect(
        await storage.hasUserMessageForTurn(userId, sessionId, 'turn-1'),
        isFalse,
      );

      final userMessage = {
        'role': 'user',
        'turn_id': 'turn-1',
        'timestamp': '2026-06-22T12:00:01.000',
        'content': [
          {'type': 'text', 'text': 'Retry me once'},
        ],
      };

      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: userMessage,
        skipIfTurnRoleExists: true,
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: userMessage,
        skipIfTurnRoleExists: true,
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: userMessage,
        skipIfTurnRoleExists: true,
      );

      expect(
        await storage.hasUserMessageForTurn(userId, sessionId, 'turn-1'),
        isTrue,
      );

      final linesAfterRetries =
          await File(storage.messagesPath(userId, sessionId)).readAsLines();
      expect(linesAfterRetries, hasLength(1));

      // Assistant row for the same turn_id must still append normally.
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'ai',
          'turn_id': 'turn-1',
          'timestamp': '2026-06-22T12:00:05.000',
          'content': [
            {'type': 'text', 'text': 'Recovered reply'},
          ],
        },
        skipIfTurnRoleExists: true,
      );

      // A different turn_id with role 'user' must also append normally.
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': 'turn-2',
          'timestamp': '2026-06-22T12:01:00.000',
          'content': [
            {'type': 'text', 'text': 'Next message'},
          ],
        },
        skipIfTurnRoleExists: true,
      );

      final loaded = await storage.loadMessages(userId, sessionId);
      expect(loaded, hasLength(3));
      expect(
        loaded.where((m) => m['role'] == 'user' && m['turn_id'] == 'turn-1'),
        hasLength(1),
      );
      expect(
        loaded.where((m) => m['role'] == 'ai' && m['turn_id'] == 'turn-1'),
        hasLength(1),
      );
      expect(
        loaded.where((m) => m['role'] == 'user' && m['turn_id'] == 'turn-2'),
        hasLength(1),
      );
    });

    test(
        'listSessionMetadata orders sessions descending by updated time via isolate',
        () async {
      final storage = ChatSessionStorage.instance;
      final sessionsRoot = FileSystemService.instance.getChatSessionsPath(
        userId,
      );

      // Session using updated_at_unix_seconds (newest).
      await storage.createSession(
        userId: userId,
        sessionId: 'session_newest',
        metadata: {
          'session_id': 'session_newest',
          'agent_name': 'memex_agent',
          'title': 'Newest',
          'created_at': '2026-06-22T12:00:00.000Z',
          'updated_at': '2026-06-22T14:00:00.000Z',
        },
      );

      // Session using updated_at_unix_seconds (oldest).
      await storage.createSession(
        userId: userId,
        sessionId: 'session_oldest',
        metadata: {
          'session_id': 'session_oldest',
          'agent_name': 'memex_agent',
          'title': 'Oldest',
          'created_at': '2026-06-22T10:00:00.000Z',
          'updated_at': '2026-06-22T10:00:00.000Z',
        },
      );

      // Session with only ISO updated_at (no updated_at_unix_seconds) in the middle.
      final middleDir = Directory(p.join(sessionsRoot, 'session_middle'));
      await middleDir.create(recursive: true);
      await File(p.join(middleDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString(
        jsonEncode({
          'session_id': 'session_middle',
          'agent_name': 'memex_agent',
          'title': 'Middle',
          'updated_at': '2026-06-22T12:30:00.000Z',
          'last_message_preview': 'cached preview',
        }),
      );

      // Session with no timestamps at all (sorts last with 0).
      final noTimeDir = Directory(p.join(sessionsRoot, 'session_no_time'));
      await noTimeDir.create(recursive: true);
      await File(p.join(noTimeDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString(
        jsonEncode({
          'session_id': 'session_no_time',
          'title': 'No Time',
          'last_message_preview': 'none',
        }),
      );

      final listed = await storage.listSessionMetadata(userId);
      expect(
        listed.map((m) => m['session_id']).toList(),
        [
          'session_newest',
          'session_middle',
          'session_oldest',
          'session_no_time',
        ],
      );
    });

    test(
        'listSessionMetadata tolerates malformed JSON, non-map JSON, and skips internal or incomplete entries',
        () async {
      final storage = ChatSessionStorage.instance;
      final sessionsRoot = FileSystemService.instance.getChatSessionsPath(
        userId,
      );

      await storage.createSession(
        userId: userId,
        sessionId: 'valid_session',
        metadata: {
          'session_id': 'valid_session',
          'agent_name': 'memex_agent',
          'title': 'Valid',
          'updated_at': '2026-06-22T12:00:00.000Z',
        },
      );

      // Mismatched and missing session_id should be normalized to directory name.
      final mismatchedDir =
          Directory(p.join(sessionsRoot, 'normalized_session'));
      await mismatchedDir.create(recursive: true);
      await File(
        p.join(mismatchedDir.path, ChatSessionStorage.metadataFileName),
      ).writeAsString(
        jsonEncode({
          'session_id': 'wrong_id',
          'title': 'Normalized',
          'updated_at': '2026-06-22T11:00:00.000Z',
          'last_message_preview': 'ok',
        }),
      );

      final missingIdDir =
          Directory(p.join(sessionsRoot, 'missing_id_session'));
      await missingIdDir.create(recursive: true);
      await File(
        p.join(missingIdDir.path, ChatSessionStorage.metadataFileName),
      ).writeAsString(
        jsonEncode({
          'title': 'Missing ID',
          'updated_at': '2026-06-22T10:00:00.000Z',
          'last_message_preview': 'ok',
        }),
      );

      // Underscore-prefixed directory must be skipped.
      final internalDir = Directory(p.join(sessionsRoot, '_internal_hidden'));
      await internalDir.create(recursive: true);
      await File(p.join(internalDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString(
        jsonEncode({
          'session_id': '_internal_hidden',
          'title': 'Should not appear',
          'updated_at': '2026-06-22T15:00:00.000Z',
        }),
      );

      // Regular file in sessions root must be skipped.
      await File(p.join(sessionsRoot, 'stray_file.json'))
          .writeAsString('{"session_id": "stray"}');

      // Directory without metadata.json must be skipped.
      await Directory(p.join(sessionsRoot, 'empty_dir'))
          .create(recursive: true);

      // Corrupted JSON file must be skipped without aborting the listing.
      final corruptDir = Directory(p.join(sessionsRoot, 'corrupt_json'));
      await corruptDir.create(recursive: true);
      await File(p.join(corruptDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString('{not valid json');

      // Valid JSON that is not a map must be skipped without aborting.
      final nonMapDir = Directory(p.join(sessionsRoot, 'non_map_json'));
      await nonMapDir.create(recursive: true);
      await File(p.join(nonMapDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString('[1, 2, 3]');

      final listed = await storage.listSessionMetadata(userId);
      expect(
        listed.map((m) => m['session_id']).toList(),
        ['valid_session', 'normalized_session', 'missing_id_session'],
      );
    });

    test(
        'listSessionMetadata backfills missing last_message_preview across batches while preserving existing previews',
        () async {
      final storage = ChatSessionStorage.instance;
      final sessionsRoot = FileSystemService.instance.getChatSessionsPath(
        userId,
      );

      // Create 10 sessions missing last_message_preview in metadata.json
      // (exceeding batch size of 8) to exercise bounded Future.wait backfill.
      for (var i = 1; i <= 10; i++) {
        final id = 'backfill_session_${i.toString().padLeft(2, '0')}';
        await storage.createSession(
          userId: userId,
          sessionId: id,
          metadata: {
            'session_id': id,
            'agent_name': 'memex_agent',
            'title': 'Session $i',
            'updated_at':
                '2026-06-22T12:${i.toString().padLeft(2, '0')}:00.000Z',
          },
          messages: [
            {
              'role': 'user',
              'content': [
                {'type': 'text', 'text': 'fallback preview $i'},
              ],
              'timestamp':
                  '2026-06-22T12:${i.toString().padLeft(2, '0')}:00.000Z',
            },
          ],
        );

        // Remove last_message_preview from metadata.json to trigger fallback.
        final metadataFile = File(storage.metadataPath(userId, id));
        final decoded = jsonDecode(await metadataFile.readAsString())
            as Map<String, dynamic>;
        decoded.remove('last_message_preview');
        await metadataFile.writeAsString(jsonEncode(decoded));
      }

      // Create one session with an existing last_message_preview that should not be overwritten.
      final cachedDir = Directory(p.join(sessionsRoot, 'cached_preview'));
      await cachedDir.create(recursive: true);
      await File(p.join(cachedDir.path, ChatSessionStorage.metadataFileName))
          .writeAsString(
        jsonEncode({
          'session_id': 'cached_preview',
          'title': 'Cached',
          'updated_at': '2026-06-22T13:00:00.000Z',
          'last_message_preview': 'already cached preview',
        }),
      );

      final listed = await storage.listSessionMetadata(userId);
      expect(listed, hasLength(11));
      expect(listed.first['session_id'], 'cached_preview');
      expect(listed.first['last_message_preview'], 'already cached preview');

      final byId = {
        for (final item in listed) item['session_id'] as String: item,
      };
      for (var i = 1; i <= 10; i++) {
        final id = 'backfill_session_${i.toString().padLeft(2, '0')}';
        expect(byId[id]?['last_message_preview'], 'fallback preview $i');
      }
    });

    test(
        'persists and paginates persona_segments_v1 with author, target and A->B->A',
        () async {
      const sessionId = 'memex_agent_discussion_segments';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'super_agent_home',
          'title': 'Collective discussion',
          'created_at': '2026-12-29T10:00:00.000Z',
          'updated_at': '2026-12-29T10:00:00.000Z',
        },
      );

      const personas = [
        (id: 'ana', name: 'Ana'),
        (id: 'bia', name: 'Bia'),
      ];
      const replyText = 'Anotado.\n\n'
          '**Ana:** Mostra o protótipo amanhã.\n\n'
          '**Bia → Ana:** E se confundirem com o sistema pronto?\n\n'
          '**Ana → Bia:** Então avisa antes de abrir a tela.';
      final segments = buildDiscussionSegments(replyText, personas);

      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': 'turn-1',
          'content': [
            {'type': 'text', 'text': 'Posso mostrar o protótipo?'},
          ],
          'timestamp': '2026-12-29T10:00:00.000Z',
        },
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'ai',
          'turn_id': 'turn-1',
          'content': [
            {'type': 'text', 'text': replyText},
          ],
          DiscussionSegment.storageKey:
              segments.map((segment) => segment.toJson()).toList(),
          'timestamp': '2026-12-29T10:00:05.000Z',
        },
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': 'turn-2',
          'content': [
            {'type': 'text', 'text': 'Turno seguinte'},
          ],
          'timestamp': '2026-12-29T10:01:00.000Z',
        },
      );

      final allMessages = await storage.loadMessages(userId, sessionId);
      final aiFromAll = allMessages
          .singleWhere((m) => m['turn_id'] == 'turn-1' && m['role'] == 'ai');
      final decodedAll = DiscussionSegment.listFromJson(
          aiFromAll[DiscussionSegment.storageKey])!;
      expect(decodedAll.map((s) => s.authorId), [null, 'ana', 'bia', 'ana']);
      expect(decodedAll.map((s) => s.authorName), [null, 'Ana', 'Bia', 'Ana']);
      expect(decodedAll.map((s) => s.replyTo), [null, null, 's1', 's2']);

      // Pagination across turn boundaries must preserve persona_segments_v1.
      final latestPage =
          await storage.loadMessagePage(userId, sessionId, limit: 1);
      expect(latestPage.hasMoreMessages, isTrue);
      final olderPage = await storage.loadMessagePage(
        userId,
        sessionId,
        limit: 1,
        beforeCursor: latestPage.olderCursor,
      );
      final aiFromPage = olderPage.messages
          .singleWhere((m) => m['role'] == 'ai' && m['turn_id'] == 'turn-1');
      final decodedPage = DiscussionSegment.listFromJson(
        aiFromPage[DiscussionSegment.storageKey],
      )!;
      expect(
        decodedPage.map((s) => s.toJson()),
        segments.map((s) => s.toJson()),
      );
    });

    test('reads older sessions without persona_segments_v1 cleanly', () async {
      const sessionId = 'memex_agent_legacy_no_segments';
      final storage = ChatSessionStorage.instance;
      await _writeLegacyYaml(
        userId: userId,
        sessionId: sessionId,
        data: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'super_agent_home',
          'title': 'Old session',
          'created_at': '2026-12-20T10:00:00.000Z',
          'updated_at': '2026-12-20T10:01:00.000Z',
          'messages': [
            {
              'role': 'ai',
              'turn_id': 'turn-old',
              'timestamp': '2026-12-20T10:01:00.000Z',
              'content': [
                {'type': 'text', 'text': 'Ok.\n\n**Curador:** Boa ideia.'},
              ],
            },
          ],
        },
      );

      final loaded = await storage.loadMessages(userId, sessionId);
      expect(loaded, hasLength(1));
      expect(loaded.single.containsKey(DiscussionSegment.storageKey), isFalse);
      expect(
        DiscussionSegment.listFromJson(
          loaded.single[DiscussionSegment.storageKey],
        ),
        isNull,
      );
      expect(_messageText(loaded.single), 'Ok.\n\n**Curador:** Boa ideia.');
    });

    test(
        'updateAssistantMessage updates reply in place, replaces usage, preserves malformed lines and leaves no tmp',
        () async {
      const sessionId = 'memex_agent_update_assistant';
      final storage = ChatSessionStorage.instance;
      await storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'title': 'Update in place',
          'created_at': '2026-12-29T10:00:00.000Z',
          'updated_at': '2026-12-29T10:00:00.000Z',
        },
      );

      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': 'turn-a',
          'content': [
            {'type': 'text', 'text': 'Pergunta A'},
          ],
          'timestamp': '2026-12-29T10:00:01.000Z',
        },
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'ai',
          'turn_id': 'turn-a',
          'content': [
            {'type': 'text', 'text': 'Resposta A inicial'},
          ],
          'timestamp': '2026-12-29T10:00:02.000Z',
          'usage': {
            'prompt_tokens': 100,
            'completion_tokens': 20,
            'cached_tokens': 10,
            'effective_prompt_tokens': 100,
            'cached_tokens_for_rate': 10,
            'total_tokens': 120,
            'total_cost': 0.01,
          },
        },
        usage: {
          'prompt_tokens': 100,
          'completion_tokens': 20,
          'cached_tokens': 10,
          'effective_prompt_tokens': 100,
          'cached_tokens_for_rate': 10,
          'total_tokens': 120,
          'total_cost': 0.01,
        },
      );

      // Inject a malformed line into messages.jsonl before user B.
      const malformedLine = '{"role":"user","broken":true';
      final messagesFile = File(storage.messagesPath(userId, sessionId));
      await messagesFile.writeAsString(
        '$malformedLine\n',
        mode: FileMode.append,
        flush: true,
      );

      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': 'turn-b',
          'content': [
            {'type': 'text', 'text': 'Pergunta B posterior'},
          ],
          'timestamp': '2026-12-29T10:00:03.000Z',
        },
      );

      final updatedTotal = await storage.updateAssistantMessage(
        userId: userId,
        sessionId: sessionId,
        turnId: 'turn-a',
        changes: {
          'content': [
            {'type': 'text', 'text': 'Resposta A atualizada'},
          ],
        },
        usage: {
          'prompt_tokens': 150,
          'completion_tokens': 35,
          'cached_tokens': 15,
          'effective_prompt_tokens': 150,
          'cached_tokens_for_rate': 15,
          'total_tokens': 185,
          'total_cost': 0.02,
        },
      );

      expect(updatedTotal?['prompt_tokens'], 150);
      expect(updatedTotal?['completion_tokens'], 35);
      expect(updatedTotal?['total_tokens'], 185);
      expect(updatedTotal?['total_cost'], closeTo(0.02, 1e-9));

      final rawLines = await messagesFile.readAsLines();
      expect(rawLines, hasLength(4));
      expect(rawLines[2], malformedLine);

      final loaded = await storage.loadMessages(userId, sessionId);
      expect(loaded, hasLength(3));
      expect(loaded[0]['role'], 'user');
      expect(loaded[0]['turn_id'], 'turn-a');
      expect(loaded[1]['role'], 'ai');
      expect(loaded[1]['turn_id'], 'turn-a');
      expect(loaded[1]['timestamp'], '2026-12-29T10:00:02.000Z');
      expect(_messageText(loaded[1]), 'Resposta A atualizada');
      expect(loaded[2]['role'], 'user');
      expect(loaded[2]['turn_id'], 'turn-b');

      final metadata = jsonDecode(
        await File(storage.metadataPath(userId, sessionId)).readAsString(),
      ) as Map<String, dynamic>;
      expect(metadata['last_message_preview'], 'Pergunta B posterior');
      expect(metadata['total_usage']['prompt_tokens'], 150);
      expect(metadata['total_usage']['total_tokens'], 185);

      // Non-existent turn returns null and does not modify messages.jsonl.
      final bytesBeforeMissing = await messagesFile.readAsBytes();
      final missingResult = await storage.updateAssistantMessage(
        userId: userId,
        sessionId: sessionId,
        turnId: 'turn-inexistente',
        changes: {
          'content': [
            {'type': 'text', 'text': 'Nao deve gravar'},
          ],
        },
        usage: const {'total_tokens': 999},
      );
      expect(missingResult, isNull);
      expect(await messagesFile.readAsBytes(), bytesBeforeMissing);

      final sessionDir = messagesFile.parent;
      final tmpFiles = sessionDir
          .listSync()
          .where((entity) => entity.path.endsWith('.tmp'))
          .toList();
      expect(tmpFiles, isEmpty);
    });
  });
}

class _BlockingJsonlFileStore extends JsonlFileStore {
  _BlockingJsonlFileStore() : super(loggerName: 'BlockingChatSessionJsonl');

  Completer<void>? _partialWritten;
  Completer<void>? _finish;
  bool _blockNext = false;

  Future<void> get partialWritten => _partialWritten!.future;

  void blockNextAppend() {
    _partialWritten = Completer<void>();
    _finish = Completer<void>();
    _blockNext = true;
  }

  void finishAppend() => _finish!.complete();

  @override
  Future<JsonlAppendResult> append(
    File file,
    List<Map<String, dynamic>> objects,
  ) async {
    final partialWritten = _partialWritten;
    final finish = _finish;
    if (!_blockNext || partialWritten == null || finish == null) {
      return super.append(file, objects);
    }
    _blockNext = false;

    await file.parent.create(recursive: true);
    final startOffset = await file.exists() ? await file.length() : 0;
    final bytes = utf8.encode('${objects.map(jsonEncode).join('\n')}\n');
    final split = bytes.length - 3;
    await file.writeAsBytes(
      bytes.sublist(0, split),
      mode: FileMode.append,
      flush: true,
    );
    partialWritten.complete();
    await finish.future;
    await file.writeAsBytes(
      bytes.sublist(split),
      mode: FileMode.append,
      flush: true,
    );
    return JsonlAppendResult(
      startOffset: startOffset,
      endOffset: startOffset + bytes.length,
    );
  }
}

String _messageText(Map<String, dynamic> message) {
  final content = message['content'] as List<dynamic>;
  final textPart = content.single as Map<String, dynamic>;
  return textPart['text'] as String;
}

Future<void> _writeLegacyYaml({
  required String userId,
  required String sessionId,
  required Map<String, dynamic> data,
}) async {
  final sessionPath = p.join(
    FileSystemService.instance.getChatSessionsPath(userId),
    '$sessionId.yaml',
  );
  await FileSystemService.instance.writeYamlFile(sessionPath, data);
}

Future<Map<String, dynamic>> _readMigrationState(String userId) async {
  final stateFile = File(p.join(
    FileSystemService.instance.getSystemPath(userId),
    'migration_state.json',
  ));
  if (!await stateFile.exists()) return const {};
  return Map<String, dynamic>.from(
    jsonDecode(await stateFile.readAsString()) as Map,
  );
}
