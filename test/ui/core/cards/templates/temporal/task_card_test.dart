import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/cards/templates/temporal/task_card.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

void main() {
  testWidgets(
      'completed task checkbox renders AppColors.onPrimary checkmark on AppColors.primary',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCard(
            cardId: 'task-done',
            configIndex: 0,
            data: const {
              'title': 'File tax return',
              'is_completed': true,
            },
            onUpdate: (_, __, ___) {},
          ),
        ),
      ),
    );

    final checkIcon = tester.widget<Icon>(find.byIcon(Icons.check));
    expect(checkIcon.color, AppColors.onPrimary);

    final checkboxContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.byIcon(Icons.check),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = checkboxContainer.decoration as BoxDecoration;
    expect(decoration.color, AppColors.primary);
  });
  testWidgets('parent completion updates every grouped subtask', (
    tester,
  ) async {
    final updates = <Map<String, dynamic>>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCard(
            cardId: 'task-1',
            configIndex: 0,
            data: const {
              'title': 'Visa checklist',
              'is_completed': false,
              'subtasks': [
                {'title': 'Collect documents', 'completed': false},
                {'title': 'Submit form', 'completed': false},
              ],
            },
            onUpdate: (_, __, data) => updates.add(data),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('task_card_toggle_task-1')));
    await tester.pump();

    expect(updates.last['is_completed'], isTrue);
    expect(
      (updates.last['subtasks'] as List).map(
        (subtask) => (subtask as Map)['completed'],
      ),
      [true, true],
    );
  });

  testWidgets('last completed subtask completes the parent task', (
    tester,
  ) async {
    final updates = <Map<String, dynamic>>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCard(
            cardId: 'task-1',
            configIndex: 0,
            data: const {
              'title': 'Visa checklist',
              'is_completed': false,
              'subtasks': [
                {'title': 'Collect documents', 'completed': true},
                {'title': 'Submit form', 'completed': false},
              ],
            },
            onUpdate: (_, __, data) => updates.add(data),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('task_card_subtask_task-1_1')));
    await tester.pump();

    expect(updates.last['is_completed'], isTrue);
    expect(
      (updates.last['subtasks'] as List).map(
        (subtask) => (subtask as Map)['completed'],
      ),
      [true, true],
    );
  });

  testWidgets(
    'task completion toggles meet tap target and labeled accessibility guidelines',
    (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TaskCard(
              cardId: 'task-a11y',
              configIndex: 0,
              data: const {
                'title': 'Review quarterly budget',
                'is_completed': false,
                'subtasks': [
                  {'title': 'Check Q1 actuals', 'completed': true},
                  {'title': 'Send summary', 'completed': false},
                ],
              },
              onUpdate: (_, __, ___) {},
            ),
          ),
        ),
      );

      final toggleFinder =
          find.byKey(const ValueKey('task_card_toggle_task-a11y'));
      final toggleSize = tester.getSize(toggleFinder);
      expect(toggleSize.width, greaterThanOrEqualTo(48));
      expect(toggleSize.height, greaterThanOrEqualTo(48));

      final semantics = tester.getSemantics(toggleFinder);
      expect(semantics.label, isNotEmpty);
      expect(
        semantics,
        isSemantics(
          label: semantics.label,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasCheckedState: true,
          isChecked: false,
          hasTapAction: true,
        ),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.tap(toggleFinder);
      await tester.pump();

      final checkedSemantics = tester.getSemantics(toggleFinder);
      expect(checkedSemantics.label, isNotEmpty);
      expect(
        checkedSemantics,
        isSemantics(
          label: checkedSemantics.label,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasCheckedState: true,
          isChecked: true,
          hasTapAction: true,
        ),
      );

      handle.dispose();
    },
  );
}
