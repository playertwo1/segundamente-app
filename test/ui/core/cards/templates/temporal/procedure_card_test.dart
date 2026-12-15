import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/cards/templates/temporal/procedure_card.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets('ProcedureCard renders AMOLED step badges with WCAG AA contrast',
      (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: ProcedureCard(
            data: const {
              'title': 'Checklist de revisão',
              'steps': [
                'Confirmar prioridades de Q3',
                'Revisar notas da reunião',
              ],
            },
            onTap: () => tapped = true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Checklist de revisão'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Confirmar prioridades de Q3'), findsOneWidget);
    expect(find.text('Revisar notas da reunião'), findsOneWidget);

    final badgeText = tester.widget<Text>(find.text('1'));
    expect(badgeText.style?.color, AppColors.primary);

    final badgeContainer = tester.widget<Container>(
      find
          .ancestor(of: find.text('1'), matching: find.byType(Container))
          .first,
    );
    final decoration = badgeContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.background);
    expect((decoration.border! as Border).top.color, AppColors.primary);
    expect(
      _contrastRatio(badgeText.style!.color!, decoration.color!),
      greaterThanOrEqualTo(4.5),
    );

    final stepText = tester.widget<Text>(find.text('Confirmar prioridades de Q3'));
    expect(stepText.style?.color, AppColors.textPrimary);
    expect(
      _contrastRatio(stepText.style!.color!, AppColors.surface),
      greaterThanOrEqualTo(4.5),
    );

    await tester.tap(find.text('Checklist de revisão'));
    expect(tapped, isTrue);
  });
}
