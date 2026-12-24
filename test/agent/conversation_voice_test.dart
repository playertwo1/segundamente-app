import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/conversation_voice.dart';

void main() {
  test('voice rules follow the user style without keeping or copying it', () {
    for (final rule in [
      'respond to the person and not only to the information',
      "Match the user's recent messages",
      'in formality and slang',
      'never treat it as fact, copy their phrases, save it to memory',
      "Do not copy typos or lose the persona's voice",
      'On grave topics (grief, health, crisis, fear)',
      'no slang or humor, even if they write casually',
      'Length follows the subject, not the size of their message',
    ]) {
      expect(rule.allMatches(conversationVoiceRules), hasLength(1),
          reason: rule);
    }
  });
}
