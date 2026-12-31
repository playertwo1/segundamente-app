import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/widgets/grow_transition.dart';

void main() {
  Widget host({bool reduced = false}) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Builder(
              builder: (context) => SizedBox(
                height: 80,
                width: 300,
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    GrowTransition.route<void>(
                      context,
                      (_) => const Scaffold(body: Text('page')),
                    ),
                  ),
                  child: const Text('row'),
                ),
              ),
            ),
          ),
        ),
      );

  Rect opening(WidgetTester tester) {
    final clip = tester.widget<ClipPath>(find.descendant(
      of: find.byType(GrowTransition),
      matching: find.byType(ClipPath),
    ));
    return clip.clipper!.getClip(const Size(800, 600)).getBounds();
  }

  testWidgets('grows out of the touched item and goes back to it',
      (tester) async {
    await tester.pumpWidget(host());
    final row = tester.getRect(find.byType(TextButton));
    await tester.tap(find.text('row'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    final start = opening(tester);
    expect(start.top, closeTo(row.top, 12));
    expect(start.width, closeTo(row.width, 12));

    await tester.pumpAndSettle();
    expect(opening(tester), const Rect.fromLTWH(0, 0, 800, 600));
    expect(find.text('page'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 410));
    expect(opening(tester).height, lessThan(300));
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);
  });

  testWidgets('reduced motion shows the page at once', (tester) async {
    await tester.pumpWidget(host(reduced: true));
    await tester.tap(find.text('row'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.text('page'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GrowTransition),
        matching: find.byType(ClipPath),
      ),
      findsNothing,
    );
  });
}
