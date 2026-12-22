import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/timeline_fitness_banner.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets(
      'uses flat AMOLED v3 tokens, high-contrast success badge, and unified button semantics',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var taps = 0;
      var dismissals = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: AppColors.background,
            body: TimelineFitnessBanner(
              onTap: () => taps++,
              onDismiss: () => dismissals++,
            ),
          ),
        ),
      );

      final bannerFinder = find.byType(TimelineFitnessBanner);

      // Single unified InkWell for the primary banner action (icon + text).
      final inkWellFinder = find.descendant(
        of: bannerFinder,
        matching: find.byType(InkWell),
      );
      expect(inkWellFinder, findsOneWidget);

      final bannerMaterial = tester.widget<Material>(
        find.ancestor(of: inkWellFinder, matching: find.byType(Material)).first,
      );
      expect(bannerMaterial.color, AppColors.surface);

      // Zero BoxShadow definitions anywhere inside the banner.
      final containers = tester.widgetList<Container>(
        find.descendant(of: bannerFinder, matching: find.byType(Container)),
      );
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, anyOf(isNull, isEmpty));
        }
      }

      // Success icon badge uses AppColors.success on AppColors.successSurface with AppColors.successBorder.
      final iconFinder = find.descendant(
        of: bannerFinder,
        matching: find.byIcon(Icons.favorite_rounded),
      );
      final icon = tester.widget<Icon>(iconFinder);
      expect(icon.color, AppColors.success);

      final badgeContainer = tester.widget<Container>(
        find.ancestor(of: iconFinder, matching: find.byType(Container)).first,
      );
      final badgeDecoration = badgeContainer.decoration! as BoxDecoration;
      expect(badgeDecoration.color, AppColors.successSurface);
      expect((badgeDecoration.border! as Border).top.color,
          AppColors.successBorder);
      expect(
        _contrastRatio(icon.color!, badgeDecoration.color!),
        greaterThanOrEqualTo(4.5),
      );

      // Primary banner action exposes button semantics and responds to taps on both icon and copy.
      expect(
        tester.getSemantics(find.text(UserStorage.l10n.enableFitness)),
        isSemantics(isButton: true, hasTapAction: true),
      );

      await tester.tap(iconFinder);
      await tester.pump();
      await tester.tap(find.text(UserStorage.l10n.fitnessBannerMessage));
      await tester.pump();
      expect(taps, 2);
      expect(dismissals, 0);

      // Dismiss button exposes separate button semantics and >= 48x48dp touch target.
      final dismissFinder =
          find.bySemanticsLabel(UserStorage.l10n.dismissBannerTooltip);
      expect(dismissFinder, findsOneWidget);
      expect(
        tester.getSemantics(dismissFinder),
        isSemantics(isButton: true, hasTapAction: true),
      );
      final dismissSize = tester.getSize(dismissFinder);
      expect(dismissSize.width, greaterThanOrEqualTo(48));
      expect(dismissSize.height, greaterThanOrEqualTo(48));

      await tester.tap(dismissFinder);
      await tester.pump();
      expect(dismissals, 1);
      expect(taps, 2);
    } finally {
      semantics.dispose();
    }
  });
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}
