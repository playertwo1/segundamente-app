import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_conversation_skill.dart';
import 'package:memex/agent/character_agent/character_initiative_skill.dart';
import 'package:memex/agent/character_agent/discussion_reply_prompt.dart';
import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/agent/skills/comment_agent/comment_agent_skill.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_conversation.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/discussion_policy.dart';
import 'package:memex/domain/use_cases/persona_daily_context_ranker.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pilotIds = [
  'amigo_bar',
  'advogado_diabo',
  'escuta_atenta',
  'calmo_crise',
  'provocador_criativo',
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Map<String, CharacterModel> seededPersonas;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.setLocale(const Locale('pt'));
    // The baseline is the incumbent tone; the pilot is on by default (D-107).
    await UserStorage.setPersonaVoicePilotEnabled(false);
    tempDir = await Directory.systemTemp.createTemp('f21_char_');
    await FileSystemService.init(tempDir.path);
    final all = await CharacterService.instance.getAllCharacters('f21_user');
    seededPersonas = {for (final c in all) c.id: c};
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'F21-01: all 5 pilot IDs seed with persona, Voice guide, examples and post_history_instructions',
      () {
    final defaultsById = {
      for (final d in AppLocalizationsExtPt().defaultCharacters)
        d['id'] as String: d,
    };

    for (final id in _pilotIds) {
      final char = seededPersonas[id];
      expect(char, isNotNull, reason: 'Missing seeded pilot character: $id');
      expect(char!.name, defaultsById[id]!['name']);
      expect(char.persona, contains('## Voice'));
      expect(char.mesExample?.trim(), isNotEmpty);
      expect(char.postHistoryInstructions?.trim(), isNotEmpty);
    }
  });

  test(
      'F21-01: every pilot persona reaches all 4 channels (turn 1 and turn 30)',
      () {
    final now = DateTime(2026, 12, 29, 20, 0);
    final thirtyTurns = [
      for (var i = 1; i <= 30; i++)
        CharacterConversationTurn(
          content: 'Turno sintético $i',
          isFromCharacter: i.isEven,
          timestamp: now.subtract(Duration(minutes: 31 - i)),
        ),
    ];

    for (final id in _pilotIds) {
      final char = seededPersonas[id]!;
      final firstExampleLine = char.mesExample!.trim().split('\n').first;
      final postInstr = char.postHistoryInstructions!.trim();

      // 1. Private chat (system + turn 30 conversation prompt)
      final privateSystem = CharacterConversationSkill.buildSystemPrompt(
        character: char,
        userName: 'Alex',
      );
      final privateUserTurn30 =
          CharacterConversationSkill.buildConversationPrompt(
        character: char,
        userName: 'Alex',
        context: CharacterConversationContext(
          sourceEventId: 'private:30',
          now: now,
          recentPrivateChat: thirtyTurns,
          incomingMessages: [
            CharacterConversationTurn(
              content: 'Quero começar outro app.',
              isFromCharacter: false,
              timestamp: now,
            ),
          ],
        ),
      );
      expect(privateSystem, contains(char.name));
      expect(privateSystem, contains('## Voice'));
      expect(privateSystem, contains(firstExampleLine));
      expect(privateSystem, contains(conversationVoiceRules.trim()));
      expect(privateUserTurn30, contains(postInstr));
      expect(privateUserTurn30, contains('Turno sintético 30'));

      // 2. Main chat (collective prompt, missing reply fallback, discussion reply)
      final mainPrompt =
          CharacterConversationSkill.buildMainChatParticipationPrompt(
        [char],
        userName: 'Alex',
      );
      final missingPrompt =
          CharacterConversationSkill.buildMissingChatReplyPrompt(
        char,
        UserStorage.l10n.commentLanguageInstruction,
        userName: 'Alex',
      );
      final discussionPrompt = buildDiscussionReplySystemPrompt(
        character: char,
        languageInstruction: UserStorage.l10n.commentLanguageInstruction,
        reason: InviteReason.coverage,
        userName: 'Alex',
      );
      for (final p in [mainPrompt, missingPrompt, discussionPrompt]) {
        expect(p, contains(char.name));
        expect(p, contains('## Voice'));
        expect(p, contains(firstExampleLine));
        expect(p, contains(postInstr));
      }

      // 3. Comment on timeline entry
      final commentSkill = CommentAgentSkill(
        character: char,
        factId: '2026/12/29.md#ts_1',
        workingDirectory: tempDir.path,
        userId: 'f21_user',
        userName: 'Alex',
        forceReply: true,
      );
      expect(commentSkill.systemPrompt, contains(char.name));
      expect(commentSkill.systemPrompt, contains('## Voice'));
      expect(commentSkill.systemPrompt, contains(firstExampleLine));
      expect(commentSkill.systemPrompt, contains(postInstr));
      expect(
          commentSkill.systemPrompt, contains(conversationVoiceRules.trim()));

      // 4. Daily message and initiative
      final dailyPrompt = PersonaDailyContextRanker.buildContextPrompt(
        character: char,
        candidate: PersonaDailyContextCandidate(
          factId: '2026/12/28.md#ts_1',
          title: 'Ideia de projeto',
          summary: 'Quero começar outro app com vários inacabados.',
          timestamp: now.subtract(const Duration(days: 1)),
          kind: PersonaDailyContextKind.note,
        ),
        languageCode: 'pt',
        now: now,
      );
      final initiativePrompt = CharacterInitiativeSkill.buildSystemPrompt(
        char,
        CharacterInitiativeContext(
          sourceEventId: 'wake:1',
          now: now,
          wakeReason: 'check_in',
        ),
        'Alex',
      );
      for (final p in [dailyPrompt, initiativePrompt]) {
        expect(p, contains(char.name));
        expect(p, contains('## Voice'));
        expect(p, contains(firstExampleLine));
        expect(p, contains(postInstr));
        expect(p, contains(conversationVoiceRules.trim()));
      }
    }
  });

  test('F21-01: custom edited persona and deleted tombstone survive reload',
      () async {
    const userId = 'f21_edit_user';
    final chars = await CharacterService.instance.getAllCharacters(userId);
    final amigo = chars.firstWhere((c) => c.id == 'amigo_bar');

    await CharacterService.instance.updateCharacter(
      userId: userId,
      characterId: amigo.id,
      updates: {
        'persona': 'Persona personalizada pelo usuário.',
        'mes_example': 'Usuário: Oi\nAmigo de bar: Opa personalizado.',
      },
      notifySync: false,
    );
    await CharacterService.instance.deleteCharacter(
      userId,
      'calmo_crise',
      notifySync: false,
    );

    final reloaded = await CharacterService.instance.getAllCharacters(userId);
    final reloadedAmigo = reloaded.firstWhere((c) => c.id == 'amigo_bar');
    expect(reloadedAmigo.persona, 'Persona personalizada pelo usuário.');
    expect(reloadedAmigo.mesExample, contains('Opa personalizado.'));
    expect(reloaded.any((c) => c.id == 'calmo_crise'), isFalse);
  });
}
