import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:memex/llm_client/codex_responses_client.dart'
    show configureProxy;

import 'local_server_service.dart';
import 'oauth_pkce_core.dart';

const _clientId = '9d1c250a-e61b-44d9-88ed-5944d1962f5e';
const _authorizeUrl = 'https://claude.com/cai/oauth/authorize';
const _tokenUrl = 'https://platform.claude.com/v1/oauth/token';
const _redirectUri = 'http://localhost:1455/callback';
const _scopes =
    'org:create_api_key user:profile user:inference user:sessions:claude_code user:mcp_servers user:file_upload';

class ClaudeAuthService {
  static final Logger _logger = Logger('ClaudeAuthService');
  static const Set<String> _allowedCallbackPaths = {
    '/callback',
    '/auth/callback',
  };

  static final OAuthTokenStore _tokenStore = OAuthTokenStore(
    providerName: 'Claude',
    accessTokenKey: 'claude_access_token',
    refreshTokenKey: 'claude_refresh_token',
    expiresAtKey: 'claude_expires_at',
    accountKey: 'claude_email',
    accountMapField: 'email',
    logger: _logger,
  );

  @visibleForTesting
  static String? handleOAuthCallback({
    required Uri uri,
    required String expectedState,
    required Completer<Map<String, String>?> completer,
  }) {
    return OAuthPkceCore.handleOAuthCallback(
      uri: uri,
      expectedState: expectedState,
      completer: completer,
      allowedPaths: _allowedCallbackPaths,
      allowHashStateInCode: true,
    );
  }

  static Future<void> startAuthFlow({
    required void Function() onStart,
    required void Function(String accountLabel) onSuccess,
    required void Function(String error) onError,
  }) async {
    await OAuthPkceCore.runAuthFlow(
      onStart: onStart,
      onSuccess: onSuccess,
      onError: onError,
      logger: _logger,
      allowedCallbackPaths: _allowedCallbackPaths,
      allowHashStateInCode: true,
      ensureServer: LocalServerService.ensureOAuthPort,
      setCallback: LocalServerService.setAuthCallback,
      clearCallback: LocalServerService.clearAuthCallback,
      buildAuthUrl: (state, codeChallenge) => Uri.parse(_authorizeUrl).replace(
        queryParameters: {
          'code': 'true',
          'client_id': _clientId,
          'response_type': 'code',
          'redirect_uri': _redirectUri,
          'scope': _scopes,
          'code_challenge': codeChallenge,
          'code_challenge_method': 'S256',
          'state': state,
        },
      ),
      exchangeCodeForAccountLabel: (code, codeVerifier, state) async {
        _logger.info('Exchanging Claude OAuth code for tokens...');
        final tokenResponse = await http.post(
          Uri.parse(_tokenUrl),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'grant_type': 'authorization_code',
            'code': code,
            'redirect_uri': _redirectUri,
            'client_id': _clientId,
            'code_verifier': codeVerifier,
            'state': state,
          }),
        );

        if (tokenResponse.statusCode != 200) {
          _logger.severe(
            'Claude token exchange failed: ${tokenResponse.statusCode}',
          );
          throw Exception('Failed to get token: ${tokenResponse.statusCode}');
        }

        final data = jsonDecode(tokenResponse.body) as Map<String, dynamic>;
        final accessToken = data['access_token'] as String?;
        final refreshToken = data['refresh_token'] as String?;
        final expiresAt = OAuthPkceCore.parseExpiresAt(data['expires_in']);

        if (accessToken == null || refreshToken == null) {
          throw Exception('Missing tokens in response');
        }

        final account = data['account'] as Map<String, dynamic>?;
        final email = (account?['email_address'] as String?) ??
            (account?['uuid'] as String?) ??
            'Claude Account';

        await _tokenStore.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
          accountValue: email,
          expiresAt: expiresAt,
        );

        return email;
      },
    );
  }

  static Future<Map<String, dynamic>?> getSavedTokens() =>
      _tokenStore.getSavedTokens();

  static Future<String?> getValidAccessToken({
    DateTime Function()? now,
  }) {
    return _tokenStore.getValidAccessToken(
      now: now,
      refreshAccessToken: (refreshToken) => _refreshAccessToken(
        refreshToken,
        now: now,
      ),
    );
  }

  static Future<OAuthRefreshedToken?> _refreshAccessToken(
    String refreshToken, {
    DateTime Function()? now,
  }) async {
    final response = await http.post(
      Uri.parse(_tokenUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': _clientId,
        'scope': _scopes,
      }),
    );

    if (response.statusCode != 200) {
      _logger.warning('Claude token refresh failed: ${response.statusCode}');
      return null;
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final newAccessToken = data['access_token'] as String?;
    if (newAccessToken == null || newAccessToken.isEmpty) return null;

    final expiresAt = OAuthPkceCore.parseExpiresAt(
      data['expires_in'],
      now: now,
    );
    final newRefreshToken = data['refresh_token'] as String?;

    return OAuthRefreshedToken(
      accessToken: newAccessToken,
      expiresAt: expiresAt,
      refreshToken: newRefreshToken,
    );
  }

  static Future<void> clearTokens() => _tokenStore.clearTokens();

  /// Creates a [Dio] client that injects Claude OAuth Bearer + beta headers
  /// into standard `ClaudeClient` requests.
  static Dio createOAuthDio(String? proxyUrl) {
    final dio = Dio();
    configureProxy(dio, proxyUrl);
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await getValidAccessToken();
          if (token == null) {
            return handler.reject(
              DioException(
                requestOptions: options,
                error: 'Claude OAuth not authorized.',
              ),
            );
          }
          options.headers.remove('x-api-key');
          options.headers.remove('X-Api-Key');
          options.headers['Authorization'] = 'Bearer $token';
          options.headers['anthropic-beta'] =
              'claude-code-20250219,oauth-2025-04-20,interleaved-thinking-2025-05-14';
          options.headers['User-Agent'] = 'claude-cli/2.1.296 (external, cli)';
          final promptId = DateTime.now().millisecondsSinceEpoch.toString();
          options.headers['x-anthropic-billing-header'] =
              'cc_version=2.1.296.406; cc_entrypoint=sdk-cli; cch=00000; cc_prompt_id=$promptId; cc_turn_origin=sdk; cc_prompt_index=0; cc_turn_index=1;';

          if (options.data is Map) {
            final dataMap = options.data as Map;
            if (dataMap['model'] is String) {
              var m = dataMap['model'] as String;
              m = m.replaceAll('-5.5', '-5-5').replaceAll('-4.5', '-4-5');
              dataMap['model'] = m;
            }
          }

          return handler.next(options);
        },
      ),
    );
    return dio;
  }
}
