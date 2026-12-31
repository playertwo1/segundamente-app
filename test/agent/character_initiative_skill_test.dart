import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_initiative_skill.dart';
import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/tool_dispatch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  late CharacterModel character;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('memex_initiative_skill_');
    await FileSystemService.init(tempRoot.path);
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她珍惜平常的来往，不把小事说得很重。',
      enabled: true,
    );
    await CharacterWorkspaceService().ensureInitialized('user-1', character);
  });

  tearDown(() async {
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('offers memory retrieval and two continuous initiative choices', () {
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-1',
        now: DateTime.parse('2026-07-13T21:00:00+08:00'),
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (_) {},
    );
    final names = skill.tools!.map((tool) => tool.name).toSet();

    expect(names, containsAll(['Glob', 'Grep', 'Read', 'Remember']));
    expect(names, containsAll(['Speak', 'SleepUntil']));
    expect(names, isNot(contains('ThinkLater')));
    expect(names, isNot(contains('StayQuiet')));
    expect(names, isNot(contains('SendActionMessage')));
    expect(names, isNot(contains('SaveComment')));
    expect(
        skill.systemPrompt, contains('original life record is deliberately'));
    expect(skill.systemPrompt, contains("Preserve this character's"));
    expect(skill.systemPrompt, contains('own voice'));
    expect(skill.systemPrompt, contains('answer truthfully'));
    expect(skill.systemPrompt, contains('never from a score or field'));
    expect(skill.systemPrompt, contains('never gates imposed by the system'));
    expect(skill.systemPrompt, isNot(contains('There is no system push')));
    expect(skill.systemPrompt, contains('private system notification'));
    expect(skill.systemPrompt, contains('shared'));
    expect(skill.systemPrompt, contains('daily notification budget'));
    expect(skill.systemPrompt, contains('neither a target nor a limit'));
    expect(skill.systemPrompt, contains(conversationVoiceRules));
  });

  test('initiative prompt carries the voice rules exactly once', () async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    final original = await UserStorage.getLocale();
    addTearDown(() => UserStorage.setLocale(original));

    for (final tag in ['pt', 'en']) {
      await UserStorage.setLocale(Locale(tag));
      final prompt = CharacterInitiativeSkill.buildSystemPrompt(
        character.copyWith(mesExample: 'Exemplo de {{char}}.'),
        CharacterInitiativeContext(
          sourceEventId: 'event-voice',
          now: DateTime.parse('2026-07-13T21:00:00+08:00'),
        ),
        'Rafael',
      );

      expect(prompt.split(conversationVoiceRules).length - 1, 1, reason: tag);
      expect(
        prompt.indexOf(conversationVoiceRules),
        lessThan(prompt.indexOf('## Style Examples')),
      );
      expect(prompt, contains('answer truthfully'));
      expect(prompt, contains('safety, truthfulness, privacy'));
      expect(prompt, contains('offline life'));
    }
  });

  test('initiative prompt states the output language before the voice rules',
      () async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    final original = await UserStorage.getLocale();
    addTearDown(() => UserStorage.setLocale(original));

    const expectedByTag = {
      'pt': 'Portuguese (pt)',
      'en': 'English language',
    };
    for (final entry in expectedByTag.entries) {
      await UserStorage.setLocale(Locale(entry.key));
      final prompt = CharacterInitiativeSkill.buildSystemPrompt(
        character,
        CharacterInitiativeContext(
          sourceEventId: 'event-language',
          now: DateTime.parse('2026-07-13T21:00:00+08:00'),
        ),
        'Rafael',
      );
      final languageLine =
          'Language: ${UserStorage.l10n.commentLanguageInstruction}';

      expect(prompt, contains(languageLine), reason: entry.key);
      expect(prompt, contains(entry.value), reason: entry.key);
      expect(
        prompt.indexOf(languageLine),
        lessThan(prompt.indexOf(conversationVoiceRules)),
        reason: entry.key,
      );
    }
  });

  test('keeps future reflection available without a fixed retry count', () {
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-2',
        now: DateTime.parse('2026-07-13T21:00:00+08:00'),
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (_) {},
    );

    expect(
      skill.tools!.map((tool) => tool.name),
      contains('SleepUntil'),
    );
    expect(skill.systemPrompt, isNot(contains('Deferral is no longer')));
    expect(skill.systemPrompt, contains('not a permanent shutdown'));
  });

  test('applies post-history instructions to proactive character prompts', () {
    final skill = CharacterInitiativeSkill(
      character: character.copyWith(
        systemPromptOverride: 'Mantenha {{char}} consistente.',
        mesExample: 'Exemplo de {{char}} com {{user}}.',
        postHistoryInstructions: 'Fale com {{user}} como {{char}}.',
      ),
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-post-history',
        now: DateTime.parse('2026-07-13T21:00:00+08:00'),
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (_) {},
    );
    final prompt = skill.systemPrompt;

    expect(prompt, contains('Mantenha 瑶瑶 consistente.'));
    expect(prompt, contains('Exemplo de 瑶瑶 com Rafael.'));
    expect(prompt, contains('Fale com Rafael como 瑶瑶.'));
    expect(
      prompt.indexOf('## Choose One Action'),
      lessThan(prompt.lastIndexOf('<character_post_history_instructions>')),
    );
  });

  test('Speak includes the character-selected next wake', () {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    CharacterInitiativeDecision? decision;
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-speak',
        now: now,
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (value) => decision = value,
    );
    final tool = skill.tools!.singleWhere((tool) => tool.name == 'Speak');
    final properties = tool.parameters['properties'] as Map;
    final messagesSchema = properties['messages'] as Map;
    expect(messagesSchema['items'], {'type': 'string'});
    expect(
      (properties['emoji'] as Map)['enum'],
      containsAll(['affection', 'moon', 'wave']),
    );
    expect(
      tool.parameters['required'],
      ['next_wake_at', 'next_wake_reason'],
    );

    Function.apply(tool.executable!, [
      ['想起你了。'],
      'warm_smile',
      now.add(const Duration(hours: 5)).toIso8601String(),
      '晚上想再看看她有没有说话。',
    ]);

    expect(decision?.action, CharacterInitiativeAction.speak);
    expect(
      decision?.messages,
      [
        CharacterOutgoingMessage.text('想起你了。'),
        CharacterOutgoingMessage.emoji('😊'),
      ],
    );
    expect(decision?.wakeAt, now.add(const Duration(hours: 5)));
  });

  test('Speak downgrades a legacy textual emoji placeholder to text', () {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    CharacterInitiativeDecision? decision;
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-legacy-emoji',
        now: now,
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (value) => decision = value,
    );
    final tool = skill.tools!.singleWhere(
      (item) => item.name == 'Speak',
    );

    Function.apply(tool.executable!, [
      [
        {'type': 'emoji', 'content': '[smile]'},
      ],
      null,
      now.add(const Duration(hours: 1)).toIso8601String(),
      '稍后再想想。',
    ]);

    expect(
      decision?.messages,
      [CharacterOutgoingMessage.text('[smile]')],
    );
  });

  test('Speak can send a Fluent emoji without a text bubble', () {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    CharacterInitiativeDecision? decision;
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-emoji-only',
        now: now,
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (value) => decision = value,
    );
    final tool = skill.tools!.singleWhere((item) => item.name == 'Speak');

    Function.apply(tool.executable!, [
      null,
      'wave',
      now.add(const Duration(hours: 2)).toIso8601String(),
      '晚一点再看看。',
    ]);

    expect(
      decision?.messages,
      [CharacterOutgoingMessage.emoji('👋')],
    );
  });

  test('SleepUntil stays quiet now without ending future initiative', () {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    CharacterInitiativeDecision? decision;
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-sleep',
        now: now,
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (value) => decision = value,
    );
    final tool = skill.tools!.singleWhere((tool) => tool.name == 'SleepUntil');

    Function.apply(tool.executable!, [
      now.add(const Duration(days: 1)).toIso8601String(),
      '明天再自然地想想要不要找她。',
    ]);

    expect(decision?.action, CharacterInitiativeAction.sleepUntil);
    expect(decision?.messages, isEmpty);
    expect(decision?.wakeAt, now.add(const Duration(days: 1)));
  });

  test('can deliberately resolve an obsolete pending thought', () {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-3',
        now: now,
        pendingThoughts: [
          CharacterPendingThought(
            id: 'thought-1',
            sourceEventId: 'older-event',
            reason: '本来想晚点问问她。',
            createdAt: now.subtract(const Duration(hours: 2)),
            wakeAt: now.add(const Duration(hours: 1)),
          ),
        ],
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (_) {},
    );

    expect(
      skill.tools!.map((tool) => tool.name),
      contains('ResolvePendingThought'),
    );
    expect(skill.systemPrompt, contains('newer moment'));
  });

  test('SuggestTask tool attaches a TodoProposal onto speak decision',
      () async {
    final now = DateTime.parse('2026-07-13T21:00:00+08:00');
    CharacterInitiativeDecision? decision;
    final skill = CharacterInitiativeSkill(
      character: character,
      userId: 'user-1',
      userName: 'Rafael',
      context: CharacterInitiativeContext(
        sourceEventId: 'event-task',
        now: now,
      ),
      workspaceService: CharacterWorkspaceService(),
      onDecision: (val) => decision = val,
    );

    final suggestTool =
        skill.tools!.singleWhere((t) => t.name == 'SuggestTask');
    final speakTool = skill.tools!.singleWhere((t) => t.name == 'Speak');

    // Call SuggestTask
    await callTool<dynamic>(suggestTool, {
      'title': 'Beber mais água',
      'date_state': 'unspecified',
      'due_date': '',
      'date_phrase': '',
      'time_state': 'unspecified',
      'due_time': '',
      'time_phrase': '',
    });

    // Call Speak
    Function.apply(speakTool.executable!, [
      ['Não se esqueça de se hidratar hoje.'],
      null,
      now.add(const Duration(hours: 4)).toIso8601String(),
      'Depois vejo se ela bebeu água.',
    ]);

    expect(decision, isNotNull);
    expect(decision!.action, CharacterInitiativeAction.speak);
    expect(decision!.suggestedTask, isNotNull);
    expect(decision!.suggestedTask!.title, 'Beber mais água');
  });
}
