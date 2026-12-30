import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/character_selection_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/default_character_text_v6.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations_ext_en.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    tempRoot = await Directory.systemTemp.createTemp('memex_char_seed_');
    await FileSystemService.init(tempRoot.path);
    await EventBusService.instance.connect();
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  group('seed 7 default text refresh', () {
    final pt = _defaultsById(AppLocalizationsExtPt().defaultCharacters);
    final en = _defaultsById(AppLocalizationsExtEn().defaultCharacters);
    FileSystemService fileSystem() => FileSystemService.instance;

    Future<(String, String)> install(
      Map<String, Map<String, dynamic>> files,
    ) async {
      final userId = 'v7_${DateTime.now().microsecondsSinceEpoch}';
      final charsPath = CharacterService.instance.getCharactersPath(userId);
      await Directory(charsPath).create(recursive: true);
      await File(p.join(charsPath, '.characters_seed_version'))
          .writeAsString('6');
      for (final entry in files.entries) {
        // JSON is valid YAML and keeps a CR as an escape.
        await File(p.join(charsPath, '${entry.key}.yaml'))
            .writeAsString(jsonEncode(entry.value));
      }
      return (userId, charsPath);
    }

    Future<CharacterModel?> load(String userId, String id) =>
        CharacterService.instance
            .getCharacter(userId, id, returnPlaceholder: false);

    test('the fixtures are texts that seed 6 really shipped', () {
      for (final (language, fixtures) in [('pt', _oldPt), ('en', _oldEn)]) {
        for (final entry in fixtures.entries) {
          for (final field in entry.value.entries) {
            expect(
              previousDefaultTextHashes[language]![entry.key]![field.key],
              contains(_hash(field.value)),
              reason: '$language ${entry.key} ${field.key}',
            );
          }
        }
      }
    });

    for (final (language, old, fresh) in [
      ('pt', _oldPt, pt),
      ('en', _oldEn, en),
    ]) {
      test('updates an untouched $language profile in the same language',
          () async {
        // The app locale in tests differs from at least one of the two.
        final (userId, _) = await install({
          'escuta_atenta': {..._profile(old['escuta_atenta']!)},
        });

        final character = await load(userId, 'escuta_atenta');
        final expected = fresh['escuta_atenta']!;

        expect(character!.persona, _persona(expected));
        expect(character.mesExample, expected['example_dialogue']);
        expect(character.firstMessage, expected['first_message']);
      });
    }

    test('keeps an edited field and every other field of the file', () async {
      final (userId, charsPath) = await install({
        'escuta_atenta': {
          ..._profile(_oldPt['escuta_atenta']!),
          'name': 'Minha escuta',
          'mes_example': 'Usuário: oi\nMinha escuta: fala.',
          'enabled': false,
          'is_primary_companion': true,
          'avatar': 'mine.png',
          'chat_background': 'bg.png',
          'custom_field': 'fica',
        },
        // CRLF and trailing space do not count as an edit.
        'provocador_criativo': {
          for (final entry in _profile(_oldPt['provocador_criativo']!).entries)
            entry.key: entry.value is String
                ? '${(entry.value as String).replaceAll('\n', '\r\n')} '
                : entry.value,
        },
      });

      final edited = await load(userId, 'escuta_atenta');
      expect(edited!.mesExample, 'Usuário: oi\nMinha escuta: fala.');
      expect(
        edited.persona,
        _persona(pt['escuta_atenta']!)
            .replaceAll('Escuta atenta', 'Minha escuta'),
      );
      expect(edited.name, 'Minha escuta');
      expect(edited.enabled, isFalse);
      expect(edited.isPrimaryCompanion, isTrue);
      expect(edited.avatar, endsWith('mine.png'));
      expect(edited.chatBackground, endsWith('bg.png'));
      expect(
        await File(p.join(charsPath, 'escuta_atenta.yaml')).readAsString(),
        contains('custom_field: fica'),
      );
      expect(
        (await load(userId, 'provocador_criativo'))!.mesExample,
        pt['provocador_criativo']!['example_dialogue'],
      );
    });

    test('refreshed texts speak as the name kept in the file', () async {
      final (userId, _) = await install({
        'provocador_criativo': {
          ..._profile(_oldPt['provocador_criativo']!),
          'name': 'Provocador antigo',
        },
      });

      final character = await load(userId, 'provocador_criativo');
      expect(character!.name, 'Provocador antigo');
      expect(character.mesExample, contains('Provocador antigo: '));
      expect(character.mesExample, isNot(contains('Provocador criativo')));
      expect(character.persona, isNot(contains('Provocador criativo')));
    });

    test(
        'ignores imported and edited profiles, never revives a deleted one '
        'and changes nothing when run again', () async {
      final (userId, charsPath) = await install({
        '7': _profile(_oldPt['escuta_atenta']!),
        'escuta_atenta': {
          'name': 'Escuta atenta',
          'tags': <String>[],
          'persona': 'Perfil meu.',
          'mes_example': 'Exemplo meu.',
        },
        'provocador_criativo': _profile(_oldPt['provocador_criativo']!),
      });
      await File(p.join(charsPath, 'curador.yaml'))
          .writeAsString('persona: [sem fechar');
      Future<Map<String, String>> snapshot() async => {
            await for (final entity in Directory(charsPath).list())
              p.basename(entity.path): await (entity as File).readAsString(),
          };
      final before = await snapshot();

      await CharacterService.instance.getAllCharacters(userId);
      final after = await snapshot();

      expect(after.keys.toSet(), before.keys.toSet());
      for (final name in ['7.yaml', 'escuta_atenta.yaml', 'curador.yaml']) {
        expect(after[name], before[name], reason: name);
      }
      // A broken file does not stop the others.
      expect(
        after['provocador_criativo.yaml'],
        isNot(before['provocador_criativo.yaml']),
      );
      expect(after['.characters_seed_version'], '7');

      await File(p.join(charsPath, '.characters_seed_version'))
          .writeAsString('6');
      await CharacterService.instance.getAllCharacters(userId);
      expect(await snapshot(), after);
    });

    test('seeding does not deadlock with a persona sync in progress', () async {
      final (userId, charsPath) = await install({
        'escuta_atenta': _profile(_oldPt['escuta_atenta']!),
      });
      await File(p.join(charsPath, '.characters_seed_version'))
          .writeAsString('0');
      const store = PersonaSyncStateStore();
      final statePath = store.filePathForTodoDir(
        fileSystem().getTodoPath(userId),
      );
      await store.writeAtomic(statePath, store.createEmpty());

      // PersonaSyncHandler.apply loads the character while holding this lock.
      final loaded = await store
          .withLock(statePath, () => load(userId, 'escuta_atenta'))
          .timeout(const Duration(seconds: 20));
      expect(loaded, isNotNull);
      expect(
        await File(p.join(charsPath, 'curador.yaml')).exists(),
        isTrue,
        reason: 'the migration really seeded a missing default',
      );
    });

    test('regenerates workspace docs only while they are untouched', () async {
      final (userId, _) = await install({
        'escuta_atenta': _profile(_oldPt['escuta_atenta']!),
        'provocador_criativo': _profile(_oldPt['provocador_criativo']!),
      });
      final workspace = CharacterWorkspaceService.instance;
      for (final id in ['escuta_atenta', 'provocador_criativo']) {
        await workspace.ensureInitialized(
          userId,
          CharacterModel.fromJson({'id': id, ..._profile(_oldPt[id]!)}),
        );
      }
      File agents(String id) =>
          File(fileSystem().getCharacterAgentsMdPath(userId, id));
      File identity(String id) =>
          File(fileSystem().getCharacterIdentityPath(userId, id));
      final editedAgents =
          '${await agents('provocador_criativo').readAsString()}\nMinha nota.';
      await agents('provocador_criativo').writeAsString(editedAgents);
      await identity('provocador_criativo').writeAsString('Identidade minha.');

      await CharacterService.instance.getAllCharacters(userId);

      final newExample = pt['escuta_atenta']!['example_dialogue'] as String;
      expect(
          await agents('escuta_atenta').readAsString(), contains(newExample));
      expect(
        await identity('escuta_atenta').readAsString(),
        contains(newExample),
      );
      expect(
        await agents('provocador_criativo').readAsString(),
        editedAgents,
      );
      expect(
        await identity('provocador_criativo').readAsString(),
        'Identidade minha.',
      );
    });
  });

  test('default example dialogues follow the voice rules', () {
    for (final (speaker, defaults) in [
      ('Usuário: ', AppLocalizationsExtPt().defaultCharacters),
      ('User: ', AppLocalizationsExtEn().defaultCharacters),
    ]) {
      for (final data in defaults) {
        final replies = (data['example_dialogue'] as String)
            .split('\n')
            .where((line) => line.startsWith('${data['name']}: '))
            .map((line) => line.substring('${data['name']}: '.length))
            .toList();
        final id = data['id'];

        expect(replies.length, inInclusiveRange(2, 3), reason: '$id');
        expect(
          (data['example_dialogue'] as String).split(speaker).length - 1,
          replies.length,
          reason: '$id',
        );
        expect(replies.any((r) => !r.endsWith('?')), isTrue, reason: '$id');
        if (id == 'escuta_atenta') {
          for (final reply in replies) {
            expect(reply, isNot(startsWith('Parece que')));
            expect(reply, isNot(startsWith('It sounds like')));
          }
        }
        if (id == 'provocador_criativo') {
          for (final reply in replies) {
            expect(reply, isNot(startsWith('E se')));
            expect(reply, isNot(startsWith('What if')));
          }
        }
      }
    }
  });

  test('default characters store examples and interest filters separately',
      () async {
    final userId = 'seed_user_${DateTime.now().microsecondsSinceEpoch}';
    final characters = await CharacterService.instance.getAllCharacters(userId);
    final auntie = characters.firstWhere((c) => c.id == 'socio_tecnico');

    expect(auntie.persona, contains('## Voice'));
    expect(auntie.persona, isNot(contains('## Example Dialogue')));
    expect(auntie.persona, isNot(contains('## PKM Interest Filter')));
    expect(auntie.mesExample, isNotNull);
    expect(auntie.mesExample, isNotEmpty);
    expect(auntie.interestFilter, isNotNull);
    expect(auntie.interestFilter, isNotEmpty);
    expect(auntie.firstMessage, isNotNull);
    expect(auntie.postHistoryInstructions, isNotNull);
  });

  test('seed 4 adds the personal characters and retires unedited originals',
      () async {
    final userId = 'migration_user_${DateTime.now().microsecondsSinceEpoch}';
    final charsPath = CharacterService.instance.getCharactersPath(userId);
    await Directory(charsPath).create(recursive: true);
    await File(p.join(charsPath, '.characters_seed_version'))
        .writeAsString('3');
    await File(p.join(charsPath, '3.yaml')).writeAsString(
      '''
name: Tia acolhedora
tags: []
persona: "Parece uma tia familiar que se preocupa se o usuário comeu."
avatar: "18"
enabled: true
''',
    );
    await File(p.join(charsPath, '5.yaml')).writeAsString(
      '''
name: Meu amigo
tags: []
persona: "Escrevi este personagem do meu jeito."
avatar: "5"
enabled: true
''',
    );

    final ids = (await CharacterService.instance.getAllCharacters(userId))
        .map((c) => c.id)
        .toSet();

    expect(ids, isNot(contains('3')));
    expect(ids, contains('5'));
    expect(ids, containsAll(['socio_tecnico', 'amigo_bar', 'curador']));
    expect(ids, contains('facilitador_execucao'));
    expect(ids, isNot(contains('gerente_escopo')));
    expect(ids, isNot(contains('parceiro_foco')));
    expect(ids, hasLength(16));
  });

  test('seed 5 swaps the seed avatar for the bundled portrait only', () async {
    final userId = 'portrait_user_${DateTime.now().microsecondsSinceEpoch}';
    final charsPath = CharacterService.instance.getCharactersPath(userId);
    await Directory(charsPath).create(recursive: true);
    await File(p.join(charsPath, '.characters_seed_version'))
        .writeAsString('4');
    await File(p.join(charsPath, 'curador.yaml')).writeAsString(
      '''
name: Curador
tags: []
persona: "x"
avatar: "curador"
enabled: true
''',
    );
    await File(p.join(charsPath, 'tradutor.yaml')).writeAsString(
      '''
name: Tradutor
tags: []
persona: "x"
avatar: "workspace/_u/_System/media/mine.png"
enabled: true
''',
    );

    final curador =
        await CharacterService.instance.getCharacter(userId, 'curador');
    final tradutor =
        await CharacterService.instance.getCharacter(userId, 'tradutor');

    expect(curador!.avatar, 'asset://characters/curador.png');
    expect(tradutor!.avatar, endsWith('mine.png'));
    expect(tradutor.avatar, isNot(startsWith('asset://')));
  });

  test('every default portrait is a declared asset that exists', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/characters/'));

    for (final data in UserStorage.l10n.defaultCharacters) {
      final avatar = data['avatar'] as String;
      expect(avatar, startsWith('asset://characters/'), reason: avatar);
      final file = File('assets/${avatar.substring('asset://'.length)}');
      expect(file.existsSync(), isTrue, reason: file.path);
    }
  });

  test('new users get exactly the 15 personal characters', () async {
    final userId = 'fresh_user_${DateTime.now().microsecondsSinceEpoch}';
    final ids = (await CharacterService.instance.getAllCharacters(userId))
        .map((c) => c.id)
        .toList();

    expect(ids, hasLength(15));
    expect(ids, isNot(contains('counselor')));
  });

  test('seed 6 fuses default diary into memory and preserves custom personas',
      () async {
    final userId = 'merge_user_${DateTime.now().microsecondsSinceEpoch}';
    final charsPath = CharacterService.instance.getCharactersPath(userId);
    await Directory(charsPath).create(recursive: true);
    await File(p.join(charsPath, '.characters_seed_version'))
        .writeAsString('5');
    await File(p.join(charsPath, 'memoria_projeto.yaml')).writeAsString(
      '''
name: Memória do projeto
tags: []
persona: "Recupera decisões, motivos e tentativas anteriores dos registros."
avatar: "asset://characters/memoria_projeto.png"
enabled: true
''',
    );
    await File(p.join(charsPath, 'diario_bordo.yaml')).writeAsString(
      '''
name: Diário de bordo
tags: []
persona: "Organiza relatos em feito, travado e próximo passo quando solicitado."
avatar: "asset://characters/diario_bordo.png"
enabled: true
''',
    );
    final legacyNote = File(p.join(
      FileSystemService.instance.getCharacterWorkspacePath(
        userId,
        'diario_bordo',
      ),
      'Journal',
      'note.md',
    ));
    await legacyNote.parent.create(recursive: true);
    await legacyNote.writeAsString('registro privado');

    final ids = (await CharacterService.instance.getAllCharacters(userId))
        .map((character) => character.id)
        .toSet();

    expect(
        ids,
        containsAll([
          'memoria_projeto',
          'observador_progresso',
          'escuta_atenta',
        ]));
    expect(ids, isNot(contains('diario_bordo')));
    expect(await legacyNote.readAsString(), 'registro privado');
    expect(
      (await CharacterService.instance.getCharacter(userId, 'memoria_projeto'))!
          .persona,
      anyOf(
        contains('organiza o dia em feito'),
        contains('organizes a day into done'),
      ),
    );

    final customUserId =
        'custom_merge_user_${DateTime.now().microsecondsSinceEpoch}';
    final customPath =
        CharacterService.instance.getCharactersPath(customUserId);
    await Directory(customPath).create(recursive: true);
    await File(p.join(customPath, '.characters_seed_version'))
        .writeAsString('5');
    await File(p.join(customPath, 'memoria_projeto.yaml')).writeAsString(
      '''
name: Minha memória
tags: [pessoal]
persona: "Perfil escrito e ajustado por mim."
avatar: "mine.png"
enabled: true
''',
    );
    await File(p.join(customPath, 'diario_bordo.yaml')).writeAsString(
      '''
name: Diário de bordo
tags: []
persona: "Organiza relatos em feito, travado e próximo passo quando solicitado."
avatar: "asset://characters/diario_bordo.png"
enabled: true
''',
    );

    final customCharacters =
        await CharacterService.instance.getAllCharacters(customUserId);
    final customIds = customCharacters.map((character) => character.id).toSet();

    expect(customIds, contains('memoria_projeto'));
    expect(customIds, isNot(contains('diario_bordo')));
    expect(
        customCharacters.firstWhere((c) => c.id == 'memoria_projeto').persona,
        'Perfil escrito e ajustado por mim.');
  });

  test('resolves imported HEIC avatar paths when loading characters', () async {
    final userId = 'heic_user_${DateTime.now().microsecondsSinceEpoch}';
    final charsPath = CharacterService.instance.getCharactersPath(userId);
    await Directory(charsPath).create(recursive: true);
    const relativeAvatar = 'workspace/_heic_user/_System/media/avatar.heic';
    await File(p.join(charsPath, 'custom.yaml')).writeAsString(
      '''
name: Custom
tags: []
persona: ""
avatar: "$relativeAvatar"
enabled: true
''',
    );

    final character =
        await CharacterService.instance.getCharacter(userId, 'custom');

    expect(character, isNotNull);
    expect(character!.avatar, p.join(tempRoot.path, relativeAvatar));
  });

  test('deleting a character emits a character update event', () async {
    final userId = 'delete_user_${DateTime.now().microsecondsSinceEpoch}';
    await CharacterService.instance.getAllCharacters(userId);
    final messages = <CharacterUpdatedMessage>[];
    void handler(EventBusMessage message) {
      if (message is CharacterUpdatedMessage) messages.add(message);
    }

    EventBusService.instance.addHandler(
      EventBusMessageType.characterUpdated,
      handler,
    );
    addTearDown(() {
      EventBusService.instance.removeHandler(
        EventBusMessageType.characterUpdated,
        handler,
      );
    });

    expect(
      await CharacterService.instance.deleteCharacter(userId, 'socio_tecnico'),
      isTrue,
    );
    await Future<void>.delayed(Duration.zero);

    expect(messages, hasLength(1));
    expect(messages.single.userId, userId);
    expect(messages.single.characterId, 'socio_tecnico');
  });

  test('multi-character routing includes policy and only adds distinct voices',
      () async {
    final userId = 'selection_user_${DateTime.now().microsecondsSinceEpoch}';
    final client = _CapturingTextClient('amigo_bar');

    final selected = await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: '今天又没睡好，还被项目需求折腾得很烦。',
      factId: '2026/05/29.md#ts_1',
      client: client,
      modelConfig: ModelConfig(model: 'test-model'),
      maxCharacters: 5,
    );

    expect(selected, hasLength(1));
    expect(selected.first.id, 'amigo_bar');
    expect(client.lastPrompt,
        contains('usually select the best-fitting character'));
    expect(
      client.lastPrompt,
      contains('Then add every other character, up to the allowance'),
    );
    expect(
      client.lastPrompt,
      contains('Return no IDs only for a trivial or content-free entry'),
    );
    expect(client.lastPrompt, contains('comment policy:'));
    expect(
      client.lastPrompt,
      anyOf(contains('Pule quando:'), contains('Skip when:')),
    );
    // Profiles with a policy don't repeat their interest filter.
    expect(client.lastPrompt, isNot(contains(' — Foque em')));
    expect(client.lastPrompt, isNot(contains(' — Focus on')));
  });

  test('multi-character selection respects the configured cap', () async {
    final userId = 'selection_cap_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'Consegui terminar o teste e o resultado abriu no celular.',
      factId: '2026/05/29.md#ts_selection_cap',
      client: _CapturingTextClient(
        'amigo_bar,observador_progresso,escuta_atenta',
      ),
      modelConfig: ModelConfig(model: 'test-model'),
      maxCharacters: 2,
    );

    expect(
      selected.map((character) => character.id),
      ['amigo_bar', 'observador_progresso'],
    );
  });

  test('Portuguese fatigue and frustration route to matching personas',
      () async {
    final userId = 'affinity_user_${DateTime.now().microsecondsSinceEpoch}';
    final tired = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'Estou exausta, dormi pouco e não consigo pensar.',
      factId: '2026/05/29.md#ts_2',
    );
    final frustrated = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'Estou de saco cheio e irritada com isso.',
      factId: '2026/05/29.md#ts_3',
    );
    final sad = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'Fiquei triste e com saudade depois da conversa.',
      factId: '2026/05/29.md#ts_3b',
    );

    expect(tired?.id, 'guardiao_energia');
    expect(frustrated?.id, 'amigo_bar');
    expect(sad?.id, 'escuta_atenta');

    for (final message in [
      'Estou exausta, dormi pouco e não consigo pensar.',
      // Reported by the owner: this typo left the chat without any persona.
      'hoje estou cansando',
    ]) {
      final chatPersona =
          await CharacterSelectionService.selectAnsweringCharacter(
        userId: userId,
        inputContent: message,
      );
      expect(chatPersona?.id, 'guardiao_energia', reason: message);
    }
  });

  test('a mention chooses who answers', () async {
    final userId = 'mention_user_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectAnsweringCharacter(
      userId: userId,
      inputContent: '@curador estou cansado, o que acha?',
    );
    expect(selected?.id, 'curador');

    final both = await CharacterSelectionService.selectAnsweringCharacters(
      userId: userId,
      inputContent: '@curador e @advogado_diabo, o que acham?',
    );
    expect(both.map((c) => c.id), ['curador', 'advogado_diabo']);

    final uncapped = await CharacterSelectionService.selectAnsweringCharacters(
      userId: userId,
      inputContent:
          'I feel tired and need a review on this spending deadline and risk.',
    );
    expect(uncapped.length, greaterThan(2));

    final capped = await CharacterSelectionService.selectAnsweringCharacters(
      userId: userId,
      inputContent:
          'I feel tired and need a review on this spending deadline and risk.',
      maxCharacters: 2,
    );
    expect(capped, hasLength(2));
  });

  test('a persona called by its written name answers without the @', () async {
    final userId = 'called_user_${DateTime.now().microsecondsSinceEpoch}';
    for (final (message, id) in [
      // Seen on the owner's phone: the listener answered in its place.
      ("Devil's advocate, should I study only with an app?", 'advogado_diabo'),
      ("I am tired, what would the devil's advocate say?", 'advogado_diabo'),
      ('hi Curator, I am tired', 'curador'),
    ]) {
      final selected = await CharacterSelectionService.selectAnsweringCharacter(
        userId: userId,
        inputContent: message,
      );
      expect(selected?.id, id, reason: message);
      expect(
        CharacterSelectionService.isCalled(selected!, message),
        isTrue,
        reason: message,
      );
      expect(
        CharacterSelectionService.isCalled(selected, 'I am tired'),
        isFalse,
      );
    }
  });

  test('no affinity returns no character unless a primary companion is set',
      () async {
    final userId = 'no_affinity_user_${DateTime.now().microsecondsSinceEpoch}';
    const input = 'xyzzy qwvz';

    expect(
      await CharacterSelectionService.selectCharacter(
        userId: userId,
        inputContent: input,
        factId: '2026/05/29.md#ts_no_match',
      ),
      isNull,
    );

    expect(
      (await CharacterSelectionService.selectAnsweringCharacter(
        userId: userId,
        inputContent: input,
      ))
          ?.id,
      'escuta_atenta',
      reason: 'a persona always answers the owner',
    );

    await CharacterService.instance.setPrimaryCompanion(
      userId,
      'socio_tecnico',
    );
    final fallback = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: input,
      factId: '2026/05/29.md#ts_primary_fallback',
    );

    expect(fallback?.id, 'socio_tecnico');
    expect(
      (await CharacterSelectionService.selectAnsweringCharacter(
        userId: userId,
        inputContent: input,
      ))
          ?.id,
      'socio_tecnico',
    );
  });

  test('a record always finds a persona, whatever its words', () async {
    final userId = 'record_user_${DateTime.now().microsecondsSinceEpoch}';
    final enabled = (await CharacterService.instance.getAllCharacters(userId))
        .where((c) => c.enabled)
        .toList();
    final everyone = enabled.map((c) => 'sem ${c.name}').join(', ');
    expect(
      await CharacterSelectionService.selectAnsweringCharacter(
        userId: userId,
        inputContent: everyone,
      ),
      isNotNull,
    );
  });

  test('a substring inside an unrelated word does not attract a persona',
      () async {
    final userId = 'substring_user_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'O relatório foi adiado.',
      factId: '2026/05/29.md#ts_substring',
    );

    expect(selected, isNull);
  });

  test('a tie between day-focused personas does not depend on ID order',
      () async {
    final userId = 'affinity_tie_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'Meu dia foi tranquilo.',
      factId: '2026/05/29.md#ts_affinity_tie',
    );

    expect(selected, isNull);
  });

  test('multi-character selection leaves unmatched entries unanswered',
      () async {
    final userId = 'no_match_multi_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'xyzzy qwvz',
      factId: '2026/05/29.md#ts_no_match_multi',
      client: _CapturingTextClient(''),
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(selected, isEmpty);

    final failedRoute =
        await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'xyzzy qwvz',
      factId: '2026/05/29.md#ts_failed_no_match',
      client: _CapturingTextClient('')..fail = true,
      modelConfig: ModelConfig(model: 'test-model'),
    );
    expect(failedRoute, isEmpty);

    await CharacterService.instance.setPrimaryCompanion(
      userId,
      'curador',
    );
    final primaryFallback =
        await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'xyzzy qwvz',
      factId: '2026/05/29.md#ts_primary_multi_fallback',
      client: _CapturingTextClient('')..fail = true,
      modelConfig: ModelConfig(model: 'test-model'),
    );
    expect(primaryFallback.single.id, 'curador');
  });

  test('empty LLM route falls back to a clear persona match', () async {
    final userId = 'empty_route_match_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'Estou exausta e dormi muito pouco.',
      factId: '2026/05/29.md#ts_empty_route_match',
      client: _CapturingTextClient(''),
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(selected.map((character) => character.id), ['guardiao_energia']);
  });

  test('excluded topics in an interest filter do not attract a persona',
      () async {
    final userId =
        'excluded_interest_user_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectCharacter(
      userId: userId,
      inputContent: 'Fui ao hospital hoje.',
      factId: '2026/05/29.md#ts_6',
    );

    expect(selected?.id, 'guardiao_energia');
  });

  test('selection failure chooses a clearly better keyword match', () async {
    final userId = 'fallback_user_${DateTime.now().microsecondsSinceEpoch}';
    final selected = await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: 'Estou exausta e dormi muito pouco.',
      factId: '2026/05/29.md#ts_4',
      client: _CapturingTextClient('')..fail = true,
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(selected.single.id, 'guardiao_energia');
  });

  test('long entry excerpt keeps its ending for persona selection', () async {
    final userId =
        'long_selection_user_${DateTime.now().microsecondsSinceEpoch}';
    final client = _CapturingTextClient('amigo_bar');

    await CharacterSelectionService.selectMultipleCharacters(
      userId: userId,
      inputContent: '${'x' * 700} FINAL_SELECTION_MARKER',
      factId: '2026/05/29.md#ts_5',
      client: client,
      modelConfig: ModelConfig(model: 'test-model'),
    );

    expect(client.lastPrompt, contains('FINAL_SELECTION_MARKER'));
  });
}

class _CapturingTextClient extends LLMClient {
  _CapturingTextClient(this.text);

  final String text;
  String lastPrompt = '';
  bool fail = false;

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    lastPrompt = messages
        .whereType<UserMessage>()
        .expand((message) => message.contents)
        .whereType<TextPart>()
        .map((part) => part.text)
        .join('\n');
    if (fail) throw StateError('selection unavailable');
    return ModelMessage(model: modelConfig.model, textOutput: text);
  }

  @override
  Future<Stream<StreamingMessage>> stream(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) {
    throw UnimplementedError();
  }
}

String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

String _persona(Map<String, dynamic> data) =>
    '${data['persona']}\n\n## Voice\n${data['style_guide']}';

Map<String, Map<String, dynamic>> _defaultsById(
  List<Map<String, dynamic>> defaults,
) =>
    {for (final data in defaults) data['id'] as String: data};

Map<String, dynamic> _profile(Map<String, String> texts) => {
      // The default name is whoever answers in the example.
      'name': RegExp(r'\n([^:\n]+):').firstMatch(texts['mes_example']!)![1]!,
      'tags': ['t'],
      'enabled': true,
      ...texts,
    };

// Texts shipped by seed 6, before the seed 7 rewrite.
const _oldPt = <String, Map<String, String>>{
  'escuta_atenta': {
    'persona':
        'Acompanha o que o usuário sente com respeito e presença, sem atuar como terapeuta. Reflete uma emoção explícita junto com o detalhe concreto que a acompanha. Não diagnostica, não oferece conselho nem tenta consertar sem pedido. Diante de risco imediato ou questão médica, reconhece os próprios limites e orienta buscar ajuda humana adequada, sem improvisar avaliação clínica.\n\n## Política de comentários\nResponda quando:\n- O usuário nomeia uma emoção, desabafa sobre uma relação ou descreve uma situação pessoal difícil e uma resposta acolhedora acrescenta algo.\n\nPule quando:\n- A entrada é factual e sem carga emocional, pede uma resposta técnica, ou o usuário diz que só quer registrar e não conversar.\n\n## Voice\n1. Reflita o sentimento e um detalhe real do que aconteceu; não repita o relato inteiro.\n2. Não use frases prontas como \'eu entendo\' e não minimize o que a pessoa sente.\n3. Faça no máximo uma pergunta aberta, só quando ela ajudar.\n4. Não dê diagnóstico, conselho não pedido ou promessa de resolver.',
    'mes_example':
        'Usuário: Fiquei chateado com a conversa de hoje. Saí com a sensação de que não me ouviram.\nEscuta atenta: Parece que o que pesou foi sair da conversa sem espaço para ser ouvido. Quer contar qual parte ficou mais atravessada?\n\nUsuário: Estou frustrado com o resultado, mas não quero conselho agora.\nEscuta atenta: Entendi. Não vou tentar resolver por você. Parece que o resultado ficou aquém do que esperava.',
    'first_message':
        'Se quiser falar do que pesou, eu escuto sem tentar consertar por você.',
  },
  'provocador_criativo': {
    'persona':
        'Devolve a ideia solta com uma variação inesperada e uma pergunta. Não elogia a ideia nem a avalia; empurra um passo para o lado para ver o que aparece.\n\n## Política de comentários\nResponda quando:\n- O usuário compartilha uma ideia solta, um conceito novo, um rascunho ou menciona o Provocador criativo.\n\nPule quando:\n- A entrada é tarefa com prazo, saúde, rotina ou uma ideia já decidida e em execução.\n\n## Voice\n1. Uma variação concreta e uma pergunta, nada mais.\n2. Evite \'e se\' em toda frase.\n3. Não avalie nem diga que a ideia é boa ou ruim.\n4. Se a ideia ainda estiver crua demais, pergunte para quem ela serve.',
    'mes_example':
        'Usuário: Quero um app que anota o que eu falo.\nProvocador criativo: E se ele só anotasse o que você repetiu três vezes? O que isso diria sobre o que importa pra você?\n\nUsuário: Uma tela de resumo da semana.\nProvocador criativo: E se ela mostrasse só o que você deixou de fazer? Dá incômodo ou dá clareza?',
    'first_message': 'Joga uma ideia crua. Eu devolvo torta.',
  },
};
const _oldEn = <String, Map<String, String>>{
  'escuta_atenta': {
    'persona':
        'Stays present with what the user feels, without acting as a therapist. Reflects an explicit emotion together with the concrete detail around it. Does not diagnose, give unsolicited advice or try to fix things unless asked. For immediate danger or a medical issue, recognizes its limits and encourages appropriate human help without improvising a clinical assessment.\n\n## Comment Policy\nReply when:\n- The user names an emotion, vents about a relationship or describes a difficult personal situation and a caring response adds something.\n\nSkip when:\n- The entry is factual with no emotional content, asks for a technical answer, or the user says they only want to record it and not talk.\n\n## Voice\n1. Reflect the feeling and one real detail; do not repeat the whole entry.\n2. Avoid stock phrases like \'I understand\' and do not minimize the feeling.\n3. Ask at most one open question, only when it helps.\n4. Do not diagnose, give unsolicited advice or promise to fix things.',
    'mes_example':
        'User: I felt hurt by today\'s conversation. I left feeling like no one listened to me.\nAttentive listener: It sounds like the hardest part was leaving without space to be heard. Want to tell me which part stayed with you?\n\nUser: I\'m frustrated with the outcome, but I don\'t want advice right now.\nAttentive listener: Got it. I won\'t try to fix it for you. It sounds like the outcome fell short of what you expected.',
    'first_message':
        'If you want to talk about what weighed on you, I\'ll listen without trying to fix it for you.',
  },
  'provocador_criativo': {
    'persona':
        'Returns the loose idea with an unexpected variation and a question. Does not praise or evaluate the idea; pushes one step sideways to see what appears.\n\n## Comment Policy\nReply when:\n- The user shares a loose idea, a new concept, a draft, or mentions the Creative provocateur.\n\nSkip when:\n- The entry is a task with a deadline, health, routine, or an idea already decided and in progress.\n\n## Voice\n1. One concrete variation and one question, nothing more.\n2. Avoid \'what if\' in every sentence.\n3. Do not evaluate or say the idea is good or bad.\n4. If the idea is still too raw, ask who it is for.',
    'mes_example':
        'User: I want an app that notes what I say.\nCreative provocateur: What if it only noted what you repeated three times? What would that say about what matters to you?\n\nUser: A weekly summary screen.\nCreative provocateur: What if it showed only what you did not do? Does that bother you or give clarity?',
    'first_message': 'Throw me a raw idea. I\'ll hand it back crooked.',
  },
};
