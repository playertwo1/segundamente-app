import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:logging/logging.dart';
import 'package:memex/utils/user_storage.dart';

String _buildOAuthStatusPage({
  required String title,
  required String message,
  required String returnToAppLabel,
  required String icon,
  Locale? locale,
}) {
  const htmlEscape = HtmlEscape();
  final resolvedLocale = locale ?? UserStorage.localeNotifier.value;
  final rawLang = UserStorage.localeTag(resolvedLocale).replaceAll('_', '-');
  final escapedLang = htmlEscape.convert(rawLang.isEmpty ? 'en' : rawLang);
  final escapedTitle = htmlEscape.convert(title);
  final escapedMessage = htmlEscape.convert(message);
  final escapedReturnLabel = htmlEscape.convert(returnToAppLabel);
  final escapedIcon = htmlEscape.convert(icon);

  return '''
<!DOCTYPE html>
<html lang="$escapedLang">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>$escapedTitle</title>
    <style>
      :root {
        color-scheme: light dark;
      }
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
        font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, system-ui, sans-serif;
        background: #f8fafc;
        color: #0f172a;
      }
      .card {
        background: #ffffff;
        border-radius: 20px;
        padding: 32px 24px;
        box-shadow: 0 12px 32px rgba(15, 23, 42, 0.08);
        max-width: 360px;
        width: 100%;
        text-align: center;
        border: 1px solid #e2e8f0;
      }
      .icon {
        font-size: 40px;
        line-height: 1;
        margin-bottom: 12px;
      }
      h1 {
        margin: 0 0 8px;
        font-size: 20px;
        line-height: 1.3;
        color: #0f172a;
      }
      p {
        margin: 6px 0 20px;
        font-size: 14px;
        line-height: 1.5;
        color: #334155;
      }
      .btn {
        display: inline-block;
        background: #b45309;
        color: #ffffff;
        font-weight: 600;
        padding: 12px 20px;
        border-radius: 12px;
        text-decoration: none;
        font-size: 15px;
        line-height: 1.3;
      }
      .btn:hover,
      .btn:active {
        background: #92400e;
      }
      .btn:focus-visible {
        outline: 2px solid #1d4ed8;
        outline-offset: 2px;
      }
      @media (prefers-color-scheme: dark) {
        body {
          background: #0f172a;
          color: #f8fafc;
        }
        .card {
          background: #1e293b;
          box-shadow: 0 20px 40px rgba(0, 0, 0, 0.4);
          border-color: rgba(255, 255, 255, 0.12);
        }
        h1 {
          color: #f8fafc;
        }
        p {
          color: #cbd5e1;
        }
        .btn {
          background: #f59e0b;
          color: #0f172a;
        }
        .btn:hover,
        .btn:active {
          background: #fbbf24;
        }
        .btn:focus-visible {
          outline: 2px solid #38bdf8;
          outline-offset: 2px;
        }
      }
    </style>
  </head>
  <body>
    <main class="card">
      <div class="icon" aria-hidden="true">$escapedIcon</div>
      <h1>$escapedTitle</h1>
      <p>$escapedMessage</p>
      <a class="btn" href="memex://">$escapedReturnLabel</a>
    </main>
  </body>
</html>
''';
}

String oauthMissingCodePage({
  String? title,
  String? message,
  String? returnToAppLabel,
  Locale? locale,
}) {
  final l10n = UserStorage.l10n;
  return _buildOAuthStatusPage(
    title: title ?? l10n.oauthMissingCodeTitle,
    message: message ?? l10n.oauthMissingCodeMessage,
    returnToAppLabel: returnToAppLabel ?? l10n.oauthReturnToApp,
    icon: '⚠️',
    locale: locale,
  );
}

String oauthErrorPage({
  String? title,
  String? message,
  String? detail,
  String? returnToAppLabel,
  Locale? locale,
}) {
  final l10n = UserStorage.l10n;
  final trimmedDetail = detail?.trim();
  final resolvedMessage = message ??
      ((trimmedDetail != null && trimmedDetail.isNotEmpty)
          ? l10n.oauthErrorMessageWithDetail(trimmedDetail)
          : l10n.oauthErrorMessage);
  return _buildOAuthStatusPage(
    title: title ?? l10n.oauthErrorTitle,
    message: resolvedMessage,
    returnToAppLabel: returnToAppLabel ?? l10n.oauthReturnToApp,
    icon: '⚠️',
    locale: locale,
  );
}

String oauthSuccessPage({
  String? title,
  String? message,
  String? returnToAppLabel,
  Locale? locale,
}) {
  final l10n = UserStorage.l10n;
  return _buildOAuthStatusPage(
    title: title ?? l10n.oauthSuccessTitle,
    message: message ?? l10n.oauthSuccessMessage,
    returnToAppLabel: returnToAppLabel ?? l10n.oauthReturnToApp,
    icon: '✅',
    locale: locale,
  );
}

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

  static Future<HttpServer> _bindLoopback(int port) async {
    return await HttpServer.bind(
      InternetAddress.loopbackIPv4,
      port,
    );
  }

  static Future<void> start() async {
    if (_server != null) return;
    try {
      _server = await _bindLoopback(1455);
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
    }
  }

  /// Ensures the server on port 8085 is running (for Gemini OAuth redirect_uri).
  static Future<void> ensureGeminiPort() async {
    if (_server8085 != null) return;
    try {
      _server8085 = await _bindLoopback(8085);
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
