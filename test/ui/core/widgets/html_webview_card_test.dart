import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

class _FakeWebViewPlatform extends WebViewPlatform {
  _FakePlatformWebViewController? lastController;

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final controller = _FakePlatformWebViewController(params);
    lastController = controller;
    return controller;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) {
    return _FakePlatformNavigationDelegate(params);
  }

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) {
    return _FakePlatformWebViewWidget(params);
  }
}

class _FakePlatformWebViewController extends PlatformWebViewController {
  _FakePlatformWebViewController(super.params) : super.implementation();

  final Map<String, void Function(JavaScriptMessage)> channels = {};
  String? lastLoadedHtml;
  Color? backgroundColor;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> setBackgroundColor(Color color) async {
    backgroundColor = color;
  }

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}

  @override
  Future<void> addJavaScriptChannel(
    JavaScriptChannelParams javaScriptChannelParams,
  ) async {
    channels[javaScriptChannelParams.name] =
        javaScriptChannelParams.onMessageReceived;
  }

  @override
  Future<void> setUserAgent(String? userAgent) async {}

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    lastLoadedHtml = html;
  }

  @override
  Future<void> runJavaScript(String javaScript) async {}
}

class _FakePlatformNavigationDelegate extends PlatformNavigationDelegate {
  _FakePlatformNavigationDelegate(super.params) : super.implementation();

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async {}

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async {}
}

class _FakePlatformWebViewWidget extends PlatformWebViewWidget {
  _FakePlatformWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Locale originalLocale;

  setUp(() {
    originalLocale = UserStorage.localeNotifier.value;
    UserStorage.localeNotifier.value = const Locale('en');
    HtmlWebViewCard.debugClearHeightCache();
  });

  tearDown(() {
    UserStorage.localeNotifier.value = originalLocale;
    HtmlWebViewCard.debugClearHeightCache();
  });

  group('HtmlWebViewCard.buildTimelineHtmlDocument - fragment wrapping', () {
    test(
        'wraps fragment with doctype, lang, heading title, and zoom-safe viewport',
        () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><h1>Lunch</h1></div>',
      );

      expect(doc, contains('<!DOCTYPE html>'));
      expect(doc, contains('<html lang="en">'));
      expect(doc, contains('<title>Lunch</title>'));
      expect(doc, contains('color-scheme: dark;'));
      expect(doc, contains('--sm-bg: #000000;'));
      expect(doc, contains('--sm-text-primary: #F3EEE6;'));
      expect(doc, contains('--sm-accent: #E99A3D;'));
      expect(doc, contains('background-color: var(--sm-bg, #000000);'));
      expect(doc, contains('color: var(--sm-text-primary, #F3EEE6);'));
      expect(doc, contains("'Inter'"));
      expect(
        doc,
        contains(
          '<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">',
        ),
      );
      expect(doc.toLowerCase(), isNot(contains('user-scalable=no')));
      expect(doc.toLowerCase(), isNot(contains('maximum-scale=1.0')));
    });

    test('uses Portuguese locale from UserStorage.localeNotifier when active',
        () {
      UserStorage.localeNotifier.value = const Locale('pt');

      final withHeading = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><h1>Almoço</h1></div>',
      );
      expect(withHeading, contains('<html lang="pt">'));
      expect(withHeading, contains('<title>Almoço</title>'));

      final withoutHeading = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Resumo do dia</p></div>',
      );
      expect(withoutHeading, contains('<html lang="pt">'));
      expect(
        withoutHeading,
        contains('<title>Cartão da linha do tempo</title>'),
      );
      expect(withoutHeading.toLowerCase(),
          isNot(contains('<title>untitled</title>')));
    });

    test(
        'uses English localized fallback title when no title or heading exists',
        () {
      UserStorage.localeNotifier.value = const Locale('en');

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Quick note without heading</p></div>',
      );

      expect(doc, contains('<html lang="en">'));
      expect(doc, contains('<title>Timeline card</title>'));
      expect(doc.toLowerCase(), isNot(contains('<title>untitled</title>')));
    });

    test(
        'resolves title precedence: explicit title > heading > localized fallback',
        () {
      final explicitWins = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><h1>Heading Title</h1></div>',
        title: '  Explicit Card Title  ',
      );
      expect(explicitWins, contains('<title>Explicit Card Title</title>'));

      final blankExplicitFallsBackToHeading =
          HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><h2>  <span>Coffee</span> &amp; Notes </h2></div>',
        title: '   ',
      );
      expect(
        blankExplicitFallsBackToHeading,
        contains('<title>Coffee &amp; Notes</title>'),
      );

      final skipsEmptyHeading = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><h1><span>&nbsp;</span></h1><h3>Second Heading</h3></div>',
      );
      expect(skipsEmptyHeading, contains('<title>Second Heading</title>'));
    });

    test('normalizes explicit lang tag underscores to BCP 47 hyphens', () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Olá</p></div>',
        lang: 'pt_BR',
      );

      expect(doc, contains('<html lang="pt-BR">'));
      expect(doc, contains('<title>Cartão da linha do tempo</title>'));
    });

    test('escapes HTML special characters in title and lang', () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Body</p></div>',
        lang: 'en" onclick=\'alert(1)\'&<>',
        title: 'Lunch & <Dinner> "Special" \'Menu\'',
      );

      expect(
        doc,
        contains(
          '<html lang="en&quot; onclick=&#39;alert(1)&#39;&amp;&lt;&gt;">',
        ),
      );
      expect(
        doc,
        contains(
          '<title>Lunch &amp; &lt;Dinner&gt; &quot;Special&quot; &#39;Menu&#39;</title>',
        ),
      );
    });

    test(
        'preserves backward-compatible snapshot invocation with single argument',
        () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="sm-card"><p>Snapshot preview</p></div>',
      );

      expect(doc, contains('<!DOCTYPE html>'));
      expect(doc, contains('<html lang="en">'));
      expect(doc, contains('<title>Timeline card</title>'));
      expect(doc, contains('pointer-events: none !important;'));
      expect(doc, contains('Snapshot preview'));
    });
  });

  group(
      'HtmlWebViewCard.buildTimelineHtmlDocument - full document normalization',
      () {
    test(
        'normalizes full document with missing lang, missing title, and blocked zoom',
        () {
      const fullDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
</head>
<body>
  <div class="card"><h1>Daily Digest</h1></div>
</body>
</html>
''';

      final normalized = HtmlWebViewCard.buildTimelineHtmlDocument(fullDoc);

      expect(normalized, contains('<html lang="en">'));
      expect(normalized, contains('<title>Daily Digest</title>'));
      expect(
        normalized,
        contains(
            '<meta name="viewport" content="width=device-width, initial-scale=1.0">'),
      );
      expect(normalized.toLowerCase(), isNot(contains('user-scalable')));
      expect(normalized.toLowerCase(), isNot(contains('maximum-scale')));
    });

    test(
        'handles reversed viewport attributes, empty title, and underscored lang',
        () {
      const fullDoc = '''
<!DOCTYPE html>
<html lang="pt_BR">
<head>
  <title>   </title>
  <meta content='user-scalable=0, maximum-scale=1, width=device-width' name='viewport'>
</head>
<body>
  <div class="card"><p>Conteúdo</p></div>
</body>
</html>
''';

      final normalized = HtmlWebViewCard.buildTimelineHtmlDocument(fullDoc);

      expect(normalized, contains('<html lang="pt-BR">'));
      expect(
        normalized,
        contains('<title>Cartão da linha do tempo</title>'),
      );
      expect(normalized, contains('content="width=device-width"'));
      expect(normalized.toLowerCase(), isNot(contains('user-scalable')));
      expect(normalized.toLowerCase(), isNot(contains('maximum-scale')));
    });

    test(
        'inserts default viewport when missing and preserves existing non-empty title',
        () {
      const fullDoc = '''
<!DOCTYPE html>
<HTML>
<HEAD>
  <title>Existing Title</title>
</HEAD>
<BODY>
  <div class="card"><p>Body</p></div>
</BODY>
</HTML>
''';

      final preserved = HtmlWebViewCard.buildTimelineHtmlDocument(fullDoc);
      expect(preserved, contains('<html lang="en">'));
      expect(preserved, contains('<title>Existing Title</title>'));
      expect(
        preserved,
        contains(
          '<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">',
        ),
      );

      final overridden = HtmlWebViewCard.buildTimelineHtmlDocument(
        fullDoc,
        lang: 'pt',
        title: 'Novo <Título>',
      );
      expect(overridden, contains('<html lang="pt">'));
      expect(overridden, contains('<title>Novo &lt;Título&gt;</title>'));
    });

    test(
        'replaces viewport content with default when only scaling blocks were present',
        () {
      const fullDoc = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="user-scalable=no, maximum-scale=1.0">
</head>
<body><div class="card"><p>Hi</p></div></body>
</html>
''';

      final normalized = HtmlWebViewCard.buildTimelineHtmlDocument(fullDoc);
      expect(
        normalized,
        contains(
          '<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">',
        ),
      );
    });
  });

  group('HtmlWebViewCard height cache keying', () {
    test('separates cached heights by textScaleFactor and localeTag', () {
      const html = '<div class="card"><h1>Lunch</h1></div>';

      HtmlWebViewCard.debugSetCachedHeight(
        html,
        180.0,
        textScaleFactor: 1.0,
        localeTag: 'en',
      );
      HtmlWebViewCard.debugSetCachedHeight(
        html,
        340.0,
        textScaleFactor: 2.0,
        localeTag: 'en',
      );
      HtmlWebViewCard.debugSetCachedHeight(
        html,
        195.0,
        textScaleFactor: 1.0,
        localeTag: 'pt',
      );

      expect(
        HtmlWebViewCard.debugGetCachedHeight(
          html,
          textScaleFactor: 1.0,
          localeTag: 'en',
        ),
        180.0,
      );
      expect(
        HtmlWebViewCard.debugGetCachedHeight(
          html,
          textScaleFactor: 2.0,
          localeTag: 'en',
        ),
        340.0,
      );
      expect(
        HtmlWebViewCard.debugGetCachedHeight(
          html,
          textScaleFactor: 1.0,
          localeTag: 'pt',
        ),
        195.0,
      );
      expect(
        HtmlWebViewCard.debugGetCachedHeight(
          html,
          textScaleFactor: 2.0,
          localeTag: 'pt',
        ),
        isNull,
      );
    });
  });

  group('HtmlWebViewCard.buildTimelineHtmlDocument - templates & interactive',
      () {
    test('sets html lang attribute from UserStorage.localeNotifier in pt',
        () async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        getProcessingCardHtml('Nota teste'),
      );

      expect(doc, contains('<html lang="pt">'));
      expect(doc, contains('<title>Cartão da linha do tempo</title>'));
      expect(doc, isNot(contains('user-scalable=no')));
      expect(doc, isNot(contains('maximum-scale=1.0')));
      expect(doc, contains('Processando...'));
    });

    test('sets data-interactive="true" when interactive is true', () async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        getProcessingCardHtml('Note'),
        interactive: true,
      );

      expect(doc, contains('<html lang="en" data-interactive="true">'));
    });

    test('supports languageTag alias for backward compatibility', () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Olá</p></div>',
        languageTag: 'pt-BR',
      );

      expect(doc, contains('<html lang="pt-BR">'));
      expect(doc, contains('<title>Cartão da linha do tempo</title>'));
    });

    test('injects lang and data-interactive on full HTML documents', () {
      UserStorage.localeNotifier.value = const Locale('pt');

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<!DOCTYPE html><html><head><title>T</title></head><body><p>Hi</p></body></html>',
        interactive: true,
      );

      expect(doc, contains('<html lang="pt" data-interactive="true">'));
    });

    test('preserves existing lang attribute on full HTML documents', () {
      UserStorage.localeNotifier.value = const Locale('pt');

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<!DOCTYPE html><html lang="en"><head><title>T</title></head><body><p>Hi</p></body></html>',
      );

      expect(doc, contains('<html lang="en">'));
      expect(doc, isNot(contains('lang="pt"')));
    });

    test(
        'injects AMOLED CSS tokens from AppColors with ivory text and transparent body',
        () {
      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        getChartHtmlFallback({
          'template_id': 'trend',
          'title': 'Weekly Trend',
          'insight': 'Steady focus',
          'data': <String, dynamic>{},
        }),
      );

      expect(doc, contains('color-scheme: dark;'));
      expect(doc, contains('--sm-bg: #000000;'));
      expect(doc, contains('--sm-surface: #161412;'));
      expect(doc, contains('--sm-surface-elevated: #241D15;'));
      expect(doc, contains('--sm-divider: #33312E;'));
      expect(doc, contains('--sm-control-border: #6B6762;'));
      expect(doc, contains('--sm-text-primary: #F3EEE6;'));
      expect(doc, contains('--sm-text-secondary: #AAA6A0;'));
      expect(doc, contains('--sm-primary: #E99A3D;'));
      expect(doc, contains('background: transparent;'));
      expect(doc, contains('color: var(--sm-text-primary, #F3EEE6);'));
    });
  });

  group('HtmlWebViewCard widget - ActionChannel and web fallback', () {
    testWidgets(
      'registers ActionChannel, enables pointer events for onRetryTap, and forwards retry clicks',
      (tester) async {
        final previousPlatform = WebViewPlatform.instance;
        final fakePlatform = _FakeWebViewPlatform();
        WebViewPlatform.instance = fakePlatform;
        addTearDown(() {
          if (previousPlatform != null) {
            WebViewPlatform.instance = previousPlatform;
          }
        });

        SharedPreferences.setMockInitialValues({'language': 'pt'});
        await UserStorage.initL10n();

        var retryCount = 0;
        var contentTapCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              backgroundColor: AppColors.background,
              body: HtmlWebViewCard(
                html: getFallbackCardHtml('Foto do quadro branco'),
                onRetryTap: () => retryCount++,
              ),
            ),
          ),
        );
        await tester.pump();

        final controller = fakePlatform.lastController;
        expect(controller, isNotNull);
        expect(controller!.channels.containsKey('ActionChannel'), isTrue);
        expect(controller.lastLoadedHtml, contains('pointer-events: auto;'));
        expect(controller.lastLoadedHtml, contains('data-interactive="true"'));
        expect(
            controller.lastLoadedHtml, contains('ActionChannel.postMessage'));

        controller.channels['ActionChannel']!(
          const JavaScriptMessage(message: 'retry'),
        );
        expect(retryCount, 1);
        expect(contentTapCount, 0);

        controller.channels['ActionChannel']!(
          const JavaScriptMessage(message: 'unknown'),
        );
        expect(retryCount, 1);
      },
    );

    testWidgets(
      'web fallback uses AppColors AMOLED tokens with >= 4.5:1 contrast',
      (tester) async {
        SharedPreferences.setMockInitialValues({'language': 'pt'});
        await UserStorage.initL10n();

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              backgroundColor: AppColors.background,
              body: HtmlWebViewCard.buildWebFallback(
                const HtmlWebViewConfig.timeline(),
              ),
            ),
          ),
        );
        await tester.pump();

        final textFinder =
            find.text(UserStorage.l10n.webHtmlPreviewUnavailable);
        expect(textFinder, findsOneWidget);

        final textWidget = tester.widget<Text>(textFinder);
        expect(textWidget.style?.color, AppColors.textPrimary);

        final container = tester.widget<Container>(
          find.ancestor(of: textFinder, matching: find.byType(Container)).first,
        );
        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.color, AppColors.surface);
        expect((decoration.border! as Border).top.color, AppColors.divider);
        expect(
          _contrastRatio(textWidget.style!.color!, decoration.color!),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });

  group('HtmlWebViewCard vertical overflow scrolling', () {
    test(
        'keeps overflow: hidden by default and unlocks overflow-y: auto when requested',
        () {
      final defaultDoc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Normal card</p></div>',
      );
      expect(defaultDoc, contains('overflow: hidden;'));
      expect(defaultDoc, isNot(contains('overflow-y: auto;')));

      final scrollableDoc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<div class="card"><p>Expanded card</p></div>',
        allowVerticalScroll: true,
      );
      expect(scrollableDoc, contains('overflow-x: hidden;'));
      expect(scrollableDoc, contains('overflow-y: auto;'));
    });

    test(
        'shouldAllowVerticalScroll unlocks only when content exceeds maxHeight',
        () {
      expect(
        HtmlWebViewCard.shouldAllowVerticalScroll(
          contentHeight: 900,
          heightPadding: 0,
          maxHeight: 1000,
        ),
        isFalse,
      );
      expect(
        HtmlWebViewCard.shouldAllowVerticalScroll(
          contentHeight: 1000,
          heightPadding: 0,
          maxHeight: 1000,
        ),
        isFalse,
      );
      expect(
        HtmlWebViewCard.shouldAllowVerticalScroll(
          contentHeight: 1001,
          heightPadding: 0,
          maxHeight: 1000,
        ),
        isTrue,
      );
      expect(
        HtmlWebViewCard.shouldAllowVerticalScroll(
          contentHeight: 990,
          heightPadding: 20,
          maxHeight: 1000,
        ),
        isTrue,
      );
    });

    test('buildOverflowScrollScript toggles overflowY between auto and hidden',
        () {
      final enableScript = HtmlWebViewCard.buildOverflowScrollScript(true);
      expect(enableScript, contains("overflowY = 'auto'"));
      expect(enableScript, contains("overflowX = 'hidden'"));

      final disableScript = HtmlWebViewCard.buildOverflowScrollScript(false);
      expect(disableScript, contains("overflow = 'hidden'"));
      expect(disableScript, contains("overflowY = 'hidden'"));
      expect(disableScript, isNot(contains("overflowY = 'auto'")));
    });
  });

  test('a card shows only its own document, but still loads resources', () {
    const base = 'http://127.0.0.1:8080/api/v1';
    bool allows(String url, {bool isMainFrame = true}) =>
        HtmlWebViewCard.allowsNavigation(
          url: url,
          isMainFrame: isMainFrame,
          baseUrl: base,
        );

    expect(allows('about:blank'), isTrue);
    expect(allows('$base/#top'), isTrue);
    expect(allows('https://example.com/?d=segredo'), isFalse);
    expect(allows('$base.example.com'), isFalse);
    expect(allows('https://example.com/map', isMainFrame: false), isTrue);
  });
}
