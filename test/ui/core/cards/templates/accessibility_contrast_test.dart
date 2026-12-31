import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/cards/templates/quantifiable/metric_card.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  for (final (name, color) in [
    ('orange', const Color(0xFFF97316)),
    ('blue', const Color(0xFF3B82F6)),
  ]) {
    testWidgets('MetricCard $name theme keeps its color, readable on its tile',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MetricCard(
              data: {'label': 'Focus', 'value': 92, 'color': name},
            ),
          ),
        ),
      );

      expect(
        find.byWidgetPredicate((w) => w is Icon && w.color == color),
        findsOneWidget,
      );
      expect(
        _contrastRatio(color, AppColors.iconBgLight),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  testWidgets('MetricCard purple theme achieves WCAG AA (>= 4.5:1) contrast',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: MetricCard(
            data: {
              'label': 'Focus Score',
              'value': 92,
              'unit': 'pts',
              'color': 'purple',
              'icon': 'bolt',
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify rendered primary purple color (0xFFC084FC) against purple badge bg (0xFF1F1727).
    const purpleBg = Color(0xFF1F1727);
    const purplePrimary = Color(0xFFC084FC);
    expect(_contrastRatio(purplePrimary, purpleBg), greaterThanOrEqualTo(4.5));

    // Confirm the rendered card uses the upgraded purple token.
    final coloredIcon = find.byWidgetPredicate(
      (widget) => widget is Icon && widget.color == purplePrimary,
    );
    final coloredText = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText().contains('92') &&
          widget.text.style?.color == purplePrimary,
    );
    expect(
      coloredIcon.evaluate().isNotEmpty || coloredText.evaluate().isNotEmpty,
      isTrue,
    );
  });

  test(
      'CardDetailNotificationWidget timestamp color meets WCAG AA (>= 4.5:1) on surface',
      () {
    final onSurfaceVariant = AppTheme.amoledTheme.colorScheme.onSurfaceVariant;
    expect(onSurfaceVariant, AppColors.textSecondary);
    expect(
      _contrastRatio(onSurfaceVariant, AppColors.surface),
      greaterThanOrEqualTo(4.5),
    );
  });
}
