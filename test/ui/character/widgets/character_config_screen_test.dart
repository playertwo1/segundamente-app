import 'dart:io';
import 'dart:typed_data';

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
    firstMessage: 'Guardei três links seus.\nQuer ver?',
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

  testWidgets(
      'shows one persona at a time and the portraits switch between them',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final page = find.byType(ListView);

    expect(
      find.descendant(of: page, matching: find.text('Curador')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: page, matching: find.text('Tradutor')),
      findsNothing,
    );
    expect(find.text('leitura, link'), findsOneWidget);
    expect(find.text('Guardei três links seus.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('persona_wheel_item_1')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: page, matching: find.text('Tradutor')),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.noTags), findsOneWidget);

    expect(find.byTooltip('Voltar'), findsOneWidget);
    // Deleting lives inside the editor only.
    expect(find.text('Excluir'), findsNothing);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('an empty list says what personas do and offers to add one',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CharacterConfigScreen(
          viewModel: CharacterViewModel(router: _FakeRouter([])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining(UserStorage.l10n.personasEmptyBody),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.addCharacter), findsOneWidget);
  });

  testWidgets('edits and saves the automatic selection interest filter',
      (tester) async {
    // Phone height: the large title takes one more line than the old bar.
    tester.view.physicalSize = const Size(2400, 2300);
    addTearDown(tester.view.reset);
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

  testWidgets('the switch changes only the persona on screen', (tester) async {
    final router = await pump(tester);
    await tester.tap(find.byKey(const ValueKey('persona_wheel_item_1')));
    await tester.pumpAndSettle();

    expect(
        find.text(UserStorage.l10n.personaJoinsConversations), findsOneWidget);
    final toggle = tester.widget<Switch>(find.byType(Switch));
    expect(toggle.value, isFalse);
    expect(toggle.activeThumbColor, AppColors.onPrimary);
    expect(toggle.activeTrackColor, AppColors.primary);
    expect(toggle.inactiveThumbColor, AppColors.textPrimary);
    expect(toggle.inactiveTrackColor, AppColors.divider);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(router.enabledCalls, [('tradutor', true)]);
  });

  testWidgets('deleting lives in the editor, is neutral and asks first',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = _FakeRouter([curador, tradutor]);
    Object? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<Object?>(
                MaterialPageRoute(
                  builder: (_) => CharacterEditPage(
                    viewModel: CharacterEditViewModel(
                      router: router,
                      character: curador,
                    ),
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('character_delete'));
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
    expect(
      tester
          .widget<TextButton>(button)
          .style
          ?.foregroundColor
          ?.resolve(<WidgetState>{}),
      AppColors.textSecondary,
    );

    await tester.tap(button);
    await tester.pumpAndSettle();
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, AppColors.surface);
    final confirm = find.widgetWithText(TextButton, UserStorage.l10n.delete);
    expect(
      tester
          .widget<TextButton>(confirm)
          .style
          ?.foregroundColor
          ?.resolve(<WidgetState>{}),
      AppColors.danger,
    );
    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();
    expect(router.deleted, isEmpty);

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(router.deleted, ['curador']);
    // Leaves without asking about unsaved changes, and tells the list.
    expect(find.byType(CharacterEditPage), findsNothing);
    expect(result, isTrue);
  });

  testWidgets(
      'editor exposes picker semantics, 48dp remove-background button, controlBorder inputs, and surface dialogs',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final tempDir = Directory.systemTemp.createTempSync('char_bg_test_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final bgFile = File('${tempDir.path}/bg.png')
      ..writeAsBytesSync(_transparentPngBytes);

    final existing = curador.copyWith(chatBackground: bgFile.path);
    final viewModel = CharacterEditViewModel(
      router: _FakeRouter([existing]),
      character: existing,
    );

    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('pt'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: CharacterEditPage(viewModel: viewModel),
        ),
      );
      await tester.pumpAndSettle();

      // Input fields use AppColors.controlBorder for default and enabled borders.
      final nameField = tester.widget<TextField>(
        find
            .descendant(
              of: find.byType(TextFormField).first,
              matching: find.byType(TextField),
            )
            .first,
      );
      expect(
        (nameField.decoration?.border as OutlineInputBorder?)?.borderSide.color,
        AppColors.controlBorder,
      );
      expect(
        (nameField.decoration?.enabledBorder as OutlineInputBorder?)
            ?.borderSide
            .color,
        AppColors.controlBorder,
      );

      // Avatar and background pickers expose button semantics.
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('character_avatar_picker')),
        ),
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
        isSemantics(
          label: UserStorage.l10n.chooseChatBackgroundImage,
          isButton: true,
          hasTapAction: true,
        ),
      );

      // Remove-background IconButton has >= 48dp hit target and tooltip.
      final removeFinder =
          find.byKey(const ValueKey('character_remove_chat_background'));
      expect(removeFinder, findsOneWidget);
      final removeButton = tester.widget<IconButton>(removeFinder);
      expect(removeButton.tooltip, UserStorage.l10n.removeImageTooltip);
      final removeSize = tester.getSize(removeFinder);
      expect(removeSize.width, greaterThanOrEqualTo(48));
      expect(removeSize.height, greaterThanOrEqualTo(48));

      // Tapping remove clears the background cleanly.
      await tester.tap(removeFinder);
      await tester.pumpAndSettle();
      expect(removeFinder, findsNothing);
      expect(
        find.text(UserStorage.l10n.chooseChatBackgroundImage),
        findsOneWidget,
      );

      // World entry and memory entry dialogs use AppColors.surface.
      final addButtons = find.byTooltip(UserStorage.l10n.addTooltip);
      expect(addButtons, findsNWidgets(2));

      await tester.tap(addButtons.first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
        AppColors.surface,
      );
      await tester.tap(find.text(UserStorage.l10n.cancel));
      await tester.pumpAndSettle();

      await tester.tap(addButtons.last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
        AppColors.surface,
      );
      await tester.tap(find.text(UserStorage.l10n.cancel));
      await tester.pumpAndSettle();
    } finally {
      handle.dispose();
    }
  });
}

final Uint8List _transparentPngBytes = Uint8List.fromList(const <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.characters);

  final List<CharacterModel> characters;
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
      const Ok(CharacterEditorData(worldEntries: [], memoryEntries: []));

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
