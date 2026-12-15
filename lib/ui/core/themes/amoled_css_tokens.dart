import 'dart:ui';

import 'package:memex/ui/core/themes/app_colors.dart';

/// Shared AMOLED v3 CSS custom property bridge derived directly from [AppColors].
///
/// Used by embedded HTML timeline cards, insight fallbacks, WebView wrapper
/// defaults, and local OAuth callback pages so every HTML surface adheres to
/// the pure-black AMOLED visual contract in `DESIGN.md`.
class AmoledCssTokens {
  const AmoledCssTokens._();

  /// Converts a Flutter [Color] to an uppercase `#RRGGBB` CSS hex literal.
  static String colorToCssHex(Color color) {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// Inter font stack matching `AppTheme` with platform system fallbacks.
  static const String fontFamily =
      "'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, system-ui, sans-serif";

  static final String bgHex = colorToCssHex(AppColors.background);
  static final String cardBgHex = colorToCssHex(AppColors.cardBackground);
  static final String surfaceHex = colorToCssHex(AppColors.surface);
  static final String iconBgHex = colorToCssHex(AppColors.iconBgLight);
  static final String dividerHex = colorToCssHex(AppColors.divider);
  static final String controlBorderHex = colorToCssHex(AppColors.controlBorder);

  static final String textPrimaryHex = colorToCssHex(AppColors.textPrimary);
  static final String textSecondaryHex = colorToCssHex(AppColors.textSecondary);
  static final String textTertiaryHex = colorToCssHex(AppColors.textTertiary);

  static final String accentHex = colorToCssHex(AppColors.primary);
  static final String onAccentHex = colorToCssHex(AppColors.onPrimary);

  static final String successHex = colorToCssHex(AppColors.success);
  static final String successSurfaceHex =
      colorToCssHex(AppColors.successSurface);
  static final String successBorderHex = colorToCssHex(AppColors.successBorder);

  static final String warningHex = colorToCssHex(AppColors.warning);
  static final String warningSurfaceHex =
      colorToCssHex(AppColors.warningSurface);
  static final String warningBorderHex = colorToCssHex(AppColors.warningBorder);

  static final String dangerHex = colorToCssHex(AppColors.danger);
  static final String dangerSurfaceHex = colorToCssHex(AppColors.dangerSurface);
  static final String dangerBorderHex = colorToCssHex(AppColors.dangerBorder);

  /// CSS custom property declarations for inside a `:root { ... }` block.
  static String get cssVariables => '''
  --sm-bg: $bgHex;
  --sm-card-bg: $cardBgHex;
  --sm-surface: $surfaceHex;
  --sm-icon-bg: $iconBgHex;
  --sm-divider: $dividerHex;
  --sm-control-border: $controlBorderHex;
  --sm-text-primary: $textPrimaryHex;
  --sm-text-secondary: $textSecondaryHex;
  --sm-text-tertiary: $textTertiaryHex;
  --sm-accent: $accentHex;
  --sm-on-accent: $onAccentHex;
  --sm-success: $successHex;
  --sm-success-surface: $successSurfaceHex;
  --sm-success-border: $successBorderHex;
  --sm-warning: $warningHex;
  --sm-warning-surface: $warningSurfaceHex;
  --sm-warning-border: $warningBorderHex;
  --sm-danger: $dangerHex;
  --sm-danger-surface: $dangerSurfaceHex;
  --sm-danger-border: $dangerBorderHex;''';

  /// Complete `:root` block injecting `color-scheme: dark` and AMOLED tokens.
  static String get rootStyleBlock => '''
:root {
  color-scheme: dark;
$cssVariables
}''';
}
