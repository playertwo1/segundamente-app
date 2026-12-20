import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';

/// Callback invoked by a [WebAuthSession] when the platform browser session
/// finishes with either a [callbackUrl] or an [errorMessage].
///
/// Mirrors `WebAuthSessionCompletionHandler` from `collectiveidea/oauth-kmp`:
/// wired once at session construction so redelivered results (e.g. after
/// Android Activity recreation) still reach the owning [OAuthPkceFlow].
typedef WebAuthSessionCompletionHandler = void Function(
  String? callbackUrl,
  String? errorMessage,
);

/// Factory that builds a [WebAuthSession] bound to [completionHandler].
typedef WebAuthSessionFactory = WebAuthSession Function(
  WebAuthSessionCompletionHandler completionHandler,
);

/// Platform seam for launching an OAuth sign-in URL in the system browser
/// (Chrome Auth Tab / Custom Tab on Android, `ASWebAuthenticationSession` on
/// iOS) and delivering the redirect callback or cancellation back to Dart.
abstract class WebAuthSession {
  Future<void> startSignIn({
    required Uri signInUrl,
    required Uri redirectUrl,
  });

  /// Closes the browser session when supported by the platform.
  Future<void> close() async {}
}

/// Default [WebAuthSession] backed by the native `com.memexlab.memex/oauth_web_auth`
/// MethodChannel (Chrome Auth Tab with Custom Tab fallback on Android;
/// `ASWebAuthenticationSession` on iOS).
///
/// Falls back to `url_launcher` (`LaunchMode.inAppBrowserView`) when running on
/// platforms without the native channel (e.g. desktop or unit tests).
class MethodChannelWebAuthSession implements WebAuthSession {
  MethodChannelWebAuthSession(
    this._completionHandler, {
    MethodChannel? channel,
    Future<bool> Function(Uri url)? fallbackLaunchBrowser,
    Future<void> Function()? fallbackCloseBrowser,
  })  : _channel = channel ?? defaultChannel,
        _fallbackLaunchBrowser = fallbackLaunchBrowser ?? _defaultLaunchBrowser,
        _fallbackCloseBrowser = fallbackCloseBrowser ?? _defaultCloseBrowser {
    _registerHandler();
  }

  static const String channelName = 'com.memexlab.memex/oauth_web_auth';
  static const MethodChannel defaultChannel = MethodChannel(channelName);
  static final Logger _logger = Logger('MethodChannelWebAuthSession');

  final WebAuthSessionCompletionHandler _completionHandler;
  final MethodChannel _channel;
  final Future<bool> Function(Uri url) _fallbackLaunchBrowser;
  final Future<void> Function() _fallbackCloseBrowser;

  bool _usedFallbackLauncher = false;

  void _registerHandler() {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onAuthResult') {
        final args = call.arguments;
        if (args is Map) {
          final callbackUrl = args['callbackUrl'] as String?;
          final errorMessage = args['errorMessage'] as String?;
          _completionHandler(callbackUrl, errorMessage);
        }
      }
      return null;
    });
  }

  @override
  Future<void> startSignIn({
    required Uri signInUrl,
    required Uri redirectUrl,
  }) async {
    _usedFallbackLauncher = false;
    try {
      final launched = await _channel.invokeMethod<bool>(
        'startSignIn',
        <String, String>{
          'signInUrl': signInUrl.toString(),
          'redirectUrl': redirectUrl.toString(),
        },
      );
      if (launched == true) {
        return;
      }
      _logger.warning(
        'Native OAuth web auth channel returned $launched; falling back to url_launcher.',
      );
    } on MissingPluginException {
      _logger.fine(
        'Native OAuth web auth channel unavailable; using url_launcher fallback.',
      );
    } on PlatformException catch (e) {
      _logger.warning(
        'Native OAuth web auth failed (${e.code}: ${e.message}); falling back to url_launcher.',
      );
    }

    _usedFallbackLauncher = true;
    final ok = await _fallbackLaunchBrowser(signInUrl);
    if (!ok) {
      throw Exception('Could not launch browser');
    }
  }

  @override
  Future<void> close() async {
    if (_usedFallbackLauncher) {
      try {
        await _fallbackCloseBrowser();
      } catch (_) {}
      return;
    }
    try {
      await _channel.invokeMethod<void>('cancelSignIn');
    } on MissingPluginException {
      // Ignore on platforms without the native channel.
    } catch (_) {}
  }

  static Future<bool> _defaultLaunchBrowser(Uri authUrl) =>
      launchUrl(authUrl, mode: LaunchMode.externalApplication);

  static Future<void> _defaultCloseBrowser() => closeInAppWebView();
}

/// Lifecycle states of an OAuth PKCE sign-in flow, mirroring
/// `PKCEFlow.PKCEAuthState.State` from `collectiveidea/oauth-kmp`.
enum OAuthPkcePhase {
  notStarted,
  waitingForAuthorizationCode,
  exchangingAuthorizationCode,
  finished,
}

/// Immutable snapshot of the current OAuth PKCE flow state.
@immutable
class OAuthPkceFlowState {
  const OAuthPkceFlowState({
    required this.phase,
    this.accountLabel,
    this.errorMessage,
  });

  const OAuthPkceFlowState.notStarted() : this(phase: OAuthPkcePhase.notStarted);

  final OAuthPkcePhase phase;
  final String? accountLabel;
  final String? errorMessage;

  bool get isSucceeded =>
      phase == OAuthPkcePhase.finished &&
      accountLabel != null &&
      errorMessage == null;

  bool get isFailed =>
      phase == OAuthPkcePhase.finished && errorMessage != null;
}
