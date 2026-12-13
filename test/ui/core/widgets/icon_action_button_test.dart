import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';

void main() {
  testWidgets('guarantees a 48dp touch target and exposes button semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppIconActionButton(
              semanticLabel: 'Close sheet',
              tooltip: 'Close sheet',
              onTap: () => taps++,
              child: const Icon(Icons.close, size: 14),
            ),
          ),
        ),
      ),
    );

    final finder = find.byType(AppIconActionButton);
    final size = tester.getSize(finder);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    expect(
      tester.getSemantics(finder),
      isSemantics(
        label: 'Close sheet',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );

    // Tapping near the outer transparent corner triggers onTap.
    final topLeft = tester.getTopLeft(finder);
    await tester.tapAt(topLeft + const Offset(2, 2));
    expect(taps, 1);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('exposes checked and selected semantic state when provided', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AppIconActionButton(
                key: const ValueKey('checked_action'),
                semanticLabel: 'Complete task',
                checked: true,
                onTap: () {},
                child: const SizedBox(width: 20, height: 20),
              ),
              AppIconActionButton(
                key: const ValueKey('selected_action'),
                semanticLabel: 'Pin item',
                selected: true,
                onTap: () {},
                child: const SizedBox(width: 20, height: 20),
              ),
            ],
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byKey(const ValueKey('checked_action'))),
      isSemantics(
        label: 'Complete task',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasCheckedState: true,
        isChecked: true,
        hasTapAction: true,
      ),
    );

    expect(
      tester.getSemantics(find.byKey(const ValueKey('selected_action'))),
      isSemantics(
        label: 'Pin item',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
