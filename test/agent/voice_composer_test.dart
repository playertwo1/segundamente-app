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
      'F21 directive gating: omits all 12 contradicting directives when pilot is active and keeps inactive/non-pilot/EN unchanged',
      () {
    final amigo = personas['amigo_bar']!;
    final escuta = personas['escuta_atenta']!;
    final curador = personas['curador']!;
    final now = DateTime(2026, 12, 30, 10, 0);
    final candidate = PersonaDailyContextCandidate(
      factId: '2026/12/29.md#ts_1',
      title: 'Ideia',
      summary: 'Quero começar outro app.',
      timestamp: now.subtract(const Duration(days: 1)),
      kind: PersonaDailyContextKind.note,
    );
    final initiativeCtx = CharacterInitiativeContext(
      sourceEventId: 'wake:gating',
      now: now,
      wakeReason: 'check_in',
    );

    // 1. Private chat (CharacterConversationSkill.buildSystemPrompt)
    final privatePilot = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(privatePilot, isNot(contains('three to six')));
    expect(privatePilot, isNot(contains('give the thought the room it needs')));
    expect(
      privatePilot,
      isNot(contains('ask whether they want a suggestion')),
    );
    expect(privatePilot, contains('Speak as\n  ${amigo.name}'));

    final privateOff = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    );
    expect(privateOff, contains('three to six'));
    expect(privateOff, contains('ask whether they want a suggestion'));

    final privateEnPilotOn = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'en',
    );
    final privateEnPilotOff = CharacterConversationSkill.buildSystemPrompt(
      character: amigo,
      userName: 'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'en',
    );
    expect(privateEnPilotOn, equals(privateEnPilotOff));

    final privateNonPilotOn = CharacterConversationSkill.buildSystemPrompt(
      character: curador,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    final privateNonPilotOff = CharacterConversationSkill.buildSystemPrompt(
      character: curador,
      userName: 'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    );
    expect(privateNonPilotOn, equals(privateNonPilotOff));

    // 2. Main chat participation (pure pilot + called pilot)
    final mainPilotSingleCalled =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [escuta],
      userName: 'Alex',
      calledByUser: true,
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(mainPilotSingleCalled, isNot(contains('three to six')));
    expect(
      mainPilotSingleCalled,
      isNot(contains('end with that\n  question for the user')),
    );
    expect(
      mainPilotSingleCalled,
      isNot(contains('with an opinion and its reason')),
    );
    expect(
      mainPilotSingleCalled,
      contains('in the form\nits own `## Voice` rules set'),
    );

    final mainPilotMultiCalled =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo, escuta],
      userName: 'Alex',
      calledByUser: true,
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(mainPilotMultiCalled, isNot(contains('three to six')));
    expect(mainPilotMultiCalled, isNot(contains('with an opinion')));
    expect(mainPilotMultiCalled, isNot(contains('an opinion with its reason')));
    expect(
      mainPilotMultiCalled,
      contains('in the form\nits own `## Voice` rules set'),
    );

    // 3. Mixed-pilot main chat turn tags pilot personas explicitly
    final mainMixed =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo, curador],
      userName: 'Alex',
      calledPersonaIds: const {'amigo_bar'},
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(
      mainMixed,
      contains('For invited pilot personas (Amigo de bar), follow '
          '`# Conversation Voice (Persona Pilot)`'),
    );
    expect(
      mainMixed,
      contains(
          'other invited personas keep the central `# Conversation Voice` rules'),
    );
    expect(mainMixed, contains('### Amigo de bar (Persona Pilot)'));
    expect(mainMixed, contains('### Curador\n'));
    expect(mainMixed, isNot(contains('### Curador (Persona Pilot)')));
    expect(
      mainMixed,
      contains(
          'Amigo de bar\n  still keep the exact length their own `## Voice` rules set; for any other\n  persona, about three to six'),
    );
    expect(mainMixed, isNot(contains('with an opinion and its reason')));
    expect(
      mainMixed,
      contains('in the form\nits own `## Voice` rules set'),
    );

    // When only the non-pilot persona is called in a mixed turn, keep opinion rule
    final mainMixedNonPilotCalled =
        CharacterConversationSkill.buildMainChatParticipationPrompt(
      [amigo, curador],
      userName: 'Alex',
      calledPersonaIds: const {'curador'},
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(
      mainMixedNonPilotCalled,
      contains('with an opinion and its reason'),
    );

    // 4. Missing-reply repair (CharacterConversationSkill.buildMissingChatReplyPrompt)
    final missingPilot = CharacterConversationSkill.buildMissingChatReplyPrompt(
      escuta,
      UserStorage.l10n.commentLanguageInstruction,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(missingPilot, isNot(contains('three to six')));
    expect(missingPilot, isNot(contains('an opinion with its reason')));
    expect(missingPilot, isNot(contains('angle of its own and develop it')));

    final missingOff = CharacterConversationSkill.buildMissingChatReplyPrompt(
      escuta,
      UserStorage.l10n.commentLanguageInstruction,
      userName: 'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    );
    expect(missingOff, contains('three to six'));
    expect(missingOff, contains('an opinion with its reason'));

    // 5. Collective follow-up (buildDiscussionReplySystemPrompt)
    final discussionPilot = buildDiscussionReplySystemPrompt(
      character: amigo,
      languageInstruction: UserStorage.l10n.commentLanguageInstruction,
      reason: InviteReason.coverage,
      userName: 'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(
        discussionPilot, isNot(contains('clarifying question for the user')));
    expect(discussionPilot, isNot(contains('three to six')));

    final discussionOff = buildDiscussionReplySystemPrompt(
      character: amigo,
      languageInstruction: UserStorage.l10n.commentLanguageInstruction,
      reason: InviteReason.coverage,
      userName: 'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    );
    expect(discussionOff, contains('clarifying question for the user'));
    expect(discussionOff, contains('three to six'));

    // 6. Diary comments (CommentAgentSkill + Prompts.commentSkillSystemPrompt)
    final commentPilot = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/30.md#ts_1',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    ).systemPrompt;
    expect(
      commentPilot,
      isNot(contains('agree, add a counterpoint, ask a sharp follow-up')),
    );
    expect(commentPilot, isNot(contains('Ask at most one question')));
    expect(commentPilot, isNot(contains('You can agree with')));

    final commentOff = CommentAgentSkill(
      character: amigo,
      factId: '2026/12/30.md#ts_1',
      workingDirectory: tempDir.path,
      userId: 'f21_vc',
      userName: 'Alex',
      forceReply: true,
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    ).systemPrompt;
    expect(
      commentOff,
      contains('agree, add a counterpoint, ask a sharp follow-up'),
    );
    expect(commentOff, contains('Ask at most one question'));
    expect(commentOff, contains('You can agree with'));

    // 7. Initiative (CharacterInitiativeSkill.buildSystemPrompt)
    final initiativePilot = CharacterInitiativeSkill.buildSystemPrompt(
      amigo,
      initiativeCtx,
      'Alex',
      pilotVoiceEnabled: true,
      languageCode: 'pt',
    );
    expect(initiativePilot, isNot(contains('three to six')));
    expect(initiativePilot, isNot(contains('ask how it is going')));

    final initiativeOff = CharacterInitiativeSkill.buildSystemPrompt(
      amigo,
      initiativeCtx,
      'Alex',
      pilotVoiceEnabled: false,
      languageCode: 'pt',
    );
    expect(initiativeOff, contains('three to six'));
    expect(initiativeOff, contains('ask how it is going'));

    // 8. Daily message (PersonaDailyContextRanker.buildContextPrompt)
    final dailyPilotPt = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'pt_BR',
      now: now,
      pilotVoiceEnabled: true,
    );
    expect(dailyPilotPt, isNot(contains('fazer uma pergunta sobre ele')));

    final dailyOffPt = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'pt_BR',
      now: now,
      pilotVoiceEnabled: false,
    );
    expect(dailyOffPt, contains('fazer uma pergunta sobre ele'));

    final dailyEnOn = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'en_US',
      now: now,
      pilotVoiceEnabled: true,
    );
    final dailyEnOff = PersonaDailyContextRanker.buildContextPrompt(
      character: amigo,
      candidate: candidate,
      languageCode: 'en_US',
      now: now,
      pilotVoiceEnabled: false,
    );
    expect(dailyEnOn, equals(dailyEnOff));
    expect(dailyEnOn, contains('ask about it'));
  });
}
