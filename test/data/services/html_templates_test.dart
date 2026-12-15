import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _cjkPattern = RegExp(r'[\u4E00-\u9FFF]');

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

      test('getProcessingCardHtml meets AMOLED, contrast, motion, ARIA, and l10n rules',
          () {
        final html = getProcessingCardHtml(
          'Nota ![Grafico de vendas](fs://img/1.png) ![](fs://img/2.png)',
        );

        // Localized Portuguese status with zero Chinese characters
        expect(html, contains('Processando...'));
        expect(_cjkPattern.hasMatch(html), isFalse);

        // AMOLED CSS variable styling with zero white panels, shadows, gradients, or blue/purple
        expect(html, contains('background: var(--sm-surface, #161412);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('border: 1px solid var(--sm-divider, #33312E);'));
        expect(html, contains('var(--sm-primary, #E99A3D)'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, isNot(contains('#FFFFFF')));
        expect(html, isNot(contains('box-shadow')));
        expect(html, isNot(contains('linear-gradient')));
        expect(html, isNot(contains('linearGradient')));
        expect(html, isNot(contains('#8B5CF6')));
        expect(html, isNot(contains('#3B82F6')));
        expect(html, isNot(contains('#9CA3AF')));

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
          contains('<div class="processing-title" role="status">Processando...</div>'),
        );
        expect(html, contains('aria-hidden="true" focusable="false"'));
        expect(html, contains('<div class="pulse-ring" aria-hidden="true"></div>'));
        expect(
          html,
          contains('<div class="shimmer-line" aria-hidden="true"></div>'),
        );

        // Preserved alt text and localized fallback alt instead of "Preview"
        expect(html, contains('<img src="fs://img/1.png" alt="Grafico de vendas">'));
        expect(html, contains('<img src="fs://img/2.png" alt="Imagem anexada">'));
        expect(html, isNot(contains('alt="Preview"')));

        // Localized pause/resume control attributes and WCAG 1.4.11 / 2.4.7 styles
        expect(html, contains('aria-pressed="false"'));
        expect(html, contains('data-pause-label="Pausar animação"'));
        expect(html, contains('data-resume-label="Retomar animação"'));
        expect(html, contains('border: 1px solid var(--sm-text-tertiary, #8E8A84);'));
        expect(html, isNot(contains('border: 1px solid #D1D5DB;')));
        expect(html, contains('color: var(--sm-text-secondary, #AAA6A0);'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, contains('.motion-toggle:focus-visible'));
        expect(html, contains('outline: 2px solid var(--sm-primary, #E99A3D);'));
        expect(html, contains('outline-offset: 2px;'));
      });

      test('escapes alt, src, and audio src to prevent HTML/attribute injection',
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
          contains('<audio controls src="fs://aud/1.m4a?x=&quot;y&quot;"></audio>'),
        );
      });

      test('getChartHtmlFallback renders AMOLED ivory headings and warm gray summary',
          () {
        final html = getChartHtmlFallback({
          'template_id': 'trend_chart_v1',
          'title': 'Energia <semanal>',
          'insight': 'Tendência estável & positiva',
          'data': {'points': [1, 2, 3]},
        });

        expect(html, contains('<h3>Energia &lt;semanal&gt;</h3>'));
        expect(
          html,
          contains('<p class="insight-text">Tendência estável &amp; positiva</p>'),
        );
        expect(html, contains('background: transparent;'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('color: var(--sm-text-secondary, #AAA6A0);'));
        expect(html, isNot(contains('#FFFFFF')));
        expect(html, isNot(contains('box-shadow')));
      });

      test('getDiscoveryHtmlFallback uses AMOLED amber tokens, hides decorative SVG, and avoids line clamping',
          () {
        final html = getDiscoveryHtmlFallback({
          'title': 'Insight <novo>',
          'alert_text': 'Texto de alerta & detalhe',
        });

        expect(html, contains('aria-hidden="true" focusable="false"'));
        expect(
          html,
          contains('<div class="status-dot theme-amber-dot" aria-hidden="true"></div>'),
        );
        expect(html, contains('Insight &lt;novo&gt;'));
        expect(html, contains('Texto de alerta &amp; detalhe'));
        expect(html, contains('background: var(--sm-surface, #161412);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('color: var(--sm-text-secondary, #AAA6A0);'));
        expect(html, contains('color: var(--sm-primary, #E99A3D);'));
        expect(html, isNot(contains('#FFFFFF')));
        expect(html, isNot(contains('#DBEAFE')));
        expect(html, isNot(contains('#2563EB')));
        expect(html, isNot(contains('#60A5FA')));
        expect(html, isNot(contains('box-shadow')));
        expect(html, contains('overflow-wrap: break-word;'));
        expect(html, isNot(contains('-webkit-line-clamp')));
        expect(html, isNot(contains('display: -webkit-box')));
        expect(html, isNot(contains('-webkit-box-orient')));
        expect(html, isNot(contains('overflow: hidden')));
      });

      test('getFallbackCardHtml renders AMOLED alert, explanation, 48px retry button, and hides warning SVG',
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

        // AMOLED styling with zero light-mode artifacts
        expect(html, contains('background: var(--sm-surface, #161412);'));
        expect(html, contains('border: 1px solid var(--sm-divider, #33312E);'));
        expect(html, contains('color: var(--sm-text-primary, #F3EEE6);'));
        expect(html, contains('color: var(--sm-text-secondary, #AAA6A0);'));
        expect(html, contains('color: var(--sm-primary, #E99A3D);'));
        expect(html, contains('background: var(--sm-bg, #000000);'));
        expect(html, isNot(contains('#FFFFFF')));
        expect(html, isNot(contains('box-shadow')));
        expect(html, isNot(contains('linear-gradient')));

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
