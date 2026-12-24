import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';

void main() {
  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(360, 780),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('EventTrailIndicator', () {
    testWidgets('renders stages with copper and muted connectors and semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(
          const EventTrailIndicator(
            stages: ['Enviado', 'Na fila', 'Aceito'],
            activeIndex: 1,
          ),
        ),
      );

      expect(find.text('Enviado'), findsOneWidget);
      expect(find.text('Na fila'), findsOneWidget);
      expect(find.text('Aceito'), findsOneWidget);

      final firstConnector = tester.widget<Container>(
        find.byKey(const ValueKey<String>('event_trail_connector_0')),
      );
      final secondConnector = tester.widget<Container>(
        find.byKey(const ValueKey<String>('event_trail_connector_1')),
      );
      expect(firstConnector.color, const Color(0xFFE99A3D));
      expect(secondConnector.color, const Color(0xFF33312E));

      expect(
        find.bySemanticsLabel('Etapa 2 de 3: Na fila'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('never auto-advances stages over time', (tester) async {
      await tester.pumpWidget(
        wrap(
          const EventTrailIndicator(
            stages: ['Origem', 'Processo', 'Retorno'],
            activeIndex: 0,
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 10));

      final firstConnector = tester.widget<Container>(
        find.byKey(const ValueKey<String>('event_trail_connector_0')),
      );
      expect(firstConnector.color, const Color(0xFF33312E));
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    });

    testWidgets('marks all stages complete when activeIndex equals length', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(
          const EventTrailIndicator(
            stages: ['Enviado', 'Aceito'],
            activeIndex: 2,
          ),
        ),
      );

      final connector = tester.widget<Container>(
        find.byKey(const ValueKey<String>('event_trail_connector_0')),
      );
      expect(connector.color, const Color(0xFFE99A3D));
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      expect(
        find.bySemanticsLabel('Concluído: 2 de 2 etapas (Aceito)'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('PrivacyCurtain', () {
    testWidgets('obscures child with #141312 mask and label when obscured=true', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(
          const PrivacyCurtain(
            obscured: true,
            label: 'Dados sensíveis ocultos',
            child: Text('Segredo local'),
          ),
        ),
      );

      final opacityWidget = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('privacy_curtain_opacity')),
      );
      expect(opacityWidget.opacity, 1.0);
      expect(opacityWidget.duration, const Duration(milliseconds: 210));

      final mask = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey<String>('privacy_curtain_mask')),
      );
      final decoration = mask.decoration as BoxDecoration;
      expect(decoration.color, const Color(0xFF141312));

      expect(find.text('Dados sensíveis ocultos'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reveals child when obscured=false', (tester) async {
      await tester.pumpWidget(
        wrap(
          const PrivacyCurtain(
            obscured: false,
            child: Text('Conteúdo visível'),
          ),
        ),
      );

      final opacityWidget = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('privacy_curtain_opacity')),
      );
      expect(opacityWidget.opacity, 0.0);
      expect(find.text('Conteúdo visível'), findsOneWidget);
    });

    testWidgets('uses Duration.zero when disableAnimations is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const PrivacyCurtain(
            obscured: true,
            child: Text('Texto'),
          ),
          disableAnimations: true,
        ),
      );

      final opacityWidget = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey<String>('privacy_curtain_opacity')),
      );
      expect(opacityWidget.duration, Duration.zero);
    });
  });

  group('ConstellationLinks', () {
    testWidgets('renders RepaintBoundary, CustomPaint and accessible text list', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrap(
          const ConstellationLinks(
            centerLabel: 'Ar livre',
            labels: ['Parque', 'Lago', 'Trilha'],
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('constellation_repaint_boundary')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('constellation_custom_paint')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('constellation_text_list')),
        findsOneWidget,
      );

      expect(find.text('Ar livre'), findsOneWidget);
      expect(find.text('Parque'), findsOneWidget);
      expect(find.text('Lago'), findsOneWidget);
      expect(find.text('Trilha'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Tema central: Ar livre. Fontes ligadas: Parque, Lago, Trilha',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
