import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/use_cases/persona_reply_segments.dart';

void main() {
  const names = ['Guardião de Energia', 'Curador'];

  group('keepOnlyInvitedPersona', () {
    String keep(String text) => keepOnlyInvitedPersona(
          text,
          invited: 'Curador',
          personaNames: names,
        );

    test('drops the paragraph of a persona that was not invited', () {
      expect(
        keep('Ok.\n\n**Curador:** Lembra maio.\n\n'
            '**Guardião de Energia:** Descansa.'),
        'Ok.\n\n**Curador:** Lembra maio.',
      );
      expect(keep('Ok.\n\n**Guardião de Energia:** Descansa.'), 'Ok.');
    });

    test('never loses the only answer and leaves good replies untouched', () {
      expect(keep('**Guardião de Energia:** Descansa.'), 'Descansa.');
      const good = 'Ok.\n\n\n**Curador**: Lembra maio.\nPrazo: sexta.';
      expect(keep(good), good);
    });
  });

  group('keepOnlyInvitedPersonas', () {
    const allNames = ['Guardião de Energia', 'Curador', 'Amigo de bar'];

    test('keeps both invited personas and drops an uninvited third one', () {
      const reply = 'Ok.\n\n**Curador:** Lembra maio.\n\n'
          '**Guardião de Energia:** Hoje pega leve.\n\n'
          '**Amigo de bar:** Bora beber.';
      expect(
        keepOnlyInvitedPersonas(
          reply,
          invited: ['Curador', 'Guardião de Energia'],
          personaNames: allNames,
        ),
        'Ok.\n\n**Curador:** Lembra maio.\n\n'
        '**Guardião de Energia:** Hoje pega leve.',
      );
    });

    test('leaves a reply with only invited personas untouched', () {
      const reply = 'Ok.\n\n**Curador:** Ideia boa.\n\n'
          '**Guardião de Energia:** Mas dorme antes.';
      expect(
        keepOnlyInvitedPersonas(
          reply,
          invited: ['Curador', 'Guardião de Energia'],
          personaNames: allNames,
        ),
        reply,
      );
    });
  });

  test('separates the central answer from the persona paragraph', () {
    expect(
      splitPersonaReply(
        'Registrei seu cansaço.\n\n**Guardião de Energia:** Hoje pega leve.\n\n'
        'Dorme cedo.',
        names,
      ),
      [
        (persona: null, replyTo: null, text: 'Registrei seu cansaço.'),
        (
          persona: 'Guardião de Energia',
          replyTo: null,
          text: 'Hoje pega leve.\n\nDorme cedo.',
        ),
      ],
    );
  });

  test('accepts missing accents and the colon outside the bold', () {
    expect(
      splitPersonaReply('Ok.\n**guardiao de energia**: Descansa.', names).last,
      (persona: 'Guardião de Energia', replyTo: null, text: 'Descansa.'),
    );
  });

  test('accepts a known name without bold, but not other plain labels', () {
    expect(
      splitPersonaReply('Curador: Isso lembra maio.\nPrazo: sexta.', names),
      [
        (
          persona: 'Curador',
          replyTo: null,
          text: 'Isso lembra maio.\nPrazo: sexta.'
        )
      ],
    );
    const text = 'Pergunte ao Curador: ele sabe.';
    expect(splitPersonaReply(text, names),
        [(persona: null, replyTo: null, text: text)]);
  });

  test('unknown bold labels, mid-line names and empty paragraphs do not split',
      () {
    const text = '**Resumo:** tudo certo. Pergunte ao **Curador:** depois.';
    expect(splitPersonaReply(text, names),
        [(persona: null, replyTo: null, text: text)]);
    expect(
      splitPersonaReply('Ok.\n\n**Curador:** ', names),
      [(persona: null, replyTo: null, text: 'Ok.')],
    );
  });

  test('curly apostrophes still find the persona', () {
    final parts = splitPersonaReply(
      'Ok.\n\n**Devil’s advocate:** I would not ship it.',
      ["Devil's advocate"],
    );
    expect(parts.last.persona, "Devil's advocate");
    expect(parts.last.text, 'I would not ship it.');
  });

  test('a plain arrow to something that is not a persona stays as text', () {
    const text = 'Curador -> leitura: o artigo de maio ainda serve.';
    final parts = splitPersonaReply(text, ['Curador']);
    expect(parts.single.persona, isNull);
    expect(parts.single.text, text);
  });
}
