import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:memex/utils/secret_storage.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'local_server_service.dart';

/// Generated PKCE parameters and CSRF state for an OAuth authorization flow.
class OAuthPkcePair {
  const OAuthPkcePair({
    required this.state,
    required this.codeVerifier,
    required this.codeChallenge,
  });

  final String state;
  final String codeVerifier;
  final String codeChallenge;
}

/// Token payload returned by a provider's refresh endpoint.
class OAuthRefreshedToken {
  const OAuthRefreshedToken({
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
  });

  final String accessToken;
  final int expiresAt;
  final String? refreshToken;
}

/// Shared PKCE generation, loopback callback validation, and browser flow
/// orchestration for OAuth providers.
class OAuthPkceCore {
  static const String _pkceCharset =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

  /// Generates a cryptographically secure random string using RFC 7636
  /// unreserved characters.
  static String generateRandomString(int length) {
    final random = Random.secure();
    return List.generate(
      length,
      (_) => _pkceCharset[random.nextInt(_pkceCharset.length)],
    ).join();
  }

  /// Generates an S256 PKCE code challenge (unpadded Base64URL of SHA-256).
  static String generateCodeChallenge(String verifier) {
    final bytes = utf8.encode(verifier);
    final digest = sha256.convert(bytes);
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }

  /// Generates a fresh CSRF state, PKCE code verifier, and S256 challenge.
  static OAuthPkcePair generatePkcePair({
    int stateLength = 32,
    int verifierLength = 64,
  }) {
    final state = generateRandomString(stateLength);
    final codeVerifier = generateRandomString(verifierLength);
    final codeChallenge = generateCodeChallenge(codeVerifier);
    return OAuthPkcePair(
      state: state,
      codeVerifier: codeVerifier,
      codeChallenge: codeChallenge,
    );
  }

  /// Parses an OAuth `expires_in` value (seconds) into a future epoch
  /// timestamp in milliseconds, defaulting to 3600 seconds when missing.
  static int parseExpiresAt(
    dynamic expiresInRaw, {
    DateTime Function()? now,
  }) {
    int expiresIn = 3600;
    if (expiresInRaw is num) {
      expiresIn = expiresInRaw.toInt();
    } else if (expiresInRaw != null) {
      expiresIn = int.tryParse(expiresInRaw.toString()) ?? 3600;
    }
    final nowMs = (now?.call() ?? DateTime.now()).millisecondsSinceEpoch;
    return nowMs + (expiresIn * 1000);
  }

  /// Validates an OAuth loopback callback [uri] against [allowedPaths] and
  /// [expectedState], updating [completer] and returning an AMOLED HTML page.
  ///
  /// Returns `null` without touching [completer] when [uri.path] is neither
  /// `/cancel` nor in [allowedPaths] (for example, stray `/favicon.ico`
  /// requests).
  static String? handleOAuthCallback({
    required Uri uri,
    required String expectedState,
    required Completer<Map<String, String>?> completer,
    required Set<String> allowedPaths,
    bool allowHashStateInCode = false,
    String invalidStateError = 'Invalid state received from callback',
    String missingCodeError = 'No code found in callback',
  }) {
    if (uri.path == '/cancel') {
      if (!completer.isCompleted) completer.complete(null);
      return oauthCallbackPage(status: OAuthCallbackStatus.cancelled);
    }

    if (!allowedPaths.contains(uri.path)) {
      return null;
    }

    if (uri.queryParameters.containsKey('error')) {
      final errorDetail = uri.queryParameters['error_description'] ??
          uri.queryParameters['error'];
      if (!completer.isCompleted) {
        completer.completeError(errorDetail ?? 'Unknown error');
      }
      return oauthCallbackPage(
        status: OAuthCallbackStatus.error,
        detail: errorDetail,
      );
    }

    final rawCode = uri.queryParameters['code'];
    final String? cleanCode;
    final String? receivedState;
    if (allowHashStateInCode) {
      cleanCode = rawCode?.split('#').first;
      receivedState = uri.queryParameters['state'] ??
          (rawCode != null && rawCode.contains('#')
              ? rawCode.split('#').last
              : null);
    } else {
      cleanCode = rawCode;
      receivedState = uri.queryParameters['state'];
    }

    if (receivedState != expectedState) {
      if (!completer.isCompleted) {
        completer.completeError(invalidStateError);
      }
      return oauthCallbackPage(status: OAuthCallbackStatus.invalidState);
    }

    if (cleanCode != null && cleanCode.isNotEmpty) {
      if (!completer.isCompleted) {
        completer.complete({'code': cleanCode});
      }
      return oauthCallbackPage(status: OAuthCallbackStatus.success);
    }

    if (!completer.isCompleted) {
      completer.completeError(missingCodeError);
    }
    return oauthCallbackPage(status: OAuthCallbackStatus.missingCode);
  }

  static Future<bool> _defaultLaunchBrowser(Uri authUrl) =>
      launchUrl(authUrl, mode: LaunchMode.inAppBrowserView);

  static Future<void> _defaultCloseBrowser() => closeInAppWebView();

  static String _l10nOrFallback(String Function() getter, String fallback) {
    try {
      return getter();
    } catch (_) {
      return fallback;
    }
  }

  /// Executes the full PKCE browser OAuth flow:
  /// 1. Starts/verifies the local callback server (failing fast on bind error).
  /// 2. Registers the callback handler and launches the in-app browser.
  /// 3. Awaits the callback with a 5-minute timeout and cleans up listeners.
  /// 4. Exchanges the authorization code via [exchangeCodeForAccountLabel].
  static Future<void> runAuthFlow({
    required Function() onStart,
    required Function(String accountLabel) onSuccess,
    required Function(String error) onError,
    required Uri Function(String state, String codeChallenge) buildAuthUrl,
    required Future<void> Function() ensureServer,
    required void Function(String? Function(Uri) callback) setCallback,
    required void Function() clearCallback,
    required Set<String> allowedCallbackPaths,
    required Future<String> Function(
      String code,
      String codeVerifier,
      String state,
    ) exchangeCodeForAccountLabel,
    required Logger logger,
    bool allowHashStateInCode = false,
    String invalidStateError = 'Invalid state received from callback',
    String missingCodeError = 'No code found in callback',
    Duration timeout = const Duration(minutes: 5),
    Future<bool> Function(Uri url)? launchBrowser,
    Future<void> Function()? closeBrowser,
  }) async {
    var browserLaunched = false;
    final launch = launchBrowser ?? _defaultLaunchBrowser;
    final close = closeBrowser ?? _defaultCloseBrowser;

    try {
      onStart();

      final pkce = generatePkcePair();
      final authUrl = buildAuthUrl(pkce.state, pkce.codeChallenge);
      final completer = Completer<Map<String, String>?>();

      await ensureServer();

      setCallback(
        (Uri uri) => handleOAuthCallback(
          uri: uri,
          expectedState: pkce.state,
          completer: completer,
          allowedPaths: allowedCallbackPaths,
          allowHashStateInCode: allowHashStateInCode,
          invalidStateError: invalidStateError,
          missingCodeError: missingCodeError,
        ),
      );

      if (!await launch(authUrl)) {
        throw Exception(
          _l10nOrFallback(
            () => UserStorage.l10n.oauthCouldNotLaunchBrowser,
            'Could not launch browser',
          ),
        );
      }
      browserLaunched = true;

      final result = await completer.future.timeout(
        timeout,
        onTimeout: () => throw TimeoutException(
          _l10nOrFallback(
            () => UserStorage.l10n.authorizationTimedOut,
            'Authorization timed out',
          ),
        ),
      );

      clearCallback();
      try {
        await close();
      } catch (_) {}
      browserLaunched = false;

      if (result == null) {
        onError(
          _l10nOrFallback(
            () => UserStorage.l10n.authorizationCancelled,
            'Authorization cancelled',
          ),
        );
        return;
      }

      final code = result['code']!;
      final accountLabel = await exchangeCodeForAccountLabel(
        code,
        pkce.codeVerifier,
        pkce.state,
      );
      onSuccess(accountLabel);
    } catch (e) {
      if (browserLaunched) {
        try {
          await close();
        } catch (_) {}
      }
      clearCallback();
      logger.severe('OAuth error: $e');
      onError(e.toString());
    }
  }
}

/// Persists OAuth tokens in [SecretStorage] and metadata in [SharedPreferences],
/// with per-provider single-flight refresh deduplication.
class OAuthTokenStore {
  OAuthTokenStore({
    required this.providerName,
    required this.accessTokenKey,
    required this.refreshTokenKey,
    required this.expiresAtKey,
    required this.accountKey,
    required this.accountMapField,
    required Logger logger,
    this.requireAccountOnRead = false,
    this.extraPrefsKeysToClear = const [],
  }) : _logger = logger;

  final String providerName;
  final String accessTokenKey;
  final String refreshTokenKey;
  final String expiresAtKey;
  final String accountKey;
  final String accountMapField;
  final bool requireAccountOnRead;
  final List<String> extraPrefsKeysToClear;
  final Logger _logger;

  Future<String?>? _inFlightRefresh;
  int _generation = 0;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    required String accountValue,
    required int expiresAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await SecretStorage.write(accessTokenKey, accessToken);
    await SecretStorage.write(refreshTokenKey, refreshToken);
    await prefs.setString(accountKey, accountValue);
    await prefs.setInt(expiresAtKey, expiresAt);
  }

  Future<Map<String, dynamic>?> getSavedTokens() async {
    final prefs = await SharedPreferences.getInstance();
    final String? accessToken;
    final String? refreshToken;
    try {
      accessToken = await SecretStorage.readMigrating(prefs, accessTokenKey);
      refreshToken = await SecretStorage.readMigrating(prefs, refreshTokenKey);
    } catch (e) {
      _logger.warning('Failed to read $providerName tokens from keystore: $e');
      return null;
    }
    final account = prefs.getString(accountKey);
    final expiresAt = prefs.getInt(expiresAtKey);

    if (accessToken == null || refreshToken == null) {
      return null;
    }
    if (requireAccountOnRead && account == null) {
      return null;
    }

    return {
      accountMapField: account ?? '',
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'expiresAt': expiresAt,
    };
  }

  /// Returns a valid access token, refreshing when expired or within
  /// [expiryMargin] (default 60 seconds). Concurrent refresh calls for this
  /// store share a single in-flight [Future].
  Future<String?> getValidAccessToken({
    required Future<OAuthRefreshedToken?> Function(String refreshToken)
        refreshAccessToken,
    Duration expiryMargin = const Duration(seconds: 60),
    DateTime Function()? now,
  }) async {
    final existingRefresh = _inFlightRefresh;
    if (existingRefresh != null) {
      return await existingRefresh;
    }

    final tokens = await getSavedTokens();
    if (tokens == null) return null;

    final expiresAt = tokens['expiresAt'] as int?;
    final nowMs = (now?.call() ?? DateTime.now()).millisecondsSinceEpoch;
    if (expiresAt != null && expiresAt > nowMs + expiryMargin.inMilliseconds) {
      return tokens['accessToken'] as String;
    }

    final concurrentRefresh = _inFlightRefresh;
    if (concurrentRefresh != null) {
      return await concurrentRefresh;
    }

    final startGeneration = _generation;
    final refreshFuture = _performRefresh(
      tokens['refreshToken'] as String,
      refreshAccessToken: refreshAccessToken,
      startGeneration: startGeneration,
    );
    _inFlightRefresh = refreshFuture;
    try {
      return await refreshFuture;
    } finally {
      if (identical(_inFlightRefresh, refreshFuture)) {
        _inFlightRefresh = null;
      }
    }
  }

  Future<String?> _performRefresh(
    String refreshToken, {
    required Future<OAuthRefreshedToken?> Function(String refreshToken)
        refreshAccessToken,
    required int startGeneration,
  }) async {
    try {
      final refreshed = await refreshAccessToken(refreshToken);
      if (refreshed == null || refreshed.accessToken.isEmpty) {
        return null;
      }

      if (_generation != startGeneration) {
        return null;
      }

      final prefs = await SharedPreferences.getInstance();
      await SecretStorage.write(accessTokenKey, refreshed.accessToken);
      await prefs.setInt(expiresAtKey, refreshed.expiresAt);
      if (refreshed.refreshToken != null &&
          refreshed.refreshToken!.isNotEmpty) {
        await SecretStorage.write(refreshTokenKey, refreshed.refreshToken!);
      }

      return refreshed.accessToken;
    } catch (e) {
      _logger.severe('Failed to refresh $providerName token: $e');
      return null;
    }
  }

  Future<void> clearTokens() async {
    _generation++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(accessTokenKey);
    await prefs.remove(refreshTokenKey);
    await SecretStorage.delete(accessTokenKey);
    await SecretStorage.delete(refreshTokenKey);
    await prefs.remove(accountKey);
    await prefs.remove(expiresAtKey);
    for (final key in extraPrefsKeysToClear) {
      await prefs.remove(key);
    }
  }
}
