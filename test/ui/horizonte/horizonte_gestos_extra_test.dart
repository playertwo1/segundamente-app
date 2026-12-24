import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos_extra.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 780),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
            body: Center(
                child:
                    Padding(padding: const EdgeInsets.all(16), child: child))),
      ),
    );
  }

  group('EclipseFocusView', () {
    testWidgets('dims unfocused items and restores all on exit focus', (
      tester,
    ) async {
      int? focusedIndex = 1;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return wrap(
              EclipseFocusView(
                items: const [
                  Text('Ler relatório'),
                  Text('Revisar pauta'),
                  Text('Reservar sala'),
                ],
                focusedIndex: focusedIndex,
                onExitFocus: () => setState(() => focusedIndex = null),
              ),
            );
          },
        ),
      );

      final op0 = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('eclipse_item_opacity_0')),
      );
      final op1 = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('eclipse_item_opacity_1')),
      );
      final op2 = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('eclipse_item_opacity_2')),
      );

      expect(op0.opacity, lessThan(1.0));
      expect(op1.opacity, 1.0);
      expect(op2.opacity, lessThan(1.0));
      expect(op0.duration, const Duration(milliseconds: 210));

      await tester.tap(
        find.byKey(const ValueKey<String>('eclipse_exit_focus_button')),
      );
      await tester.pump();

      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const ValueKey<String>('eclipse_item_opacity_0')),
            )
            .opacity,
        1.0,
      );
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.byKey(const ValueKey<String>('eclipse_item_opacity_2')),
            )
            .opacity,
        1.0,
      );
      expect(
        find.byKey(const ValueKey<String>('eclipse_exit_focus_button')),
        findsNothing,
      );
    });

    testWidgets('uses Duration.zero when disableAnimations is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          EclipseFocusView(
            items: const [Text('Item A'), Text('Item B')],
            focusedIndex: 0,
            onExitFocus: () {},
          ),
          disableAnimations: true,
        ),
      );

      final op1 = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('eclipse_item_opacity_1')),
      );
      expect(op1.duration, Duration.zero);
      expect(op1.opacity, lessThan(1.0));
    });
  });
}
