import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_editor.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/character/view_models/character_edit_viewmodel.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/ui/character/widgets/character_config_screen.dart';
import 'package:memex/ui/character/widgets/persona_weekly_metrics_card.dart';
import 'package:memex/ui/character/widgets/persona_why_received_sheet.dart';
import 'package:memex/ui/character/widgets/tavern_import_screen.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(420, 900),
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(body: child),
      ),
    );
  }

  testWidgets('PersonaWhyReceivedSheet shows branches and requires explicit tap',
      (tester) async {
    var usefulTapped = false;
    var muteTapped = false;

    await tester.pumpWidget(
      wrap(
        PersonaWhyReceivedSheet(
          personaName: 'Lia',
          reason: 'A pauta vence hoje',
          sourceRefs: const ['Tarefa 09:30', 'Nota de ontem'],
          onMarkUseful: () => usefulTapped = true,
          onDoNotSuggestAgain: () => muteTapped = true,
        ),
      ),
    );

    expect(find.byType(ConstellationLinks), findsOneWidget);
    expect(find.text('Tarefa 09:30'), findsOneWidget);
    expect(usefulTapped, isFalse);
    expect(muteTapped, isFalse);

    await tester.tap(find.byKey(const ValueKey('persona_why_received_useful')));
    await tester.pump();
    expect(usefulTapped, isTrue);

    await tester.tap(find.byKey(const ValueKey('persona_why_received_mute')));
    await tester.pump();
    expect(muteTapped, isTrue);
  });

  testWidgets('PersonaWeeklyMetricsCard distinguishes no sample from zero',
      (tester) async {
    await tester.pumpWidget(
      wrap(const PersonaWeeklyMetricsCard(personaName: 'Lia')),
    );
    expect(find.byKey(const ValueKey('persona_weekly_no_sample')), findsOneWidget);
    expect(find.byKey(const ValueKey('persona_weekly_evidence_links')), findsNothing);

    var adjusted = false;
    await tester.pumpWidget(
      wrap(
        PersonaWeeklyMetricsCard(
          personaName: 'Lia',
          sentCount: 3,
          usefulCount: 2,
          dismissedCount: 1,
          onAdjustFrequency: () => adjusted = true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('persona_weekly_no_sample')), findsNothing);
    expect(find.byKey(const ValueKey('persona_weekly_evidence_links')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('persona_weekly_adjust_frequency')));
    await tester.pump();
    expect(adjusted, isTrue);
  });

  testWidgets('CharacterConfigScreen renders PersonaWheel and editor shows limits banner',
      (tester) async {
    final lia = CharacterModel(
      id: 'lia',
      name: 'Lia',
      tags: const ['org'],
      persona: 'direta',
      enabled: true,
    );
    final tom = CharacterModel(
      id: 'tom',
      name: 'Tom',
      tags: const ['foco'],
      persona: 'calmo',
      enabled: true,
    );
    final router = _FakeRouter([lia, tom]);
    final vm = CharacterViewModel(router: router);
    await vm.loadCharacters();

    await tester.pumpWidget(wrap(CharacterConfigScreen(viewModel: vm)));
    await tester.pump();
    expect(find.byType(PersonaWheel), findsOneWidget);
    expect(find.text('Seleção local: Lia'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('persona_wheel_item_1')));
    await tester.pump();
    expect(find.text('Seleção local: Tom'), findsOneWidget);

    final editVm = CharacterEditViewModel(router: router, character: lia);
    await tester.pumpWidget(wrap(CharacterEditPage(viewModel: editVm)));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('character_role_limits_banner')),
      findsOneWidget,
    );
  });

  testWidgets('TavernImportScreen obscures external instructions with PrivacyCurtain',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        TavernImportScreen(
          filePathPicker: () async => '/tmp/lia.json',
          previewLoader: (_) async => {
            'name': 'Lia',
            'tags': ['calma'],
            'persona_preview': 'Instruções externas confidenciais',
            'world_entries_count': 0,
          },
          userIdLoader: () async => 'u1',
          conflictDetector: (_, __) async => {'has_conflict': false},
        ),
        disableAnimations: true,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(UserStorage.l10n.pickCharacterFile));
    await tester.pumpAndSettle();

    final curtainBefore = tester.widget<PrivacyCurtain>(
      find.byKey(const ValueKey('tavern_import_privacy_curtain')),
    );
    expect(curtainBefore.obscured, isTrue);

    await tester.tap(find.byKey(const ValueKey('tavern_import_curtain_toggle')));
    await tester.pump();

    final curtainAfter = tester.widget<PrivacyCurtain>(
      find.byKey(const ValueKey('tavern_import_privacy_curtain')),
    );
    expect(curtainAfter.obscured, isFalse);
  });
}

class _FakeRouter implements MemexRouter {
  _FakeRouter(this.characters);
  final List<CharacterModel> characters;

  @override
  Future<Result<List<CharacterModel>>> fetchCharacters() async =>
      Ok(List.of(characters));

  @override
  Future<Result<CharacterEditorData>> loadCharacterEditor(
    CharacterModel character,
  ) async =>
      const Ok(CharacterEditorData(worldEntries: [], memoryEntries: []));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
