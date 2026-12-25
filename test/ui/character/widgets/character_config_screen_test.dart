import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_editor.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/character/view_models/character_edit_viewmodel.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/ui/character/widgets/character_config_screen.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  final curador = CharacterModel(
    id: 'curador',
    name: 'Curador',
    tags: const ['leitura', 'link'],
    persona: 'x',
    enabled: true,
    avatar: 'asset://characters/curador.png',
  );
  final tradutor = CharacterModel(
    id: 'tradutor',
    name: 'Tradutor',
    tags: const [],
    persona: 'x',
    enabled: false,
    avatar: 'asset://characters/tradutor.png',
  );

  Future<_FakeRouter> pump(WidgetTester tester) async {
    final router = _FakeRouter([curador, tradutor]);
    final viewModel = CharacterViewModel(router: router);
    await viewModel.loadCharacters();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: CharacterConfigScreen(viewModel: viewModel),
      ),
    );
    await tester.pump();
    return router;
  }

  testWidgets('loads a replacement ViewModel, as after the route rebuilds',
      (tester) async {
    final router = _FakeRouter([curador, tradutor]);
    Widget app(CharacterViewModel vm) => MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: CharacterConfigScreen(viewModel: vm),
        );

    await tester.pumpWidget(app(CharacterViewModel(router: router)));
    await tester.pump();
    expect(
      find.descendant(
          of: find.byType(ListView), matching: find.text('Curador')),
      findsOneWidget,
    );

    await tester.pumpWidget(app(CharacterViewModel(router: router)));
    await tester.pump();
    await tester.pump();
    expect(
      find.descendant(
          of: find.byType(ListView), matching: find.text('Curador')),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.noCharacters), findsNothing);
  });

  testWidgets('lists characters as open rows with a labelled back arrow',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(
      find.descendant(
          of: find.byType(ListView), matching: find.text('Curador')),
      findsOneWidget,
    );
    expect(
      find.descendant(
          of: find.byType(ListView), matching: find.text('Tradutor')),
      findsOneWidget,
    );
    expect(find.text('leitura  ·  link'), findsOneWidget);
    expect(find.text(UserStorage.l10n.noTags), findsOneWidget);

    // Open list: no repeated panel with a shadow behind each character.
    final shadowed = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.boxShadow != null && d.boxShadow!.isNotEmpty);
    expect(shadowed, isEmpty);

    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(AppBackButton)),
      isSemantics(label: 'Voltar', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });

  testWidgets('delete is a 48dp neutral action, not a red one', (tester) async {
    await pump(tester);

    final button = find.byKey(const ValueKey('character_delete_curador'));
    expect(button, findsOneWidget);
    final size = tester.getSize(button);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));

    final text = tester.widget<Text>(
      find.descendant(of: button, matching: find.text('Excluir')),
    );
    final color =
        DefaultTextStyle.of(tester.element(find.text('Excluir').first))
            .style
            .color;
    expect(text.style?.color, isNot(Colors.red[300]));
    expect(color, isNot(Colors.red[300]));
    expect(AppColors.textSecondary, isNot(Colors.red[300]));
  });

  testWidgets('edits and saves the automatic selection interest filter',
      (tester) async {
    final existing = curador.copyWith(
      interestFilter: 'artigos, livros e referências',
    );
    final router = _FakeRouter([existing]);
    final viewModel = CharacterEditViewModel(
      router: router,
      character: existing,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: CharacterEditPage(viewModel: viewModel),
      ),
    );
    await tester.pumpAndSettle();

    final filter = find.byKey(const ValueKey('character_interest_filter'));
    expect(filter, findsOneWidget);
    expect(
      tester.widget<TextFormField>(filter).controller!.text,
      'artigos, livros e referências',
    );

    await tester.ensureVisible(filter);
    await tester.enterText(filter, 'decisões e arquitetura');
    await tester.tap(find.text(UserStorage.l10n.save));
    await tester.pumpAndSettle();

    expect(router.savedDraft?.interestFilter, 'decisões e arquitetura');
  });

  testWidgets('entry delete buttons are neutral 48dp targets with a label',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final viewModel = CharacterEditViewModel(router: _FakeRouter([]))
      ..worldEntries = [
        {
          'content': 'Mundo',
          'keys': ['a'],
          'comment': 'c'
        }
      ]
      ..memoryEntries = [
        {'label': 'Memoria', 'content': 'm'}
      ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: CharacterEditPage(viewModel: viewModel),
      ),
    );
    await tester.pump();

    final buttons = find.widgetWithIcon(IconButton, Icons.delete_outline);
    expect(buttons, findsNWidgets(2));
    for (final b in buttons.evaluate()) {
      final button = b.widget as IconButton;
      expect(button.tooltip, 'Excluir');
      expect(button.color, AppColors.textTertiary);
      final size = tester.getSize(find.byWidget(button));
      expect(size.shortestSide, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('the switch toggles a character and delete asks first',
      (tester) async {
    final router = await pump(tester);

    await tester.tap(find.byType(Switch).last);
    await tester.pump();
    expect(router.enabledCalls, [('tradutor', true)]);

    await tester.tap(find.byKey(const ValueKey('character_delete_curador')));
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.confirmDelete), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();
    expect(router.deleted, isEmpty);

    await tester.tap(find.byKey(const ValueKey('character_delete_curador')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Excluir').last);
    await tester.pumpAndSettle();
    expect(router.deleted, ['curador']);
    expect(find.text('Curador'), findsNothing);
  });

  testWidgets(
      'switch thumb tokens and delete dialog surface/danger meet WCAG tokens',
      (tester) async {
    await pump(tester);

    final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches, hasLength(2));
    for (final sw in switches) {
      expect(sw.activeThumbColor, AppColors.onPrimary);
      expect(sw.inactiveThumbColor, AppColors.textPrimary);
    }

    await tester.tap(find.byKey(const ValueKey('character_delete_curador')));
    await tester.pumpAndSettle();

    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, AppColors.surface);

    final confirmDelete = tester.widget<TextButton>(
      find.widgetWithText(TextButton, UserStorage.l10n.delete).last,
    );
    expect(
      confirmDelete.style?.foregroundColor?.resolve(<WidgetState>{}),
      AppColors.danger,
    );
  });

  testWidgets(
      'character edit uses controlBorder, 48dp remove-background button, and picker Semantics',
      (tester) async {
    final handle = tester.ensureSemantics();
    final tempDir = Directory.systemTemp.createTempSync('char_bg_test_');
    final bgFile = File('${tempDir.path}/bg.png')
      ..writeAsBytesSync(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
      ]);
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final existing = curador.copyWith(chatBackground: bgFile.path);
    final viewModel = CharacterEditViewModel(
      router: _FakeRouter(
        [existing],
        editorData: const CharacterEditorData(
          worldEntries: [
            {
              'content': 'Mundo',
              'keys': ['a'],
              'comment': 'c',
            },
          ],
          memoryEntries: [
            {'label': 'Memoria', 'content': 'm'},
          ],
        ),
      ),
      character: existing,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: CharacterEditPage(viewModel: viewModel),
      ),
    );
    await tester.pumpAndSettle();

    // Verify input border uses AppColors.controlBorder.
    final textField = tester.widget<TextField>(find.byType(TextField).first);
    final enabledBorder =
        textField.decoration?.enabledBorder as OutlineInputBorder;
    final defaultBorder = textField.decoration?.border as OutlineInputBorder;
    expect(enabledBorder.borderSide.color, AppColors.controlBorder);
    expect(defaultBorder.borderSide.color, AppColors.controlBorder);

    // Verify avatar & background picker Semantics.
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey('character_avatar_picker'))),
      isSemantics(
        label: UserStorage.l10n.chooseAvatar,
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(
        find.byKey(const ValueKey('character_chat_background_picker')),
      ),
      matchesSemantics(
        label: UserStorage.l10n.chooseChatBackgroundImage,
        isButton: true,
        hasTapAction: true,
      ),
    );

    // Verify remove-background button is a 48x48dp IconButton with tooltip.
    final removeBtnFinder =
        find.byKey(const ValueKey('character_remove_chat_background'));
    expect(removeBtnFinder, findsOneWidget);
    final removeBtn = tester.widget<IconButton>(removeBtnFinder);
    expect(removeBtn.tooltip, UserStorage.l10n.removeChatBackgroundImage);
    final size = tester.getSize(removeBtnFinder);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    // Verify world entry and memory dialogs use AppColors.surface.
    await tester.tap(find.byTooltip(UserStorage.l10n.editWorldEntry));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      AppColors.surface,
    );
    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(UserStorage.l10n.editMemory));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      AppColors.surface,
    );
    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();

    handle.dispose();
  });
}

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(
    this.characters, {
    this.editorData =
        const CharacterEditorData(worldEntries: [], memoryEntries: []),
  });

  final List<CharacterModel> characters;
  final CharacterEditorData editorData;
  final enabledCalls = <(String, bool)>[];
  final deleted = <String>[];
  CharacterDraft? savedDraft;

  @override
  Future<Result<List<CharacterModel>>> fetchCharacters() async =>
      Ok(List.of(characters));

  @override
  Future<Result<bool>> setCharacterEnabled(String id, bool enabled) async {
    enabledCalls.add((id, enabled));
    return const Ok(true);
  }

  @override
  Future<Result<bool>> deleteCharacter(String id) async {
    deleted.add(id);
    return const Ok(true);
  }

  @override
  Future<Result<CharacterEditorData>> loadCharacterEditor(
    CharacterModel character,
  ) async =>
      Ok(editorData);

  @override
  Future<Result<CharacterModel>> saveCharacterDraft(
    CharacterDraft draft,
  ) async {
    savedDraft = draft;
    final character = characters.firstWhere((c) => c.id == draft.characterId);
    return Ok(character.copyWith(
      name: draft.name,
      tags: draft.tags,
      persona: draft.persona,
      interestFilter: draft.interestFilter,
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
