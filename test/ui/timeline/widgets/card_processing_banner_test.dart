import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  testWidgets(
      'CardProcessingBanner renders high-contrast ivory text on AMOLED surface',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: const Scaffold(
          backgroundColor: AppColors.background,
          body: CardProcessingBanner(),
        ),
      ),
    );
    await tester.pump();

    final labelFinder = find.text(UserStorage.l10n.processingStatus);
    expect(labelFinder, findsOneWidget);

    final label = tester.widget<Text>(labelFinder);
    expect(label.style?.color, AppColors.textPrimary);

    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(CardProcessingBanner),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.surface);
    expect(
      _contrastRatio(label.style!.color!, decoration.color!),
      greaterThanOrEqualTo(4.5),
    );
  });
}
