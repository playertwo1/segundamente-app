import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/state_util.dart';
import 'package:memex/data/services/agent_activity_service.dart';
import 'package:memex/data/services/chat_service.dart';
import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'reply-recovery-user';
const _turnId = 'turn-1';
const _runningTurnIdKey = 'running_chat_turn_id';
const _reply = 'Anotado, sem pressa.';

void main() {
  late Directory tempDir;
  late AppDatabase db;
  late HttpServer server;
  late int modelCalls;
  Future<void> Function()? onModelCall;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await UserStorage.saveUser(_userId);
    tempDir = await Directory.systemTemp.createTemp('memex_reply_recovery_');
    await FileSystemService.init(tempDir.path);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
    AgentActivityService.setInstance(LocalAgentActivityService.instance);

    modelCalls = 0;
    onModelCall = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await utf8.decodeStream(request);
      modelCalls++;
      await onModelCall?.call();
      request.response.headers.contentType =
          ContentType('text', 'event-stream', charset: 'utf-8');
      for (final choice in [
        {
          'index': 0,
          'delta': {'role': 'assistant', 'content': _reply},
          'finish_reason': null,
        },
        {'index': 0, 'delta': <String, dynamic>{}, 'finish_reason': 'stop'},
      ]) {
        request.response.write('data: ${jsonEncode({
              'id': 'c1',
              'object': 'chat.completion.chunk',
              'created': 1,
              'model': 'test-model',
              'choices': [choice],
            })}\n\n');
      }
      request.response.write('data: [DONE]\n\n');
      await request.response.close();
    });
    await UserStorage.saveLLMConfigs([
      LLMConfig(
        key: LLMConfig.defaultClientKey,
        type: LLMConfig.typeChatCompletion,
        modelId: 'test-model',
        apiKey: 'test-key',
        baseUrl: 'http://127.0.0.1:${server.port}',
      ),
    ]);
  });

  tearDown(() async {
    await server.close(force: true);
    await LocalAssetServer.stopServer();
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> createSession(String sessionId) {
    return ChatSessionStorage.instance.createSession(
      userId: _userId,
      sessionId: sessionId,
      metadata: {
        'session_id': sessionId,
        'agent_name': 'memex_agent',
        'scene': 'super_agent_home',
        'title': 'Recovery',
      },
      messages: [
        {
          'role': 'user',
          'turn_id': _turnId,
          'content': [
            {'type': 'text', 'text': 'Que dia longo.'},
          ],
        },
      ],
    );
  }

  Future<void> runTurn(String sessionId) {
    return ChatService.instance.handleSuperAgentChatTurnTask(
      _userId,
      {
        'session_id': sessionId,
        'turn_id': _turnId,
        'message': 'Que dia longo.',
        'agent_name': 'memex_agent',
        'scene': 'super_agent_home',
        'agent_state_session_id': sessionId,
      },
      TaskContext(
        taskId: 'task-$sessionId',
        taskType: 'super_agent_chat_turn_task',
      ),
    );
  }

  Future<List<String>> storedReplies(String sessionId) async {
    final messages =
        await ChatSessionStorage.instance.loadMessages(_userId, sessionId);
    return [
      for (final message in messages)
        if (message['role'] == 'ai')
          ((message['content'] as List).first as Map)['text'] as String,
    ];
  }

  Future<AgentState> state(String sessionId) =>
      loadOrCreateAgentState(sessionId, {'userId': _userId});

  test('a turn whose agent finished only stores its reply after a restart',
      () async {
    const sessionId = 'memex_agent_recovery_restart';
    await createSession(sessionId);
    final saved = await state(sessionId);
    saved.isRunning = false;
    saved.metadata[_runningTurnIdKey] = _turnId;
    saved.history.messages.addAll([
      UserMessage.text('Que dia longo.'),
      ModelMessage(
        model: 'test-model',
        textOutput: '**Ninguém:** Descansa.\n\n$_reply',
        stopReason: 'stop',
      ),
    ]);
    await saveAgentState(saved);

    await runTurn(sessionId);

    expect((await storedReplies(sessionId)).single, contains(_reply));
    final after = await state(sessionId);
    expect(after.metadata.containsKey(_runningTurnIdKey), isFalse);
    expect(after.history.messages.whereType<UserMessage>(), hasLength(1));
  });

  test('a finished turn without text is closed instead of running again',
      () async {
    const sessionId = 'memex_agent_recovery_empty';
    await createSession(sessionId);
    final saved = await state(sessionId);
    saved.isRunning = false;
    saved.metadata[_runningTurnIdKey] = _turnId;
    saved.history.messages.addAll([
      UserMessage.text('Que dia longo.'),
      ModelMessage(model: 'test-model', stopReason: 'stop'),
    ]);
    await saveAgentState(saved);

    await runTurn(sessionId);

    expect(await storedReplies(sessionId), hasLength(1));
    final after = await state(sessionId);
    expect(after.metadata.containsKey(_runningTurnIdKey), isFalse);
    expect(after.history.messages.whereType<UserMessage>(), hasLength(1));
  });

  test('a disk failure on the reply is retried without running the agent again',
      () async {
    const sessionId = 'memex_agent_recovery_disk';
    await createSession(sessionId);
    final messagesPath = p.join(
      FileSystemService.instance.getChatSessionsPath(_userId),
      sessionId,
      ChatSessionStorage.messagesFileName,
    );
    final backup = File('$messagesPath.bak');
    onModelCall = () async {
      onModelCall = null;
      await File(messagesPath).rename(backup.path);
      await Directory(messagesPath).create();
    };

    await expectLater(runTurn(sessionId), throwsA(anything));
    final failed = await state(sessionId);
    expect(failed.isRunning, isFalse);
    expect(failed.metadata[_runningTurnIdKey], _turnId);
    final agentMessages = failed.history.messages.length;

    await Directory(messagesPath).delete();
    await backup.rename(messagesPath);
    await runTurn(sessionId);

    expect((await storedReplies(sessionId)).single, contains(_reply));
    final after = await state(sessionId);
    expect(after.history.messages, hasLength(agentMessages));
    expect(after.metadata.containsKey(_runningTurnIdKey), isFalse);
  });

  test('a normal turn runs once, stores the reply and forgets the turn',
      () async {
    const sessionId = 'memex_agent_recovery_normal';
    await createSession(sessionId);

    await runTurn(sessionId);

    expect(modelCalls, greaterThan(0));
    expect((await storedReplies(sessionId)).single, contains(_reply));
    final after = await state(sessionId);
    expect(after.isRunning, isFalse);
    expect(after.metadata.containsKey(_runningTurnIdKey), isFalse);
  });
}
