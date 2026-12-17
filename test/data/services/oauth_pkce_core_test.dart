import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logging/logging.dart';
import 'package:memex/app_startup.dart';
import 'package:memex/data/services/claude_auth_service.dart';
import 'package:memex/data/services/gemini_auth_service.dart';
import 'package:memex/data/services/local_server_service.dart';
import 'package:memex/data/services/oauth_pkce_core.dart';
import 'package:memex/data/services/openai_auth_service.dart';
import 'package:memex/data/services/speech_transcription_service.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/llm_client/codex_responses_client.dart';
import 'package:memex/utils/secret_storage.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _unsignedJwt(Map<String, dynamic> payload) {
  return JWT(payload).sign(SecretKey('test-secret'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    LocalServerService.resetBinderForTest();
    await LocalServerService.stop();
    await OpenAiAuthService.clearTokens();
    await ClaudeAuthService.clearTokens();
    await GeminiAuthService.clearTokens();
  });

  tearDown(() async {
    LocalServerService.resetBinderForTest();
    await LocalServerService.stop();
  });

  group('OAuthPkceCore', () {
    test('generates RFC 7636 compliant random strings and S256 challenges', () {
      // RFC 7636 Appendix B test vector.
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';
      expect(
        OAuthPkceCore.generateCodeChallenge(verifier),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );

      final pkce = OAuthPkceCore.generatePkcePair();
      expect(pkce.state.length, 32);
      expect(pkce.codeVerifier.length, 64);
      expect(
        pkce.codeChallenge,
        OAuthPkceCore.generateCodeChallenge(pkce.codeVerifier),
      );
      expect(pkce.codeChallenge, isNot(contains('=')));
    });

    test(
        'runAuthFlow fails fast on ensureServer error without launching browser',
        () async {
      var started = false;
      var browserLaunched = false;
      var callbackCleared = false;
      String? receivedError;

      await OAuthPkceCore.runAuthFlow(
        onStart: () => started = true,
        onSuccess: (_) => fail('should not succeed'),
        onError: (e) => receivedError = e,
        logger: Logger('test'),
        allowedCallbackPaths: const {'/auth/callback'},
        buildAuthUrl: (state, challenge) => Uri.parse('https://example.com'),
        ensureServer: () async => throw const SocketException('Address in use'),
        setCallback: (_) => fail('should not register callback'),
        clearCallback: () => callbackCleared = true,
        launchBrowser: (_) async {
          browserLaunched = true;
          return true;
        },
        exchangeCodeForAccountLabel: (_, __, ___) async => 'unused',
      );

      expect(started, isTrue);
      expect(browserLaunched, isFalse);
      expect(callbackCleared, isTrue);
      expect(receivedError, contains('Address in use'));
    });

    test('runAuthFlow completes full callback flow and ignores stray paths',
        () async {
      String? Function(Uri)? registeredCallback;
      var callbackCleared = false;
      var browserClosed = false;
      String? successLabel;
      String? capturedState;

      await OAuthPkceCore.runAuthFlow(
        onStart: () {},
        onSuccess: (label) => successLabel = label,
        onError: (e) => fail('unexpected error: $e'),
        logger: Logger('test'),
        allowedCallbackPaths: const {'/auth/callback'},
        buildAuthUrl: (state, challenge) {
          capturedState = state;
          return Uri.parse('https://example.com/auth?state=$state');
        },
        ensureServer: () async {},
        setCallback: (cb) => registeredCallback = cb,
        clearCallback: () => callbackCleared = true,
        launchBrowser: (_) async {
          scheduleMicrotask(() {
            // Stray path must be ignored.
            expect(
              registeredCallback!(
                  Uri.parse('http://localhost:1455/favicon.ico')),
              isNull,
            );
            // Valid callback completes flow.
            final html = registeredCallback!(
              Uri.parse(
                'http://localhost:1455/auth/callback?state=$capturedState&code=auth-code-1',
              ),
            );
            expect(html, contains('data-status="success"'));
          });
          return true;
        },
        closeBrowser: () async => browserClosed = true,
        exchangeCodeForAccountLabel: (code, verifier, state) async {
          expect(code, 'auth-code-1');
          expect(verifier.length, 64);
          expect(state, capturedState);
          return 'acc-123';
        },
      );

      expect(successLabel, 'acc-123');
      expect(callbackCleared, isTrue);
      expect(browserClosed, isTrue);
    });
  });

  group('OpenAiAuthService token exchange parsing', () {
    test('parses response cleanly when id_token is omitted', () {
      final accessJwt = _unsignedJwt({'chatgpt_account_id': 'acc-from-access'});
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(1000000);

      final parsed = OpenAiAuthService.parseTokenExchangeResponse(
        jsonEncode({
          'access_token': accessJwt,
          'refresh_token': 'ref-123',
          'expires_in': 1800,
        }),
        now: () => fixedNow,
      );

      expect(parsed.accessToken, accessJwt);
      expect(parsed.refreshToken, 'ref-123');
      expect(parsed.idToken, isNull);
      expect(parsed.accountId, 'acc-from-access');
      expect(parsed.expiresAt, 1000000 + 1800 * 1000);
    });

    test('falls back to default_account when neither token is a JWT', () {
      final parsed = OpenAiAuthService.parseTokenExchangeResponse(
        jsonEncode({
          'access_token': 'opaque-access',
          'refresh_token': 'opaque-refresh',
        }),
      );

      expect(parsed.accountId, 'default_account');
      expect(parsed.idToken, isNull);
    });

    test('throws clear exception when access_token or refresh_token is missing',
        () {
      expect(
        () => OpenAiAuthService.parseTokenExchangeResponse(
          jsonEncode({'refresh_token': 'ref-123'}),
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('access_token'),
          ),
        ),
      );

      expect(
        () => OpenAiAuthService.parseTokenExchangeResponse(
          jsonEncode({'access_token': 'acc-123'}),
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('refresh_token'),
          ),
        ),
      );
    });
  });

  group('OpenAiAuthService.getValidAccessToken', () {
    test('returns cached token when more than 60 seconds remain', () async {
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(1000000);
      await SecretStorage.write('openai_access_token', 'cached-access');
      await SecretStorage.write('openai_refresh_token', 'cached-refresh');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('openai_account_id', 'acc-1');
      await prefs.setInt(
          'openai_expires_at', fixedNow.millisecondsSinceEpoch + 61000);

      var networkCalled = false;
      final token = await http.runWithClient(
        () => OpenAiAuthService.getValidAccessToken(now: () => fixedNow),
        () => MockClient((request) async {
          networkCalled = true;
          return http.Response('{}', 500);
        }),
      );

      expect(token, 'cached-access');
      expect(networkCalled, isFalse);
    });

    test(
        'refreshes near-expiry token, persists new token, and rotates refresh token',
        () async {
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(2000000);
      await SecretStorage.write('openai_access_token', 'old-access');
      await SecretStorage.write('openai_refresh_token', 'old-refresh');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('openai_account_id', 'acc-1');
      // 30s left (within 60s expiry margin)
      await prefs.setInt(
          'openai_expires_at', fixedNow.millisecondsSinceEpoch + 30000);

      http.Request? capturedRequest;
      final token = await http.runWithClient(
        () => OpenAiAuthService.getValidAccessToken(now: () => fixedNow),
        () => MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode({
              'access_token': 'new-access',
              'refresh_token': 'rotated-refresh',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );

      expect(token, 'new-access');
      expect(
        capturedRequest!.url.toString(),
        'https://auth.openai.com/oauth/token',
      );
      expect(capturedRequest!.bodyFields['grant_type'], 'refresh_token');
      expect(capturedRequest!.bodyFields['refresh_token'], 'old-refresh');
      expect(
          capturedRequest!.bodyFields['client_id'], OpenAiAuthService.clientId);

      final saved = await OpenAiAuthService.getSavedTokens();
      expect(saved?['accessToken'], 'new-access');
      expect(saved?['refreshToken'], 'rotated-refresh');
      expect(saved?['expiresAt'], fixedNow.millisecondsSinceEpoch + 3600000);
    });

    test('deduplicates concurrent OpenAI refreshes into a single HTTP request',
        () async {
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(3000000);
      await SecretStorage.write('openai_access_token', 'expired-access');
      await SecretStorage.write('openai_refresh_token', 'ref-1');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('openai_account_id', 'acc-1');
      await prefs.setInt(
          'openai_expires_at', fixedNow.millisecondsSinceEpoch - 1000);

      var requestCount = 0;
      final gate = Completer<void>();

      final results = await http.runWithClient(
        () async {
          final f1 = OpenAiAuthService.getValidAccessToken(now: () => fixedNow);
          final f2 = OpenAiAuthService.getValidAccessToken(now: () => fixedNow);
          final f3 = OpenAiAuthService.getValidAccessToken(now: () => fixedNow);
          // Let all callers reach the refresh gate.
          await Future<void>.delayed(const Duration(milliseconds: 10));
          gate.complete();
          return Future.wait([f1, f2, f3]);
        },
        () => MockClient((request) async {
          requestCount++;
          await gate.future;
          return http.Response(
            jsonEncode({
              'access_token': 'deduped-access',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );

      expect(requestCount, 1);
      expect(results, ['deduped-access', 'deduped-access', 'deduped-access']);
    });
  });

  group('Claude and Gemini single-flight token refresh', () {
    test('deduplicates concurrent Claude refreshes', () async {
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(4000000);
      await SecretStorage.write('claude_access_token', 'expired-claude');
      await SecretStorage.write('claude_refresh_token', 'claude-ref');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('claude_email', 'u@example.com');
      await prefs.setInt(
          'claude_expires_at', fixedNow.millisecondsSinceEpoch - 1000);

      var requestCount = 0;
      final gate = Completer<void>();

      final results = await http.runWithClient(
        () async {
          final f1 = ClaudeAuthService.getValidAccessToken(now: () => fixedNow);
          final f2 = ClaudeAuthService.getValidAccessToken(now: () => fixedNow);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          gate.complete();
          return Future.wait([f1, f2]);
        },
        () => MockClient((request) async {
          requestCount++;
          await gate.future;
          return http.Response(
            jsonEncode({'access_token': 'fresh-claude', 'expires_in': 3600}),
            200,
          );
        }),
      );

      expect(requestCount, 1);
      expect(results, ['fresh-claude', 'fresh-claude']);
    });

    test('deduplicates concurrent Gemini refreshes', () async {
      final fixedNow = DateTime.fromMillisecondsSinceEpoch(5000000);
      await SecretStorage.write('gemini_access_token', 'expired-gemini');
      await SecretStorage.write('gemini_refresh_token', 'gemini-ref');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gemini_email', 'g@example.com');
      await prefs.setInt(
          'gemini_expires_at', fixedNow.millisecondsSinceEpoch - 1000);

      var requestCount = 0;
      final gate = Completer<void>();

      final results = await http.runWithClient(
        () async {
          final f1 = GeminiAuthService.getValidAccessToken(now: () => fixedNow);
          final f2 = GeminiAuthService.getValidAccessToken(now: () => fixedNow);
          await Future<void>.delayed(const Duration(milliseconds: 10));
          gate.complete();
          return Future.wait([f1, f2]);
        },
        () => MockClient((request) async {
          requestCount++;
          await gate.future;
          return http.Response(
            jsonEncode({'access_token': 'fresh-gemini', 'expires_in': 3600}),
            200,
          );
        }),
      );

      expect(requestCount, 1);
      expect(results, ['fresh-gemini', 'fresh-gemini']);
    });
  });

  group('LocalServerService port 1455 bind handling', () {
    test('ensureOAuthPort rethrows bind errors while start stays non-fatal',
        () async {
      LocalServerService.bindLoopback = (port) async {
        throw const SocketException('Port 1455 already in use');
      };

      await expectLater(
        LocalServerService.ensureOAuthPort(),
        throwsA(isA<SocketException>()),
      );

      // App startup using LocalServerService.start must not crash.
      await initializeStartupServices(
        initL10n: () async {},
        initWorkmanager: () async {},
        initAgentBridge: () async {},
        startLocalServer: LocalServerService.start,
      );
    });

    test(
        'OpenAiAuthService and ClaudeAuthService fail immediately on port 1455 bind error',
        () async {
      LocalServerService.bindLoopback = (port) async {
        throw const SocketException('Port 1455 already in use');
      };

      String? openAiError;
      await OpenAiAuthService.startAuthFlow(
        onStart: () {},
        onSuccess: (_) => fail('OpenAI should not succeed'),
        onError: (e) => openAiError = e,
      );
      expect(openAiError, contains('Port 1455 already in use'));

      String? claudeError;
      await ClaudeAuthService.startAuthFlow(
        onStart: () {},
        onSuccess: (_) => fail('Claude should not succeed'),
        onError: (e) => claudeError = e,
      );
      expect(claudeError, contains('Port 1455 already in use'));
    });
  });

  group('OpenAI refreshed token wiring', () {
    test(
        'CodexResponsesClient and SpeechTranscriptionService use accessTokenProvider',
        () async {
      var tokenCalls = 0;
      final client = CodexResponsesClient(
        accessToken: 'stale-initial',
        accountId: 'acc-1',
        accessTokenProvider: () async {
          tokenCalls++;
          return 'fresh-token-$tokenCalls';
        },
      );

      expect(await client.resolveAccessToken(), 'fresh-token-1');

      http.BaseRequest? seen;
      await http.runWithClient(
        () => SpeechTranscriptionService.instance
            .transcribeViaChatGpt(client, [1, 2, 3], mimeType: 'audio/mp4'),
        () => MockClient.streaming((request, body) async {
          seen = request;
          return http.StreamedResponse(
            Stream.value(utf8.encode('{"text":"ok"}')),
            200,
          );
        }),
      );

      expect(seen!.headers['Authorization'], 'Bearer fresh-token-2');
    });

    test(
        'UserStorage.isConfigReady and buildLLMResources refresh expired OpenAI token',
        () async {
      await SecretStorage.write('openai_access_token', 'expired-tok');
      await SecretStorage.write('openai_refresh_token', 'ref-tok');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('openai_account_id', 'acc-42');
      await prefs.setInt('openai_expires_at', 1);

      const config = LLMConfig(
        key: 'openai-oauth',
        type: LLMConfig.typeOpenAiOauth,
        modelId: 'gpt-5.4',
        apiKey: '',
        baseUrl: '',
      );

      await http.runWithClient(
        () async {
          expect(await UserStorage.isConfigReady(config), isTrue);

          final resources = await UserStorage.buildLLMResources(config);
          expect(resources.client, isA<CodexResponsesClient>());
          final codex = resources.client as CodexResponsesClient;
          expect(codex.accessToken, 'refreshed-tok');
          expect(codex.accountId, 'acc-42');
          expect(await codex.resolveAccessToken(), 'refreshed-tok');
        },
        () => MockClient((request) async {
          return http.Response(
            jsonEncode({
              'access_token': 'refreshed-tok',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );
    });
  });
}
