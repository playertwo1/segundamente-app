import 'dart:convert';
import 'package:memex/l10n/app_localizations_ext.dart';
import 'package:memex/ui/core/themes/amoled_css_tokens.dart';
import 'package:memex/utils/user_storage.dart';

// HTML转义工具函数
String _escapeHtml(String text) {
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

AppLocalizationsExt? _tryL10n() {
  try {
    return UserStorage.l10n;
  } catch (_) {
    return null;
  }
}

/// Generate processing card HTML
///
/// mirrors backend `get_processing_card_html` in `app/services/html_templates.py`
// Helper to process content (extract media, truncate text)
String _processForDisplay(String rawContent, {String? imageFallbackAlt}) {
  String mediaHtml = '';
  String textContent = rawContent;
  final fallbackAlt = imageFallbackAlt ??
      _tryL10n()?.attachedImageFallbackAlt ??
      'Attached image';

  // Extract images
  final imgPattern = RegExp(r'!\[(.*?)\]\((.*?)\)');
  textContent = textContent.replaceAllMapped(imgPattern, (match) {
    final rawAlt = (match.group(1) ?? '').trim();
    final path = _escapeHtml(match.group(2) ?? '');
    final alt = _escapeHtml(rawAlt.isNotEmpty ? rawAlt : fallbackAlt);
    mediaHtml +=
        '<div class="media-preview"><img src="$path" alt="$alt"></div>';
    return ''; // Remove from text content
  });

  // Extract audio
  final audioPattern = RegExp(r'\[(.*?(?:audio|Audio).*?)\]\((.*?)\)');
  textContent = textContent.replaceAllMapped(audioPattern, (match) {
    final path = _escapeHtml(match.group(2) ?? '');
    mediaHtml +=
        '<div class="media-preview"><audio controls src="$path"></audio></div>';
    return ''; // Remove from text content
  });

  // Process remaining text
  textContent = textContent.trim();
  if (textContent.length > 200) {
    textContent = '${textContent.substring(0, 200)}...';
  }
  final textHtml = _escapeHtml(textContent);

  return mediaHtml.isNotEmpty
      ? '$textHtml<div class="media-container">$mediaHtml</div>'
      : textHtml;
}

/// Generate processing card HTML
///
/// mirrors backend `get_processing_card_html` in `app/services/html_templates.py`
String getProcessingCardHtml(
  String rawContent, {
  String? processingLabel,
  String? imageFallbackAlt,
  bool interactive = false,
  String? pauseAnimationLabel,
  String? resumeAnimationLabel,
}) {
  final processedContent = _processForDisplay(
    rawContent,
    imageFallbackAlt: imageFallbackAlt,
  );
  final l10n = _tryL10n();
  final titleText = _escapeHtml(
    processingLabel ?? l10n?.processingEllipsis ?? 'Processing...',
  );
  final pauseLabel = _escapeHtml(
    pauseAnimationLabel ?? l10n?.pauseAnimation ?? 'Pause animation',
  );
  final resumeLabel = _escapeHtml(
    resumeAnimationLabel ?? l10n?.resumeAnimation ?? 'Resume animation',
  );
  final interactiveAttr = interactive ? ' data-interactive="true"' : '';

  return '''<div class="processing-card"$interactiveAttr>
            <div class="processing-content">
                <div class="processing-icon-area">
                    <div class="sparkle-icon">
                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false">
                            <path d="M12 2L14.4 9.6L22 12L14.4 14.4L12 22L9.6 14.4L2 12L9.6 9.6L12 2Z"
                                fill="${AmoledCssTokens.accentHex}" />
                        </svg>
                    </div>
                    <div class="pulse-ring" aria-hidden="true"></div>
                </div>
                <div class="processing-text-area">
                    <div class="processing-title" role="status">$titleText</div>
                </div>
                <button type="button" class="motion-toggle" aria-pressed="false" data-pause-label="$pauseLabel" data-resume-label="$resumeLabel">$pauseLabel</button>
            </div>

            <div class="shimmer-line" aria-hidden="true"></div>

            <div class="original-input">
                <div class="input-content">$processedContent</div>
            </div>
        </div>

        <style>
            ${AmoledCssTokens.rootStyleBlock}

            .processing-card {
                background: var(--sm-bg, ${AmoledCssTokens.bgHex});
                color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
                border-radius: 12px;
                padding: 16px;
                border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
                position: relative;
                overflow: hidden;
                font-family: ${AmoledCssTokens.fontFamily};
            }

            .processing-content {
                display: flex;
                align-items: center;
                gap: 12px;
                margin-bottom: 12px;
            }

            .processing-icon-area {
                position: relative;
                width: 28px;
                height: 28px;
                display: flex;
                align-items: center;
                justify-content: center;
                background: var(--sm-icon-bg, ${AmoledCssTokens.iconBgHex});
                border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
                border-radius: 14px;
                flex-shrink: 0;
            }

            .sparkle-icon {
                z-index: 2;
                display: flex;
                align-items: center;
                justify-content: center;
                animation: spin-slow 5s linear 1;
            }

            .pulse-ring {
                position: absolute;
                top: 0;
                left: 0;
                right: 0;
                bottom: 0;
                border-radius: 14px;
                border: 2px solid var(--sm-accent, ${AmoledCssTokens.accentHex});
                opacity: 0;
                animation: pulse-ring 2s cubic-bezier(0.215, 0.61, 0.355, 1) 2;
            }

            .processing-text-area {
                flex: 1;
                min-width: 0;
            }

            .processing-title {
                font-size: 15px;
                font-weight: 500;
                color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
                margin-bottom: 0;
            }

            .motion-toggle {
                display: none;
                align-items: center;
                justify-content: center;
                min-height: 48px;
                min-width: 48px;
                padding: 0 16px;
                font-size: 14px;
                font-weight: 500;
                line-height: 1.2;
                color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
                background: var(--sm-surface, ${AmoledCssTokens.surfaceHex});
                border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
                border-radius: 9999px;
                cursor: pointer;
                flex-shrink: 0;
            }

            .motion-toggle:focus-visible {
                outline: 2px solid var(--sm-accent, ${AmoledCssTokens.accentHex});
                outline-offset: 2px;
            }

            .processing-card[data-interactive="true"] .motion-toggle,
            html[data-interactive="true"] .motion-toggle {
                display: inline-flex;
            }

            .processing-card.motion-paused .sparkle-icon,
            .processing-card.motion-paused .pulse-ring,
            .processing-card.motion-paused .shimmer-line::after {
                animation-play-state: paused !important;
            }

            .shimmer-line {
                height: 2px;
                background: var(--sm-divider, ${AmoledCssTokens.dividerHex});
                border-radius: 1px;
                overflow: hidden;
                position: relative;
                margin-bottom: 12px;
            }

            .shimmer-line::after {
                content: '';
                position: absolute;
                top: 0;
                left: 0;
                height: 100%;
                width: 50%;
                background: var(--sm-accent, ${AmoledCssTokens.accentHex});
                animation: shimmer 1.5s 3 forwards;
            }

            .processing-card .original-input {
                background: var(--sm-surface, ${AmoledCssTokens.surfaceHex});
                border-radius: 10px;
                padding: 12px 14px;
                border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
            }

            .processing-card .input-content {
                font-size: 14px;
                color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
                line-height: 1.5;
            }

            .media-preview {
                margin-top: 8px;
                width: 100%;
                border-radius: 8px;
                overflow: hidden;
            }

            .media-preview img {
                width: 100%;
                height: auto;
                display: block;
                border-radius: 8px;
                object-fit: cover;
            }

            .media-preview audio {
                width: 100%;
                height: 40px;
                margin-top: 4px;
            }

            @keyframes spin-slow {
                0% { transform: rotate(0deg) scale(1); }
                50% { transform: rotate(180deg) scale(1.05); }
                100% { transform: rotate(360deg) scale(1); }
            }

            @keyframes pulse-ring {
                100% { transform: scale(1.25); opacity: 0; }
            }

            @keyframes shimmer {
                0% { transform: translateX(-150%); }
                100% { transform: translateX(250%); }
            }

            @media (prefers-reduced-motion: reduce) {
                .sparkle-icon,
                .pulse-ring,
                .shimmer-line::after {
                    animation: none !important;
                }

                .pulse-ring {
                    opacity: 0;
                }

                .shimmer-line::after {
                    width: 100%;
                    transform: none;
                    background: var(--sm-accent, ${AmoledCssTokens.accentHex});
                    opacity: 0.45;
                }

                .motion-toggle {
                    display: none !important;
                }
            }
        </style>
        <script>
            (function() {
                document.querySelectorAll('.processing-card .motion-toggle').forEach(function(btn) {
                    if (btn.dataset.bound === 'true') return;
                    btn.dataset.bound = 'true';
                    btn.addEventListener('click', function(e) {
                        e.stopPropagation();
                        var card = btn.closest('.processing-card');
                        if (!card) return;
                        var paused = card.classList.toggle('motion-paused');
                        btn.setAttribute('aria-pressed', paused ? 'true' : 'false');
                        btn.textContent = paused
                            ? (btn.dataset.resumeLabel || btn.textContent)
                            : (btn.dataset.pauseLabel || btn.textContent);
                    });
                });
            })();
        </script>''';
}

/// Generate chart HTML fallback
///
/// mirrors backend `get_chart_html_fallback` in `app/services/html_templates.py`
String getChartHtmlFallback(Map<String, dynamic> chart) {
  final templateId = chart['template_id'] as String? ?? '';
  final title = _escapeHtml(chart['title'] as String? ?? '');
  final insight = _escapeHtml(chart['insight'] as String? ?? '');
  final data = chart['data'] as Map<String, dynamic>? ?? {};

  final dataJson = _escapeHtml(const JsonEncoder().convert(data));
  final templateIdEscaped = _escapeHtml(templateId);

  return '''
<div class="insight-chart">
  <h3>$title</h3>
  <p class="insight-text">$insight</p>
  <div class="chart-data" data-template="$templateIdEscaped" data-chart="$dataJson"></div>
</div>
<style>
  ${AmoledCssTokens.rootStyleBlock}
  .insight-chart {
    padding: 16px;
    background: var(--sm-bg, ${AmoledCssTokens.bgHex});
    color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
    border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
    border-radius: 12px;
    font-family: ${AmoledCssTokens.fontFamily};
  }
  .insight-chart h3 {
    margin: 0 0 8px;
    font-size: 16px;
    font-weight: 600;
    color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
    line-height: 1.4;
  }
  .insight-chart .insight-text {
    margin: 0;
    font-size: 14px;
    color: var(--sm-text-secondary, ${AmoledCssTokens.textSecondaryHex});
    line-height: 1.5;
  }
</style>''';
}

/// Generate discovery HTML fallback
///
/// mirrors backend `get_discovery_html_fallback` in `app/services/html_templates.py`
String getDiscoveryHtmlFallback(Map<String, dynamic> discovery) {
  final title = _escapeHtml(discovery['title'] as String? ?? '');
  final alertText = _escapeHtml(discovery['alert_text'] as String? ?? '');

  return '''
<div class="alert-card">
  <div class="card-header">
    <div class="icon-box theme-amber-bg">
      <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" focusable="false"><path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z"/></svg>
    </div>
    <span class="header-title">$title</span>
    <div class="status-dot theme-amber-dot" aria-hidden="true"></div>
  </div>
  <p class="alert-text">$alertText</p>
</div>
<style>
  ${AmoledCssTokens.rootStyleBlock}
  .alert-card {
    padding: 16px;
    background: var(--sm-bg, ${AmoledCssTokens.bgHex});
    color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
    border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
    border-radius: 12px;
    font-family: ${AmoledCssTokens.fontFamily};
  }
  .card-header { display: flex; align-items: center; gap: 12px; margin-bottom: 12px; }
  .icon-box { width: 32px; height: 32px; border-radius: 50%; display: flex; align-items: center; justify-content: center; flex-shrink: 0; }
  .theme-amber-bg {
    background: var(--sm-icon-bg, ${AmoledCssTokens.iconBgHex});
    color: var(--sm-accent, ${AmoledCssTokens.accentHex});
    border: 1px solid var(--sm-divider, ${AmoledCssTokens.dividerHex});
  }
  .header-title { font-size: 15px; font-weight: 600; color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex}); }
  .status-dot { margin-left: auto; width: 8px; height: 8px; border-radius: 50%; flex-shrink: 0; }
  .theme-amber-dot { background: var(--sm-accent, ${AmoledCssTokens.accentHex}); }
  .alert-text { font-size: 14px; color: var(--sm-text-secondary, ${AmoledCssTokens.textSecondaryHex}); line-height: 1.6; margin: 0; overflow-wrap: break-word; }
</style>''';
}

/// Generate fallback card HTML
///
/// mirrors backend `get_fallback_card_html` in `app/services/html_templates.py`
String getFallbackCardHtml(
  String content, {
  String? failedLabel,
  String? failureMessage,
  String? retryLabel,
  String? imageFallbackAlt,
}) {
  final processedContent = _processForDisplay(
    content,
    imageFallbackAlt: imageFallbackAlt,
  );
  final l10n = _tryL10n();
  final titleText = _escapeHtml(
    failedLabel ?? l10n?.processingFailed ?? 'Processing failed',
  );
  final messageText = _escapeHtml(
    failureMessage ??
        l10n?.unableToParseRecord ??
        'Unable to parse your record.',
  );
  final retryText = _escapeHtml(
    retryLabel ?? l10n?.retry ?? 'Retry',
  );

  final previewBlock = processedContent.isNotEmpty
      ? '''
    <div class="separator-line" aria-hidden="true"></div>

    <div class="original-input">
        <div class="input-content">$processedContent</div>
    </div>'''
      : '';

  return '''
<div class="fallback-card">
    <div class="fallback-header">
        <div class="fallback-icon-area">
            <div class="warning-icon">
                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false">
                    <path d="M12 22C6.477 22 2 17.523 2 12S6.477 2 12 2s10 4.477 10 10-4.477 10-10 10zm-1-7v2h2v-2h-2zm0-8v6h2V7h-2z"
                        fill="${AmoledCssTokens.warningHex}" />
                </svg>
            </div>
        </div>
        <div class="fallback-header-text">
            <div class="fallback-title" role="alert">$titleText</div>
        </div>
    </div>

    <p class="fallback-message">$messageText</p>

    <div class="fallback-actions">
        <button type="button" class="retry-button" data-action="retry">$retryText</button>
    </div>$previewBlock
</div>

<style>
    ${AmoledCssTokens.rootStyleBlock}

    .fallback-card {
        background: var(--sm-bg, ${AmoledCssTokens.bgHex});
        color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
        border-radius: 12px;
        padding: 16px;
        border: 1px solid var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex});
        position: relative;
        overflow: hidden;
        font-family: ${AmoledCssTokens.fontFamily};
    }

    .fallback-header {
        display: flex;
        align-items: center;
        gap: 12px;
        margin-bottom: 8px;
    }

    .fallback-icon-area {
        position: relative;
        width: 28px;
        height: 28px;
        display: flex;
        align-items: center;
        justify-content: center;
        background: var(--sm-warning-surface, ${AmoledCssTokens.warningSurfaceHex});
        border: 1px solid var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex});
        border-radius: 14px;
        flex-shrink: 0;
    }

    .warning-icon {
        display: flex;
        align-items: center;
        justify-content: center;
    }

    .fallback-header-text {
        flex: 1;
        min-width: 0;
    }

    .fallback-title {
        font-size: 15px;
        font-weight: 500;
        color: var(--sm-warning, ${AmoledCssTokens.warningHex});
        margin-bottom: 0;
    }

    .fallback-message {
        margin: 0 0 4px 0;
        font-size: 13px;
        line-height: 1.45;
        color: var(--sm-text-secondary, ${AmoledCssTokens.textSecondaryHex});
    }

    .fallback-actions {
        display: flex;
        align-items: center;
        margin-bottom: 4px;
    }

    .retry-button {
        display: inline-flex;
        align-items: center;
        min-height: 48px;
        min-width: 48px;
        padding: 12px 4px;
        background: transparent;
        border: none;
        color: var(--sm-accent, ${AmoledCssTokens.accentHex});
        font-family: inherit;
        font-size: 14px;
        font-weight: 500;
        line-height: 20px;
        cursor: pointer;
        text-align: left;
    }

    .retry-button:active {
        opacity: 0.7;
    }

    .retry-button:focus-visible {
        outline: 2px solid var(--sm-accent, ${AmoledCssTokens.accentHex});
        outline-offset: 2px;
    }

    .separator-line {
        height: 1px;
        background: var(--sm-divider, ${AmoledCssTokens.dividerHex});
        margin: 4px 0 12px 0;
    }

    .fallback-card .original-input {
        background: var(--sm-warning-surface, ${AmoledCssTokens.warningSurfaceHex});
        border-radius: 10px;
        padding: 12px 14px;
        border: 1px solid var(--sm-warning-border, ${AmoledCssTokens.warningBorderHex});
    }

    .fallback-card .input-content {
        font-size: 14px;
        color: var(--sm-text-primary, ${AmoledCssTokens.textPrimaryHex});
        line-height: 1.5;
    }

    .media-preview {
        margin-top: 8px;
        width: 100%;
        border-radius: 8px;
        overflow: hidden;
    }

    .media-preview img {
        width: 100%;
        height: auto;
        display: block;
        border-radius: 8px;
        object-fit: cover;
    }

    .media-preview audio {
        width: 100%;
        height: 40px;
        margin-top: 4px;
    }
</style>
<script>
    (function() {
        document.querySelectorAll('.fallback-card .retry-button').forEach(function(btn) {
            if (btn.dataset.bound === 'true') return;
            btn.dataset.bound = 'true';
            btn.addEventListener('click', function(e) {
                e.stopPropagation();
                if (window.ActionChannel) {
                    window.ActionChannel.postMessage('retry');
                }
            });
        });
    })();
</script>''';
}
