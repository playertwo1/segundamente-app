import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

void main() {
  group('HorizonteTokens', () {
    test('defines expected colors and motion timings', () {
      expect(HorizonteTokens.bg, const Color(0xFF000000));
      expect(HorizonteTokens.surface, const Color(0xFF141312));
      expect(HorizonteTokens.ivory, const Color(0xFFF3EEE6));
      expect(HorizonteTokens.muted, const Color(0xFFAAA6A0));
      expect(HorizonteTokens.copper, const Color(0xFFE99A3D));
      expect(HorizonteTokens.copperSoft, const Color(0xFFFFB26E));
      expect(HorizonteTokens.divider, const Color(0xFF33312E));
      expect(HorizonteTokens.sheetCurve, const Cubic(0.22, 0.8, 0.25, 1.0));
      expect(HorizonteTokens.tabDuration, const Duration(milliseconds: 180));
      expect(HorizonteTokens.detailDuration, const Duration(milliseconds: 210));
      expect(HorizonteTokens.actionDuration, const Duration(milliseconds: 320));
    });
  });

  group('InkCheckmark', () {
    testWidgets('toggles checked state with animation and keeps 48dp target', (
      tester,
    ) async {
      var checked = false;
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  return InkCheckmark(
                    checked: checked,
                    semanticLabel: 'Concluir pauta',
                    onTap: () => setState(() => checked = !checked),
                  );
                },
              ),
            ),
          ),
        ),
      );

      final targetSize = tester.getSize(find.byType(InkCheckmark));
      expect(targetSize.width, greaterThanOrEqualTo(48));
      expect(targetSize.height, greaterThanOrEqualTo(48));

      final before = tester.getSemantics(find.byType(InkCheckmark));
      expect(before.label, contains('Concluir pauta'));
      expect(before.flagsCollection.isChecked, CheckedState.isFalse);

      await tester.tap(find.byType(InkCheckmark));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expect(checked, isTrue);

      await tester.pumpAndSettle();
      final after = tester.getSemantics(find.byType(InkCheckmark));
      expect(after.flagsCollection.isChecked, CheckedState.isTrue);

      semanticsHandle.dispose();
    });

    testWidgets('jumps immediately when disableAnimations is true', (
      tester,
    ) async {
      var checked = false;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return InkCheckmark(
                      checked: checked,
                      semanticLabel: 'Concluir item',
                      onTap: () => setState(() => checked = !checked),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(InkCheckmark));
      await tester.pump();

      expect(checked, isTrue);
      // No pending animation frames remain when reduce motion is active.
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('VoiceWaveformBar', () {
    testWidgets('renders inside RepaintBoundary and exposes semantics', (
      tester,
    ) async {
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: VoiceWaveformBar(
                progress: 0.42,
                semanticLabel: 'Nota de voz',
              ),
            ),
          ),
        ),
      );

      expect(find.byType(VoiceWaveformBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VoiceWaveformBar),
          matching: find.byType(RepaintBoundary),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(VoiceWaveformBar),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );

      final semantics = tester.getSemantics(find.byType(VoiceWaveformBar));
      expect(semantics.label, contains('Nota de voz'));
      expect(semantics.value, '42%');

      semanticsHandle.dispose();
    });

    testWidgets('clamps out-of-range progress cleanly', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VoiceWaveformBar(progress: 1.8),
          ),
        ),
      );

      final semantics = tester.getSemantics(find.byType(VoiceWaveformBar));
      expect(semantics.value, '100%');

      semanticsHandle.dispose();
    });
  });

  group('showHorizonteSuggestionSheet', () {
    testWidgets('opens with Horizonte styling and closes with returned value', (
      tester,
    ) async {
      String? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      result = await showHorizonteSuggestionSheet<String>(
                        context: context,
                        builder: (sheetContext) {
                          return Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Revisar a pauta'),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(sheetContext).pop('closed'),
                                  child: const Text('Voltar à conversa'),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                    child: const Text('Revisar sugestão'),
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Revisar sugestão'));
      await tester.pumpAndSettle();

      expect(find.text('Revisar a pauta'), findsOneWidget);

      final sheetMaterial = tester.widget<Material>(
        find
            .ancestor(
              of: find.text('Revisar a pauta'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(sheetMaterial.color, const Color(0xFF22211F));
      expect(
        sheetMaterial.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      );

      await tester.tap(find.text('Voltar à conversa'));
      await tester.pumpAndSettle();

      expect(find.text('Revisar a pauta'), findsNothing);
      expect(result, 'closed');
    });
  });
}
