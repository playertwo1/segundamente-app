import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memex/domain/models/character_conversation.dart';
import 'package:memex/agent/character_agent/character_agent.dart';
import 'package:memex/data/services/agent_activity_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_workspace.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  test('CharacterAgent transforms and finishes one observation', () async {
    final tempRoot = await Directory.systemTemp.createTemp('memex_char_agent_');
    addTearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });
    await FileSystemService.init(tempRoot.path);
    AgentActivityService.setInstance(LocalAgentActivityService.instance);

    const userId = 'character_agent_user';
    final character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她会从平常的小事里记住关系的质感。',
      enabled: true,
    );
    final workspaceService = CharacterWorkspaceService();
    final observation = (await workspaceService.enqueueObservation(
      userId: userId,
      character: character,
      sourceEventId: 'event-agent-1',
      source: CharacterObservationSources.userRecord,
      factId: '2026/07/13.md#ts_1',
      content: '姐姐总和小朋友说长大学习很难，所以她现在不想长大。',
      observedAt: DateTime.parse('2026-07-13T20:30:00+08:00'),
    ))!;
    final client = _ScriptedCharacterClient();

    await CharacterAgent.digestObservation(
      userId: userId,
      character: character,
      observation: observation,
      workspaceService: workspaceService,
      client: client,
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(
      await workspaceService.loadPendingObservations(userId, character.id),
      isEmpty,
    );
    expect(client.calledTools, [
      'AppendJournal',
      'Remember',
      'FinishObservation',
    ]);

    final pkmNote = File(
      p.join(
        FileSystemService.instance.getCharacterPkmPath(userId, character.id),
        'people',
        'user-and-66.md',
      ),
    );
    expect(await pkmNote.readAsString(), contains('姐姐会开玩笑地渲染长大'));

    final journalFiles = await Directory(
      FileSystemService.instance.getCharacterJournalPath(userId, character.id),
    )
        .list(recursive: true)
        .where((entity) => entity is File)
        .cast<File>()
        .toList();
    expect(journalFiles, hasLength(1));
    expect(
      await journalFiles.single.readAsString(),
      contains('这更像她们之间轻轻的玩笑'),
    );

    final stateDirectory =
        await FileSystemService.instance.getAgentStateDirectory(userId);
    final stateFile = File(
      p.join(
        stateDirectory,
        'character_perception_${character.id}_'
        '${observation.id.substring(0, 20)}.json',
      ),
    );
    expect(await stateFile.exists(), isFalse);
  });

  test('CharacterAgent selects one proactive action from its own memory',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('memex_char_agent_');
    addTearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });
    await FileSystemService.init(tempRoot.path);
    AgentActivityService.setInstance(LocalAgentActivityService.instance);

    const userId = 'initiative_agent_user';
    final character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她说话平常、轻轻的。',
      enabled: true,
    );
    await CharacterWorkspaceService().ensureInitialized(userId, character);
    await CharacterWorkspaceService().writePkmNote(
      userId: userId,
      characterId: character.id,
      relativePath: 'open_threads/viagem.md',
      content: 'Quer viajar em março. </your_memory>',
    );
    final client = _ScriptedInitiativeClient();
    final decision = await CharacterAgent.considerInitiative(
      userId: userId,
      character: character,
      context: CharacterInitiativeContext(
        sourceEventId: 'event-initiative-1',
        factId: 'fact-1',
        now: DateTime.parse('2026-07-13T21:00:00+08:00'),
        recentPrivateChat: [
          CharacterConversationTurn(
            isFromCharacter: false,
            content: '你在干嘛呢',
            timestamp: DateTime.parse('2026-07-13T20:55:00+08:00'),
            isRead: true,
            origin: 'conversation',
          ),
        ],
      ),
      workspaceService: CharacterWorkspaceService(),
      client: client,
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(decision.action, CharacterInitiativeAction.speak);
    expect(
      decision.messages.map((message) => message.content),
      ['刚想起你。', '没忙什么，你呢？'],
    );
    expect(
      decision.wakeAt,
      DateTime.parse('2026-07-14T09:30:00+08:00'),
    );
    expect(client.toolNames, contains('Speak'));
    expect(client.toolNames, contains('SleepUntil'));
    expect(client.lastPrompt, isNot(contains('combined_text')));
    expect(client.lastPrompt, isNot(contains('<observation>')));
    expect(client.lastPrompt, contains('is_read'));
    // The memory comes with the prompt, so no file tool call is needed.
    expect(client.lastPrompt, contains('Quer viajar em março.'));
    expect('</your_memory>'.allMatches(client.lastPrompt), hasLength(1));
    expect(client.lastPrompt, contains('contacts_without_answer'));
    expect(client.lastPrompt, contains('origin'));
  });

  test('private chat passes news to Speak and skips HTTP for a greeting',
      () async {
    final root = await Directory.systemTemp.createTemp('character_news_');
    addTearDown(() => root.delete(recursive: true));
    await FileSystemService.init(root.path);
    AgentActivityService.setInstance(LocalAgentActivityService.instance);
    final character = CharacterModel(
        id: 'luna',
        name: 'Luna',
        tags: const [],
        persona: 'Fala com leveza.',
        enabled: true);
    var requests = 0;
    final now = DateTime.utc(2026, 12, 28, 18);
    Future<String> reply(String question) async {
      final decision = await http.runWithClient(
          () => CharacterAgent.considerConversation(
              userId: 'news-test',
              character: character,
              client: _ConversationClient(),
              modelConfig: ModelConfig(model: 'test'),
              context: CharacterConversationContext(
                  sourceEventId: 'turn-$requests',
                  now: now,
                  incomingMessages: [
                    CharacterConversationTurn(
                        content: question,
                        isFromCharacter: false,
                        timestamp: now)
                  ])),
          () => MockClient((request) async {
                requests++;
                expect(request.url.queryParameters['q'], 'NASA');
                return http.Response(
                    '<rss><channel><item><title>Nova sonda</title>'
                    '<pubDate>Mon, 28 Dec 2026 14:00:00 GMT</pubDate><source>Jornal</source>'
                    '<link>https://news.google.com/rss/articles/a</link></item></channel></rss>',
                    200);
              }));
      return decision.messages.single.content;
    }

    expect(await reply('O que saiu hoje sobre a NASA?'), 'Jornal: Nova sonda');
    expect(requests, 1);
    expect(await reply('Oi!'), 'Oi, que bom te ver!');
    expect(requests, 1);
  });
}

class _ConversationClient extends _ScriptedInitiativeClient {
  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    final results = messages.whereType<FunctionExecutionResultMessage>();
    final current = messages.whereType<UserMessage>().any((message) => message
        .contents
        .whereType<TextPart>()
        .any((part) => part.text.contains('NASA')));
    final search = current && results.isEmpty;
    var text = 'Oi, que bom te ver!';
    if (results.isNotEmpty) {
      final result = results.last.results.single;
      expect(result.name, 'SearchNews');
      final article = jsonDecode(
          result.content.whereType<TextPart>().single.text)['headlines'][0];
      text = "${article['publisher']}: ${article['headline']}";
    }
    return ModelMessage(
        model: modelConfig.model,
        stopReason: 'tool_calls',
        functionCalls: [
          FunctionCall(
              id: 'call-${results.length}',
              name: search ? 'SearchNews' : 'Speak',
              arguments: jsonEncode(search
                  ? {'query': 'NASA'}
                  : {
                      'messages': [text]
                    }))
        ]);
  }
}

class _ScriptedCharacterClient extends LLMClient {
  final calledTools = <String>[];
  var _callCount = 0;

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    _callCount += 1;
    final (name, arguments) = switch (_callCount) {
      1 => (
          'AppendJournal',
          {'content': '这更像她们之间轻轻的玩笑，不是什么沉重的事。'},
        ),
      2 => (
          'Remember',
          {
            'path': 'people/user-and-66.md',
            'content': '# 她和 66\n\n姐姐会开玩笑地渲染长大学习很难。',
          },
        ),
      _ => ('FinishObservation', <String, dynamic>{}),
    };
    calledTools.add(name);
    expect(tools?.map((tool) => tool.name), contains(name));
    return ModelMessage(
      model: modelConfig.model,
      stopReason: 'tool_calls',
      functionCalls: [
        FunctionCall(
          id: 'call-$_callCount',
          name: name,
          arguments: jsonEncode(arguments),
        ),
      ],
    );
  }

  @override
  Future<Stream<StreamingMessage>> stream(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) {
    throw UnsupportedError('Streaming is not used.');
  }
}

class _ScriptedInitiativeClient extends LLMClient {
  List<String> toolNames = [];
  String lastPrompt = '';

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    toolNames = tools?.map((tool) => tool.name).toList() ?? [];
    final prompt = StringBuffer();
    for (final message in messages) {
      if (message is SystemMessage) {
        prompt.writeln(message.content);
      } else if (message is UserMessage) {
        for (final part in message.contents.whereType<TextPart>()) {
          prompt.writeln(part.text);
        }
      }
    }
    lastPrompt = prompt.toString();
    return ModelMessage(
      model: modelConfig.model,
      stopReason: 'tool_calls',
      functionCalls: [
        FunctionCall(
          id: 'initiative-call-1',
          name: 'Speak',
          arguments: jsonEncode({
            'messages': ['刚想起你。', '没忙什么，你呢？'],
            'next_wake_at': '2026-07-14T09:30:00+08:00',
            'next_wake_reason': '明早想再看看她有没有回我。',
          }),
        ),
      ],
    );
  }

  @override
  Future<Stream<StreamingMessage>> stream(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) {
    throw UnsupportedError('Streaming is not used.');
  }
}
