import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/conversation_voice.dart';
import 'package:memex/agent/super_agent/prompts.dart';

void main() {
  test('SuperAgent prompt includes the conversation voice rules once', () {
    expect(
      conversationVoiceRules.allMatches(superAgentSystemPrompt).length,
      1,
    );
  });

  test('SuperAgent prompt keeps its safety and reporting rules', () {
    expect(superAgentSystemPrompt, contains('## Truthfulness'));
    expect(superAgentSystemPrompt, contains('## Judgment and confirmation'));
    expect(
      superAgentSystemPrompt,
      contains('Surface any genuine failure plainly'),
    );
  });
}
