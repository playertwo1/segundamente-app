import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/character/widgets/tavern_import_screen.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/utils/user_storage.dart';

Map<String, dynamic> _samplePreview() => {
      'name': 'Aria',
      'tags': ['calm', 'editorial'],
      'persona_preview': '## Identity\nThoughtful writing partner.',
      'first_message': 'Hello there.',
      'system_prompt_override': '',
      'post_history_instructions': '',
      'mes_example': '',
      'world_entries_count': 2,
    };

CharacterModel _sampleCharacter() => CharacterModel(
      id: 'aria_1',
      name: 'Aria',
      tags: const ['calm', 'editorial'],
      persona: '## Identity\nThoughtful writing partner.',
      enabled: true,
    );

Widget _wrapApp(Widget home) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

void main() {
  setUpAll(() async {
    await UserStorage.initL10n();
  });

  testWidgets('empty state renders enabled picker buttons and allows pop',
      (tester) async {
    await tester.pumpWidget(_wrapApp(const TavernImportScreen()));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.supportedFormats), findsOneWidget);
    expect(find.text(UserStorage.l10n.selectFromAlbum), findsOneWidget);
    expect(find.text(UserStorage.l10n.pickCharacterFile), findsOneWidget);

    final albumButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.selectFromAlbum),
        matching: find.byType(OutlinedButton),
      ),
    );
    final fileButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.pickCharacterFile),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(albumButton.onPressed, isNotNull);
    expect(fileButton.onPressed, isNotNull);

    expect(
        find.byKey(const ValueKey('tavern_import_error_card')), findsNothing);
    expect(
      find.byKey(const ValueKey('tavern_import_preview_card')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('tavern_import_conflict_warning')),
      findsNothing,
    );
    expect(find.text(UserStorage.l10n.confirmImport), findsNothing);

    final popScope = tester.widget<PopScope>(find.byType(PopScope));
    expect(popScope.canPop, isTrue);
  });

  testWidgets('loading state disables both picker buttons until preview ends',
      (tester) async {
    final previewCompleter = Completer<Map<String, dynamic>>();

    await tester.pumpWidget(
      _wrapApp(
        TavernImportScreen(
          filePathPicker: () async => '/tmp/aria.json',
          previewLoader: (_) => previewCompleter.future,
          userIdLoader: () async => 'u1',
          conflictDetector: (_, __) async => {'has_conflict': false},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(UserStorage.l10n.pickCharacterFile));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    final albumButtonWhileLoading = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.selectFromAlbum),
        matching: find.byType(OutlinedButton),
      ),
    );
    final fileButtonWhileLoading = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.repickFile),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(albumButtonWhileLoading.onPressed, isNull);
    expect(fileButtonWhileLoading.onPressed, isNull);

    previewCompleter.complete(_samplePreview());
    await tester.pumpAndSettle();

    final albumButtonAfter = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.selectFromAlbum),
        matching: find.byType(OutlinedButton),
      ),
    );
    final fileButtonAfter = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.repickFile),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(albumButtonAfter.onPressed, isNotNull);
    expect(fileButtonAfter.onPressed, isNotNull);
  });

  testWidgets(
      'error state uses AppColors.danger tokens and dismiss button clears banner',
      (tester) async {
    await tester.pumpWidget(
      _wrapApp(
        TavernImportScreen(
          filePathPicker: () async => '/tmp/corrupt.json',
          previewLoader: (_) async =>
              throw ArgumentError('Invalid card: missing name'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(UserStorage.l10n.pickCharacterFile));
    await tester.pumpAndSettle();

    final errorCardFinder =
        find.byKey(const ValueKey('tavern_import_error_card'));
    expect(errorCardFinder, findsOneWidget);

    final errorContainer = tester.widget<Container>(errorCardFinder);
    final decoration = errorContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.danger.withValues(alpha: 0.12));
    expect(
      decoration.border,
      Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
    );
    expect(decoration.boxShadow, isNull);

    final errorIcon = tester.widget<Icon>(
      find.descendant(
        of: errorCardFinder,
        matching: find.byIcon(Icons.error_outline),
      ),
    );
    expect(errorIcon.color, AppColors.danger);

    final errorText = tester.widget<Text>(
      find.descendant(
        of: errorCardFinder,
        matching: find.textContaining('Invalid card: missing name'),
      ),
    );
    expect(errorText.style?.color, AppColors.danger);

    await tester.tap(find.byKey(const ValueKey('tavern_import_error_dismiss')));
    await tester.pumpAndSettle();

    expect(errorCardFinder, findsNothing);
  });

  testWidgets(
      'preview card has no BoxShadow and conflict warning uses AppColors.warning tokens',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapApp(
        TavernImportScreen(
          galleryPathPicker: (_) async => '/tmp/aria.png',
          previewLoader: (_) async => _samplePreview(),
          userIdLoader: () async => 'u1',
          conflictDetector: (_, __) async => {
            'has_conflict': true,
            'same_name_characters': [
              {'id': 'existing_1', 'name': 'Aria'},
            ],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(UserStorage.l10n.selectFromAlbum));
    await tester.pumpAndSettle();

    final previewFinder =
        find.byKey(const ValueKey('tavern_import_preview_card'));
    expect(previewFinder, findsOneWidget);
    final previewContainer = tester.widget<Container>(previewFinder);
    final previewDecoration = previewContainer.decoration! as BoxDecoration;
    expect(previewDecoration.boxShadow, isNull);
    expect(previewDecoration.color, AppColors.cardBackground);

    final conflictFinder =
        find.byKey(const ValueKey('tavern_import_conflict_warning'));
    expect(conflictFinder, findsOneWidget);
    final conflictContainer = tester.widget<Container>(conflictFinder);
    final conflictDecoration = conflictContainer.decoration! as BoxDecoration;
    expect(conflictDecoration.color, AppColors.warningSurface);
    expect(
        conflictDecoration.border, Border.all(color: AppColors.warningBorder));
    expect(conflictDecoration.boxShadow, isNull);

    final warningIcon = tester.widget<Icon>(
      find.descendant(
        of: conflictFinder,
        matching: find.byIcon(Icons.warning_amber_rounded),
      ),
    );
    expect(warningIcon.color, AppColors.warning);

    final warningText = tester.widget<Text>(
      find.descendant(
        of: conflictFinder,
        matching: find.byType(Text),
      ),
    );
    expect(warningText.style?.color, AppColors.warning);
  });

  testWidgets(
      'importing state disables pickers, uses AppColors.onPrimary spinner, and blocks pop until complete',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final importCompleter = Completer<CharacterModel>();
    CharacterModel? poppedResult;

    await tester.pumpWidget(
      _wrapApp(
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  poppedResult =
                      await Navigator.of(context).push<CharacterModel>(
                    MaterialPageRoute(
                      builder: (_) => TavernImportScreen(
                        filePathPicker: () async => '/tmp/aria.json',
                        previewLoader: (_) async => _samplePreview(),
                        userIdLoader: () async => 'u1',
                        conflictDetector: (_, __) async =>
                            {'has_conflict': false},
                        importer: ({
                          required String userId,
                          required String filePath,
                          required bool setPrimaryCompanion,
                        }) =>
                            importCompleter.future,
                      ),
                    ),
                  );
                },
                child: const Text('Open import'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open import'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(UserStorage.l10n.pickCharacterFile));
    await tester.pumpAndSettle();

    final importButtonFinder = find.ancestor(
      of: find.text(UserStorage.l10n.confirmImport),
      matching: find.byType(ElevatedButton),
    );
    await tester.ensureVisible(importButtonFinder);
    await tester.pumpAndSettle();

    await tester.tap(importButtonFinder);
    await tester.pump();

    // Both pickers disabled while importing.
    final albumButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.selectFromAlbum),
        matching: find.byType(OutlinedButton),
      ),
    );
    final fileButton = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text(UserStorage.l10n.repickFile),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(albumButton.onPressed, isNull);
    expect(fileButton.onPressed, isNull);

    // Import button disabled and spinner uses AppColors.onPrimary.
    final importButton = tester.widget<ElevatedButton>(
      find.byType(ElevatedButton),
    );
    expect(importButton.onPressed, isNull);

    final spinner = tester.widget<CircularProgressIndicator>(
      find.descendant(
        of: find.byType(ElevatedButton),
        matching: find.byType(CircularProgressIndicator),
      ),
    );
    expect(spinner.color, AppColors.onPrimary);

    // PopScope blocks both system back and AppBackButton while importing.
    final popScope = tester.widget<PopScope>(find.byType(PopScope));
    expect(popScope.canPop, isFalse);

    await tester.tap(find.byType(AppBackButton));
    await tester.pump();
    expect(find.byType(TavernImportScreen), findsOneWidget);

    await Navigator.of(
      tester.element(find.byType(TavernImportScreen)),
    ).maybePop();
    await tester.pump();
    expect(find.byType(TavernImportScreen), findsOneWidget);

    // Completing import pops with the created CharacterModel.
    final expected = _sampleCharacter();
    importCompleter.complete(expected);
    await tester.pumpAndSettle();

    expect(find.byType(TavernImportScreen), findsNothing);
    expect(poppedResult?.id, expected.id);
    expect(poppedResult?.name, expected.name);
  });
}
