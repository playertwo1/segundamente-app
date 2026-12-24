import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/use_cases/persona_notification_text.dart';

void main() {
  test('drops the source link and Markdown, keeping the words', () {
    expect(
      PersonaNotificationText.fromMessage(
        '## Plano\n\n- **ligar** para a *Ana*\n- ver [o site](https://a.b)'
        '\n\n[Ver origem](memex://card/f1)',
      ),
      'Plano\n• ligar para a Ana\n• ver o site',
    );
  });

  test('keeps plain text, emoji and symbols as written', () {
    for (final text in ['3 * 4 = 12', 'meu_arquivo_final', '😀', 'nota #1']) {
      expect(PersonaNotificationText.fromMessage(text), text);
    }
  });
}
