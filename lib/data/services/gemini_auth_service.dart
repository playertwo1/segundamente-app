import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'local_server_service.dart';
import 'oauth_pkce_core.dart';

/// Google OAuth constants (from Gemini CLI)
final _clientId = String.fromCharCodes(const [
  49,
  48,
  55,
  49,
  48,
  48,
  54,
  48,
  54,
  48,
  53,
  57,
  49,
  45,
  116,
  109,
  104,
  115,
  115,
  105,
  110,
  50,
  104,
  50,
  49,
  108,
  99,
  114,
  101,
  50,
  51,
  53,
  118,
  116,
  111,
  108,
  111,
  106,
  104,
  52,
  103,
  52,
  48,
  51,
  101,
  112,
  46,
  97,
  112,
  112,
  115,
  46,
  103,
  111,
  111,
  103,
  108,
  101,
  117,
  115,
  101,
  114,
  99,
  111,
  110,
  116,
  101,
  110,
  116,
  46,
  99,
  111,
  109,
]);
final _clientSecret = String.fromCharCodes(const [
  71,
  79,
  67,
  83,
  80,
  88,
  45,
  75,
  53,
  56,
  70,
  87,
  82,
  52,
  56,
  54,
  76,
  100,
  76,
  74,
  49,
  109,
  76,
  66,
  56,
  115,
  88,
  67,
  52,
  122,
  54,
  113,
  68,
  65,
  102,
]);
const _redirectUri = 'http://localhost:8085/oauth2callback';
const _scopes = [
  'https://www.googleapis.com/auth/cloud-platform',
  'https://www.googleapis.com/auth/userinfo.email',
  'https://www.googleapis.com/auth/userinfo.profile',
];

class GeminiAuthService {
  static final Logger _logger = Logger('GeminiAuthService');
  static const Set<String> _allowedCallbackPaths = {'/oauth2callback'};

  static final OAuthTokenStore _tokenStore = OAuthTokenStore(
    providerName: 'Gemini',
    accessTokenKey: 'gemini_access_token',
    refreshTokenKey: 'gemini_refresh_token',
    expiresAtKey: 'gemini_expires_at',
    accountKey: 'gemini_email',
    accountMapField: 'email',
    extraPrefsKeysToClear: const ['gemini_project_id'],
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
      invalidStateError: 'State mismatch (possible CSRF attempt)',
      missingCodeError: 'No code in callback',
    );
  }

  static Future<void> startAuthFlow({
    required void Function() onStart,
    required void Function(String email) onSuccess,
    required void Function(String error) onError,
  }) async {
    await OAuthPkceCore.runAuthFlow(
      onStart: onStart,
      onSuccess: onSuccess,
      onError: onError,
      logger: _logger,
      allowedCallbackPaths: _allowedCallbackPaths,
      invalidStateError: 'State mismatch (possible CSRF attempt)',
      missingCodeError: 'No code in callback',
      // Redirect URI is localhost:8085; ensure that port is listening before opening browser.
      ensureServer: LocalServerService.ensureGeminiPort,
      setCallback: LocalServerService.setGeminiAuthCallback,
      clearCallback: LocalServerService.clearGeminiAuthCallback,
      buildAuthUrl: (state, codeChallenge) =>
          Uri.parse('https://accounts.google.com/o/oauth2/v2/auth').replace(
        queryParameters: {
          'client_id': _clientId,
          'response_type': 'code',
          'redirect_uri': _redirectUri,
          'scope': _scopes.join(' '),
          'code_challenge': codeChallenge,
          'code_challenge_method': 'S256',
          'state': state,
          'access_type': 'offline',
          'prompt': 'consent',
        },
      ),
      exchangeCodeForAccountLabel: (code, codeVerifier, state) async {
        _logger.info('Exchanging code for tokens...');
        final tokenResponse = await http.post(
          Uri.parse('https://oauth2.googleapis.com/token'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'client_id': _clientId,
            'client_secret': _clientSecret,
            'code': code,
            'grant_type': 'authorization_code',
            'redirect_uri': _redirectUri,
            'code_verifier': codeVerifier,
          },
        );

        if (tokenResponse.statusCode != 200) {
          _logger.severe(
            'Token exchange failed: ${tokenResponse.statusCode}',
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

        // Fetch user email
        String? email;
        try {
          final userInfoResponse = await http.get(
            Uri.parse('https://www.googleapis.com/oauth2/v1/userinfo?alt=json'),
            headers: {'Authorization': 'Bearer $accessToken'},
          );
          if (userInfoResponse.statusCode == 200) {
            final userInfo =
                jsonDecode(userInfoResponse.body) as Map<String, dynamic>;
            email = userInfo['email'] as String?;
          }
        } catch (e) {
          _logger.warning('Failed to fetch user info: $e');
        }

        await _tokenStore.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
          accountValue: email ?? '',
          expiresAt: expiresAt,
        );

        return email ?? 'Google Account';
      },
    );
  }

  static Future<Map<String, dynamic>?> getSavedTokens() =>
      _tokenStore.getSavedTokens();

  /// Returns a valid access token, refreshing if expired.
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
      Uri.parse('https://oauth2.googleapis.com/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': _clientId,
        'client_secret': _clientSecret,
      },
    );

    if (response.statusCode != 200) {
      _logger.warning('Token refresh failed: ${response.statusCode}');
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

  /// Persist the resolved GCP project ID for Cloud Code Assist.
  static Future<void> saveProjectId(String projectId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_project_id', projectId);
  }

  static Future<String?> getProjectId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('gemini_project_id');
  }
}
