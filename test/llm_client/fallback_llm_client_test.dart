import 'dart:async';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/llm_client/fallback_llm_client.dart';
import 'package:memex/utils/user_storage.dart';

class _MockTestLLMClient extends LLMClient {
  final Future<ModelMessage> Function(ModelConfig modelConfig)? onGenerate;
  final Future<Stream<StreamingMessage>> Function(ModelConfig modelConfig)?
      onStream;

  _MockTestLLMClient({this.onGenerate, this.onStream});

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    if (onGenerate != null) {
      return onGenerate!(modelConfig);
    }
    return ModelMessage(
      model: modelConfig.model,
      textOutput: 'success from ${modelConfig.model}',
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
  }) async {
    if (onStream != null) {
      return onStream!(modelConfig);
    }
    return Stream.value(
      StreamingMessage(
        modelMessage: ModelMessage(
          model: modelConfig.model,
          textOutput: 'stream from ${modelConfig.model}',
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messages = [UserMessage.text('Hello')];
  final dummyModelConfig = ModelConfig(model: 'primary-model');

  group('FallbackLLMClient', () {
    setUp(FallbackLLMClient.resetCooldowns);
    test('returns primary result directly when primary succeeds', () async {
      int primaryCalls = 0;
      int fallbackCalls = 0;

      final primary = _MockTestLLMClient(
        onGenerate: (cfg) async {
          primaryCalls++;
          return ModelMessage(model: cfg.model, textOutput: 'chatgpt output');
        },
      );

      final fallback = _MockTestLLMClient(
        onGenerate: (cfg) async {
          fallbackCalls++;
          return ModelMessage(model: cfg.model, textOutput: 'claude output');
        },
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: fallback,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final response = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );

      expect(primaryCalls, 1);
      expect(fallbackCalls, 0);
      expect(response.textOutput, 'chatgpt output');
      expect(response.model, 'gpt-5.6');
    });

    test('falls back to secondary when primary throws rate limit or error',
        () async {
      int primaryCalls = 0;
      int fallbackCalls = 0;

      final primary = _MockTestLLMClient(
        onGenerate: (_) async {
          primaryCalls++;
          throw Exception('Rate limit 429');
        },
      );

      final fallback = _MockTestLLMClient(
        onGenerate: (cfg) async {
          fallbackCalls++;
          return ModelMessage(model: cfg.model, textOutput: 'claude recovered');
        },
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: fallback,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final response = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );

      expect(primaryCalls, 1);
      expect(fallbackCalls, 1);
      expect(response.textOutput, 'claude recovered');
      expect(response.model, 'claude-sonnet-5-5');
    });

    test('cascades through multiple failing models to find working one',
        () async {
      final primary = _MockTestLLMClient(
        onGenerate: (_) async => throw Exception('ChatGPT down'),
      );
      final secondary = _MockTestLLMClient(
        onGenerate: (_) async => throw Exception('Claude rate limited'),
      );
      final tertiary = _MockTestLLMClient(
        onGenerate: (cfg) async =>
            ModelMessage(model: cfg.model, textOutput: 'Gemini saved the day'),
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: secondary,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
          FallbackCandidate(
            key: 'gemini',
            name: 'Gemini',
            client: tertiary,
            modelConfig: ModelConfig(model: 'gemini-2.5-flash'),
          ),
        ],
      );

      final response = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );

      expect(response.textOutput, 'Gemini saved the day');
      expect(response.model, 'gemini-2.5-flash');
    });

    test('throws error if all candidates fail', () async {
      final primary = _MockTestLLMClient(
        onGenerate: (_) async => throw Exception('Error 1'),
      );
      final secondary = _MockTestLLMClient(
        onGenerate: (_) async => throw Exception('Error 2'),
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'c1',
            name: 'C1',
            client: primary,
            modelConfig: ModelConfig(model: 'm1'),
          ),
          FallbackCandidate(
            key: 'c2',
            name: 'C2',
            client: secondary,
            modelConfig: ModelConfig(model: 'm2'),
          ),
        ],
      );

      expect(
        () => client.generate(messages, modelConfig: dummyModelConfig),
        throwsA(isA<Exception>()),
      );
    });

    test('stream falls back to secondary when primary stream connection fails',
        () async {
      final primary = _MockTestLLMClient(
        onStream: (_) async => throw Exception('Connection timeout'),
      );
      final fallback = _MockTestLLMClient(
        onStream: (cfg) async => Stream.value(
          StreamingMessage(
            modelMessage: ModelMessage(
              model: cfg.model,
              textOutput: 'fallback stream output',
            ),
          ),
        ),
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: fallback,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final stream =
          await client.stream(messages, modelConfig: dummyModelConfig);
      final chunks = await stream.toList();

      expect(chunks.length, 1);
      expect(chunks.first.modelMessage?.textOutput, 'fallback stream output');
      expect(chunks.first.modelMessage?.model, 'claude-sonnet-5-5');
    });

    test('skips rate-limited ChatGPT on subsequent calls during cooldown',
        () async {
      var now = DateTime(2026, 12, 20, 9, 0);
      int chatgptCalls = 0;
      int claudeCalls = 0;

      final chatgpt = _MockTestLLMClient(
        onGenerate: (_) async {
          chatgptCalls++;
          throw Exception('429 insufficient_quota');
        },
      );
      final claude = _MockTestLLMClient(
        onGenerate: (cfg) async {
          claudeCalls++;
          return ModelMessage(model: cfg.model, textOutput: 'claude ok');
        },
      );

      final client = FallbackLLMClient(
        clock: () => now,
        rateLimitCooldown: const Duration(minutes: 5),
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: chatgpt,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: claude,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final first = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );
      expect(first.textOutput, 'claude ok');
      expect(chatgptCalls, 1);
      expect(claudeCalls, 1);
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isTrue);

      // Next call within cooldown goes directly to Claude without hitting ChatGPT
      now = now.add(const Duration(minutes: 2));
      final second = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );
      expect(second.textOutput, 'claude ok');
      expect(chatgptCalls, 1);
      expect(claudeCalls, 2);
    });

    test('cascades directly to Gemini when ChatGPT and Claude are in cooldown',
        () async {
      var now = DateTime(2026, 12, 20, 9, 0);
      int chatgptCalls = 0;
      int claudeCalls = 0;
      int geminiCalls = 0;

      final chatgpt = _MockTestLLMClient(
        onGenerate: (_) async {
          chatgptCalls++;
          throw Exception('HTTP 429 rate limit exceeded');
        },
      );
      final claude = _MockTestLLMClient(
        onGenerate: (_) async {
          claudeCalls++;
          throw Exception('quota_exceeded');
        },
      );
      final gemini = _MockTestLLMClient(
        onGenerate: (cfg) async {
          geminiCalls++;
          return ModelMessage(model: cfg.model, textOutput: 'gemini ok');
        },
      );

      final client = FallbackLLMClient(
        clock: () => now,
        rateLimitCooldown: const Duration(minutes: 5),
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: chatgpt,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: claude,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
          FallbackCandidate(
            key: 'gemini',
            name: 'Gemini',
            client: gemini,
            modelConfig: ModelConfig(model: 'gemini-2.5-flash'),
          ),
        ],
      );

      await client.generate(messages, modelConfig: dummyModelConfig);
      expect(chatgptCalls, 1);
      expect(claudeCalls, 1);
      expect(geminiCalls, 1);

      now = now.add(const Duration(minutes: 1));
      final second = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );
      expect(second.textOutput, 'gemini ok');
      expect(chatgptCalls, 1);
      expect(claudeCalls, 1);
      expect(geminiCalls, 2);
    });

    test('retries primary and clears cooldown after expiry', () async {
      var now = DateTime(2026, 12, 20, 9, 0);
      bool shouldFail = true;

      final chatgpt = _MockTestLLMClient(
        onGenerate: (cfg) async {
          if (shouldFail) throw Exception('429 Too Many Requests');
          return ModelMessage(model: cfg.model, textOutput: 'chatgpt back');
        },
      );
      final claude = _MockTestLLMClient(
        onGenerate: (cfg) async =>
            ModelMessage(model: cfg.model, textOutput: 'claude fallback'),
      );

      final client = FallbackLLMClient(
        clock: () => now,
        rateLimitCooldown: const Duration(minutes: 5),
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: chatgpt,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: claude,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final first = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );
      expect(first.textOutput, 'claude fallback');
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isTrue);

      shouldFail = false;
      now = now.add(const Duration(minutes: 6));
      final second = await client.generate(
        messages,
        modelConfig: dummyModelConfig,
      );
      expect(second.textOutput, 'chatgpt back');
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isFalse);
    });

    test('honors Retry-After header from DioException 429', () async {
      final now = DateTime(2026, 12, 20, 9, 0);
      final requestOptions = RequestOptions(path: '/v1/responses');
      final dio429 = DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 429,
          headers: Headers.fromMap({
            'retry-after': ['120'],
          }),
        ),
      );

      final client = FallbackLLMClient(
        clock: () => now,
        rateLimitCooldown: const Duration(minutes: 5),
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: _MockTestLLMClient(
              onGenerate: (_) async => throw dio429,
            ),
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: _MockTestLLMClient(),
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      await client.generate(messages, modelConfig: dummyModelConfig);
      expect(
        FallbackLLMClient.cooldownUntil('chatgpt', now: now),
        now.add(const Duration(seconds: 120)),
      );
    });

    test('still attempts all candidates when every candidate is in cooldown',
        () async {
      final now = DateTime(2026, 12, 20, 9, 0);
      int chatgptCalls = 0;

      final client = FallbackLLMClient(
        clock: () => now,
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: _MockTestLLMClient(
              onGenerate: (_) async {
                chatgptCalls++;
                throw Exception('429 limit reached');
              },
            ),
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: _MockTestLLMClient(
              onGenerate: (_) async => throw Exception('429 overloaded'),
            ),
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      await expectLater(
        () => client.generate(messages, modelConfig: dummyModelConfig),
        throwsA(isA<Exception>()),
      );
      expect(chatgptCalls, 1);

      // Even with both cooling down, next call still attempts ChatGPT
      await expectLater(
        () => client.generate(messages, modelConfig: dummyModelConfig),
        throwsA(isA<Exception>()),
      );
      expect(chatgptCalls, 2);
    });

    test('stream error before data records cooldown and cascades to Gemini',
        () async {
      final now = DateTime(2026, 12, 20, 9, 0);
      final chatgpt = _MockTestLLMClient(
        onStream: (_) async => Stream<StreamingMessage>.error(
          Exception('429 rate limit exceeded'),
        ),
      );
      final claude = _MockTestLLMClient(
        onStream: (_) async => throw Exception('resource_exhausted'),
      );
      final gemini = _MockTestLLMClient(
        onStream: (cfg) async => Stream.value(
          StreamingMessage(
            modelMessage: ModelMessage(
              model: cfg.model,
              textOutput: 'gemini stream ok',
            ),
          ),
        ),
      );

      final client = FallbackLLMClient(
        clock: () => now,
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: chatgpt,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: claude,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
          FallbackCandidate(
            key: 'gemini',
            name: 'Gemini',
            client: gemini,
            modelConfig: ModelConfig(model: 'gemini-2.5-flash'),
          ),
        ],
      );

      final stream =
          await client.stream(messages, modelConfig: dummyModelConfig);
      final chunks = await stream.toList();

      expect(chunks.single.modelMessage?.textOutput, 'gemini stream ok');
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isTrue);
      expect(FallbackLLMClient.isInCooldown('claude', now: now), isTrue);
    });

    test(
        'stream fails over to secondary after retry control messages followed by 429 error',
        () async {
      final now = DateTime(2026, 12, 20, 9, 0);
      int secondaryCalls = 0;

      Stream<StreamingMessage> retryThen429() async* {
        yield StreamingMessage(
          controlMessage: StreamingControlMessage(
            controlFlag: StreamingControlFlag.retry,
            data: const {'retryReason': 'status 429'},
          ),
        );
        yield StreamingMessage(
          controlMessage: StreamingControlMessage(
            controlFlag: StreamingControlFlag.retry,
            data: const {'retryReason': 'status 429'},
          ),
        );
        throw Exception('Codex API error: 429 Too Many Requests');
      }

      final primary = _MockTestLLMClient(
        onStream: (_) async => retryThen429(),
      );

      final secondary = _MockTestLLMClient(
        onStream: (cfg) async {
          secondaryCalls++;
          return Stream.value(
            StreamingMessage(
              modelMessage: ModelMessage(
                model: cfg.model,
                textOutput: 'claude recovered after retry control',
              ),
            ),
          );
        },
      );

      final client = FallbackLLMClient(
        clock: () => now,
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: secondary,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final stream =
          await client.stream(messages, modelConfig: dummyModelConfig);
      final chunks = await stream.toList();

      expect(secondaryCalls, 1);
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isTrue);
      expect(FallbackLLMClient.isInCooldown('claude', now: now), isFalse);
      final modelMessages =
          chunks.where((m) => m.modelMessage != null).toList();
      expect(modelMessages.length, 1);
      expect(
        modelMessages.single.modelMessage?.textOutput,
        'claude recovered after retry control',
      );
      expect(modelMessages.single.modelMessage?.model, 'claude-sonnet-5-5');
    });

    test(
        'stream cascades through multiple candidates that emit only retry control messages before failing',
        () async {
      final now = DateTime(2026, 12, 20, 9, 0);

      Stream<StreamingMessage> retryThenFail(String errorMessage) async* {
        yield StreamingMessage(
          controlMessage: StreamingControlMessage(
            controlFlag: StreamingControlFlag.retry,
            data: {'retryReason': errorMessage},
          ),
        );
        throw Exception(errorMessage);
      }

      final primary = _MockTestLLMClient(
        onStream: (_) async => retryThenFail('429 rate limit exceeded'),
      );
      final secondary = _MockTestLLMClient(
        onStream: (_) async => retryThenFail('429 quota_exceeded'),
      );
      final tertiary = _MockTestLLMClient(
        onStream: (cfg) async => Stream.value(
          StreamingMessage(
            modelMessage: ModelMessage(
              model: cfg.model,
              textOutput: 'gemini saved after multi-hop retries',
            ),
          ),
        ),
      );

      final client = FallbackLLMClient(
        clock: () => now,
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: secondary,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
          FallbackCandidate(
            key: 'gemini',
            name: 'Gemini',
            client: tertiary,
            modelConfig: ModelConfig(model: 'gemini-2.5-flash'),
          ),
        ],
      );

      final stream =
          await client.stream(messages, modelConfig: dummyModelConfig);
      final chunks = await stream.toList();

      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isTrue);
      expect(FallbackLLMClient.isInCooldown('claude', now: now), isTrue);
      final modelMessages =
          chunks.where((m) => m.modelMessage != null).toList();
      expect(modelMessages.single.modelMessage?.textOutput,
          'gemini saved after multi-hop retries');
    });

    test(
        'stream propagates error without switching providers once modelMessage is emitted',
        () async {
      int secondaryCalls = 0;

      Stream<StreamingMessage> partialThenFail(ModelConfig cfg) async* {
        yield StreamingMessage(
          controlMessage: StreamingControlMessage(
            controlFlag: StreamingControlFlag.retry,
            data: const {'retryReason': 'status 503'},
          ),
        );
        yield StreamingMessage(
          modelMessage: ModelMessage(
            model: cfg.model,
            textOutput: 'partial output',
          ),
        );
        throw Exception('429 mid-stream failure');
      }

      final primary = _MockTestLLMClient(
        onStream: (cfg) async => partialThenFail(cfg),
      );
      final secondary = _MockTestLLMClient(
        onStream: (cfg) async {
          secondaryCalls++;
          return Stream.value(
            StreamingMessage(
              modelMessage: ModelMessage(
                model: cfg.model,
                textOutput: 'should not be called',
              ),
            ),
          );
        },
      );

      final client = FallbackLLMClient(
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: secondary,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final stream =
          await client.stream(messages, modelConfig: dummyModelConfig);
      final received = <StreamingMessage>[];
      Object? caughtError;

      final done = Completer<void>();
      stream.listen(
        received.add,
        onError: (Object e) => caughtError = e,
        onDone: done.complete,
      );
      await done.future;

      expect(secondaryCalls, 0);
      expect(caughtError, isA<Exception>());
      expect(caughtError.toString(), contains('mid-stream failure'));
      final modelMessages =
          received.where((m) => m.modelMessage != null).toList();
      expect(modelMessages.length, 1);
      expect(modelMessages.single.modelMessage?.textOutput, 'partial output');
    });

    test(
        'stream cancellation via cancelToken stops failover without switching providers',
        () async {
      final now = DateTime(2026, 12, 20, 9, 0);
      final cancelToken = CancelToken();
      int secondaryCalls = 0;

      Stream<StreamingMessage> retryThenCancel() async* {
        yield StreamingMessage(
          controlMessage: StreamingControlMessage(
            controlFlag: StreamingControlFlag.retry,
            data: const {'retryReason': 'status 429'},
          ),
        );
        cancelToken.cancel('user cancelled');
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: '/v1/responses'),
          reason: 'user cancelled',
        );
      }

      final primary = _MockTestLLMClient(
        onStream: (_) async => retryThenCancel(),
      );
      final secondary = _MockTestLLMClient(
        onStream: (cfg) async {
          secondaryCalls++;
          return Stream.value(
            StreamingMessage(
              modelMessage: ModelMessage(
                model: cfg.model,
                textOutput: 'should not switch on cancel',
              ),
            ),
          );
        },
      );

      final client = FallbackLLMClient(
        clock: () => now,
        candidates: [
          FallbackCandidate(
            key: 'chatgpt',
            name: 'ChatGPT',
            client: primary,
            modelConfig: ModelConfig(model: 'gpt-5.6'),
          ),
          FallbackCandidate(
            key: 'claude',
            name: 'Claude',
            client: secondary,
            modelConfig: ModelConfig(model: 'claude-sonnet-5-5'),
          ),
        ],
      );

      final stream = await client.stream(
        messages,
        modelConfig: dummyModelConfig,
        cancelToken: cancelToken,
      );

      await expectLater(
        stream.toList(),
        throwsA(
          isA<DioException>().having(
            (e) => e.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );
      expect(secondaryCalls, 0);
      expect(FallbackLLMClient.isInCooldown('chatgpt', now: now), isFalse);
    });
  });

  group('UserStorage.sortFallbackConfigs', () {
    test('defaults to OpenAI/ChatGPT -> Claude -> Gemini -> others', () {
      const configs = [
        LLMConfig(
          key: 'ollama',
          type: LLMConfig.typeOllama,
          apiKey: '',
          baseUrl: '',
          modelId: 'llama',
        ),
        LLMConfig(
          key: 'gemini',
          type: LLMConfig.typeGemini,
          apiKey: '',
          baseUrl: '',
          modelId: 'gemini',
        ),
        LLMConfig(
          key: 'claude',
          type: LLMConfig.typeClaude,
          apiKey: '',
          baseUrl: '',
          modelId: 'claude',
        ),
        LLMConfig(
          key: 'chatgpt',
          type: LLMConfig.typeOpenAiOauth,
          apiKey: '',
          baseUrl: '',
          modelId: 'gpt',
        ),
        LLMConfig(
          key: 'gemini_oauth',
          type: LLMConfig.typeGeminiOauth,
          apiKey: '',
          baseUrl: '',
          modelId: 'gemini-oauth',
        ),
      ];

      final sorted = UserStorage.sortFallbackConfigs(configs, const []);
      expect(
        sorted.map((c) => c.key).toList(),
        ['chatgpt', 'claude', 'gemini_oauth', 'gemini', 'ollama'],
      );
    });

    test('honors custom preferredOrder before default priority', () {
      const configs = [
        LLMConfig(
          key: 'gemini',
          type: LLMConfig.typeGemini,
          apiKey: '',
          baseUrl: '',
          modelId: 'gemini',
        ),
        LLMConfig(
          key: 'claude',
          type: LLMConfig.typeClaude,
          apiKey: '',
          baseUrl: '',
          modelId: 'claude',
        ),
        LLMConfig(
          key: 'chatgpt',
          type: LLMConfig.typeChatCompletion,
          apiKey: '',
          baseUrl: '',
          modelId: 'gpt',
        ),
      ];

      final sorted =
          UserStorage.sortFallbackConfigs(configs, const ['gemini', 'chatgpt']);
      expect(
        sorted.map((c) => c.key).toList(),
        ['gemini', 'chatgpt', 'claude'],
      );
    });
  });
}
