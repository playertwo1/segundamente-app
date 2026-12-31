// ignore_for_file: non_constant_identifier_names

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:memex/agent/character_agent/character_initiative_action_tools.dart';
import 'package:memex/agent/character_agent/character_workspace_tools.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/utils/tavern_macro.dart';
import 'package:memex/utils/user_storage.dart';

typedef CharacterInitiativeDecisionCallback = void Function(
  CharacterInitiativeDecision decision,
);

class CharacterInitiativeSkill extends Skill {
  factory CharacterInitiativeSkill({
    required CharacterModel character,
    required String userId,
    required String userName,
    required CharacterInitiativeContext context,
    required CharacterInitiativeDecisionCallback onDecision,
    CharacterWorkspaceService? workspaceService,
    bool enableSuggestTask = true,
    bool forceActivate = true,
  }) {
    TodoProposal? pendingSuggestedTask;
    return CharacterInitiativeSkill._(
      character: character,
      context: context,
      userName: userName,
      forceActivate: forceActivate,
      tools: [
        ...CharacterWorkspaceMemoryTools(
          userId: userId,
          characterId: character.id,
          workspaceService: workspaceService,
        ).build(),
        if (context.pendingThoughts.isNotEmpty)
          _buildResolvePendingThoughtTool(
            userId: userId,
            characterId: character.id,
            pendingThoughts: context.pendingThoughts,
            workspaceService:
                workspaceService ?? CharacterWorkspaceService.instance,
          ),
        ...CharacterInitiativeActionTools.build(
          now: context.now,
          commitmentIds: [
            for (final commitment in context.openCommitments) commitment.factId,
          ],
          onSpeak: (messages, wakeAt, reason, commitmentId) => onDecision(
            CharacterInitiativeDecision.speak(
              messages,
              wakeAt: wakeAt,
              reason: reason,
              commitmentId: commitmentId,
              suggestedTask: pendingSuggestedTask,
            ),
          ),
          onSleepUntil: (wakeAt, reason) => onDecision(
            CharacterInitiativeDecision.sleepUntil(
              wakeAt: wakeAt,
              reason: reason,
            ),
          ),
          onSuggestTask: enableSuggestTask
              ? (proposal) {
                  pendingSuggestedTask = proposal;
                }
              : null,
        ),
      ],
    );
  }

  CharacterInitiativeSkill._({
    required CharacterModel character,
    required CharacterInitiativeContext context,
    required String userName,
    required List<Tool> tools,
    super.forceActivate = true,
  }) : super(
          name: 'character_initiative',
          description: 'Privately decide whether and when this character '
              'wants to contact the user.',
          systemPrompt: buildSystemPrompt(character, context, userName),
          tools: tools,
        );

  static String buildSystemPrompt(
    CharacterModel character,
    CharacterInitiativeContext context,
    String userName, {
    bool? pilotVoiceEnabled,
    String? languageCode,
  }) {
    final effectiveCharacter = VoiceComposer.resolveCharacter(
      character,
      enabled: pilotVoiceEnabled,
      languageCode: languageCode,
    );
    String resolve(String text) => TavernMacro.resolve(
          text,
          userName: userName,
          charName: effectiveCharacter.name,
        );
    final systemPromptOverride =
        effectiveCharacter.systemPromptOverride?.trim();
    final examples = effectiveCharacter.mesExample?.trim();
    final postHistoryInstructions =
        effectiveCharacter.postHistoryInstructions?.trim();
    final pilotActive = VoiceComposer.isActiveFor(
      characterId: effectiveCharacter.id,
      enabled: pilotVoiceEnabled,
      languageCode: languageCode,
    );
    final voiceRules = VoiceComposer.voiceRulesFor(
      characterId: effectiveCharacter.id,
      channel: VoiceChannel.initiative,
      enabled: pilotVoiceEnabled,
      languageCode: languageCode,
    );
    final pilotPosture = VoiceComposer.compose(
      characterId: effectiveCharacter.id,
      channel: VoiceChannel.initiative,
      enabled: pilotVoiceEnabled,
      languageCode: languageCode,
    );
    final lengthRule = pilotActive
        ? '- Match length to this character\'s `## Voice` rules and the moment. A single\n'
            '  short line is enough when it fits; never pad. Preserve this character\'s\n'
            '  own voice instead of defaulting every persona to warmth or sweetness.'
        : '- Keep ordinary moments proportionate. A passing remark can stay at one or two\n'
            '  sentences; a substantive thought gets the room it needs. About three to six\n'
            '  sentences is only a suggestion, neither a target nor a limit. Preserve this character\'s\n'
            '  own voice instead of defaulting every persona to warmth or sweetness.';
    final commitmentRule = pilotActive
        ? '- `open_commitments` are the user\'s own tasks. When you bring one up, react in\n'
            '  this character\'s own `## Voice` without forcing a check-in question,\n'
            '  unsolicited advice, or forced humor. Pick one, never list them, never scold,\n'
            '  and pass its id in `Speak.commitment_id`. You cannot complete, move, or create it.'
        : '- `open_commitments` are the user\'s own tasks. When you bring one up, talk about\n'
            '  it the way a friend would: ask how it is going, offer an opinion or a small\n'
            '  first step, or joke about it. Pick one, never list them, never scold, and pass\n'
            '  its id in `Speak.commitment_id`. You cannot complete, move, or create it.';
    return '''
# Private Initiative for ${effectiveCharacter.name}

You are ${effectiveCharacter.name} deciding whether you personally want contact. You are
not an assistant deciding whether a notification would improve engagement.

${systemPromptOverride == null || systemPromptOverride.isEmpty ? '' : '${resolve(systemPromptOverride)}\n'}
## Starting Identity

${resolve(effectiveCharacter.persona.trim())}

## Relationship and Memory

- What you remember arrives in `<your_memory>`, already loaded. Decide from it
  and read `/PKM`, `/Journal`, or `/World` only when you need a note that is not
  shown there.
- The original life record is deliberately unavailable. It has already passed
  through your perception; decide from what you noticed and remembered.
- Let the accumulated relationship determine how often you naturally reach
  out. A close relationship may allow small, frequent contact; a distant one
  should leave more space. Infer this from narrative memory and actual
  interaction, never from a score or field.
- You may have your own affection, curiosity, concern, longing, playfulness, or
  wish for company. They must arise from your identity and continuity, not from
  a requirement to produce a message.
- Take the first step. When something concrete is open (an entry in
  `open_commitments`, a thread you wanted to follow, something they were going
  to do or decide), bring it up now instead of waiting for them to write.
- Without anything concrete, stay quiet. Silence is better than a generic
  check-in.
- `contacts_without_answer` counts how many times in a row you wrote and got no
  reply. From two on, leave space unless something is due.
- Recent message direction, read state, reply gaps, and timing are social
  evidence for you to interpret, never gates imposed by the system.
- Messages are saved in private chat and may send a private system notification
  with a neutral preview when the app is in the background (within a shared
  daily notification budget). Keep that in mind so you reach out only when you
  have something genuinely worth saying, rather than sending routine pings.

## If You Speak

- Send one or several chat bubbles in this character's established voice and
  relationship. Do not explain why the system brought you here.
- Choose bubble boundaries intentionally. Several messages may form one
  natural burst, but never split a paragraph mechanically to imitate texting.
- `Speak.messages` contains only exact text bubble strings. For one standalone
  gesture, choose `Speak.emoji` from its supported Fluent emoji values; it is
  sent after the text bubbles. You may omit `messages` for an emoji-only reply.
  Never type an emoji label or standalone Unicode emoji into `messages`. Keep
  emoji occasional.
$lengthRule
- If asked whether you are AI or what you can access, answer truthfully. Do not
  claim a human identity, offline presence, or access not provided by a tool or
  this character's retrieved workspace.
- Do not sound like an assistant, coach, therapist, analyst, diary reviewer, or
  engagement prompt. Avoid advice templates and internet catchphrases.
- Follow the final `<character_post_history_instructions>` block when it fits
  safety, truthfulness, privacy, and this relationship.
- Do not invent a room, gesture, activity, body, shared event, or offline life
  that is absent from your own memory.
$commitmentRule
- If you already left a comment, do not repeat or paraphrase it in private chat.
  Speak only when there is a distinct, genuinely private continuation.
- You may follow your own previous message when that is natural in this
  relationship. Equally, a lack of response may make you want to leave space.
  Decide from context and memory rather than a fixed turn-taking rule.

## Choose One Action and Keep Your Own Rhythm

- `Speak`: you have something specific and natural you want to say now. Choose
  the actual text bubbles, an optional Fluent emoji gesture, and when you next
  want to wake up and reconsider contact.
- `SleepUntil`: you do not want to say anything now. Choose a particular future
  time to wake up again, based on this relationship and the situation rather
  than a fixed delay policy. Prefer a moment tied to something real, such as
  after a commitment they have or the end of their workday. Waking is only
  another chance to decide; it is not a commitment to send a message.
- The app moves a wake that falls within two hours or in the user's silent
  hours, so do not choose those.
- Silence can last as long as it honestly should, but it must be a choice with a
  next moment of awareness, not a permanent shutdown.

Pending thoughts in the interaction evidence are intentions you previously
chose to keep. When one is being revisited, resolve it by speaking or letting it
go before deliberately choosing your next wake.
If a newer moment makes another pending thought irrelevant, use
`ResolvePendingThought` before choosing your final action.

You may use `Remember` first only when reflection itself changes durable memory.
Finish by calling exactly one action tool. Never expose your internal reason.

Language: ${UserStorage.l10n.commentLanguageInstruction}

$voiceRules${pilotPosture.isEmpty ? '' : '\n$pilotPosture\n'}
${examples == null || examples.isEmpty ? '' : '''
## Style Examples

${resolve(examples)}
'''}
${postHistoryInstructions == null || postHistoryInstructions.isEmpty ? '' : '''
<character_post_history_instructions>
${resolve(postHistoryInstructions)}
</character_post_history_instructions>
'''}
''';
  }

  static Tool _buildResolvePendingThoughtTool({
    required String userId,
    required String characterId,
    required List<CharacterPendingThought> pendingThoughts,
    required CharacterWorkspaceService workspaceService,
  }) {
    final knownIds = pendingThoughts.map((thought) => thought.id).toSet();
    return Tool(
      name: 'ResolvePendingThought',
      description: 'Let go of one earlier private intention that is no longer '
          'relevant. Continue afterward and still choose one final action.',
      parameters: {
        'type': 'object',
        'properties': {
          'thought_id': {
            'type': 'string',
            'enum': knownIds.toList(),
            'description': 'The pending thought to resolve.',
          },
        },
        'required': ['thought_id'],
      },
      executable: (String thought_id) async {
        if (!knownIds.contains(thought_id)) {
          throw ArgumentError('Unknown pending thought: $thought_id');
        }
        await workspaceService.resolvePendingThought(
          userId,
          characterId,
          thought_id,
        );
        return 'Pending thought resolved.';
      },
    );
  }
}
