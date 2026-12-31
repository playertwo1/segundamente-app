import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_history_acquaintance_skill.dart';
import 'package:memex/agent/pilot_persona_voices.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/data/services/character_history_acquaintance_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('requires a real history visit before completing acquaintance',
      () async {
    final root = await Directory.systemTemp.createTemp('history_skill_');
    await FileSystemService.init(root.path);
    final workspace = CharacterWorkspaceService();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final service = CharacterHistoryAcquaintanceService.forTesting(
      fileSystem: FileSystemService.instance,
      workspaceService: workspace,
      taskExecutor: LocalTaskExecutor.forTesting(db: db),
    );
    final character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她会留意家庭里轻轻的玩笑。',
      enabled: true,
    );
    addTearDown(() async {
      await db.close();
      await root.delete(recursive: true);
    });
    await workspace.ensureInitialized('user-1', character);
    const factId = '2026/07/13.md#ts_1';
    await FileSystemService.instance.writeYamlFile(
      FileSystemService.instance.getCardPath('user-1', factId),
      const CardData(
        factId: factId,
        timestamp: 1783951200,
        status: 'completed',
        tags: ['日常'],
        uiConfigs: [],
        title: '长大',
        fact: '小朋友说现在每天都玩不够。',
      ).toJson(),
    );

    final skill = CharacterHistoryAcquaintanceSkill(
      character: character,
      userId: 'user-1',
      workspaceService: workspace,
      historyService: service,
    );
    final browse = skill.tools!.singleWhere(
      (tool) => tool.name == 'BrowseHistory',
    );
    final finish = skill.tools!.singleWhere(
      (tool) => tool.name == 'FinishAcquaintance',
    );

    await expectLater(
      Future.sync(() => Function.apply(finish.executable!, const [])),
      throwsStateError,
    );
    final result = await Function.apply(browse.executable!, [1, 12]);
    expect(result, contains('每天都玩不够'));
    await Function.apply(finish.executable!, const []);

    expect(
      await workspace.isHistoryAcquaintanceComplete('user-1', 'yaoyao'),
      isTrue,
    );
    expect(skill.systemPrompt, contains('subjective and selective'));
  });

  group('F21 pilot persona resolution', () {
    late Directory tempRoot;
    late Map<String, CharacterModel> ptPersonas;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('history_f21_skill_');
      await FileSystemService.init(tempRoot.path);
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();
      await UserStorage.setLocale(const Locale('pt'));
      VoiceComposer.enabled = false;
      final all = await CharacterService.instance
          .getAllCharacters('f21_acquaintance_user');
      ptPersonas = {for (final c in all) c.id: c};
    });

    tearDown(() async {
      VoiceComposer.enabled = false;
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('resolves all five F21 pilot personas when enabled in PT-BR', () {
      for (final id in VoiceComposer.pilotCharacterIds) {
        final original = ptPersonas[id]!;
        final resolved = VoiceComposer.resolveCharacter(
          original,
          enabled: true,
          languageCode: 'pt',
        );
        final incumbentPrompt =
            CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
          original,
          pilotVoiceEnabled: false,
          languageCode: 'pt',
        );
        final pilotPrompt = CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
          original,
          pilotVoiceEnabled: true,
          languageCode: 'pt',
        );

        expect(
          pilotPrompt,
          contains('# Getting to Know the User as ${original.name}'),
        );
        expect(pilotPrompt, contains('You are ${original.name}.'));
        expect(
            pilotPrompt, contains(pilotPersonaVoices[id]!.personaBody.trim()));
        expect(pilotPrompt, contains(resolved.persona.trim()));
        expect(pilotPrompt, isNot(contains(original.persona.trim())));
        expect(
          pilotPrompt.length,
          lessThanOrEqualTo((incumbentPrompt.length * 1.25).ceil()),
          reason: 'F21 prompt overhead for $id should stay within <=25%',
        );
      }
    });

    test('keeps incumbent persona unchanged when disabled or in EN', () {
      for (final id in ['advogado_diabo', 'provocador_criativo']) {
        final original = ptPersonas[id]!;
        final disabledPrompt =
            CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
          original,
          pilotVoiceEnabled: false,
          languageCode: 'pt',
        );
        final enPrompt = CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
          original,
          pilotVoiceEnabled: true,
          languageCode: 'en',
        );

        expect(disabledPrompt, contains(original.persona.trim()));
        expect(
          disabledPrompt,
          isNot(contains(pilotPersonaVoices[id]!.personaBody.trim())),
        );
        expect(enPrompt, equals(disabledPrompt));
      }
    });

    test('leaves non-pilot personas unchanged when enabled in PT-BR', () {
      final socio = ptPersonas['socio_tecnico']!;
      final disabledPrompt =
          CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
        socio,
        pilotVoiceEnabled: false,
        languageCode: 'pt',
      );
      final enabledPrompt = CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
        socio,
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );

      expect(enabledPrompt, equals(disabledPrompt));
      expect(enabledPrompt, contains(socio.persona.trim()));
    });

    test('preserves user-edited custom persona text when enabled in PT-BR', () {
      final provocador = ptPersonas['provocador_criativo']!;
      final edited = provocador.copyWith(
        persona: 'Persona personalizada pelo usuário para primeira visita.',
      );
      final prompt = CharacterHistoryAcquaintanceSkill.buildSystemPrompt(
        edited,
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );

      expect(
        prompt,
        contains('Persona personalizada pelo usuário para primeira visita.'),
      );
      expect(
        prompt,
        isNot(
          contains(
            pilotPersonaVoices['provocador_criativo']!.personaBody.trim(),
          ),
        ),
      );
    });

    test('defaults to VoiceComposer.enabled when optional args are omitted',
        () {
      final provocador = ptPersonas['provocador_criativo']!;
      final workspace = CharacterWorkspaceService();

      VoiceComposer.enabled = false;
      final baseSkill = CharacterHistoryAcquaintanceSkill(
        character: provocador,
        userId: 'user-1',
        workspaceService: workspace,
      );
      expect(baseSkill.systemPrompt, contains(provocador.persona.trim()));

      VoiceComposer.enabled = true;
      final pilotSkill = CharacterHistoryAcquaintanceSkill(
        character: provocador,
        userId: 'user-1',
        workspaceService: workspace,
      );
      expect(
        pilotSkill.systemPrompt,
        contains(
          pilotPersonaVoices['provocador_criativo']!.personaBody.trim(),
        ),
      );
      expect(
        pilotSkill.systemPrompt,
        isNot(contains(provocador.persona.trim())),
      );

      VoiceComposer.enabled = false;
      final revertedSkill = CharacterHistoryAcquaintanceSkill(
        character: provocador,
        userId: 'user-1',
        workspaceService: workspace,
      );
      expect(revertedSkill.systemPrompt, equals(baseSkill.systemPrompt));
    });
  });
}
