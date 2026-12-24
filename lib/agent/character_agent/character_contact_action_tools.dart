import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:memex/domain/models/character_emoji.dart';
import 'package:memex/domain/models/character_message.dart';

abstract final class CharacterContactActionTools {
  static List<Tool> build({
    required void Function(List<CharacterOutgoingMessage> messages) onSpeak,
  }) {
    return [_speak(onSpeak)];
  }

  static Tool _speak(
    void Function(List<CharacterOutgoingMessage>) onSpeak,
  ) {
    return Tool(
      name: 'Speak',
      description:
          'Send one natural private-chat burst as one or more bubbles.',
      parameters: {
        'type': 'object',
        'properties': {
          'messages': {
            'type': 'array',
            'items': {'type': 'string'},
            'minItems': 1,
            'description': 'Optional exact text bubbles in send order. Keep '
                'standalone emoji out of this field.',
          },
          'emoji': {
            'type': 'string',
            'enum': CharacterEmoji.agentIds,
            'description': 'Optional standalone Fluent emoji gesture, sent '
                'after the text bubbles. Omit it when no gesture is natural.',
          },
        },
      },
      executable: (List<dynamic>? messages, String? emoji) {
        final normalized = parseCharacterOutgoingMessages(
          messages,
          emojiId: emoji,
        );
        onSpeak(normalized);
        return AgentToolResult(
          content: TextPart('Private messages selected.'),
          stopFlag: true,
        );
      },
    );
  }
}
