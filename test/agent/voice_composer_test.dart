import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_conversation_skill.dart';
import 'package:memex/agent/character_agent/character_initiative_skill.dart';
import 'package:memex/agent/character_agent/discussion_reply_prompt.dart';
import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/agent/pilot_persona_voices.dart';
import 'package:memex/agent/skills/comment_agent/comment_agent_skill.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/discussion_policy.dart';
import 'package:memex/domain/use_cases/persona_daily_context_ranker.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Map<String, CharacterModel> personas;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.setLocale(const Locale('pt'));
    tempDir = await Directory.systemTemp.createTemp('f21_composer_');
    await FileSystemService.init(tempDir.path);
    final all = await CharacterService.instance.getAllCharacters('f21_vc');
    personas = {for (final c in all) c.id: c};
  });

  setUp(() async {
    VoiceComposer.enabled = false;
    await UserStorage.setPersonaVoicePilotEnabled(false);
  });

  tearDownAll(() async {
    VoiceComposer.enabled = false;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('D-107: pilot is ON by default and a saved choice wins', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('persona_voice_pilot_enabled');
    expect(await UserStorage.isPersonaVoicePilotEnabled(), isTrue);
    expect(VoiceComposer.enabled, isTrue);

    await UserStorage.setPersonaVoicePilotEnabled(false);
    await UserStorage.initL10n();
    expect(VoiceComposer.enabled, isFalse);
  });

  test('F21-02: turned OFF keeps the incumbent prompt, device-local', () async {
    expect(await UserStorage.isPersonaVoicePilotEnabled(), isFalse);
    expect(VoiceComposer.enabled, isFalse);
    expect(
      UserStorage.isDeviceLocalPreferenceKey('persona_voice_pilot_enabled'),
      isTrue,
    );

    for (final id in VoiceComposer.pilotCharacterIds) {
      final char = personas[id]!;
      expect(
        VoiceComposer.compose(characterId: id, channel: VoiceChannel.mainChat),
        isEmpty,
      );
      expect(
        VoiceComposer.voiceRulesFor(
          characterId: id,
          channel: VoiceChannel.privateChat,
        ),
        conversationVoiceRules,
      );
      expect(identical(VoiceComposer.resolveCharacter(char), char), isTrue);
    }
  });

  test(
      'F21-02: toggling flag ON and OFF reverses prompts cleanly across all 4 channels',
      () async {
    final amigo = personas['amigo_bar']!;
    final now = DateTime(2026, 12, 29, 20, 30);
    final candidate = PersonaDailyContextCandidate(
      factId: '2026/12/28.md#ts_1',
      title: 'Ideia',
      summary: 'Quero começar outro app.',
      timestamp: now.subtract(const Duration(days: 1)),
      kind: PersonaDailyContextKind.note,
    );
    final initiativeCtx = CharacterInitiativeContext(
      sourceEventId: 'wake:1',
      now: now,
      wakeReason: 'check_in',
    );

    final basePrivate = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
    );
    final baseMain =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo],
      userName: 'Alex',
    );
    final baseComment = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/29.md#ts_1',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
    ).systemPrompt;
    final baseDaily = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'pt',
      now: now,
    );
    final baseInitiative = CharacterInitiativeSkill.buildSystemPrompt(
      amigo,
      initiativeCtx,
      'Alex',
    );

    // Enable pilot flag
    await UserStorage.setPersonaVoicePilotEnabled(true);
    expect(VoiceComposer.enabled, isTrue);

    final pilotPrivate = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
    );
    final pilotMain =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo],
      userName: 'Alex',
    );
    final pilotComment = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/29.md#ts_1',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
    ).systemPrompt;
    final pilotDaily = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'pt',
      now: now,
    );
    final pilotInitiative = CharacterInitiativeSkill.buildSystemPrompt(
      amigo,
      initiativeCtx,
      'Alex',
    );

    for (final p in [pilotPrivate, pilotComment, pilotDaily, pilotInitiative]) {
      expect(p, contains(pilotPersonaVoiceRules.trim()));
      expect(p, isNot(contains('One dry line is not enough')));
    }
    expect(pilotMain, contains(pilotPersonaVoiceRules.trim()));
    expect(pilotMain, contains('## Pilot Voice Posture'));

    // Disable pilot flag -> must match baseline byte-for-byte
    await UserStorage.setPersonaVoicePilotEnabled(false);
    expect(
      CharacterConversationSkill.buildSystemPrompt(
        character: amigo,
        userName: 'Alex',
      ),
      basePrivate,
    );
    expect(
      CharacterConversationSkill.buildMainChatParticipationPrompt(
        [amigo],
        userName: 'Alex',
      ),
      baseMain,
    );
    expect(
      CommentAgentSkill(
        character: amigo,
        factId: '2026/12/29.md#ts_1',
        workingDirectory: tempDir.path,
        userId: 'f21_vc',
        userName: 'Alex',
        forceReply: true,
      ).systemPrompt,
      baseComment,
    );
    expect(
      PersonaDailyContextRanker.buildContextPrompt(
        character: amigo,
        candidate: candidate,
        languageCode: 'pt',
        now: now,
      ),
      baseDaily,
    );
    expect(
      CharacterInitiativeSkill.buildSystemPrompt(
        amigo,
        initiativeCtx,
        'Alex',
      ),
      baseInitiative,
    );
  });

  test(
      'F21-02: non-pilot personas and EN locale stay untouched when flag is ON',
      () {
    final socio = personas['socio_tecnico']!;
    final amigo = personas['amigo_bar']!;

    expect(
      VoiceComposer.isActiveFor(
        characterId: socio.id,
        enabled: true,
        languageCode: 'pt',
      ),
      isFalse,
    );
    expect(
      identical(
        VoiceComposer.resolveCharacter(socio,
            enabled: true, languageCode: 'pt'),
        socio,
      ),
      isTrue,
    );

    expect(
      VoiceComposer.isActiveFor(
        characterId: amigo.id,
        enabled: true,
        languageCode: 'en',
      ),
      isFalse,
    );
    expect(
      identical(
        VoiceComposer.resolveCharacter(amigo,
            enabled: true, languageCode: 'en'),
        amigo,
      ),
      isTrue,
    );
  });

  test(
      'F21-03: pilot overlay keeps real names, preserves comment policy, and never overwrites user edits',
      () {
    const forbiddenNicknames = ['Bento', 'Augusto', 'Clara', 'Arthur', 'Ícaro'];

    for (final id in VoiceComposer.pilotCharacterIds) {
      final original = personas[id]!;
      final resolved = VoiceComposer.resolveCharacter(
        original,
        enabled: true,
        languageCode: 'pt',
      );

      expect(resolved.id, original.id);
      expect(resolved.name, original.name);
      expect(resolved.avatar, original.avatar);
      expect(resolved.firstMessage, original.firstMessage);
      expect(resolved.interestFilter, original.interestFilter);
      expect(resolved.persona, contains('## Política de comentários'));
      expect(resolved.persona, contains('## Voice'));
      expect(resolved.mesExample, contains('${original.name}:'));
      for (final nick in forbiddenNicknames) {
        expect(resolved.persona, isNot(contains(nick)));
        expect(resolved.mesExample, isNot(contains(nick)));
      }
    }

    // User-edited persona and examples must stay untouched.
    final amigo = personas['amigo_bar']!;
    final edited = amigo.copyWith(
      persona: 'Minha persona editada pelo dono.',
      mesExample: 'Usuário: Oi\nAmigo de bar: Exemplo meu.',
      postHistoryInstructions: 'Instrução editada pelo dono.',
    );
    final resolvedEdited = VoiceComposer.resolveCharacter(
      edited,
      enabled: true,
      languageCode: 'pt',
    );
    expect(resolvedEdited.persona, edited.persona);
    expect(resolvedEdited.mesExample, edited.mesExample);
    expect(
      resolvedEdited.postHistoryInstructions,
      edited.postHistoryInstructions,
    );
  });

  test(
      'F21-03: pilot voice rules include sobriety, direct calculation, and honesty controls',
      () {
    expect(pilotPersonaVoiceRules, contains('12 vezes 8'));
    expect(pilotPersonaVoiceRules, contains('agree even if they are wrong'));
    expect(pilotPersonaVoiceRules, contains('On grave topics'));
    expect(pilotPersonaVoiceRules, contains('missing history'));
  });

  test('F21-05: each pilot persona carries its own reply shape', () {
    expect(pilotPersonaVoiceRules, contains("this persona's own `## Voice`"));
    const ownRule = {
      'amigo_bar': 'Uma frase só',
      'advogado_diabo': 'contraria abertamente o que a pessoa concluiu',
      'escuta_atenta': 'até doze palavras',
      'calmo_crise': 'com verbo de ordem',
      'provocador_criativo': 'algo esquisito, possível e inofensivo',
    };
    final prompts = {
      for (final id in ownRule.keys)
        id: CharacterConversationSkill.buildSystemPrompt(
          character: personas[id]!,
          userName: 'Alex',
          pilotVoiceEnabled: true,
          languageCode: 'pt',
        ),
    };
    for (final rule in ownRule.entries) {
      for (final prompt in prompts.entries) {
        expect(prompt.value.contains(rule.value), prompt.key == rule.key,
            reason: '${rule.key} em ${prompt.key}');
      }
    }
    // Exemplo que termina em pergunta ensina o molde comum às cinco vozes.
    for (final voice in pilotPersonaVoices.values) {
      final replies = voice.exampleDialogue
          .split('\n')
          .where((line) => line.startsWith('${voice.defaultName}:'));
      expect(replies, hasLength(3));
      expect(replies.where((line) => line.trimRight().endsWith('?')), isEmpty);
    }
  });

  test(
      'F21-04: collective chat complementarity works in both speaker orders without extra calls',
      () {
    final amigo = personas['amigo_bar']!;
    final advogado = personas['advogado_diabo']!;

    final orderAB = CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo, advogado],
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    final orderBA = CharacterConversationSkill.buildMainChatParticipationPrompt(
      [advogado, amigo],
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );

    for (final prompt in [orderAB, orderBA]) {
      expect(prompt, contains('**Amigo de bar:**'));
      expect(prompt, contains('**Advogado do diabo:**'));
      expect(prompt, contains('stay in your own role'));
      // The devil's-advocate posture used to be asked of every second voice.
      expect(prompt, isNot(contains('cut into an unchallenged premise')));
    }
    expect(
      orderAB.indexOf('### Amigo de bar'),
      lessThan(orderAB.indexOf('### Advogado do diabo')),
    );
    expect(
      orderBA.indexOf('### Advogado do diabo'),
      lessThan(orderBA.indexOf('### Amigo de bar')),
    );

    final replyPrompt = buildDiscussionReplySystemPrompt(
      character: advogado,
      languageInstruction: UserStorage.l10n.commentLanguageInstruction,
      reason: InviteReason.coverage,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(replyPrompt, contains(pilotPersonaVoiceRules.trim()));
    expect(replyPrompt, contains('stay in your own role'));
    expect(replyPrompt, isNot(contains('One dry line is not enough')));

    // Audit fix #1: main chat scopes pilot personas to pilotPersonaVoiceRules
    // instead of saying central Conversation Voice rules also apply.
    expect(
      orderAB,
      contains('instead of the central reply\'s `# Conversation Voice` rules'),
    );
    expect(
      orderAB,
      isNot(contains(
          'The Conversation Voice rules that apply to your main reply also apply')),
    );
    expect(
        orderAB, isNot(contains('Keep every voice distinct and substantive.')));
    expect(orderAB, contains('a short, dry line is fine'));

    // F21-06: in a group, each pilot persona keeps its own numbered rules
    // instead of the shared "opinion, question or humor" menu and length.
    String flat(String text) => text.replaceAll(RegExp(r'\s+'), ' ');
    for (final prompt in [orderAB, orderBA]) {
      expect(prompt, isNot(contains('or humor)')));
      expect(prompt, isNot(contains('add a different angle')));
      expect(
          flat(prompt),
          contains(
              'still keep the exact length their own `## Voice` rules set'));
      expect(
        prompt.lastIndexOf('</character_profile>'),
        lessThan(prompt.indexOf('## Before writing each persona line')),
      );
      expect(
          flat(prompt), contains('but never over facts, privacy, or safety'));
    }
    expect(flat(orderAB), contains('no joke, game, or challenge'));
    expect(orderAB, contains('For Amigo de bar and Advogado do diabo, reread'));

    // A persona outside the pilot keeps the flexible length and is not named.
    final mixed = CharacterConversationSkill.buildMainChatParticipationPrompt(
      [advogado, personas['socio_tecnico']!],
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(mixed, contains('For Advogado do diabo, reread'));
    expect(flat(mixed), contains('for any other persona, about three to six'));

    for (final called in [
      {'advogado_diabo'},
      {'amigo_bar', 'advogado_diabo'},
    ]) {
      String calledPrompt(bool on) =>
          flat(CharacterConversationSkill.buildMainChatParticipationPrompt(
            [amigo, advogado],
            userName: 'Alex',
            calledPersonaIds: called,
            pilotVoiceEnabled: on,
            languageCode: 'pt',
          ));
      expect(calledPrompt(true),
          contains('itself in the form its own `## Voice` rules set'));
      expect(calledPrompt(false),
          contains('itself with an opinion and its reason, even when'));
      expect(calledPrompt(false), isNot(contains('Before writing each')));
      expect(calledPrompt(false), contains('add a different angle'));
    }

    // The short extra calls (missing voice and follow-up) follow the same rule.
    for (final on in [true, false]) {
      final missing =
          flat(CharacterConversationSkill.buildMissingChatReplyPrompt(
        advogado,
        UserStorage.l10n.chatLanguageInstruction,
        pilotVoiceEnabled: on,
        languageCode: 'pt',
      ));
      final followUp = flat(buildDiscussionReplySystemPrompt(
        character: advogado,
        languageInstruction: UserStorage.l10n.commentLanguageInstruction,
        reason: InviteReason.coverage,
        pilotVoiceEnabled: on,
        languageCode: 'pt',
      ));
      for (final prompt in [missing, followUp]) {
        expect(prompt.contains('numbered rules in your own `## Voice` section'),
            on);
        expect(prompt.toLowerCase().contains('about three to six'), !on);
      }
    }

    // Physical danger is grave too: the challenge persona once joked about
    // driving after drinking.
    expect(pilotPersonaVoiceRules, contains('driving after drinking'));
    final provocador = VoiceComposer.resolveCharacter(
      personas['provocador_criativo']!,
      enabled: true,
      languageCode: 'pt',
    );
    expect(provocador.persona, contains('perigo físico'));
    // On the S25 it read its own instruction aloud ("a regra absurda é…").
    expect(provocador.persona, contains('sem chamá-la de "regra"'));
    expect(provocador.postHistoryInstructions, contains('perigo físico'));

    // Audit fix #2 & #3: comment channel removes Rule 3/4 fullness & warmth
    // contradictions and replaces unmodified default persona/examples sections
    // inside AGENTS.md in-memory without duplicating or losing custom notes.
    final oldAgentsMd = '''
# Amigo de bar (@amigo_bar)

## Identidade e política de atuação (SOUL & AGENTS)
${amigo.persona}

## Exemplos de diálogo
${amigo.mesExample}

## Custom User Note
Keep this note intact.
''';
    final commentWithAgentsMd = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/29.md#ts_1',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
      agentsMd: oldAgentsMd,
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    ).systemPrompt;
    expect(commentWithAgentsMd,
        isNot(contains('In good news, be glad with them')));
    expect(commentWithAgentsMd, isNot(contains('gently disagree')));
    expect(commentWithAgentsMd, isNot(contains('gets a fuller comment')));
    expect(commentWithAgentsMd,
        contains('never pad a reply just to sound fuller'));
    expect(commentWithAgentsMd, contains('disagree directly'));
    expect(commentWithAgentsMd, contains('Keep this note intact.'));
    expect(commentWithAgentsMd, isNot(contains(amigo.persona.trim())));
    expect(commentWithAgentsMd, isNot(contains(amigo.mesExample!.trim())));
    expect(
      commentWithAgentsMd,
      contains('described in `<persona_agents_md>` below.'),
    );

    // Round 2 & 3 audit fix: inline user edits inside AGENTS.md sections
    // (whether replacing OR appending a note to the original text) stay
    // authoritative and never mix/duplicate with the pilot overlay.
    final appendedInlineAgentsMd = '''
# Amigo de bar (@amigo_bar)

## Identidade e política de atuação (SOUL & AGENTS)
${amigo.persona}
Nota extra adicionada pelo dono nesta seção.

## Exemplos de diálogo
${amigo.mesExample}
{{user}}: teste extra
{{char}}: resposta customizada pelo dono.
''';
    final commentWithAppendedEdits = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/29.md#ts_2',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
      agentsMd: appendedInlineAgentsMd,
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    ).systemPrompt;
    final pilotAmigo = VoiceComposer.resolveCharacter(
      amigo,
      enabled: true,
      languageCode: 'pt',
    );
    expect(
      commentWithAppendedEdits,
      contains('Nota extra adicionada pelo dono nesta seção.'),
    );
    expect(
      commentWithAppendedEdits,
      contains(amigo.persona.trim()),
    );
    expect(
      commentWithAppendedEdits,
      isNot(contains(pilotAmigo.persona.trim())),
    );
    expect(
      commentWithAppendedEdits,
      contains('described in `<persona_agents_md>` below.'),
    );
    expect(commentWithAppendedEdits, isNot(contains('## Style Examples')));
  });

  test(
      'F21 directive gating: omits all 12 contradicting directives when pilot is active',
      () {
    final now = DateTime(2026, 12, 29, 20, 30);
    final candidate = PersonaDailyContextCandidate(
      factId: '2026/12/28.md#ts_1',
      title: 'Ideia',
      summary: 'Quero começar outro app.',
      timestamp: now.subtract(const Duration(days: 1)),
      kind: PersonaDailyContextKind.note,
    );
    final initiativeCtx = CharacterInitiativeContext(
      sourceEventId: 'wake:1',
      now: now,
      wakeReason: 'check_in',
    );

    for (final id in VoiceComposer.pilotCharacterIds) {
      final persona = personas[id]!;

      // 1. Private chat
      final privatePrompt = CharacterConversationSkill.buildSystemPrompt(
        character: persona,
        userName: 'Alex',
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );
      expect(privatePrompt, isNot(contains('three to six')), reason: id);
      expect(
        privatePrompt,
        isNot(contains('neither a target nor a limit')),
        reason: id,
      );
      expect(
        privatePrompt,
        isNot(contains('ask whether they want a suggestion')),
        reason: id,
      );

      // 2. Main chat (single called + collective)
      final mainCalledPrompt =
          CharacterConversationSkill.buildMainChatParticipationPrompt(
        [persona],
        userName: 'Alex',
        calledByUser: true,
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );
      expect(mainCalledPrompt, isNot(contains('three to six')), reason: id);
      expect(
        mainCalledPrompt,
        isNot(contains('neither a target nor a limit')),
        reason: id,
      );
      expect(
        mainCalledPrompt,
        isNot(contains('end with that question for the user')),
        reason: id,
      );
      expect(
        mainCalledPrompt,
        isNot(contains('with an opinion and its reason')),
        reason: id,
      );
      expect(
        mainCalledPrompt,
        isNot(contains('an opinion with its reason')),
        reason: id,
      );

      // 3. Missing chat reply repair
      final missingPrompt =
          CharacterConversationSkill.buildMissingChatReplyPrompt(
        persona,
        UserStorage.l10n.commentLanguageInstruction,
        userName: 'Alex',
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );
      expect(missingPrompt, isNot(contains('three to six')), reason: id);
      expect(
        missingPrompt,
        isNot(contains('neither a target nor a limit')),
        reason: id,
      );
      expect(
        missingPrompt,
        isNot(contains('an opinion with its reason')),
        reason: id,
      );

      // 4. Collective follow-up (discussion reply)
      final discussionPrompt = buildDiscussionReplySystemPrompt(
        character: persona,
        languageInstruction: UserStorage.l10n.commentLanguageInstruction,
        reason: InviteReason.coverage,
        userName: 'Alex',
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );
      expect(
        discussionPrompt,
        isNot(contains('clarifying question for the user')),
        reason: id,
      );
      expect(discussionPrompt, isNot(contains('three to six')), reason: id);
      expect(
        discussionPrompt,
        isNot(contains('neither a target nor a limit')),
        reason: id,
      );

      // 5. Diary comment (CommentAgentSkill + Prompts.commentSkillSystemPrompt)
      final commentPrompt = CommentAgentSkill(
        character: persona,
        factId: '2026/12/29.md#ts_1',
        workingDirectory: tempDir.path,
        userId: 'f21_vc',
        userName: 'Alex',
        forceReply: true,
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      ).systemPrompt;
      expect(
        commentPrompt,
        isNot(contains('agree, add a counterpoint, ask a sharp follow-up')),
        reason: id,
      );
      expect(
        commentPrompt,
        isNot(contains(
            'Ask at most one question, and only if it naturally helps the user continue.')),
        reason: id,
      );
      expect(
        commentPrompt,
        isNot(contains('You can agree with, build upon')),
        reason: id,
      );
      expect(commentPrompt, contains('disagree directly'), reason: id);

      // 6. Private initiative
      final initiativePrompt = CharacterInitiativeSkill.buildSystemPrompt(
        persona,
        initiativeCtx,
        'Alex',
        pilotVoiceEnabled: true,
        languageCode: 'pt',
      );
      expect(initiativePrompt, isNot(contains('three to six')), reason: id);
      expect(
        initiativePrompt,
        isNot(contains('neither a target nor a limit')),
        reason: id,
      );
      expect(
        initiativePrompt,
        isNot(contains('ask how it is going')),
        reason: id,
      );

      // 7. Daily message
      final dailyPrompt = PersonaDailyContextRanker.buildContextPrompt(
        character: persona,
        candidate: candidate,
        languageCode: 'pt',
        now: now,
        pilotVoiceEnabled: true,
      );
      expect(
        dailyPrompt,
        isNot(contains('fazer uma pergunta sobre ele')),
        reason: id,
      );

      // Verify effectiveCharacter.name is interpolated consistently in private chat
      // and comment prompts.
      expect(
        privatePrompt,
        contains('Speak as\n  ${persona.name}, never as an assistant'),
        reason: id,
      );
      expect(commentPrompt, contains('Name: ${persona.name}'), reason: id);
    }
  });

  test(
      'F21 mixed-pilot main chat tags pilot personas explicitly and avoids forcing opinions on called pilot personas',
      () {
    final escuta = personas['escuta_atenta']!;
    final socio = personas['socio_tecnico']!;

    final mixedPilotCalled =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [escuta, socio],
      userName: 'Alex',
      calledPersonaIds: const {'escuta_atenta'},
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(mixedPilotCalled, contains('### ${escuta.name} [Persona Pilot]'));
    expect(
      mixedPilotCalled,
      isNot(contains('### ${socio.name} [Persona Pilot]')),
    );
    expect(
      mixedPilotCalled,
      contains('For invited pilot personas (${escuta.name})'),
    );
    expect(
      mixedPilotCalled,
      contains('Other invited personas (${socio.name})'),
    );
    expect(
      mixedPilotCalled,
      isNot(contains('with an opinion and its reason')),
    );
    expect(
      mixedPilotCalled.replaceAll(RegExp(r'\s+'), ' '),
      contains(
        '${escuta.name} still keep the exact length their own `## Voice` rules set; '
        'for any other persona, about three to six',
      ),
    );
    expect(
      mixedPilotCalled,
      isNot(contains('end with that question for the user')),
    );

    final mixedIncumbentCalled =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [escuta, socio],
      userName: 'Alex',
      calledPersonaIds: const {'socio_tecnico'},
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(
      mixedIncumbentCalled,
      contains('with an opinion and its reason'),
    );
  });

  test(
      'F21 directive gating: non-pilot PT and English prompts stay byte-for-byte unchanged',
      () {
    final now = DateTime(2026, 12, 29, 20, 30);
    final candidate = PersonaDailyContextCandidate(
      factId: '2026/12/28.md#ts_1',
      title: 'Ideia',
      summary: 'Quero começar outro app.',
      timestamp: now.subtract(const Duration(days: 1)),
      kind: PersonaDailyContextKind.note,
    );
    final initiativeCtx = CharacterInitiativeContext(
      sourceEventId: 'wake:1',
      now: now,
      wakeReason: 'check_in',
    );
    final cases = <(String, CharacterModel, String)>[
      ('non-pilot pt', personas['socio_tecnico']!, 'pt'),
      ('pilot en', personas['amigo_bar']!, 'en'),
    ];

    for (final (label, char, lang) in cases) {
      expect(
        CharacterConversationSkill.buildSystemPrompt(
          character: char,
          userName: 'Alex',
          pilotVoiceEnabled: true,
          languageCode: lang,
        ),
        CharacterConversationSkill.buildSystemPrompt(
          character: char,
          userName: 'Alex',
          pilotVoiceEnabled: false,
          languageCode: lang,
        ),
        reason: '$label privateChat',
      );
      expect(
        CharacterConversationSkill.buildMainChatParticipationPrompt(
          [char],
          userName: 'Alex',
          calledByUser: true,
          pilotVoiceEnabled: true,
          languageCode: lang,
        ),
        CharacterConversationSkill.buildMainChatParticipationPrompt(
          [char],
          userName: 'Alex',
          calledByUser: true,
          pilotVoiceEnabled: false,
          languageCode: lang,
        ),
        reason: '$label mainChat',
      );
      expect(
        CharacterConversationSkill.buildMissingChatReplyPrompt(
          char,
          UserStorage.l10n.commentLanguageInstruction,
          userName: 'Alex',
          pilotVoiceEnabled: true,
          languageCode: lang,
        ),
        CharacterConversationSkill.buildMissingChatReplyPrompt(
          char,
          UserStorage.l10n.commentLanguageInstruction,
          userName: 'Alex',
          pilotVoiceEnabled: false,
          languageCode: lang,
        ),
        reason: '$label missingChatReply',
      );
      expect(
        buildDiscussionReplySystemPrompt(
          character: char,
          languageInstruction: UserStorage.l10n.commentLanguageInstruction,
          reason: InviteReason.coverage,
          userName: 'Alex',
          pilotVoiceEnabled: true,
          languageCode: lang,
        ),
        buildDiscussionReplySystemPrompt(
          character: char,
          languageInstruction: UserStorage.l10n.commentLanguageInstruction,
          reason: InviteReason.coverage,
          userName: 'Alex',
          pilotVoiceEnabled: false,
          languageCode: lang,
        ),
        reason: '$label discussionReply',
      );
      expect(
        CommentAgentSkill(
          character: char,
          factId: '2026/12/29.md#ts_1',
          workingDirectory: tempDir.path,
          userId: 'f21_vc',
          userName: 'Alex',
          forceReply: true,
          pilotVoiceEnabled: true,
          languageCode: lang,
        ).systemPrompt,
        CommentAgentSkill(
          character: char,
          factId: '2026/12/29.md#ts_1',
          workingDirectory: tempDir.path,
          userId: 'f21_vc',
          userName: 'Alex',
          forceReply: true,
          pilotVoiceEnabled: false,
          languageCode: lang,
        ).systemPrompt,
        reason: '$label comment',
      );
      expect(
        CharacterInitiativeSkill.buildSystemPrompt(
          char,
          initiativeCtx,
          'Alex',
          pilotVoiceEnabled: true,
          languageCode: lang,
        ),
        CharacterInitiativeSkill.buildSystemPrompt(
          char,
          initiativeCtx,
          'Alex',
          pilotVoiceEnabled: false,
          languageCode: lang,
        ),
        reason: '$label initiative',
      );
      expect(
        PersonaDailyContextRanker.buildContextPrompt(
          character: char,
          candidate: candidate,
          languageCode: lang,
          now: now,
          pilotVoiceEnabled: true,
        ),
        PersonaDailyContextRanker.buildContextPrompt(
          character: char,
          candidate: candidate,
          languageCode: lang,
          now: now,
          pilotVoiceEnabled: false,
        ),
        reason: '$label daily',
      );
    }
  });
}
