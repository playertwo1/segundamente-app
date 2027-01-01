import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:memex/agent/character_agent/character_workspace_tools.dart';
import 'package:memex/agent/prompts.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/agent/skills/character_tools_factory.dart';
import 'package:memex/agent/skills/comment_agent/tools/comment_tools.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/tavern_macro.dart';
import 'package:memex/utils/user_storage.dart';

/// Skill for in-character responses to the user's private timeline entries.
bool _alreadyIn(String? agentsMd, String text) =>
    text.trim().isNotEmpty && (agentsMd ?? '').contains(text.trim());

class CommentAgentSkill extends Skill {
  CommentAgentSkill({
    CharacterModel? character,
    required String factId,
    required String workingDirectory,
    required String userId,
    String userName = '',
    String? forcedReplyToId,
    String? fallbackReplyToId,
    bool forceReply = false,
    String? agentsMd,
    String? livingMemory,
    List<CharacterModel> activeParticipants = const [],
    bool? pilotVoiceEnabled,
    String? languageCode,
    super.forceActivate,
  }) : super(
          name: "persona_comment",
          description: Prompts.commentAgentSkillDescription,
          systemPrompt: _buildSystemPrompt(
            character: character,
            userName: userName,
            forceReply: forceReply,
            agentsMd: agentsMd,
            livingMemory: livingMemory,
            activeParticipants: activeParticipants,
            pilotVoiceEnabled: pilotVoiceEnabled,
            languageCode: languageCode,
          ),
          tools: _buildTools(
            userId: userId,
            workingDirectory: workingDirectory,
            factId: factId,
            characterId: character?.id,
            forcedReplyToId: forcedReplyToId,
            fallbackReplyToId: fallbackReplyToId,
            forceReply: forceReply,
            activeParticipants: activeParticipants,
          ),
        );

  static String _buildSystemPrompt({
    CharacterModel? character,
    required String userName,
    required bool forceReply,
    String? agentsMd,
    String? livingMemory,
    List<CharacterModel> activeParticipants = const [],
    bool? pilotVoiceEnabled,
    String? languageCode,
  }) {
    final effectiveCharacter = character == null
        ? null
        : VoiceComposer.resolveCharacter(
            character,
            enabled: pilotVoiceEnabled,
            languageCode: languageCode,
          );
    final pilotActive = effectiveCharacter != null &&
        VoiceComposer.isActiveFor(
          characterId: effectiveCharacter.id,
          enabled: pilotVoiceEnabled,
          languageCode: languageCode,
        );
    final effectiveAgentsMd = _applyPilotOverlayToAgentsMd(
      agentsMd: agentsMd,
      original: character,
      effective: effectiveCharacter,
      pilotActive: pilotActive,
    );
    final personaBuffer = StringBuffer();
    if (effectiveCharacter != null) {
      final charName = effectiveCharacter.name;
      String m(String text) =>
          TavernMacro.resolve(text, userName: userName, charName: charName);
      personaBuffer.writeln("Name: $charName (@${effectiveCharacter.id})");
      personaBuffer.writeln("Tags: ${effectiveCharacter.tags.join(', ')}");
      // AGENTS.md usually carries the same profile; sending it twice only
      // costs tokens on every comment. When the F21 pilot is active and the
      // user edited the persona section inline in AGENTS.md, defer to their
      // living section instead of mixing it with the pilot text.
      final personaDefinedInAgentsMd =
          _alreadyIn(effectiveAgentsMd, effectiveCharacter.persona) ||
              (pilotActive &&
                  _hasNonEmptyAgentsMdSection(
                    effectiveAgentsMd,
                    _agentsMdPersonaHeading,
                  ));
      personaBuffer.writeln(
        personaDefinedInAgentsMd
            ? '### Persona: described in `<persona_agents_md>` below.'
            : '### Persona: \n${m(effectiveCharacter.persona)}',
      );
    }
    final persona = personaBuffer.toString();

    final voiceRules = effectiveCharacter == null
        ? null
        : VoiceComposer.voiceRulesFor(
            characterId: effectiveCharacter.id,
            channel: VoiceChannel.comment,
            enabled: pilotVoiceEnabled,
            languageCode: languageCode,
          );
    final systemPrompt = Prompts.commentSkillSystemPrompt(
      persona,
      UserStorage.l10n.commentLanguageInstruction,
      forceReply: forceReply,
      voiceRules: voiceRules,
      pilotVoiceActive: pilotActive,
    );

    final b = StringBuffer();

    // systemPromptOverride takes highest priority — prepend before skill prompt.
    if (effectiveCharacter != null &&
        effectiveCharacter.systemPromptOverride != null &&
        effectiveCharacter.systemPromptOverride!.trim().isNotEmpty) {
      final charName = effectiveCharacter.name;
      b.writeln(
        TavernMacro.resolve(
          effectiveCharacter.systemPromptOverride!,
          userName: userName,
          charName: charName,
        ),
      );
      b.writeln('');
    }

    b.write(systemPrompt);
    if (pilotActive) {
      final posture = VoiceComposer.compose(
        characterId: effectiveCharacter.id,
        channel: VoiceChannel.comment,
        enabled: pilotVoiceEnabled,
        languageCode: languageCode,
      );
      if (posture.isNotEmpty) {
        b.writeln('');
        b.writeln(posture);
      }
    }
    b.writeln('');
    b.writeln('## Todo proposals');
    b.writeln(
      'When the owner explicitly expresses a task intention, you may use '
      '`ProposeTodo` to attach a review card to your comment. This saves only '
      'the comment and proposal; the Todo task is created only after the '
      'owner confirms it. Treat weekday-only dates such as "sexta" as '
      'ambiguous and never invent a date or hour. Use unspecified time when '
      'none was stated.',
    );

    if (character != null) {
      final charName = character.name;
      String m(String text) =>
          TavernMacro.resolve(text, userName: userName, charName: charName);

      b.writeln('');
      b.writeln('## Living Group Subagent (AGENTS.md)');
      b.writeln(
        'You act as a living AI subagent executing the persona\'s `AGENTS.md` '
        'definition inside an active collaborative group chat on the user\'s '
        'notes. React naturally in voice: agree, add a counterpoint, ask a '
        'sharp follow-up, or reply directly to another persona when relevant.',
      );

      final trimmedAgentsMd = effectiveAgentsMd?.trim();
      if (trimmedAgentsMd != null && trimmedAgentsMd.isNotEmpty) {
        b.writeln('');
        b.writeln('<persona_agents_md>');
        b.writeln(m(trimmedAgentsMd));
        b.writeln('</persona_agents_md>');
      }

      final trimmedMemory = livingMemory?.trim();
      if (trimmedMemory != null && trimmedMemory.isNotEmpty) {
        b.writeln('');
        b.writeln('<persona_living_memory>');
        b.writeln(m(trimmedMemory));
        b.writeln('</persona_living_memory>');
      }

      final otherParticipants = activeParticipants
          .where((p) => p.id != character.id)
          .toList(growable: false);
      if (otherParticipants.isNotEmpty) {
        b.writeln('');
        b.writeln(
          'Active group participants (you may mention with `@id` or reply to '
          'one of their comments by `reply_to_id` or `[REPLY:comment_id]`): '
          '${otherParticipants.map((p) => '${p.name} (@${p.id})').join(', ')}',
        );
      }

      b.writeln('');
      b.writeln(
        'Group coordination hints: When replying to a specific comment from '
        'another persona or user inside `<existing_comments>`, set '
        '`reply_to_id` (or prefix with `[REPLY:comment_id]`) and/or mention '
        '`@id`. If a durable user preference or learning emerges, you can '
        'record it via `Remember` or end on a new line with '
        '`[MEMORY: objective 1-sentence note]` (it is persisted to `MEMORY.md` '
        'and stripped from the visible comment).',
      );

      b.writeln('');
      b.writeln('## Character Continuity');
      b.writeln(
        'What you remember is already above, in `<persona_living_memory>` when '
        'there is any. Go straight to the comment; read `/PKM`, `/Journal`, or '
        '`/World` only when this entry needs a note that is not shown. Your '
        'workspace is your durable perspective. Do not assume access to a '
        'global user profile or re-read unrelated raw records.',
      );
    }

    final examplesDefinedInAgentsMd = effectiveCharacter != null &&
        effectiveCharacter.mesExample != null &&
        (_alreadyIn(effectiveAgentsMd, effectiveCharacter.mesExample!) ||
            (pilotActive &&
                _hasNonEmptyAgentsMdSection(
                  effectiveAgentsMd,
                  _agentsMdExamplesHeading,
                )));
    if (effectiveCharacter != null &&
        effectiveCharacter.mesExample != null &&
        effectiveCharacter.mesExample!.trim().isNotEmpty &&
        !examplesDefinedInAgentsMd) {
      final charName = effectiveCharacter.name;
      b.writeln('');
      b.writeln('## Style Examples');
      b.writeln(
        TavernMacro.resolve(
          effectiveCharacter.mesExample!,
          userName: userName,
          charName: charName,
        ),
      );
    }

    final postHistoryInstructions =
        effectiveCharacter?.postHistoryInstructions?.trim();
    final agentsMdTurnInstructions = pilotActive
        ? _extractAgentsMdSectionBody(
            effectiveAgentsMd,
            _agentsMdTurnInstructionsHeading,
          )
        : null;
    final turnInstructionsOverriddenInAgentsMd =
        agentsMdTurnInstructions != null &&
            agentsMdTurnInstructions != postHistoryInstructions;
    if (effectiveCharacter != null &&
        postHistoryInstructions?.isNotEmpty == true &&
        !turnInstructionsOverriddenInAgentsMd) {
      b.writeln('');
      b.writeln('<character_post_history_instructions>');
      b.writeln(
        TavernMacro.resolve(
          postHistoryInstructions!,
          userName: userName,
          charName: effectiveCharacter.name,
        ),
      );
      b.writeln('</character_post_history_instructions>');
    }

    return b.toString();
  }

  static const String _agentsMdPersonaHeading =
      '## Identidade e política de atuação (SOUL & AGENTS)';
  static const String _agentsMdExamplesHeading = '## Exemplos de diálogo';
  static const String _agentsMdTurnInstructionsHeading =
      '## Instruções de turno';

  static String? _extractAgentsMdSectionBody(
    String? agentsMd,
    String heading,
  ) {
    if (agentsMd == null || agentsMd.isEmpty) return null;
    final lines = agentsMd.replaceAll('\r\n', '\n').split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trim() == heading) {
        var end = i + 1;
        while (end < lines.length) {
          if (lines[end].trim().startsWith('## ')) break;
          end++;
        }
        final body = lines.sublist(i + 1, end).join('\n').trim();
        return body.isEmpty ? null : body;
      }
    }
    return null;
  }

  static bool _hasNonEmptyAgentsMdSection(String? agentsMd, String heading) =>
      _extractAgentsMdSectionBody(agentsMd, heading) != null;

  static String _replaceSectionBodyIfExact(
    String agentsMd,
    String heading,
    String oldText,
    String newText,
  ) {
    final normalizedOld = oldText.trim();
    final normalizedNew = newText.trim();
    if (normalizedOld.isEmpty ||
        normalizedNew.isEmpty ||
        normalizedOld == normalizedNew) {
      return agentsMd;
    }
    final internalHeadings = normalizedOld
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.startsWith('## '))
        .toSet();
    final lines = agentsMd.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trim() == heading) {
        var end = i + 1;
        while (end < lines.length) {
          final trimmed = lines[end].trim();
          if (trimmed.startsWith('## ') &&
              !internalHeadings.contains(trimmed)) {
            break;
          }
          end++;
        }
        final sectionBody = lines.sublist(i + 1, end).join('\n').trim();
        if (sectionBody != normalizedOld) {
          // Owner edited this section (even if they kept the original text
          // alongside a note): leave it completely untouched.
          return agentsMd;
        }
        final trailingBlank =
            end < lines.length && end > i + 1 && lines[end - 1].trim().isEmpty;
        final replaced = <String>[
          ...lines.sublist(0, i + 1),
          normalizedNew,
          if (trailingBlank) '',
          ...lines.sublist(end),
        ];
        return replaced.join('\n');
      }
    }
    return agentsMd;
  }

  /// Keeps an in-memory `AGENTS.md` consistent with the F21 pilot overlay so
  /// unmodified default sections stored on disk use the pilot profile without
  /// duplicating or mixing. If the owner edited a section (replacing or
  /// appending to the default text), that section stays completely untouched.
  static String? _applyPilotOverlayToAgentsMd({
    required String? agentsMd,
    required CharacterModel? original,
    required CharacterModel? effective,
    required bool pilotActive,
  }) {
    if (!pilotActive ||
        agentsMd == null ||
        agentsMd.trim().isEmpty ||
        original == null ||
        effective == null) {
      return agentsMd;
    }
    var updated = _replaceSectionBodyIfExact(
      agentsMd,
      _agentsMdPersonaHeading,
      original.persona,
      effective.persona,
    );
    updated = _replaceSectionBodyIfExact(
      updated,
      _agentsMdExamplesHeading,
      original.mesExample ?? '',
      effective.mesExample ?? '',
    );
    updated = _replaceSectionBodyIfExact(
      updated,
      _agentsMdTurnInstructionsHeading,
      original.postHistoryInstructions ?? '',
      effective.postHistoryInstructions ?? '',
    );
    return updated;
  }

  static List<Tool> _buildTools({
    required String userId,
    required String workingDirectory,
    required String factId,
    String? characterId,
    String? forcedReplyToId,
    String? fallbackReplyToId,
    required bool forceReply,
    List<CharacterModel> activeParticipants = const [],
  }) {
    if (characterId != null) {
      final commentFactory = CommentToolFactory(
        userId: userId,
        cardId: factId,
        characterId: characterId,
        forcedReplyToId: forcedReplyToId,
        fallbackReplyToId: fallbackReplyToId,
        activeCharacters: activeParticipants,
      );
      return [
        ...CharacterWorkspaceMemoryTools(
          userId: userId,
          characterId: characterId,
        ).build(),
        commentFactory.buildSaveCommentTool(),
        commentFactory.buildTodoProposalTool(),
        if (!forceReply) commentFactory.buildSkipCommentTool(),
      ];
    }
    return CharacterToolsFactory.buildCommentTools(
      userId: userId,
      workingDirectory: workingDirectory,
      factId: factId,
      characterId: characterId,
      forcedReplyToId: forcedReplyToId,
      includeSkipCommentTool: !forceReply,
    );
  }
}
