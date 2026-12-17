import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:logging/logging.dart';
import 'package:memex/l10n/app_localizations_ext.dart';
import 'package:memex/ui/core/themes/amoled_css_tokens.dart';
import 'package:memex/utils/user_storage.dart';

/// Semantic states rendered by [oauthCallbackPage].
enum OAuthCallbackStatus {
  success,
  cancelled,
  invalidState,
  missingCode,
  error,
}

AppLocalizationsExt? _tryOAuthL10n() {
  try {
    return UserStorage.l10n;
  } catch (_) {
    return null;
  }
}

/// Renders a complete, localized, HTML-escaped AMOLED HTML page for any local
/// OAuth callback outcome with a 48px-tall `memex://` return link.
String oauthCallbackPage({
  required OAuthCallbackStatus status,
  String? title,
  String? message,
  String? detail,
  String? returnToAppLabel,
  Locale? locale,
}) {
  const htmlEscape = HtmlEscape();
  final l10n = _tryOAuthL10n();
  final resolvedLocale = locale ?? UserStorage.localeNotifier.value;
  final rawLang = UserStorage.localeTag(resolvedLocale).replaceAll('_', '-');
  final escapedLang = htmlEscape.convert(rawLang.isEmpty ? 'en' : rawLang);

  final String defaultTitle;
  final String defaultMessage;
  final String statusRole;
  final String cardBorderVar;
  final String iconColorVar;
  final String iconSvgPath;
  final String detailSurfaceVar;
  final String detailBorderVar;

  switch (status) {
    case OAuthCallbackStatus.success:
      defaultTitle = l10n?.oauthSuccessTitle ?? 'Authorization successful';
      defaultMessage = l10n?.oauthSuccessMessage ??
          'You can now close this browser and return to Segunda Mente.';
      statusRole = 'status';
      cardBorderVar = 'var(--sm-divider, ${AmoledCssTokens.dividerHex})';
      iconColorVar = 'var(--sm-success, ${AmoledCssTokens.successHex})';
      iconSvgPath =
          '<circle cx="12" cy="12" r="10"/><path d="M8.5 12.5l2.5 2.5 4.5-5"/>';
      detailSurfaceVar =
          'var(--sm-success-surface, ${AmoledCssTokens.successSurfaceHex})';
      detailBorderVar =
          'var(--sm-success-border, ${AmoledCssTokens.successBorderHex})';
      break;
    case OAuthCallbackStatus.cancelled:
      defaultTitle = l10n?.oauthCancelledTitle ?? 'Authorization cancelled';
      defaultMessage = l10n?.oauthCancelledMessage ??
          'The sign-in flow was cancelled. You can close this browser and return to Segunda Mente.';
      statusRole = 'status';
      cardBorderVar = 'var(--sm-divider, ${AmoledCssTokens.dividerHex})';
      iconColorVar = 'var(--sm-warning, ${AmoledCssTokens.warningHex})';
      iconSvgPath =
          '<circle cx="12" cy="12" r="10"/><path d="M15 9l-6 6M9 9l6 6"/>';
      detailSurfaceVar =
          'var(--sm-warning-surface, ${AmoledCssTokens.warningSurfaceHex})';
      detailBorderVar =
          'var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex})';
      break;
    case OAuthCallbackStatus.invalidState:
      defaultTitle =
          l10n?.oauthInvalidStateTitle ?? 'Invalid authorization state';
      defaultMessage = l10n?.oauthInvalidStateMessage ??
          'The security check failed. Return to Segunda Mente and try again.';
      statusRole = 'alert';
      cardBorderVar =
          'var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex})';
      iconColorVar = 'var(--sm-warning, ${AmoledCssTokens.warningHex})';
      iconSvgPath =
          '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>';
      detailSurfaceVar =
          'var(--sm-warning-surface, ${AmoledCssTokens.warningSurfaceHex})';
      detailBorderVar =
          'var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex})';
      break;
    case OAuthCallbackStatus.missingCode:
      defaultTitle =
          l10n?.oauthMissingCodeTitle ?? 'Authorization code missing';
      defaultMessage = l10n?.oauthMissingCodeMessage ??
          'No authorization code was returned. Return to Segunda Mente and try again.';
      statusRole = 'alert';
      cardBorderVar =
          'var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex})';
      iconColorVar = 'var(--sm-warning, ${AmoledCssTokens.warningHex})';
      iconSvgPath =
          '<path d="M10.29 3.86L1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0z"/><line x1="12" y1="9" x2="12" y2="13"/><line x1="12" y1="17" x2="12.01" y2="17"/>';
      detailSurfaceVar =
          'var(--sm-warning-surface, ${AmoledCssTokens.warningSurfaceHex})';
      detailBorderVar =
          'var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex})';
      break;
    case OAuthCallbackStatus.error:
      defaultTitle = l10n?.oauthErrorTitle ?? 'Authorization failed';
      defaultMessage = l10n?.oauthErrorMessage ??
          'Could not complete authorization. Return to Segunda Mente and try again.';
      statusRole = 'alert';
      cardBorderVar =
          'var(--sm-danger-border, ${AmoledCssTokens.dangerBorderHex})';
      iconColorVar = 'var(--sm-danger, ${AmoledCssTokens.dangerHex})';
      iconSvgPath =
          '<circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/>';
      detailSurfaceVar =
          'var(--sm-danger-surface, ${AmoledCssTokens.dangerSurfaceHex})';
      detailBorderVar =
          'var(--sm-danger-border, ${AmoledCssTokens.dangerBorderHex})';
      break;
  }

  final escapedTitle = htmlEscape.convert(title ?? defaultTitle);
  final escapedMessage = htmlEscape.convert(message ?? defaultMessage);
  final escapedReturnLabel = htmlEscape.convert(
    returnToAppLabel ?? l10n?.oauthReturnToApp ?? 'Return to Segunda Mente',
  );
  final trimmedDetail = detail?.trim() ?? '';
  final detailBlock = trimmedDetail.isNotEmpty
      ? '\n      <p class="detail">${htmlEscape.convert(trimmedDetail)}</p>'
      : '';

  return '''
<!DOCTYPE html>
<html lang="$escapedLang">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>$escapedTitle</title>
    <style>
      ${AmoledCssTokens.rootStyleBlock}
      * {
        box-sizing: border-box;
      }
      body {
        margin: 0;
        min-height: 100vh;
        padding: 24px;
        display: flex;
        align-items: center;
        justify-content: center;
        font-family: ${AmoledCssTokens.fontFamily};
        background: var(--sm-bg, ${AmoledCssTokens.bgHex});
        color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
      }
      .card {
        background: var(--sm-surface, ${AmoledCssTokens.surfaceHex});
        border: 1px solid $cardBorderVar;
        border-radius: 12px;
        padding: 24px;
        max-width: 380px;
        width: 100%;
        text-align: left;
      }
      .header {
        display: flex;
        align-items: center;
        gap: 10px;
        margin-bottom: 12px;
      }
      .icon {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        flex-shrink: 0;
        color: $iconColorVar;
      }
      h1 {
        margin: 0;
        font-size: 18px;
        font-weight: 600;
        line-height: 1.3;
        color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
      }
      p.message {
        margin: 0 0 20px;
        font-size: 15px;
        line-height: 1.5;
        color: var(--sm-text-secondary, ${AmoledCssTokens.textSecondaryHex});
      }
      p.detail {
        margin: 0 0 20px;
        padding: 12px 14px;
        border-radius: 10px;
        background: $detailSurfaceVar;
        border: 1px solid $detailBorderVar;
        font-size: 13px;
        line-height: 1.5;
        color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
        word-break: break-word;
      }
      .btn {
        display: flex;
        align-items: center;
        justify-content: center;
        width: 100%;
        min-height: 48px;
        padding: 12px 20px;
        background: var(--sm-accent, ${AmoledCssTokens.accentHex});
        color: var(--sm-on-accent, ${AmoledCssTokens.onAccentHex});
        font-weight: 600;
        border-radius: 10px;
        text-decoration: none;
        font-size: 15px;
        line-height: 1.3;
        text-align: center;
      }
      .btn:active {
        opacity: 0.85;
      }
      .btn:focus-visible {
        outline: 2px solid var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
        outline-offset: 2px;
      }
    </style>
  </head>
  <body>
    <main class="card" data-status="${status.name}">
      <div class="header">
        <span class="icon" aria-hidden="true">
          <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">$iconSvgPath</svg>
        </span>
        <h1 role="$statusRole">$escapedTitle</h1>
      </div>
      <p class="message">$escapedMessage</p>$detailBlock
      <a class="btn" href="memex://">$escapedReturnLabel</a>
    </main>
  </body>
</html>
''';
}

String oauthMissingCodePage({Locale? locale}) => oauthCallbackPage(
      status: OAuthCallbackStatus.missingCode,
      locale: locale,
    );

String oauthSuccessPage({
  String? title,
  String? message,
  String? returnToAppLabel,
  Locale? locale,
}) =>
    oauthCallbackPage(
      status: OAuthCallbackStatus.success,
      title: title,
      message: message,
      returnToAppLabel: returnToAppLabel,
      locale: locale,
    );

class LocalServerService {
  static final Logger _logger = Logger('LocalServerService');
  static HttpServer? _server;
  static String? Function(Uri)? _authCallback;

  /// Server on 8085 for Gemini OAuth (redirect_uri must match Google's registered client).
  static HttpServer? _server8085;
  static String? Function(Uri)? _geminiAuthCallback;

  static void setAuthCallback(String? Function(Uri) callback) {
    _authCallback = callback;
  }

  static void clearAuthCallback() {
    _authCallback = null;
  }

  static void setGeminiAuthCallback(String? Function(Uri) callback) {
    _geminiAuthCallback = callback;
  }

  static void clearGeminiAuthCallback() {
    _geminiAuthCallback = null;
  }

  /// Dispatches an OAuth callback URI received via HTTP or Android Intent.
  static bool handleCallbackUri(Uri uri) {
    if (uri.path == '/oauth2callback' || uri.port == 8085) {
      if (_geminiAuthCallback != null) {
        _geminiAuthCallback!(uri);
        return true;
      }
    }
    if (uri.path == '/auth/callback' ||
        uri.path == '/callback' ||
        uri.path == '/cancel' ||
        uri.port == 1455) {
      if (_authCallback != null) {
        _authCallback!(uri);
        return true;
      }
    }
    return false;
  }

  @visibleForTesting
  static Future<HttpServer> Function(int port) bindLoopback =
      _defaultBindLoopback;

  @visibleForTesting
  static void resetBinderForTest() {
    bindLoopback = _defaultBindLoopback;
  }

  static Future<HttpServer> _defaultBindLoopback(int port) async {
    return await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      port,
    );
  }

  /// Ensures the local OAuth callback server on port 1455 is running.
  /// Rethrows bind errors so OAuth login flows fail fast instead of hanging.
  static Future<void> ensureOAuthPort() async {
    if (_server != null) return;
    try {
      _server = await bindLoopback(1455);
      _logger.info('Local server running on localhost:1455');

      _server!.listen((HttpRequest request) {
        final uri = request.uri;
        _logger.info('Local server received request: ${uri.path}');

        if (_authCallback != null) {
          final htmlResponse = _authCallback!(uri);
          if (htmlResponse != null) {
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.html
              ..write(htmlResponse)
              ..close();
            return;
          }
        }

        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.text
          ..write('hello world')
          ..close();
      });
    } catch (e) {
      _logger.severe('Failed to start local server: $e');
      rethrow;
    }
  }

  /// Best-effort startup for app boot so a busy port 1455 never crashes launch.
  static Future<void> start() async {
    try {
      await ensureOAuthPort();
    } catch (e) {
      _logger.warning(
        'Local server startup skipped (port 1455 unavailable): $e',
      );
    }
  }

  /// Ensures the server on port 8085 is running (for Gemini OAuth redirect_uri).
  static Future<void> ensureGeminiPort() async {
    if (_server8085 != null) return;
    try {
      _server8085 = await bindLoopback(8085);
      _logger.info('Local server (Gemini OAuth) running on localhost:8085');

      _server8085!.listen((HttpRequest request) {
        final uri = request.uri;
        _logger.info('Local server 8085 received request: ${uri.path}');

        if (_geminiAuthCallback != null) {
          final htmlResponse = _geminiAuthCallback!(uri);
          if (htmlResponse != null) {
            request.response
              ..statusCode = HttpStatus.ok
              ..headers.contentType = ContentType.html
              ..write(htmlResponse)
              ..close();
            return;
          }
        }

        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.text
          ..write('OK')
          ..close();
      });
    } catch (e) {
      _logger.severe('Failed to start local server on 8085: $e');
      rethrow;
    }
  }

  static Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    await _server8085?.close(force: true);
    _server8085 = null;
  }
}
