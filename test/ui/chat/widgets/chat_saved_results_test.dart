import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/chat/widgets/chat_saved_results.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

void main() {
  Widget receipts({required bool reduced, bool live = true}) => MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: ChatSavedResults(
              results: const [
                (
                  label: 'Card created',
                  icon: Icons.bookmark,
                  color: AppColors.primary,
                  updated: false
                ),
                (
                  label: 'File updated',
                  icon: Icons.description,
                  color: AppColors.accentTeal,
                  updated: true
                ),
              ],
              countLabel: 'Result · 2',
              animateEntrance: live,
              details: (_) => const Text('Details'),
            ),
          ),
        ),
      );

  testWidgets('a new card scales and an updated file slides', (tester) async {
    await tester.pumpWidget(receipts(reduced: false));
    await tester.pump(const Duration(milliseconds: 80));
    Transform motion(IconData icon) => tester.widget<Transform>(
          find
              .ancestor(of: find.byIcon(icon), matching: find.byType(Transform))
              .first,
        );
    expect(motion(Icons.bookmark).transform.entry(0, 0), lessThan(1));
    expect(motion(Icons.description).transform.entry(1, 3), greaterThan(0));
    await tester.pumpAndSettle();
    expect(motion(Icons.bookmark).transform.entry(0, 0), 1);
    expect(motion(Icons.description).transform.entry(1, 3), 0);
  });

  testWidgets('reduced motion skips entrance and opens immediately',
      (tester) async {
    await tester.pumpWidget(receipts(reduced: true));
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    await tester.tap(find.byKey(const ValueKey('chat_saved_results')));
    await tester.pump();
    expect(find.text('Details'), findsOneWidget);
    expect(find.byType(AnimatedSize), findsNothing);
    expect(find.byType(AnimatedRotation), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reopening history does not replay the receipt', (tester) async {
    await tester.pumpWidget(receipts(reduced: false, live: false));
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });
}
