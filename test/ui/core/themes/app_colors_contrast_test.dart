import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

double _ratio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // WCAG AA for normal text is 4.5:1; the divider is decoration, not text.
  const textTokens = {
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'textTertiary': AppColors.textTertiary,
    'primary': AppColors.primary,
    'success': AppColors.success,
    'warning': AppColors.warning,
    'danger': AppColors.danger,
  };

  for (final bg in {
    'background': AppColors.background,
    'surface': AppColors.surface,
  }.entries) {
    for (final fg in textTokens.entries) {
      test('${fg.key} on ${bg.key} has at least 4.5:1', () {
        expect(_ratio(fg.value, bg.value), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('onPrimary on primary has at least 4.5:1', () {
    expect(_ratio(AppColors.onPrimary, AppColors.primary),
        greaterThanOrEqualTo(4.5));
  });

  test('the divider is not used as a readable text color', () {
    expect(_ratio(AppColors.divider, AppColors.background), lessThan(3));
  });

  test(
      'controlBorder meets WCAG 2.2 SC 1.4.11 (>= 3:1) on background and surface',
      () {
    expect(AppColors.controlBorder, const Color(0xFF6B6762));
    expect(_ratio(AppColors.controlBorder, AppColors.background),
        greaterThanOrEqualTo(3.0));
    expect(_ratio(AppColors.controlBorder, AppColors.surface),
        greaterThanOrEqualTo(3.0));
  });

  const minAaNormalText = 4.5;

  group('AppColors WCAG 2.1 AA contrast ratios', () {
    test('textTertiary is lifted to #8E8A84 and meets AA on dark surfaces', () {
      expect(AppColors.textTertiary, const Color(0xFF8E8A84));

      final surfaces = <String, Color>{
        'background': AppColors.background,
        'surface': AppColors.surface,
        'iconBgLight': AppColors.iconBgLight,
        'chatBubblePersona': AppColors.chatBubblePersona,
        'successSurface': AppColors.successSurface,
        'warningSurface': AppColors.warningSurface,
        'dangerSurface': AppColors.dangerSurface,
      };

      for (final entry in surfaces.entries) {
        final ratio = _ratio(AppColors.textTertiary, entry.value);
        expect(
          ratio,
          greaterThanOrEqualTo(minAaNormalText),
          reason:
              'textTertiary on ${entry.key} measured ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });

    test(
        'textPrimary and textSecondary meet AA on all dark and semantic surfaces',
        () {
      final foregrounds = <String, Color>{
        'textPrimary': AppColors.textPrimary,
        'textSecondary': AppColors.textSecondary,
      };
      final backgrounds = <String, Color>{
        'background': AppColors.background,
        'cardBackground': AppColors.cardBackground,
        'surface': AppColors.surface,
        'iconBgLight': AppColors.iconBgLight,
        'chatBubblePersona': AppColors.chatBubblePersona,
        'successSurface': AppColors.successSurface,
        'warningSurface': AppColors.warningSurface,
        'dangerSurface': AppColors.dangerSurface,
      };

      for (final fg in foregrounds.entries) {
        for (final bg in backgrounds.entries) {
          final ratio = _ratio(fg.value, bg.value);
          expect(
            ratio,
            greaterThanOrEqualTo(minAaNormalText),
            reason:
                '${fg.key} on ${bg.key} measured ${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test('brand and semantic foregrounds meet AA on dark and tinted surfaces',
        () {
      final pairs = <(String, Color, Color)>[
        ('onPrimary on primary', AppColors.onPrimary, AppColors.primary),
        ('primary on background', AppColors.primary, AppColors.background),
        ('primary on surface', AppColors.primary, AppColors.surface),
        ('primary on iconBgLight', AppColors.primary, AppColors.iconBgLight),
        ('success on background', AppColors.success, AppColors.background),
        ('success on surface', AppColors.success, AppColors.surface),
        (
          'success on successSurface',
          AppColors.success,
          AppColors.successSurface,
        ),
        ('warning on background', AppColors.warning, AppColors.background),
        ('warning on surface', AppColors.warning, AppColors.surface),
        (
          'warning on warningSurface',
          AppColors.warning,
          AppColors.warningSurface,
        ),
        ('danger on background', AppColors.danger, AppColors.background),
        ('danger on surface', AppColors.danger, AppColors.surface),
        ('danger on dangerSurface', AppColors.danger, AppColors.dangerSurface),
        ('onPrimary on danger', AppColors.onPrimary, AppColors.danger),
      ];

      for (final (label, fg, bg) in pairs) {
        final ratio = _ratio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(minAaNormalText),
          reason: '$label measured ${ratio.toStringAsFixed(2)}:1',
        );
      }
    });
  });
}
