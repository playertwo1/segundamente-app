import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _cjkPattern = RegExp(r'[\u4E00-\u9FFF]');

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('html_templates accessibility, AMOLED tokens, and localization', () {
    test('works safely with optional overrides before l10n initialization', () {
      final processing = getProcessingCardHtml(
        'Note ![Sales chart](fs://img/1.png)',
        processingLabel: 'Custom <Status>',
        imageFallbackAlt: 'Fallback',
        interactive: true,
        pauseAnimationLabel: 'Stop',
        resumeAnimationLabel: 'Start',
      );
      expect(processing, contains('Custom &lt;Status&gt;'));
      expect(processing, contains('data-interactive="true"'));
      expect(processing, contains('aria-pressed="false"'));
      expect(processing, contains('data-pause-label="Stop"'));
      expect(processing, contains('data-resume-label="Start"'));
      expect(processing, contains('alt="Sales chart"'));

      final fallback = getFallbackCardHtml(
        '![](fs://img/2.png)',
        failedLabel: 'Custom "Failed"',
        failureMessage: 'Could not <save> entry.',
        retryLabel: 'Try & again',
        imageFallbackAlt: 'Fallback <Img>',
      );
      expect(fallback, contains('Custom &quot;Failed&quot;'));
      expect(fallback, contains('Could not &lt;save&gt; entry.'));
      expect(fallback, contains('Try &amp; again'));
      expect(fallback, contains('alt="Fallback &lt;Img&gt;"'));
    });

    group('Portuguese locale (pt)', () {
      setUp(() async {
        SharedPreferences.setMockInitialValues({'language': 'pt'});
        await UserStorage.initL10n();
      });

      test(
          'getProcessingCardHtml meets AMOLED, contrast, motion, ARIA, and l10n rules',
          () {
        final html = getProcessingCardHtml(
          'Nota ![Grafico de vendas](fs://img/1.png) ![](fs://img/2.png)',
        );

        // Localized Portuguese status with zero Chinese characters
        expect(html, contains('Processando...'));
        expect(_cjkPattern.hasMatch(html), isFalse);

        // AMOLED palette and dark color-scheme tokens (zero light/blue/purple/shadow/gradient)
        expect(html, contains('color-scheme: dark;'));
        expect(html, contains('--sm-bg: #000000;'));
        expect(html, contains('--sm-text-primary: #F3EEE6;'));
        expect(html, contains('--sm-divider: #33312E;'));
        expect(html, contains('--sm-control-border: #6B6762;'));
        expect(html, contains('--sm-accent: #E99A3D;'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
        expect(html.toUpperCase(), isNot(contains('#F9FAFB')));
        expect(html.toUpperCase(), isNot(contains('#F3F4F6')));
        expect(html.toUpperCase(), isNot(contains('#8B5CF6')));
        expect(html.toUpperCase(), isNot(contains('#3B82F6')));
        expect(html.toLowerCase(), isNot(contains('box-shadow')));
        expect(html.toLowerCase(), isNot(contains('linear-gradient')));
        expect(html.toLowerCase(), isNot(contains('<lineargradient')));

        // 48dp minimum touch target and >= 3:1 control border contrast for interactive motion toggle
        expect(html, contains('min-height: 48px;'));
        expect(html, contains('min-width: 48px;'));
        final motionToggleMatch = RegExp(
          r'\.motion-toggle\s*\{([^}]*)\}',
          dotAll: true,
        ).firstMatch(html);
        expect(motionToggleMatch, isNotNull);
        final motionToggleCss = motionToggleMatch!.group(1)!;
        expect(
          motionToggleCss,
          contains('border: 1px solid var(--sm-control-border, #6B6762);'),
        );
        expect(motionToggleCss, isNot(contains('--sm-divider')));
        expect(
          _contrastRatio(AppColors.controlBorder, AppColors.background),
          greaterThanOrEqualTo(3.0),
        );
        expect(
          _contrastRatio(AppColors.controlBorder, AppColors.surface),
          greaterThanOrEqualTo(3.0),
        );

        // Finite animations bounded to <= 5s and guarded by prefers-reduced-motion
        expect(html, isNot(contains('infinite')));
        expect(html, contains('animation: spin-slow 5s linear 1;'));
        expect(
          html,
          contains(
            'animation: pulse-ring 2s cubic-bezier(0.215, 0.61, 0.355, 1) 2;',
          ),
        );
        expect(html, contains('animation: shimmer 1.5s 3 forwards;'));
        expect(html, contains('@media (prefers-reduced-motion: reduce)'));
        expect(html, contains('animation: none !important;'));

        // Live region and decorative element hiding
        expect(
          html,
          contains(
              '<div class="processing-title" role="status">Processando...</div>'),
        );
        expect(html, contains('aria-hidden="true" focusable="false"'));
        expect(html,
            contains('<div class="pulse-ring" aria-hidden="true"></div>'));
        expect(
          html,
          contains('<div class="shimmer-line" aria-hidden="true"></div>'),
        );

        // Preserved alt text and localized fallback alt instead of "Preview"
        expect(html,
            contains('<img src="fs://img/1.png" alt="Grafico de vendas">'));
        expect(
            html, contains('<img src="fs://img/2.png" alt="Imagem anexada">'));
        expect(html, isNot(contains('alt="Preview"')));

        // Localized pause/resume control attributes
        expect(html, contains('aria-pressed="false"'));
        expect(html, contains('data-pause-label="Pausar animação"'));
        expect(html, contains('data-resume-label="Retomar animação"'));
      });

      test(
          'escapes alt, src, and audio src to prevent HTML/attribute injection',
          () {
        final html = getProcessingCardHtml(
          '![A "quote" & <tag>](fs://img/1.png?a=1&b="2") [Audio](fs://aud/1.m4a?x="y")',
        );

        expect(
          html,
          contains(
            '<img src="fs://img/1.png?a=1&amp;b=&quot;2&quot;" alt="A &quot;quote&quot; &amp; &lt;tag&gt;">',
          ),
        );
        expect(
          html,
          contains(
              '<audio controls src="fs://aud/1.m4a?x=&quot;y&quot;"></audio>'),
        );
      });

      test(
          'getDiscoveryHtmlFallback uses AMOLED amber tokens and hides decorative icons',
          () {
        final html = getDiscoveryHtmlFallback({
          'title': 'Insight <novo>',
          'alert_text': 'Texto de alerta & detalhe',
        });

        expect(html, contains('aria-hidden="true" focusable="false"'));
        expect(
          html,
          contains(
              '<div class="status-dot theme-amber-dot" aria-hidden="true"></div>'),
        );
        expect(html, contains('Insight &lt;novo&gt;'));
        expect(html, contains('Texto de alerta &amp; detalhe'));
        expect(html, contains('color-scheme: dark;'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('var(--sm-accent, #E99A3D)'));
        expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
        expect(html.toUpperCase(), isNot(contains('#DBEAFE')));
        expect(html.toUpperCase(), isNot(contains('#2563EB')));
        expect(html.toUpperCase(), isNot(contains('#60A5FA')));
        expect(html.toLowerCase(), isNot(contains('box-shadow')));
        expect(html.toLowerCase(), isNot(contains('linear-gradient')));
      });

      test(
          'getChartHtmlFallback renders AMOLED styles and escapes chart attributes',
          () {
        final html = getChartHtmlFallback({
          'template_id': 'trend_<v1>',
          'title': 'Tendência & <Resumo>',
          'insight': 'Crescimento "constante"',
          'data': {'label': '<script>alert(1)</script>'},
        });

        expect(html, contains('color-scheme: dark;'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('Tendência &amp; &lt;Resumo&gt;'));
        expect(html, contains('Crescimento &quot;constante&quot;'));
        expect(html, contains('data-template="trend_&lt;v1&gt;"'));
        expect(html, isNot(contains('<script>')));
        expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
        expect(html.toLowerCase(), isNot(contains('box-shadow')));
        expect(html.toLowerCase(), isNot(contains('linear-gradient')));
      });

      test(
          'getFallbackCardHtml renders localized alert with AMOLED warning tokens',
          () {
        final html = getFallbackCardHtml(
          'Falha com ![Recibo](fs://img/r.png) e ![](fs://img/empty.png)',
        );

        expect(
          html,
          contains(
            '<div class="fallback-title" role="alert">Falha no processamento</div>',
          ),
        );
        expect(
          html,
          contains(
            '<p class="fallback-message">Não foi possível analisar seu registro.</p>',
          ),
        );
        expect(
          html,
          contains(
            '<button type="button" class="retry-button" data-action="retry">Tentar novamente</button>',
          ),
        );
        expect(html, contains('min-height: 48px;'));
        expect(html, contains('min-width: 48px;'));
        expect(html, contains("ActionChannel.postMessage('retry')"));
        expect(_cjkPattern.hasMatch(html), isFalse);
        expect(html, contains('aria-hidden="true" focusable="false"'));
        expect(html, contains('color-scheme: dark;'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(
            html, contains('background: var(--sm-warning-surface, #231A0C);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
        expect(html.toUpperCase(), isNot(contains('#FFFBEB')));
        expect(html.toUpperCase(), isNot(contains('#FEF3C7')));
        expect(html.toLowerCase(), isNot(contains('box-shadow')));
        expect(html.toLowerCase(), isNot(contains('linear-gradient')));
        expect(html, contains('<img src="fs://img/r.png" alt="Recibo">'));
        expect(
          html,
          contains('<img src="fs://img/empty.png" alt="Imagem anexada">'),
        );
        expect(html, isNot(contains('alt="Preview"')));
      });
    });

    group('English locale (en)', () {
      setUp(() async {
        SharedPreferences.setMockInitialValues({'language': 'en'});
        await UserStorage.initL10n();
      });

      test('renders English labels when locale is en', () {
        final processing = getProcessingCardHtml('![](fs://img/1.png)');
        expect(processing, contains('Processing...'));
        expect(processing, contains('alt="Attached image"'));
        expect(processing, contains('data-pause-label="Pause animation"'));
        expect(processing, contains('data-resume-label="Resume animation"'));

        final fallback = getFallbackCardHtml('![](fs://img/1.png)');
        expect(fallback, contains('Processing failed'));
        expect(fallback, contains('Unable to parse your record.'));
        expect(
          fallback,
          contains(
            '<button type="button" class="retry-button" data-action="retry">Retry</button>',
          ),
        );
        expect(fallback, contains('alt="Attached image"'));
      });
    });
  });
}
