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
        child: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(16), child: child))),
      ),
    );
  }

  group('HorizonReveal', () {
    testWidgets('clips child at center when revealed is false and reveals over 300ms', (
      tester,
    ) async {
      bool revealed = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return wrap(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HorizonReveal(
                    revealed: revealed,
                    child: const SizedBox(
                      width: 200,
                      height: 100,
                      child: Text('Lembrança guardada'),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => revealed = true),
                    child: const Text('Abrir'),
                  ),
                ],
              ),
            );
          },
        ),
      );

      final clipFinder = find.byKey(const ValueKey<String>('horizon_reveal_clip'));
      ClipRect clip = tester.widget<ClipRect>(clipFinder);
      expect(clip.clipper!.getClip(const Size(200, 100)).height, 0.0);

      await tester.tap(find.text('Abrir'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      clip = tester.widget<ClipRect>(clipFinder);
      final double midHeight = clip.clipper!.getClip(const Size(200, 100)).height;
      expect(midHeight, greaterThan(0.0));
      expect(midHeight, lessThan(100.0));

      await tester.pump(const Duration(milliseconds: 200));
      clip = tester.widget<ClipRect>(clipFinder);
      expect(clip.clipper!.getClip(const Size(200, 100)).height, 100.0);
      expect(find.text('Lembrança guardada'), findsOneWidget);
    });

    testWidgets('jumps immediately when disableAnimations is true', (
      tester,
    ) async {
      bool revealed = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return wrap(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  HorizonReveal(
                    revealed: revealed,
                    child: const SizedBox(
                      width: 200,
                      height: 100,
                      child: Text('Memória instantânea'),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => setState(() => revealed = true),
                    child: const Text('Revelar'),
                  ),
                ],
              ),
              disableAnimations: true,
            );
          },
        ),
      );

      final clipFinder = find.byKey(const ValueKey<String>('horizon_reveal_clip'));
      expect(
        tester.widget<ClipRect>(clipFinder).clipper!.getClip(const Size(200, 100)).height,
        0.0,
      );

      await tester.tap(find.text('Revelar'));
      await tester.pump();

      expect(
        tester.widget<ClipRect>(clipFinder).clipper!.getClip(const Size(200, 100)).height,
        100.0,
      );
    });
  });

  group('LivingMarginProposal', () {
    testWidgets('renders quote, copper connector, and never executes on open', (
      tester,
    ) async {
      int confirmCount = 0;
      int dismissCount = 0;

      await tester.pumpWidget(
        wrap(
          LivingMarginProposal(
            quote: 'Preciso reservar a sala amanhã cedo.',
            proposalTitle: 'Reservar a sala',
            proposalSubtitle: 'Amanhã · Escolher horário',
            onConfirm: () => confirmCount++,
            onDismiss: () => dismissCount++,
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 2));
      expect(confirmCount, 0);
      expect(dismissCount, 0);

      expect(find.text('Preciso reservar a sala amanhã cedo.'), findsOneWidget);
      expect(find.text('Reservar a sala'), findsOneWidget);

      final connector = tester.widget<Container>(
        find.byKey(const ValueKey<String>('living_margin_connector')),
      );
      expect(connector.color, const Color(0xFFE99A3D));

      await tester.tap(
        find.byKey(const ValueKey<String>('living_margin_confirm_button')),
      );
      expect(confirmCount, 1);
      expect(dismissCount, 0);

      await tester.tap(
        find.byKey(const ValueKey<String>('living_margin_dismiss_button')),
      );
      expect(confirmCount, 1);
      expect(dismissCount, 1);
    });
  });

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

  group('TraversalBridge', () {
    testWidgets('renders real state labels without advancing by timer', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(
        wrap(const TraversalBridge(state: TraversalState.sending)),
      );
      expect(find.text('Celular'), findsOneWidget);
      expect(find.text('Notebook'), findsOneWidget);
      expect(find.text('Enviando'), findsOneWidget);

      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Enviando'), findsOneWidget);
      expect(find.text('Aceito pelo notebook'), findsNothing);

      for (final entry in <TraversalState, String>{
        TraversalState.idle: 'Aguardando envio',
        TraversalState.queued: 'Na fila · Aguardando o notebook',
        TraversalState.accepted: 'Aceito pelo notebook',
        TraversalState.failed: 'Falha no envio',
      }.entries) {
        await tester.pumpWidget(wrap(TraversalBridge(state: entry.key)));
        expect(find.text(entry.value), findsOneWidget);
      }

      handle.dispose();
    });
  });
}
