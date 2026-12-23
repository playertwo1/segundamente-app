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

  test('SuperAgent prompt has one closing-a-turn section with real phrases',
      () {
    expect('## Closing a turn'.allMatches(superAgentSystemPrompt).length, 1);
    expect(superAgentSystemPrompt, contains('"Anotei."'));
    expect(
      superAgentSystemPrompt,
      contains('"Não consegui salvar. Quer que eu tente de novo?"'),
    );
    expect(
      superAgentSystemPrompt,
      contains('"Anotei. A consulta ficou para sexta, mas falta o horário."'),
    );
    expect(superAgentSystemPrompt, contains('verified `completed`'));
  });

  test('SuperAgent prompt stays a compile-time constant', () {
    const prompt = superAgentSystemPrompt;
    expect(prompt, isNotEmpty);
  });
}
