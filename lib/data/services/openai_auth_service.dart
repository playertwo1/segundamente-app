import 'dart:async';
import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import 'local_server_service.dart';
import 'oauth_pkce_core.dart';

class OpenAiTokenExchangeResult {
  const OpenAiTokenExchangeResult({
    required this.accessToken,
    required this.refreshToken,
    required this.accountId,
    required this.expiresAt,
    this.idToken,
  });

  final String accessToken;
  final String refreshToken;
  final String accountId;
  final int expiresAt;
  final String? idToken;
}

class OpenAiAuthService {
  static final Logger _logger = Logger('OpenAiAuthService');

  static const String clientId = 'app_EMoamEEZ73f0CkXaXp7hrann';
  static const String issuer = 'https://auth.openai.com';
  static const int oauthPort = 1455;
  static const String redirectUri = 'http://localhost:$oauthPort/auth/callback';
  static const Set<String> _allowedCallbackPaths = {'/auth/callback'};

  static final OAuthTokenStore _tokenStore = OAuthTokenStore(
    providerName: 'OpenAI',
    accessTokenKey: 'openai_access_token',
    refreshTokenKey: 'openai_refresh_token',
    expiresAtKey: 'openai_expires_at',
    accountKey: 'openai_account_id',
    accountMapField: 'accountId',
    requireAccountOnRead: true,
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
    );
  }

  @visibleForTesting
  static OpenAiTokenExchangeResult parseTokenExchangeResponse(
    String responseBody, {
    DateTime Function()? now,
  }) {
    return _parseTokenExchangePayload(jsonDecode(responseBody), now: now);
  }

  static OpenAiTokenExchangeResult _parseTokenExchangePayload(
    dynamic decoded, {
    DateTime Function()? now,
  }) {
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid OpenAI token response format');
    }

    final accessToken = decoded['access_token'];
    final refreshToken = decoded['refresh_token'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw Exception('Missing access_token in OpenAI token response');
    }
    if (refreshToken is! String || refreshToken.isEmpty) {
      throw Exception('Missing refresh_token in OpenAI token response');
    }

    final rawIdToken = decoded['id_token'];
    final idToken =
        rawIdToken is String && rawIdToken.isNotEmpty ? rawIdToken : null;
    final expiresAt = OAuthPkceCore.parseExpiresAt(
      decoded['expires_in'],
      now: now,
    );

    final accountId = _extractAccountId(
      idToken: idToken,
      accessToken: accessToken,
    );

    return OpenAiTokenExchangeResult(
      accessToken: accessToken,
      refreshToken: refreshToken,
      accountId: accountId,
      expiresAt: expiresAt,
      idToken: idToken,
    );
  }

  static String _extractAccountId({
    required String? idToken,
    required String accessToken,
  }) {
    String? accountId;

    // Try parsing id_token first
    if (idToken != null) {
      try {
        final jwt = JWT.decode(idToken);
        final payload = jwt.payload as Map<String, dynamic>;

        accountId = payload['chatgpt_account_id'] as String?;
        if (accountId == null &&
            payload['https://api.openai.com/auth'] is Map<String, dynamic>) {
          accountId = (payload['https://api.openai.com/auth']
              as Map<String, dynamic>)['chatgpt_account_id'] as String?;
        }
        if (accountId == null && payload['organizations'] is List) {
          final orgs = payload['organizations'] as List;
          if (orgs.isNotEmpty && orgs[0] is Map) {
            accountId = (orgs[0] as Map)['id'] as String?;
          }
        }
      } catch (e) {
        _logger.warning('Failed to parse id_token: $e');
      }
    }

    // Fallback: try parsing access_token
    if (accountId == null) {
      try {
        final jwt = JWT.decode(accessToken);
        final payload = jwt.payload as Map<String, dynamic>;
        accountId = payload['chatgpt_account_id'] as String?;
        if (accountId == null &&
            payload['https://api.openai.com/auth'] is Map<String, dynamic>) {
          accountId = (payload['https://api.openai.com/auth']
              as Map<String, dynamic>)['chatgpt_account_id'] as String?;
        }
      } catch (e) {
        _logger.warning('Failed to parse access_token: $e');
      }
    }

    if (accountId == null) {
      _logger.warning('Could not extract Account ID, using default');
      accountId = 'default_account';
    }

    return accountId;
  }

  /// Starts the browser PKCE flow
  static Future<void> startAuthFlow({
    required Function() onStart,
    required Function(String accountId) onSuccess,
    required Function(String error) onError,
  }) async {
    await OAuthPkceCore.runAuthFlow(
      onStart: onStart,
      onSuccess: onSuccess,
      onError: onError,
      logger: _logger,
      allowedCallbackPaths: _allowedCallbackPaths,
      ensureServer: LocalServerService.ensureOAuthPort,
      setCallback: LocalServerService.setAuthCallback,
      clearCallback: LocalServerService.clearAuthCallback,
      buildAuthUrl: (state, codeChallenge) =>
          Uri.parse('$issuer/oauth/authorize').replace(
        queryParameters: {
          'response_type': 'code',
          'client_id': clientId,
          'redirect_uri': redirectUri,
          'scope': 'openid profile email offline_access',
          'code_challenge': codeChallenge,
          'code_challenge_method': 'S256',
          'id_token_add_organizations': 'true',
          'codex_cli_simplified_flow': 'true',
          'originator': 'opencode', // Or memex
          'state': state,
        },
      ),
      exchangeCodeForAccountLabel: (code, codeVerifier, state) async {
        _logger.info('Exchanging code for tokens...');
        final tokenResponse = await http.post(
          Uri.parse('$issuer/oauth/token'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'grant_type': 'authorization_code',
            'code': code,
            'redirect_uri': redirectUri,
            'client_id': clientId,
            'code_verifier': codeVerifier,
          },
        );

        if (tokenResponse.statusCode != 200) {
          _logger.severe(
            'Token exchange failed: ${tokenResponse.statusCode}',
          );
          throw Exception('Failed to get token: ${tokenResponse.statusCode}');
        }

        _logger.info('Token exchange successful.');

        final parsed = _parseTokenExchangePayload(
          jsonDecode(tokenResponse.body),
        );
        _logger.info('OpenAI auth tokens stored');

        await _tokenStore.saveTokens(
          accessToken: parsed.accessToken,
          refreshToken: parsed.refreshToken,
          accountValue: parsed.accountId,
          expiresAt: parsed.expiresAt,
        );

        return parsed.accountId;
      },
    );
  }

  /// Get the saved tokens as a Map
  static Future<Map<String, dynamic>?> getSavedTokens() =>
      _tokenStore.getSavedTokens();

  /// Returns a valid access token, refreshing against OpenAI when expired or
  /// within the 60-second expiry margin.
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
      Uri.parse('$issuer/oauth/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': clientId,
      },
    );

    if (response.statusCode != 200) {
      _logger.warning('OpenAI token refresh failed: ${response.statusCode}');
      return null;
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      _logger.warning('OpenAI token refresh returned unexpected payload');
      return null;
    }

    final newAccessToken = decoded['access_token'];
    if (newAccessToken is! String || newAccessToken.isEmpty) {
      _logger.warning('OpenAI token refresh response missing access_token');
      return null;
    }

    final newRefreshToken = decoded['refresh_token'];
    final expiresAt = OAuthPkceCore.parseExpiresAt(
      decoded['expires_in'],
      now: now,
    );

    return OAuthRefreshedToken(
      accessToken: newAccessToken,
      expiresAt: expiresAt,
      refreshToken: newRefreshToken is String && newRefreshToken.isNotEmpty
          ? newRefreshToken
          : null,
    );
  }

  /// Clear the saved tokens
  static Future<void> clearTokens() => _tokenStore.clearTokens();

  /// Fetch available models using the models.dev API (matching opencode's approach)
  ///
  /// models.dev/api.json structure: { "openai": { "models": { "modelId": {...} } }, ... }
  /// We extract the "openai" provider's models, then filter to Codex-allowed ones.
  static Future<List<dynamic>> getModels() async {
    final tokens = await getSavedTokens();
    if (tokens == null) throw Exception('Unauthorized, please login first');

    _logger.info('Fetching models from models.dev/api.json...');
    final response = await http
        .get(Uri.parse('https://models.dev/api.json'))
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
          'Failed to fetch model list: Status ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    // Extract the "openai" provider's models (same as opencode)
    final openaiProvider = data['openai'] as Map<String, dynamic>?;
    final openaiModels =
        (openaiProvider?['models'] as Map<String, dynamic>?) ?? {};

    // Allowed models whitelist (from opencode codex.ts)
    const allowedModels = {
      'gpt-6-luna',
      'gpt-6.1-sol',
      'gpt-6.1-terra',
      'gpt-5.6',
      'gpt-5.6-sol',
      'gpt-5.6-terra',
      'gpt-5.6-luna',
      'gpt-5.5',
      'gpt-5.4-mini',
      'gpt-5.3-codex',
      'gpt-5.4',
    };

    List<Map<String, dynamic>> finalModels = [];

    // Filter: keep only curated GPT 5.3+ OAuth models.
    openaiModels.forEach((modelId, modelInfo) {
      if (allowedModels.contains(modelId)) {
        final info = modelInfo as Map<String, dynamic>;
        finalModels.add({
          'id': modelId,
          'name': info['name'] ?? modelId,
          'limit': info['limit'],
          'reasoning': info['reasoning'] ?? false,
          'cost': 0, // Codex models are free with ChatGPT subscription
        });
      }
    });

    // O catálogo remoto pode não listar os modelos mais novos; força a presença.
    for (final id in const ['gpt-6-luna', 'gpt-6.1-sol', 'gpt-6.1-terra']) {
      if (!finalModels.any((m) => m['id'] == id)) {
        finalModels.add({
          'id': id,
          'name': id.toUpperCase(),
          'limit': {'context': 400000, 'input': 272000, 'output': 128000},
          'reasoning': true,
          'cost': 0,
        });
      }
    }

    // Manually inject gpt-5.3-codex if not present (same as opencode)
    if (!finalModels.any((m) => m['id'] == 'gpt-5.3-codex')) {
      finalModels.add({
        'id': 'gpt-5.3-codex',
        'name': 'GPT-5.3 Codex',
        'limit': {'context': 400000, 'input': 272000, 'output': 128000},
        'reasoning': true,
        'cost': 0,
      });
    }

    finalModels
        .sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    return finalModels;
  }
}
