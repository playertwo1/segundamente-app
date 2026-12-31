import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/ui/character/view_models/character_edit_viewmodel.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });
  final character = CharacterModel(
    id: 'friend',
    name: '小安',
    tags: const [],
    persona: '温柔的朋友',
    enabled: true,
  );

  test('loads characters and reports failures explicitly', () async {
    final router = _FakeMemexRouter(characters: [character]);
    final viewModel = CharacterViewModel(router: router);

    expect(await viewModel.loadCharacters(), isTrue);
    expect(viewModel.characters, [character]);

    router.fetchError = StateError('load failed');
    expect(await viewModel.loadCharacters(), isFalse);
    expect(viewModel.characters, [character]);
    expect(viewModel.errorMessage, contains('load failed'));
  });

  test('does not update enabled state when persistence fails', () async {
    final router = _FakeMemexRouter(characters: [character]);
    final viewModel = CharacterViewModel(router: router);
    await viewModel.loadCharacters();
    router.enabledError = StateError('write failed');

    expect(await viewModel.setCharacterEnabled(character, false), isFalse);
    expect(viewModel.characters.single.enabled, isTrue);
    expect(viewModel.errorMessage, contains('write failed'));
  });

  test('does not update enabled state when persist returns false', () async {
    final router = _FakeMemexRouter(characters: [character]);
    final viewModel = CharacterViewModel(router: router);
    await viewModel.loadCharacters();
    router.enabledResult = const Ok(false);

    expect(await viewModel.setCharacterEnabled(character, false), isFalse);
    expect(viewModel.characters.single.enabled, isTrue);
    expect(viewModel.errorMessage, UserStorage.l10n.unknownError);
  });

  test('the editor reports a delete as done only when it succeeded', () async {
    final router = _FakeMemexRouter(characters: [character]);
    final viewModel =
        CharacterEditViewModel(router: router, character: character);
    router.deleteResult = const Ok(false);

    expect(await viewModel.delete(), isFalse);
    expect(viewModel.errorMessage, UserStorage.l10n.unknownError);
    expect(viewModel.isDeleting, isFalse);

    router.deleteResult = const Ok(true);
    expect(await viewModel.delete(), isTrue);
    expect(viewModel.errorMessage, isNull);
  });
}

class _FakeMemexRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeMemexRouter({required this.characters});

  final List<CharacterModel> characters;
  Object? fetchError;
  Object? enabledError;
  Result<bool> enabledResult = const Ok(true);
  Result<bool> deleteResult = const Ok(true);

  @override
  Future<Result<List<CharacterModel>>> fetchCharacters() async {
    final error = fetchError;
    return error == null
        ? Ok(characters)
        : Error<List<CharacterModel>>(error, StackTrace.current);
  }

  @override
  Future<Result<bool>> setCharacterEnabled(
    String characterId,
    bool enabled,
  ) async {
    final error = enabledError;
    return error == null
        ? enabledResult
        : Error<bool>(error, StackTrace.current);
  }

  @override
  Future<Result<bool>> deleteCharacter(String characterId) async {
    return deleteResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
