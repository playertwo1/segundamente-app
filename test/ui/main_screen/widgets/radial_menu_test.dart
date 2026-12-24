import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/shortcut_item.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/main_screen/widgets/radial_menu.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  testWidgets(
      'quick record: dark veil, amber mic hub, live transcript and cancel',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            RadialMenu(
              items: const [],
              center: const Offset(300, 600),
              visible: true,
              onItemSelected: (_) {},
              onCancel: () {},
              transcriptText: 'Amanhã quero caminhar cedo',
            ),
          ],
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    final hub = tester.widget<Container>(find
        .ancestor(
            of: find.byIcon(Icons.mic_none), matching: find.byType(Container))
        .first);
    final deco = hub.decoration! as BoxDecoration;
    expect(deco.color, AppColors.primary);
    expect(deco.boxShadow, isNull);
    expect(tester.widget<Icon>(find.byIcon(Icons.mic_none)).color,
        AppColors.onPrimary);

    expect(find.textContaining('Amanhã quero caminhar cedo'), findsOneWidget);
    expect(find.text(UserStorage.l10n.cancel), findsOneWidget);

    // The veil darkens the screen instead of washing it white.
    final veils = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) => c.color != null && c.color!.a > 0.5);
    expect(veils.every((c) => c.color!.r < 0.1), isTrue);
    expect(veils, isNotEmpty);
  });

  testWidgets('respects disableAnimations by jumping directly to final state',
      (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                RadialMenu(
                  items: const [],
                  center: const Offset(300, 600),
                  visible: true,
                  onItemSelected: (_) {},
                  onCancel: () {},
                  transcriptText: 'Sem animação',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // Single frame pump (no 400ms advance): must already be at full opacity/scale.
    await tester.pump();

    final state = tester.state<RadialMenuState>(find.byType(RadialMenu));
    expect(state.mounted, isTrue);

    final opacities = tester.widgetList<Opacity>(find.byType(Opacity));
    expect(opacities, isNotEmpty);
    for (final opacity in opacities) {
      expect(opacity.opacity, 1.0);
    }

    final veils = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) => c.color != null && c.color!.a > 0.8);
    expect(veils, isNotEmpty);
  });

  testWidgets(
      'renders shortcut items on arc with gesture/a11y selection and hides spinner when calibrating under disableAnimations',
      (tester) async {
    ShortcutItem? selected;
    const shortcuts = [
      ShortcutItem(id: '1', name: 'Nota', content: 'Anotar ideia'),
      ShortcutItem(id: '2', name: 'Tarefa', content: 'Criar tarefa'),
    ];

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                RadialMenu(
                  items: shortcuts,
                  center: const Offset(300, 600),
                  visible: true,
                  isCalibrating: true,
                  onItemSelected: (item) => selected = item,
                  onCancel: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // No spinner when disableAnimations is true during calibration.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);

    // Shortcut items are rendered on the arc with >=48dp height and semantics.
    final firstChip = find.byKey(const ValueKey('radial_menu_item_Anotar ideia'));
    final secondChip = find.byKey(const ValueKey('radial_menu_item_Criar tarefa'));
    expect(firstChip, findsOneWidget);
    expect(secondChip, findsOneWidget);
    expect(tester.getSize(firstChip).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('Anotar ideia'), findsOneWidget);

    // Selecting via tap/accessibility invokes onItemSelected with that ShortcutItem.
    await tester.tap(firstChip);
    await tester.pump();
    expect(selected?.id, '1');

    // Selecting via arc gesture (handleUpdate + handleRelease) selects the second item.
    final secondCenter = tester.getCenter(secondChip);
    final state = tester.state<RadialMenuState>(find.byType(RadialMenu));
    state.handleUpdate(secondCenter);
    await tester.pump();
    state.handleRelease();
    await tester.pump();
    expect(selected?.id, '2');
  });

  testWidgets(
      'accessible non-voice radial entry shows shortcuts and list action without mic state',
      (tester) async {
    var viewAsListCalled = false;
    const shortcuts = [
      ShortcutItem(id: '1', name: 'Nota', content: 'Anotar ideia'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              RadialMenu(
                items: shortcuts,
                center: const Offset(300, 600),
                visible: true,
                isVoiceActive: false,
                onItemSelected: (_) {},
                onCancel: () {},
                onViewAsList: () => viewAsListCalled = true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.mic_none), findsNothing);
    expect(find.byIcon(Icons.bolt_rounded), findsOneWidget);
    expect(find.text(UserStorage.l10n.releaseToSend), findsNothing);
    expect(find.text(UserStorage.l10n.horizonteShortcutsListTitle), findsOneWidget);
    expect(
      find.byKey(const ValueKey('radial_menu_item_Anotar ideia')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('radial_menu_view_as_list')));
    await tester.pump();
    expect(viewAsListCalled, isTrue);
  });
}
