import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';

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
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      ),
    );
  }

  group('BeforeAfterSplit', () {
    testWidgets('grows with long text instead of cutting it', (tester) async {
      final long = List.filled(30, 'texto revisado').join(' ');
      await tester.pumpWidget(
        wrap(
          SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 104),
              child: BeforeAfterSplit(before: 'curto', after: long),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(BeforeAfterSplit)).height,
        greaterThan(tester.getSize(find.text(long)).height),
      );
    });

    testWidgets(
      'displays before and after side by side with copper divider and allows dragging',
      (tester) async {
        await tester.pumpWidget(
          wrap(
            const SizedBox(
              width: 300,
              child: BeforeAfterSplit(
                before: 'Ouviu • pasta',
                after: 'Correção • pauta',
              ),
            ),
          ),
        );

        expect(find.text('Antes'), findsOneWidget);
        expect(find.text('Depois'), findsOneWidget);
        expect(find.text('Ouviu • pasta'), findsOneWidget);
        expect(find.text('Correção • pauta'), findsOneWidget);

        final line = tester.widget<Container>(
          find.byKey(const ValueKey<String>('before_after_divider_line')),
        );
        expect(line.color, HorizonteTokens.copper);

        final initialWidth = tester
            .getSize(
              find.byKey(const ValueKey<String>('before_after_before_pane')),
            )
            .width;

        await tester.drag(
          find.byKey(const ValueKey<String>('before_after_divider')),
          const Offset(45, 0),
        );
        await tester.pump();

        final updatedWidth = tester
            .getSize(
              find.byKey(const ValueKey<String>('before_after_before_pane')),
            )
            .width;
        expect(updatedWidth, greaterThan(initialWidth));
      },
    );
  });

  group('PersonaWheel', () {
    testWidgets(
      'renders personas with >= 48dp targets, highlights selected in copper, and calls onSelect',
      (tester) async {
        int selected = 0;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return wrap(
                PersonaWheel(
                  names: const ['Lia', 'Tom', 'Olívia'],
                  selectedIndex: selected,
                  onSelect: (index) => setState(() => selected = index),
                ),
              );
            },
          ),
        );

        expect(find.text('Lia'), findsOneWidget);
        expect(find.text('Tom'), findsOneWidget);
        expect(find.text('Olívia'), findsOneWidget);

        for (var i = 0; i < 3; i++) {
          final size = tester.getSize(
            find.byKey(ValueKey<String>('persona_wheel_item_$i')),
          );
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));
        }

        final tomLabelBefore = tester.widget<Text>(find.text('Tom'));
        expect(tomLabelBefore.style?.color, HorizonteTokens.muted);

        await tester.tap(
          find.byKey(const ValueKey<String>('persona_wheel_item_1')),
        );
        await tester.pumpAndSettle();

        expect(selected, 1);
        final tomLabelAfter = tester.widget<Text>(find.text('Tom'));
        expect(tomLabelAfter.style?.color, HorizonteTokens.copper);
      },
    );

    testWidgets('renders nothing when names is empty', (tester) async {
      await tester.pumpWidget(
        wrap(PersonaWheel(names: const [], selectedIndex: 0, onSelect: (_) {})),
      );
      expect(find.byType(PersonaWheel), findsOneWidget);
      expect(find.byType(GestureDetector), findsNothing);
    });
  });

  group('ConnectionRadar', () {
    testWidgets(
      'wraps CustomPaint in RepaintBoundary and animates only while scanning',
      (tester) async {
        final handle = tester.ensureSemantics();

        await tester.pumpWidget(wrap(const ConnectionRadar(scanning: false)));

        final boundaryFinder = find.byKey(
          const ValueKey<String>('connection_radar_boundary'),
        );
        expect(boundaryFinder, findsOneWidget);
        expect(
          find.descendant(
            of: boundaryFinder,
            matching: find.byKey(
              const ValueKey<String>('connection_radar_paint'),
            ),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Radar inativo'), findsOneWidget);
        expect(tester.binding.transientCallbackCount, 0);

        await tester.pumpWidget(wrap(const ConnectionRadar(scanning: true)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.bySemanticsLabel('Procurando dispositivo'),
          findsOneWidget,
        );
        expect(tester.binding.transientCallbackCount, greaterThan(0));
        expect(tester.binding.hasScheduledFrame, isTrue);

        await tester.pumpWidget(wrap(const ConnectionRadar(scanning: false)));
        await tester.pump();
        expect(tester.binding.transientCallbackCount, 0);
        expect(find.bySemanticsLabel('Radar inativo'), findsOneWidget);

        handle.dispose();
      },
    );

    testWidgets('does not schedule continuous frames when disableAnimations', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const ConnectionRadar(scanning: true), disableAnimations: true),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('LockLatch', () {
    testWidgets('transitions between locked and unlocked over 180 ms', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(wrap(const LockLatch(locked: true)));

      expect(find.text('Bloqueado'), findsOneWidget);
      expect(find.bySemanticsLabel('Bloqueado'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(wrap(const LockLatch(locked: false)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.text('Desbloqueado'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pump(const Duration(milliseconds: 120));
      expect(find.bySemanticsLabel('Desbloqueado'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);

      handle.dispose();
    });

    testWidgets('jumps directly when disableAnimations is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(const LockLatch(locked: true), disableAnimations: true),
      );
      expect(find.text('Bloqueado'), findsOneWidget);

      await tester.pumpWidget(
        wrap(const LockLatch(locked: false), disableAnimations: true),
      );
      await tester.pump();

      expect(find.text('Desbloqueado'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
