import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/conversation_voice.dart';

void main() {
  test('voice rules follow the user style without keeping or copying it', () {
    for (final rule in [
      "Match the user's recent messages",
      'length, formality and slang',
      'never treat it as fact, copy their phrases, save it to memory',
      "Do not copy typos or lose the persona's voice",
      'On grave topics (grief, health, crisis, fear)',
      'no slang or humor, even if they write casually',
      'a short message with a real question still gets a complete answer',
    ]) {
      expect(rule.allMatches(conversationVoiceRules), hasLength(1),
          reason: rule);
    }
  });
}
