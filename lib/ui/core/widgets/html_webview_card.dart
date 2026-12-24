import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:logging/logging.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/themes/amoled_css_tokens.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

/// Global height cache to avoid recalculating heights for the same HTML content
/// Key includes HTML content, text scale factor bucket, and locale tag.
class _HtmlHeightCache {
  static final Map<(String, int, String), double> _cache = {};
  static const int _maxCacheSize = 200;

  static (String, int, String) _key(
    String html,
    double textScaleFactor,
    String localeTag,
  ) {
    final scaleBucket = (textScaleFactor * 100).round();
    return (html, scaleBucket, localeTag);
  }

  static double? get(
    String html, {
    double textScaleFactor = 1.0,
    String localeTag = 'en',
  }) {
    return _cache[_key(html, textScaleFactor, localeTag)];
  }

  static void set(
    String html,
    double height, {
    double textScaleFactor = 1.0,
    String localeTag = 'en',
  }) {
    // Evict oldest entries if cache is too large
    if (_cache.length >= _maxCacheSize) {
      final keysToRemove =
          _cache.keys.take(_cache.length - _maxCacheSize + 50).toList();
      for (final key in keysToRemove) {
        _cache.remove(key);
      }
    }
    _cache[_key(html, textScaleFactor, localeTag)] = height;
  }

  static void clear() {
    _cache.clear();
  }
}

/// Configuration for HTML WebView card
class HtmlWebViewConfig {
  /// Initial height before content loads
  final double initialHeight;

  /// Minimum height threshold (content below this will trigger retry)
  final double minHeightThreshold;

  /// Maximum height limit
  final double maxHeight;

  /// Padding added to calculated height
  final double heightPadding;

  /// Base URL for resolving relative paths
  final String baseUrl;

  /// Whether to show container decoration (border, shadow, etc.)
  final bool showContainerDecoration;

  /// Border radius for the container
  final double borderRadius;

  /// Background color of the container
  final Color? backgroundColor;

  /// Border color of the container
  final Color? borderColor;

  const HtmlWebViewConfig({
    this.initialHeight = 160,
    this.minHeightThreshold = 100,
    this.maxHeight = 1000,
    this.heightPadding = 10,
    this.baseUrl = 'http://127.0.0.1:8080/api/v1',
    this.showContainerDecoration = false,
    this.borderRadius = 24,
    this.backgroundColor,
    this.borderColor,
  });

  /// Default config for timeline cards
  const factory HtmlWebViewConfig.timeline() = _TimelineConfig;

  /// Default config for insight cards
  const factory HtmlWebViewConfig.insight() = _InsightConfig;

  /// Default config for analysis content (larger)
  const factory HtmlWebViewConfig.analysis() = _AnalysisConfig;

  /// Default config for related cards (smaller)
  const factory HtmlWebViewConfig.relatedCard() = _RelatedCardConfig;

  /// Default config for snippets (header/footer in native widgets)
  const factory HtmlWebViewConfig.snippet() = _SnippetConfig;
}

/// Private implementation for timeline config
class _TimelineConfig extends HtmlWebViewConfig {
  const _TimelineConfig()
      : super(
          initialHeight: 160,
          minHeightThreshold: 100,
          maxHeight: 3000,
          heightPadding:
              0, // No extra padding, height should match content exactly
          showContainerDecoration: true,
          borderRadius: 24,
          backgroundColor: null, // Transparent to allow HTML background to show
          borderColor: AppColors.background,
        );
}

/// Private implementation for insight config
class _InsightConfig extends HtmlWebViewConfig {
  const _InsightConfig()
      : super(
          initialHeight: 160,
          minHeightThreshold: 100,
          maxHeight: 1000,
          heightPadding:
              0, // No extra padding, height should match content exactly
          showContainerDecoration: true,
          borderRadius: 24,
          backgroundColor: AppColors.cardBackground,
          borderColor: AppColors.background,
        );
}

/// Private implementation for analysis config
class _AnalysisConfig extends HtmlWebViewConfig {
  const _AnalysisConfig()
      : super(
          initialHeight: 200,
          minHeightThreshold: 100,
          maxHeight: 2000,
          heightPadding:
              0, // No extra padding, height should match content exactly
          showContainerDecoration: false,
          borderRadius: 12,
        );
}

/// Private implementation for related card config
class _RelatedCardConfig extends HtmlWebViewConfig {
  const _RelatedCardConfig()
      : super(
          initialHeight: 120,
          minHeightThreshold: 60,
          maxHeight: 1000,
          heightPadding:
              0, // No extra padding, height should match content exactly
          showContainerDecoration: true,
          borderRadius: 16,
          backgroundColor: AppColors.cardBackground,
          borderColor: AppColors.divider,
        );
}

/// Private implementation for snippet config
class _SnippetConfig extends HtmlWebViewConfig {
  const _SnippetConfig()
      : super(
          initialHeight: 100,
          minHeightThreshold: 40,
          maxHeight: 2000,
          heightPadding: 20,
          showContainerDecoration: false,
          borderRadius: 0,
          backgroundColor: null,
          borderColor: null,
        );
}

/// Unified HTML WebView card widget
///
/// This widget provides a consistent way to render HTML content in WebView
/// across the app. It handles:
/// - Automatic height calculation
/// - Pointer events disabling
/// - HTML structure normalization
/// - Retry logic for height calculation
///
/// HTML Source Specification:
/// - The HTML should be a complete HTML document or a fragment
/// - If it's a fragment, it will be wrapped in a proper HTML structure
/// - The HTML should have a single root element for best height calculation
/// - External resources should use absolute URLs or relative to baseUrl
/// - CSS should be self-contained or use absolute URLs
class HtmlWebViewCard extends StatefulWidget {
  /// HTML content to render
  final String html;

  /// Configuration for the WebView
  final HtmlWebViewConfig config;

  const HtmlWebViewCard({
    super.key,
    required this.html,
    this.config = const HtmlWebViewConfig.timeline(),
    this.onContentTap,
    this.onRetryTap,
    this.lang,
    this.title,
  });

  /// Callback for content taps (when not clicking interactive elements)
  final VoidCallback? onContentTap;

  /// Callback for retry actions posted through JavaScript `ActionChannel`.
  final VoidCallback? onRetryTap;

  /// Builds the AMOLED-styled fallback placeholder shown on web builds where
  /// platform WebView is unavailable.
  @visibleForTesting
  static Widget buildWebFallback(HtmlWebViewConfig config) {
    return Container(
      height: config.initialHeight,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(config.borderRadius),
        border: Border.all(color: AppColors.divider),
      ),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          UserStorage.l10n.webHtmlPreviewUnavailable,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  /// Optional BCP 47 language tag for `<html lang="...">`.
  /// Defaults to `UserStorage.localeNotifier.value.toLanguageTag()`.
  final String? lang;

  /// Optional accessible document title for `<title>...</title>`.
  final String? title;

  /// Wraps raw card HTML into the normalized timeline document used by the live
  /// WebView card. Shared by the live render path and the off-screen snapshot
  /// path (see `WebviewSnapshotService`) so agent render previews match the real
  /// Timeline rendering pixel-for-pixel.
  ///
  /// - [interactive] mirrors `onContentTap != null` and controls pointer-events.
  /// - [extraScript] is injected before `</body>`; the live card passes its
  ///   height/click-reporting script, the snapshot path passes nothing.
  /// - [lang] sets the BCP 47 language tag on `<html>` (defaults to the active
  ///   app locale from `UserStorage.localeNotifier`).
  /// - [title] sets the document `<title>` (falls back to the first non-empty
  ///   heading in [html], then to a localized card title).
  static String buildTimelineHtmlDocument(
    String html, {
    bool interactive = false,
    bool allowVerticalScroll = false,
    String extraScript = '',
    String? lang,
    String? languageTag,
    String? title,
  }) =>
      _HtmlWebViewCardState.buildTimelineHtmlDocument(
        html,
        interactive: interactive,
        allowVerticalScroll: allowVerticalScroll,
        extraScript: extraScript,
        lang: lang,
        languageTag: languageTag,
        title: title,
      );

  /// Whether the web view may load [url]. Only the card's own document can
  /// fill the main frame.
  static bool allowsNavigation({
    required String url,
    required bool isMainFrame,
    required String baseUrl,
  }) {
    if (!isMainFrame) return true;
    String bare(String value) {
      final path = value.split('#').first;
      return path.endsWith('/') ? path.substring(0, path.length - 1) : path;
    }

    return url.startsWith('about:') ||
        url.startsWith('data:text/html') ||
        bare(url) == bare(baseUrl);
  }

  /// Returns true when the measured document height plus configured padding
  /// exceeds [maxHeight], indicating vertical scrolling must be unlocked.
  static bool shouldAllowVerticalScroll({
    required double contentHeight,
    required double heightPadding,
    required double maxHeight,
  }) =>
      (contentHeight + heightPadding) > maxHeight;

  /// Builds the JavaScript snippet that toggles vertical overflow scrolling on
  /// `<html>` and `<body>`.
  static String buildOverflowScrollScript(bool allowVerticalScroll) {
    if (allowVerticalScroll) {
      return '''
        (function() {
          document.documentElement.style.overflowX = 'hidden';
          document.documentElement.style.overflowY = 'auto';
          if (document.body) {
            document.body.style.overflowX = 'hidden';
            document.body.style.overflowY = 'auto';
          }
        })();
      ''';
    }
    return '''
      (function() {
        document.documentElement.style.overflow = 'hidden';
        document.documentElement.style.overflowX = 'hidden';
        document.documentElement.style.overflowY = 'hidden';
        if (document.body) {
          document.body.style.overflow = 'hidden';
          document.body.style.overflowX = 'hidden';
          document.body.style.overflowY = 'hidden';
        }
      })();
    ''';
  }

  @visibleForTesting
  static double? debugGetCachedHeight(
    String html, {
    double textScaleFactor = 1.0,
    String localeTag = 'en',
  }) =>
      _HtmlHeightCache.get(
        html,
        textScaleFactor: textScaleFactor,
        localeTag: localeTag,
      );

  @visibleForTesting
  static void debugSetCachedHeight(
    String html,
    double height, {
    double textScaleFactor = 1.0,
    String localeTag = 'en',
  }) =>
      _HtmlHeightCache.set(
        html,
        height,
        textScaleFactor: textScaleFactor,
        localeTag: localeTag,
      );

  @visibleForTesting
  static void debugClearHeightCache() => _HtmlHeightCache.clear();

  @override
  State<HtmlWebViewCard> createState() => _HtmlWebViewCardState();
}

class _HtmlWebViewCardState extends State<HtmlWebViewCard> {
  final Logger _logger = getLogger('HtmlWebViewCard');
  WebViewController? _controller;
  double _height = 160;
  double _textScaleFactor = 1.0;
  String _localeTag = 'en';
  bool _hasLoadedInitialHtml = false;
  bool _allowVerticalScroll = false;
  // Layer 2: Flutter MethodChannel
  static const MethodChannel _channel =
      MethodChannel('com.memexlab.memex/webview');

  /// Applies vertical overflow behavior to the WebView document and native scroll view.
  void _applyOverflowBehavior(bool allowVerticalScroll) {
    if (!allowVerticalScroll) {
      _disableWebViewScrolling();
    }
    _controller?.runJavaScript(
      HtmlWebViewCard.buildOverflowScrollScript(allowVerticalScroll),
    );
  }

  /// Layer 2: disable WebView scrolling via platform channel
  /// Called when: 1) page load complete (onPageFinished) 2) height updated (Future.microtask after setState)
  Future<void> _disableWebViewScrolling() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod('disableScrolling');
    } catch (e) {
      // platform channel may be unavailable, ignore
      _logger.warning('Failed to disable WebView scrolling: $e', e);
    }
  }

  /// Removes border-radius from root container only to avoid duplicate rounding
  /// Flutter layer handles root container border radius uniformly
  /// Internal elements (icons, badges, etc.) keep their border-radius
  static String _removeBorderRadius(String html) {
    // Remove border-radius from .card class (root container)
    // This preserves border-radius for internal elements like icons, badges, etc.
    // Note: Border removal is handled by CSS, not here
    html = html.replaceAllMapped(
      RegExp(r'\.card\s*\{[^}]*\}', caseSensitive: false),
      (match) {
        // Remove border-radius from .card rule, keep the rest
        String rule = match.group(0)!;
        rule = rule.replaceAllMapped(
          RegExp(r'border-radius[^;}]*:\s*[^;}]+[;\s]*', caseSensitive: false),
          (m) => '',
        );
        // Clean up multiple semicolons
        rule = rule.replaceAll(RegExp(r';;+'), ';');
        return rule;
      },
    );

    // Remove border-radius from root div with class="card" in inline styles
    // Handle both single and double quotes separately
    // Note: Border removal is handled by CSS, not here
    html = html.replaceAllMapped(
      RegExp('<div[^>]*class\\s*=\\s*"card"[^>]*style\\s*="[^"]*"',
          caseSensitive: false),
      (match) {
        String div = match.group(0)!;
        // Remove border-radius only
        div = div.replaceAllMapped(
          RegExp(r'border-radius[^;"]*:\s*[^;"]+;?', caseSensitive: false),
          (m) => '',
        );
        // Clean up multiple semicolons
        div = div.replaceAll(RegExp(r';;+'), ';');
        return div;
      },
    );
    html = html.replaceAllMapped(
      RegExp("<div[^>]*class\\s*=\\s*'card'[^>]*style\\s*='[^']*'",
          caseSensitive: false),
      (match) {
        String div = match.group(0)!;
        // Remove border-radius only
        div = div.replaceAllMapped(
          RegExp('border-radius[^;\']*:\\s*[^;\']+;?', caseSensitive: false),
          (m) => '',
        );
        // Clean up multiple semicolons
        div = div.replaceAll(RegExp(r';;+'), ';');
        return div;
      },
    );

    // Remove rounded-* classes from root container only (class="card rounded-*")
    html = html.replaceAllMapped(
      RegExp('class\\s*=\\s*"card\\s+rounded-\\[?[^\\s">)\\]\\]]+\\]?"',
          caseSensitive: false),
      (match) => match.group(0)!.replaceAllMapped(
            RegExp('\\s+rounded-\\[?[^\\s">)\\]\\]]+\\]?',
                caseSensitive: false),
            (m) => '',
          ),
    );
    html = html.replaceAllMapped(
      RegExp("class\\s*=\\s*'card\\s+rounded-\\[?[^\\s'>)\\]\\]]+\\]?'",
          caseSensitive: false),
      (match) => match.group(0)!.replaceAllMapped(
            RegExp('\\s+rounded-\\[?[^\\s\'>)\\]\\]]+\\]?',
                caseSensitive: false),
            (m) => '',
          ),
    );
    html = html.replaceAllMapped(
      RegExp('class\\s*=\\s*"rounded-\\[?[^\\s">)\\]\\]]+\\]?\\s+card"',
          caseSensitive: false),
      (match) => match.group(0)!.replaceAllMapped(
            RegExp('rounded-\\[?[^\\s">)\\]\\]]+\\]?\\s+',
                caseSensitive: false),
            (m) => '',
          ),
    );
    html = html.replaceAllMapped(
      RegExp("class\\s*=\\s*'rounded-\\[?[^\\s'>)\\]\\]]+\\]?\\s+card'",
          caseSensitive: false),
      (match) => match.group(0)!.replaceAllMapped(
            RegExp('rounded-\\[?[^\\s\'>)\\]\\]]+\\]?\\s+',
                caseSensitive: false),
            (m) => '',
          ),
    );

    return html;
  }

  /// Wraps HTML with necessary scripts and styles
  ///
  /// This method:
  /// 1. Removes border-radius from HTML (handled by Flutter layer)
  /// 2. Adds CSS to disable pointer events
  /// 3. Adds JavaScript to calculate and report height
  /// 4. Ensures proper HTML structure
  String _wrapHtmlWithScript(String html) {
    // Reduced number of retries to minimize setState calls
    String script = '''
      <script>
        (function() {
          let lastHeight = 0;
          let retryCount = 0;
          // Increased minimal polling duration
          const maxRetries = 20; 
          const minHeightThreshold = ${widget.config.minHeightThreshold};

          // Click handler for interaction
          document.addEventListener('click', function(e) {
            const actionTarget = e.target.closest('[data-action]');
            if (actionTarget) {
              const action = actionTarget.getAttribute('data-action');
              if (action && window.ActionChannel) {
                e.stopPropagation();
                ActionChannel.postMessage(action);
              }
              return;
            }
            const interactive = e.target.closest('audio, video, a, button, input');
            if (interactive) return;
            if (window.ClickChannel) {
              ClickChannel.postMessage('click');
            }
          });

          function sendHeight(height) {
             if (Math.abs(height - lastHeight) > 2 && height > 0) {
                lastHeight = height;
                if (window.HeightChannel) {
                   HeightChannel.postMessage(height.toString());
                }
             }
          }

          function calculateHeight() {
            try {
              const body = document.body;
              if (!body) return 0;

              let height = 0;
              // Method 1: Scroll Height (most reliable for overflowing content)
              height = body.scrollHeight;

              // Method 2: Bounding Client Rect of Body (if scrollHeight is weird)
              const bodyRect = body.getBoundingClientRect();
              if (bodyRect.height > height) height = bodyRect.height;
              
              // Method 3: First child check (for single car usage)
              if (body.firstElementChild) {
                 const rect = body.firstElementChild.getBoundingClientRect();
                 const childHeight = rect.bottom - rect.top; // includes margins if mapped correctly
                 if (childHeight > height) height = childHeight;
              }

              // Report unclamped height so host can detect maxHeight overflow.
              return height;
            } catch (e) {
              return 0;
            }
          }

          function checkUpdate() {
             const h = calculateHeight();
             if (h > 0) sendHeight(h);
          }

          // 1. Initial Check
          checkUpdate();

          // 2. ResizeObserver for dynamic content changes
          if (window.ResizeObserver) {
            const resizeObserver = new ResizeObserver(() => checkUpdate());
            resizeObserver.observe(document.body);
            if (document.body.firstElementChild) {
               resizeObserver.observe(document.body.firstElementChild);
            }
          }

          // 3. Image Load Listeners
          const images = document.querySelectorAll('img');
          images.forEach(img => {
             img.addEventListener('load', checkUpdate);
          });

          // 4. Polling Fallback (Aggressive at start, then slower)
          // Run frequently at start to catch initial render
          let interval = setInterval(() => {
             checkUpdate();
             retryCount++;
             if (retryCount > maxRetries) {
                clearInterval(interval);
                // From here on the observer reports changes; polling forever
                // would keep every visible card awake.
                if (!window.ResizeObserver) setInterval(checkUpdate, 1000);
             }
          }, 200);
          
          // Also listen to window load and viewport resize (e.g., zoom/text scale)
          window.addEventListener('load', checkUpdate);
          window.addEventListener('resize', checkUpdate);
        })();
      </script>
    ''';

    // Remove border-radius from outermost container only
    // Flutter layer handles all border radius uniformly
    // Border removal is handled by CSS (body > *:first-child rule)
    // Delegate normalization + structure wrapping to the shared builder so the
    // off-screen snapshot path renders identically to the live card.
    return buildTimelineHtmlDocument(
      html,
      interactive: widget.onContentTap != null || widget.onRetryTap != null,
      extraScript: script,
      lang: widget.lang,
      title: widget.title,
    );
  }

  static String _toCssHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static String _buildAmoledCssTokens() {
    return '''
        :root {
          color-scheme: dark;
          --sm-bg: ${_toCssHex(AppColors.background)};
          --sm-surface: ${_toCssHex(AppColors.surface)};
          --sm-surface-elevated: ${_toCssHex(AppColors.iconBgLight)};
          --sm-divider: ${_toCssHex(AppColors.divider)};
          --sm-control-border: ${_toCssHex(AppColors.controlBorder)};
          --sm-text-primary: ${_toCssHex(AppColors.textPrimary)};
          --sm-text-secondary: ${_toCssHex(AppColors.textSecondary)};
          --sm-text-tertiary: ${_toCssHex(AppColors.textTertiary)};
          --sm-primary: ${_toCssHex(AppColors.primary)};
          --sm-on-primary: ${_toCssHex(AppColors.onPrimary)};
          --sm-success: ${_toCssHex(AppColors.success)};
          --sm-warning: ${_toCssHex(AppColors.warning)};
          --sm-danger: ${_toCssHex(AppColors.danger)};
          --sm-success-surface: ${_toCssHex(AppColors.successSurface)};
          --sm-success-border: ${_toCssHex(AppColors.successBorder)};
          --sm-warning-surface: ${_toCssHex(AppColors.warningSurface)};
          --sm-warning-border: ${_toCssHex(AppColors.warningBorder)};
          --sm-danger-surface: ${_toCssHex(AppColors.dangerSurface)};
          --sm-danger-border: ${_toCssHex(AppColors.dangerBorder)};
        }''';
  }

  static const String _defaultViewportContent =
      'width=device-width, initial-scale=1.0, viewport-fit=cover';

  static String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static String _decodeBasicHtmlEntities(String value) {
    return value
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
  }

  static String _normalizeWhitespace(String value) {
    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _resolveLanguageTag(String? lang) {
    final trimmed = lang?.trim();
    final raw = (trimmed != null && trimmed.isNotEmpty)
        ? trimmed.replaceAll('_', '-')
        : UserStorage.localeNotifier.value.toLanguageTag();
    final normalized = raw.trim().replaceAll('_', '-');
    if (normalized.isEmpty || normalized == 'und') {
      return 'en';
    }
    return normalized;
  }

  static String _localizedFallbackTitle(String resolvedLang) {
    final lower = resolvedLang.toLowerCase();
    if (lower == 'pt' || lower.startsWith('pt-')) {
      return 'Cartão da linha do tempo';
    }
    return 'Timeline card';
  }

  static String? _extractFirstHeadingText(String html) {
    final headingRegex = RegExp(
      r'<h[1-6]\b[^>]*>([\s\S]*?)</h[1-6]>',
      caseSensitive: false,
    );
    for (final match in headingRegex.allMatches(html)) {
      final inner = match.group(1) ?? '';
      final stripped = inner.replaceAll(RegExp(r'<[^>]*>'), ' ');
      final decoded = _decodeBasicHtmlEntities(stripped);
      final normalized = _normalizeWhitespace(decoded);
      if (normalized.isNotEmpty) {
        return normalized;
      }
    }
    return null;
  }

  static String _resolveTitle(
    String html,
    String? explicitTitle,
    String resolvedLang,
  ) {
    if (explicitTitle != null) {
      final normalized = _normalizeWhitespace(explicitTitle);
      if (normalized.isNotEmpty) {
        return normalized;
      }
    }
    final heading = _extractFirstHeadingText(html);
    if (heading != null && heading.isNotEmpty) {
      return heading;
    }
    return _localizedFallbackTitle(resolvedLang);
  }

  static String _insertIntoHead(String html, String snippet) {
    final closeHeadRegex = RegExp(r'</head>', caseSensitive: false);
    if (closeHeadRegex.hasMatch(html)) {
      return html.replaceFirstMapped(
        closeHeadRegex,
        (m) => '$snippet${m.group(0)}',
      );
    }
    final openHeadRegex = RegExp(r'<head\b[^>]*>', caseSensitive: false);
    if (openHeadRegex.hasMatch(html)) {
      return html.replaceFirstMapped(
        openHeadRegex,
        (m) => '${m.group(0)}$snippet',
      );
    }
    return html;
  }

  static (String, String) _normalizeFullDocumentHtmlRoot(
    String html,
    String? explicitLang,
    String resolvedLang, {
    required bool interactive,
  }) {
    final escapedResolvedLang = _escapeHtml(resolvedLang);
    final interactiveAttr = interactive ? ' data-interactive="true"' : '';
    final hasExplicitLang =
        explicitLang != null && explicitLang.trim().isNotEmpty;
    final htmlTagRegex = RegExp(r'<html\b([^>]*)>', caseSensitive: false);
    final match = htmlTagRegex.firstMatch(html);
    if (match == null) {
      return (
        '<!DOCTYPE html>\n<html lang="$escapedResolvedLang"$interactiveAttr>\n$html\n</html>',
        resolvedLang,
      );
    }

    final attrs = match.group(1) ?? '';
    final langAttrRegex = RegExp(
      r'''\blang\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))''',
      caseSensitive: false,
    );
    final langMatch = langAttrRegex.firstMatch(attrs);

    String effectiveLang = resolvedLang;
    String updatedAttrs;
    if (langMatch != null) {
      final existingValue =
          (langMatch.group(1) ?? langMatch.group(2) ?? langMatch.group(3) ?? '')
              .trim();
      final nextRawLang = (hasExplicitLang || existingValue.isEmpty)
          ? resolvedLang
          : existingValue.replaceAll('_', '-');
      effectiveLang = nextRawLang;
      updatedAttrs = attrs.replaceRange(
        langMatch.start,
        langMatch.end,
        'lang="${_escapeHtml(nextRawLang)}"',
      );
    } else {
      updatedAttrs = ' lang="$escapedResolvedLang"$attrs';
    }

    if (interactive &&
        !RegExp(r'\bdata-interactive\s*=', caseSensitive: false)
            .hasMatch(updatedAttrs)) {
      updatedAttrs = '$updatedAttrs data-interactive="true"';
    }

    return (
      html.replaceRange(match.start, match.end, '<html$updatedAttrs>'),
      effectiveLang,
    );
  }

  static String _normalizeFullDocumentTitle(
    String html,
    String? explicitTitle,
    String escapedResolvedTitle,
  ) {
    final hasExplicitTitle =
        explicitTitle != null && _normalizeWhitespace(explicitTitle).isNotEmpty;
    final titleRegex = RegExp(
      r'<title\b[^>]*>([\s\S]*?)</title>',
      caseSensitive: false,
    );
    final match = titleRegex.firstMatch(html);
    if (match != null) {
      final existingContent = _normalizeWhitespace(match.group(1) ?? '');
      if (hasExplicitTitle || existingContent.isEmpty) {
        return html.replaceRange(
          match.start,
          match.end,
          '<title>$escapedResolvedTitle</title>',
        );
      }
      return html;
    }
    return _insertIntoHead(html, '<title>$escapedResolvedTitle</title>');
  }

  static String _sanitizeViewportContent(String content) {
    final directives = content
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .where((part) {
      final key = part.split('=').first.trim().toLowerCase();
      return key != 'user-scalable' && key != 'maximum-scale';
    }).toList();
    if (directives.isEmpty) {
      return _defaultViewportContent;
    }
    return directives.join(', ');
  }

  static String _normalizeFullDocumentViewport(String html) {
    final metaTagRegex = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
    final viewportNameRegex = RegExp(
      r'''\bname\s*=\s*(?:"viewport"|'viewport'|viewport(?:\s|>|/))''',
      caseSensitive: false,
    );
    final contentAttrRegex = RegExp(
      r'''\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))''',
      caseSensitive: false,
    );

    bool foundViewport = false;
    final updated = html.replaceAllMapped(metaTagRegex, (match) {
      final tag = match.group(0)!;
      if (!viewportNameRegex.hasMatch(tag)) {
        return tag;
      }
      foundViewport = true;
      final contentMatch = contentAttrRegex.firstMatch(tag);
      if (contentMatch == null) {
        return tag.replaceFirst(
          RegExp(r'\s*/?>$'),
          ' content="$_defaultViewportContent">',
        );
      }
      final existingContent = contentMatch.group(1) ??
          contentMatch.group(2) ??
          contentMatch.group(3) ??
          '';
      final sanitized = _sanitizeViewportContent(existingContent);
      return tag.replaceRange(
        contentMatch.start,
        contentMatch.end,
        'content="$sanitized"',
      );
    });

    if (!foundViewport) {
      return _insertIntoHead(
        updated,
        '<meta name="viewport" content="$_defaultViewportContent">',
      );
    }
    return updated;
  }

  /// Wraps raw card HTML into the normalized timeline document used by the live
  /// WebView card. Shared by the live render path and the off-screen snapshot
  /// path (see `WebviewSnapshotService`) so agent render previews match the real
  /// Timeline rendering pixel-for-pixel.
  ///
  /// - [interactive] mirrors `onContentTap != null` and controls pointer-events.
  /// - [extraScript] is injected before `</body>`; the live card passes its
  ///   height/click-reporting script, while the snapshot path passes nothing
  ///   (those channels do not exist off-screen and have no visual effect).
  /// - [lang] (or its alias [languageTag]) sets the BCP 47 language tag on
  ///   `<html>` (defaults to the active app locale from
  ///   `UserStorage.localeNotifier`).
  /// - [title] sets the document `<title>` (falls back to the first non-empty
  ///   heading in [html], then to a localized card title).
  static String buildTimelineHtmlDocument(
    String html, {
    bool interactive = false,
    bool allowVerticalScroll = false,
    String extraScript = '',
    String? lang,
    String? languageTag,
    String? title,
  }) {
    html = _removeBorderRadius(html);
    final String pointer = interactive ? 'auto' : 'none !important';
    final String overflowRules = allowVerticalScroll
        ? 'overflow-x: hidden;\n          overflow-y: auto;'
        : 'overflow: hidden;';
    final String? explicitLang =
        (lang != null && lang.trim().isNotEmpty) ? lang : languageTag;
    final String resolvedLang = _resolveLanguageTag(explicitLang);
    final String escapedLang = _escapeHtml(resolvedLang);
    final String interactiveAttr =
        interactive ? ' data-interactive="true"' : '';
    final String resolvedTitle = _resolveTitle(html, title, resolvedLang);
    final String escapedTitle = _escapeHtml(resolvedTitle);

    // CSS to disable pointer events and ensure proper sizing
    // Add cross-platform normalization for iOS and Android WebView rendering
    final String amoledTokens = _buildAmoledCssTokens();
    final String pointerEventsStyle = '''
      <style>
${AmoledCssTokens.rootStyleBlock}
$amoledTokens
        html, body {
          margin: 0;
          padding: 0;
          border: 0;
          outline: 0;
          background: transparent;
          color: var(--sm-text-primary, ${_toCssHex(AppColors.textPrimary)});
          $overflowRules
          background-color: var(--sm-bg, ${AmoledCssTokens.bgHex});
          color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
          pointer-events: $pointer;
          height: auto !important;
          min-height: 0 !important;
          -webkit-text-size-adjust: 100%;
          -moz-text-size-adjust: 100%;
          -ms-text-size-adjust: 100%;
          text-size-adjust: 100%;
          -webkit-font-smoothing: antialiased;
          -moz-osx-font-smoothing: grayscale;
        }
        * {
          pointer-events: $pointer;
          -webkit-box-sizing: border-box;
          -moz-box-sizing: border-box;
          box-sizing: border-box;
          -webkit-tap-highlight-color: transparent;
        }
        /* Only remove borders from root html/body elements, not from internal elements */
        html, body {
          border: 0 !important;
          outline: 0 !important;
        }
        /* Remove border from body's first direct child element (the root card container) */
        /* Preserve explicit borders on built-in AMOLED template containers. */
        body > *:first-child:not(.processing-card):not(.fallback-card):not(.alert-card):not(.insight-chart) {
          border: none !important;
          border-width: 0 !important;
          border-top: none !important;
          border-bottom: none !important;
          border-left: none !important;
          border-right: none !important;
          outline: none !important;
        }
        /* Ensure consistent rendering across platforms */
        body {
          font-family: ${AmoledCssTokens.fontFamily};
          background-color: var(--sm-bg, ${AmoledCssTokens.bgHex});
          color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
          -webkit-font-smoothing: antialiased;
          -moz-osx-font-smoothing: grayscale;
          border: none !important;
          outline: none !important;
        }
        /* Normalize image rendering - preserve image borders if they exist */
        img {
          max-width: 100%;
          height: auto;
          display: block;
        }
        /* Remove bottom margin/padding from all elements to avoid blank space */
        body > *:last-child {
          margin-bottom: 0 !important;
          padding-bottom: 0 !important;
        }
        /* Remove bottom margin from all direct children to prevent blank space */
        body > * {
          margin-bottom: 0;
        }
        /* Ensure body itself has no bottom padding/margin */
        body {
          margin-bottom: 0 !important;
          padding-bottom: 0 !important;
        }
        /* Remove any table borders if present */
        table, td, th {
          border: none !important;
          border-collapse: collapse;
        }
        /* Remove any hr or line elements */
        hr {
          display: none !important;
          border: none !important;
          height: 0 !important;
        }
      </style>
    ''';

    // Normalize HTML structure
    final closeHeadRegex = RegExp(r'</head>', caseSensitive: false);
    final openHeadRegex = RegExp(r'<head\b[^>]*>', caseSensitive: false);
    final closeBodyRegex = RegExp(r'</body>', caseSensitive: false);

    if (closeHeadRegex.hasMatch(html) || openHeadRegex.hasMatch(html)) {
      final (normalizedLangHtml, effectiveLang) =
          _normalizeFullDocumentHtmlRoot(
        html,
        explicitLang,
        resolvedLang,
        interactive: interactive,
      );
      html = normalizedLangHtml;
      final String fullDocEscapedTitle =
          _escapeHtml(_resolveTitle(html, title, effectiveLang));
      html = _normalizeFullDocumentTitle(html, title, fullDocEscapedTitle);
      html = _normalizeFullDocumentViewport(html);
      if (closeHeadRegex.hasMatch(html)) {
        html = html.replaceFirstMapped(
          closeHeadRegex,
          (m) => '$pointerEventsStyle${m.group(0)}',
        );
      } else {
        html = html.replaceFirstMapped(
          openHeadRegex,
          (m) => '${m.group(0)}$pointerEventsStyle',
        );
      }
      if (closeBodyRegex.hasMatch(html)) {
        html = html.replaceFirstMapped(
          closeBodyRegex,
          (m) => '$extraScript${m.group(0)}',
        );
      } else {
        html = '$html$extraScript';
      }
    } else {
      // Wrap in full HTML structure with zoom-safe viewport and accessibility metadata
      html = '''
      <!DOCTYPE html>
      <html lang="$escapedLang"$interactiveAttr>
      <head>
        <meta charset="UTF-8">
        <title>$escapedTitle</title>
        <meta name="viewport" content="$_defaultViewportContent">
        <meta name="apple-mobile-web-app-capable" content="yes">
        <meta name="apple-mobile-web-app-status-bar-style" content="default">
        $pointerEventsStyle
      </head>
      <body>
        $html
        $extraScript
      </body>
      </html>
      ''';
    }

    return html;
  }

  void _reloadHtmlContent() {
    _allowVerticalScroll = false;
    final cachedHeight = _HtmlHeightCache.get(
      widget.html,
      textScaleFactor: _textScaleFactor,
      localeTag: _localeTag,
    );
    if (mounted) {
      setState(() {
        _height = cachedHeight ?? widget.config.initialHeight;
      });
    } else {
      _height = cachedHeight ?? widget.config.initialHeight;
    }
    _controller?.loadHtmlString(
      _wrapHtmlWithScript(widget.html),
      baseUrl: widget.config.baseUrl,
    );
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    final nextLocaleTag = _resolveLanguageTag(widget.lang);
    if (nextLocaleTag == _localeTag) return;
    _localeTag = nextLocaleTag;
    _reloadHtmlContent();
  }

  @override
  void initState() {
    super.initState();
    _localeTag = _resolveLanguageTag(widget.lang);
    UserStorage.localeNotifier.addListener(_onLocaleChanged);
    // Try to use cached height first for instant display
    final cachedHeight = _HtmlHeightCache.get(
      widget.html,
      textScaleFactor: _textScaleFactor,
      localeTag: _localeTag,
    );
    _height = cachedHeight ?? widget.config.initialHeight;

    if (!kIsWeb) {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0x00000000))
        ..setNavigationDelegate(
          NavigationDelegate(
            // The card is a local document written by the model: images and
            // other resources load, but it cannot take the view elsewhere.
            onNavigationRequest: (NavigationRequest request) =>
                HtmlWebViewCard.allowsNavigation(
              url: request.url,
              isMainFrame: request.isMainFrame,
              baseUrl: widget.config.baseUrl,
            )
                    ? NavigationDecision.navigate
                    : NavigationDecision.prevent,
            // apply overflow policy as soon as page loads
            onPageFinished: (String url) {
              _applyOverflowBehavior(_allowVerticalScroll);
            },
          ),
        )
        ..addJavaScriptChannel(
          'ClickChannel',
          onMessageReceived: (JavaScriptMessage message) {
            if (message.message == 'click') {
              widget.onContentTap?.call();
            }
          },
        )
        ..addJavaScriptChannel(
          'ActionChannel',
          onMessageReceived: (JavaScriptMessage message) {
            if (message.message == 'retry') {
              widget.onRetryTap?.call();
            }
          },
        )
        ..addJavaScriptChannel(
          'HeightChannel',
          onMessageReceived: (JavaScriptMessage message) {
            final height = double.tryParse(message.message);

            if (height == null || height <= 0) return;

            final newHeight = height + widget.config.heightPadding;

            // Limit height to reasonable range
            if (!mounted) {
              return;
            }

            final exceedsMaxHeight = HtmlWebViewCard.shouldAllowVerticalScroll(
              contentHeight: height,
              heightPadding: widget.config.heightPadding,
              maxHeight: widget.config.maxHeight,
            );
            final heightToSet =
                exceedsMaxHeight ? widget.config.maxHeight : newHeight;

            if (_allowVerticalScroll != exceedsMaxHeight) {
              _allowVerticalScroll = exceedsMaxHeight;
              _applyOverflowBehavior(exceedsMaxHeight);
            }

            final cachedHeight = _HtmlHeightCache.get(
              widget.html,
              textScaleFactor: _textScaleFactor,
              localeTag: _localeTag,
            );

            // Only update if changed significantly
            if (cachedHeight == null ||
                (heightToSet - cachedHeight).abs() > 2) {
              // Cache the height for future use
              _HtmlHeightCache.set(
                widget.html,
                heightToSet,
                textScaleFactor: _textScaleFactor,
                localeTag: _localeTag,
              );
              setState(() {
                _height = heightToSet;
              });
              if (!exceedsMaxHeight) {
                // disable scrolling right after height update (Future.microtask after setState)
                Future.microtask(() {
                  _disableWebViewScrolling();
                });
              }
            }
          },
        );

      // Set platform-specific user agent for consistent rendering
      if (Platform.isIOS) {
        _controller!.setUserAgent(
            'Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1');
      } else if (Platform.isAndroid) {
        _controller!.setUserAgent(
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36');
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextTextScaleFactor = MediaQuery.textScalerOf(context).scale(1.0);
    final scaleChanged = (nextTextScaleFactor - _textScaleFactor).abs() > 0.01;
    _textScaleFactor = nextTextScaleFactor;
    _localeTag = _resolveLanguageTag(widget.lang);

    if (!_hasLoadedInitialHtml) {
      _hasLoadedInitialHtml = true;
      final cachedHeight = _HtmlHeightCache.get(
        widget.html,
        textScaleFactor: _textScaleFactor,
        localeTag: _localeTag,
      );
      _height = cachedHeight ?? widget.config.initialHeight;
      _controller?.loadHtmlString(
        _wrapHtmlWithScript(widget.html),
        baseUrl: widget.config.baseUrl,
      );
    } else if (scaleChanged) {
      _reloadHtmlContent();
    }
  }

  @override
  void didUpdateWidget(covariant HtmlWebViewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextLocaleTag = _resolveLanguageTag(widget.lang);
    final htmlChanged = oldWidget.html != widget.html;
    final titleChanged = oldWidget.title != widget.title;
    final langChanged =
        oldWidget.lang != widget.lang || nextLocaleTag != _localeTag;
    final interactiveChanged =
        (oldWidget.onContentTap != null || oldWidget.onRetryTap != null) !=
            (widget.onContentTap != null || widget.onRetryTap != null);
    if (htmlChanged || titleChanged || langChanged || interactiveChanged) {
      _localeTag = nextLocaleTag;
      _reloadHtmlContent();
    }
  }

  @override
  void dispose() {
    UserStorage.localeNotifier.removeListener(_onLocaleChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Web fallback
    if (kIsWeb) {
      return HtmlWebViewCard.buildWebFallback(widget.config);
    }

    if (_controller == null) {
      return const SizedBox.shrink();
    }

    // Create WebView widget
    // Use RepaintBoundary to prevent unnecessary repaints that might cause visual artifacts
    Widget webView = RepaintBoundary(
      child: SizedBox(
        height: _height,
        child: WebViewWidget(controller: _controller!),
      ),
    );

    // Always wrap in Container with border radius to ensure proper clipping
    // The border should be applied to the outer container, not clipped
    // Background color is optional - if null, HTML background will show through
    return Container(
      decoration: BoxDecoration(
        color: widget.config.backgroundColor,
        borderRadius: BorderRadius.circular(widget.config.borderRadius),
        border: widget.config.borderColor != null
            ? Border.all(
                color: widget.config.borderColor!,
                width: 1.0,
              )
            : null,
        boxShadow: widget.config.showContainerDecoration &&
                widget.config.backgroundColor == Colors.white
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.config.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: webView,
      ),
    );
  }
}
