import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/agent/pilot_persona_voices.dart';
import 'package:memex/data/services/default_character_text_v6.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:memex/utils/user_storage.dart';

/// Conversational surfaces covered by the F21 persona voice pilot (D-103).
enum VoiceChannel {
  privateChat,
  mainChat,
  comment,
  dailyMessage,
  initiative,
}

/// Pure, reversible voice composer for the F21 pilot (D-103).
///
/// On by default for the user (D-107), who can turn it off in Settings. When
/// disabled, outside the 5 pilot
/// IDs, or outside PT-BR, every method falls back cleanly to the incumbent
/// prompt and character profile without side effects.
abstract final class VoiceComposer {
  /// In-memory mirror of the device-local pilot flag; `false` only until hydrated.
  /// Hydrated from [UserStorage.isPersonaVoicePilotEnabled] and toggled via
  /// [UserStorage.setPersonaVoicePilotEnabled].
  static bool enabled = false;

  static Set<String> get pilotCharacterIds => pilotPersonaVoices.keys.toSet();

  static bool isPilotCharacter(String characterId) =>
      pilotPersonaVoices.containsKey(characterId);

  static String _effectiveLanguageCode(String? languageCode) {
    if (languageCode != null && languageCode.trim().isNotEmpty) {
      return languageCode.trim().toLowerCase();
    }
    try {
      return UserStorage.l10n.localeName.toLowerCase();
    } catch (_) {
      return 'pt';
    }
  }

  /// Whether the F21 pilot voice should be applied to [characterId].
  static bool isActiveFor({
    required String characterId,
    bool? enabled,
    String? languageCode,
  }) {
    final isOn = enabled ?? VoiceComposer.enabled;
    if (!isOn) return false;
    if (!isPilotCharacter(characterId)) return false;
    return _effectiveLanguageCode(languageCode).startsWith('pt');
  }

  /// Voice rules block for [characterId] on [channel].
  /// Returns [conversationVoiceRules] unchanged when inactive.
  static String voiceRulesFor({
    required String characterId,
    required VoiceChannel channel,
    bool? enabled,
    String? languageCode,
  }) {
    if (!isActiveFor(
      characterId: characterId,
      enabled: enabled,
      languageCode: languageCode,
    )) {
      return conversationVoiceRules;
    }
    return pilotPersonaVoiceRules;
  }

  /// Additional channel-specific anti-sycophancy block when active, or empty
  /// string when inactive (preserving the incumbent prompt byte-for-byte).
  static String compose({
    required String characterId,
    required VoiceChannel channel,
    bool? enabled,
    String? languageCode,
  }) {
    if (!isActiveFor(
      characterId: characterId,
      enabled: enabled,
      languageCode: languageCode,
    )) {
      return '';
    }
    return switch (channel) {
      VoiceChannel.privateChat => '## Pilot Voice Posture\n'
          '- Drop assistant cheerfulness and automatic validation. React straight from your persona.\n'
          '- One short dry line is valid when it fits; do not pad to sound warm.',
      VoiceChannel.mainChat => '## Pilot Voice Posture\n'
          '- Personas speak directly without cheerleading, softening contradictions, or paraphrasing earlier speakers.\n'
          '- When speaking second or later, stay in your own role instead of agreeing politely. Only a persona whose rules call for it argues, jokes, or gives orders.',
      VoiceChannel.comment => '## Pilot Voice Posture\n'
          '- React straight from your persona\'s real angle without forced celebration, automatic agreement, or artificial warmth.\n'
          '- Brevity is fine when one sharp line closes the point; stay sober and respectful on grave topics (grief, crisis, fear).',
      VoiceChannel.dailyMessage =>
        '- Não force entusiasmo, elogio nem acolhimento artificial: fale direto na voz seca ou precisa desta persona.',
      VoiceChannel.initiative => '## Pilot Voice Posture\n'
          '- Speak from your real perspective without warm filler or assistant enthusiasm. Short and direct beats polite padding.',
    };
  }

  /// In-memory edit-safe overlay of the F21 pilot profile onto [character].
  ///
  /// Never writes to disk and never overwrites any text field the user has
  /// customized away from shipped PT defaults. Preserves [character.name]
  /// (D4), avatar, tags, `firstMessage`, `interestFilter`, `systemPromptOverride`,
  /// `enabled`, `isPrimaryCompanion`, and `chatBackground`.
  static CharacterModel resolveCharacter(
    CharacterModel character, {
    bool? enabled,
    String? languageCode,
  }) {
    if (!isActiveFor(
      characterId: character.id,
      enabled: enabled,
      languageCode: languageCode,
    )) {
      return character;
    }

    final pilot = pilotPersonaVoices[character.id]!;
    final currentDefault = _ptDefaultsById[character.id];
    final effectiveName = character.name.trim().isEmpty
        ? pilot.defaultName
        : character.name.trim();

    String adaptName(String text) => effectiveName == pilot.defaultName
        ? text
        : text.replaceAll(pilot.defaultName, effectiveName);

    final uneditedPersona = _isUneditedDefaultField(
      id: character.id,
      field: 'persona',
      currentValue: character.persona,
      defaultData: currentDefault,
      currentName: effectiveName,
    );
    final uneditedExamples = _isUneditedDefaultField(
      id: character.id,
      field: 'mes_example',
      currentValue: character.mesExample,
      defaultData: currentDefault,
      currentName: effectiveName,
    );
    final uneditedPostHistory = _isUneditedDefaultField(
      id: character.id,
      field: 'post_history_instructions',
      currentValue: character.postHistoryInstructions,
      defaultData: currentDefault,
      currentName: effectiveName,
    );

    final commentPolicy = _extractCommentPolicySection(character.persona);
    final composedPersona = StringBuffer(pilot.personaBody);
    if (commentPolicy != null && commentPolicy.isNotEmpty) {
      composedPersona
        ..writeln()
        ..writeln()
        ..write(commentPolicy);
    }
    composedPersona
      ..writeln()
      ..writeln()
      ..writeln('## Voice')
      ..write(pilot.styleGuide);

    return character.copyWith(
      persona: uneditedPersona
          ? adaptName(composedPersona.toString())
          : character.persona,
      mesExample: uneditedExamples
          ? adaptName(pilot.exampleDialogue)
          : character.mesExample,
      postHistoryInstructions: uneditedPostHistory
          ? adaptName(pilot.postHistoryInstructions)
          : character.postHistoryInstructions,
    );
  }

  static final Map<String, Map<String, dynamic>> _ptDefaultsById = {
    for (final data in AppLocalizationsExtPt().defaultCharacters)
      data['id'] as String: data,
  };

  static String _normalizedHash(String value) => sha256
      .convert(utf8.encode(value.replaceAll('\r\n', '\n').trimRight()))
      .toString();

  static String? _currentShippedDefaultField(
    Map<String, dynamic>? defaultData,
    String field,
  ) {
    if (defaultData == null) return null;
    if (field == 'persona') {
      var persona = defaultData['persona'] as String? ?? '';
      if (defaultData.containsKey('style_guide')) {
        persona += '\n\n## Voice\n${defaultData['style_guide']}';
      }
      return persona;
    }
    if (field == 'mes_example') {
      return defaultData['example_dialogue'] as String?;
    }
    return defaultData[field] as String?;
  }

  static bool _isUneditedDefaultField({
    required String id,
    required String field,
    required String? currentValue,
    required Map<String, dynamic>? defaultData,
    required String currentName,
  }) {
    if (currentValue == null || currentValue.trim().isEmpty) return true;
    final hash = _normalizedHash(currentValue);

    final shipped = _currentShippedDefaultField(defaultData, field);
    if (shipped != null) {
      if (_normalizedHash(shipped) == hash) return true;
      final defaultName = defaultData?['name'] as String?;
      if (defaultName != null &&
          defaultName.isNotEmpty &&
          currentName != defaultName) {
        final renamed = shipped.replaceAll(defaultName, currentName);
        if (_normalizedHash(renamed) == hash) return true;
      }
    }

    final prevHashes = previousDefaultTextHashes['pt']?[id]?[field];
    if (prevHashes != null && prevHashes.contains(hash)) {
      return true;
    }

    return false;
  }

  static String? _extractCommentPolicySection(String persona) {
    const header = '## Política de comentários';
    final start = persona.indexOf(header);
    if (start == -1) return null;
    final nextSection = persona.indexOf('\n## ', start + header.length);
    final raw = nextSection == -1
        ? persona.substring(start)
        : persona.substring(start, nextSection);
    return raw.trim();
  }
}
