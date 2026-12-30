import 'package:memex/utils/mention_parser.dart';
import 'package:test/test.dart';

void main() {
  group('indexOfStandaloneMention', () {
    test('matches a mention surrounded by whitespace', () {
      expect(indexOfStandaloneMention('hello @Bob there', '@Bob'), 6);
    });

    test('matches a mention at the start or end of the string', () {
      expect(indexOfStandaloneMention('@Bob', '@Bob'), 0);
      expect(indexOfStandaloneMention('ping @Bob', '@Bob'), 5);
    });

    test('matches when the mention is followed by punctuation', () {
      expect(indexOfStandaloneMention('see @Bob.', '@Bob'), 4);
      expect(indexOfStandaloneMention('see @Bob/next', '@Bob'), 4);
      expect(indexOfStandaloneMention('see @Bob-next', '@Bob'), 4);
    });

    test('does not match a longer token that shares a prefix', () {
      expect(indexOfStandaloneMention('hello @Bobby', '@Bob'), -1);
      expect(indexOfStandaloneMention('@Anne hi', '@Ann'), -1);
      expect(indexOfStandaloneMention('hello @Бобби', '@Боб'), -1);
      expect(indexOfStandaloneMention('你好 @小明明', '@小明'), -1);
    });

    test('matches non-ASCII mentions with explicit boundaries', () {
      expect(indexOfStandaloneMention('hello @Боб!', '@Боб'), 6);
      expect(indexOfStandaloneMention('你好 @小明。', '@小明'), 3);
    });

    test('does not match an email-style prefix', () {
      expect(indexOfStandaloneMention('mail@Bob.com', '@Bob'), -1);
    });

    test('returns the first standalone mention when a prefix also appears', () {
      expect(
        indexOfStandaloneMention('@Bobby and @Bob later', '@Bob'),
        11,
      );
    });
  });

  group('firstCalledByName', () {
    String? call(String text) => firstCalledByName<String>(
          text,
          ['Advogado do diabo', 'Curador', 'Memória do projeto'],
          nameOf: (name) => name,
        );

    test('finds a full name anywhere, ignoring case and accents', () {
      expect(call('o que o advogado do diabo diria?'), 'Advogado do diabo');
      expect(call('memoria do projeto, o que decidi?'), 'Memória do projeto');
    });

    test('takes a one-word name only when it is addressed', () {
      expect(call('Curador, o que leio hoje?'), 'Curador');
      expect(call('ei curador, tudo bem?'), 'Curador');
      expect(call('o que leio hoje, curador?'), 'Curador');
      expect(call('o curador do museu ligou'), isNull);
      expect(call('falei com o curador'), isNull);
    });

    test('ignores partial names and picks the first one called', () {
      expect(call('falei com o advogado hoje'), isNull);
      expect(call('advogado do diabolô'), isNull);
      expect(
        call('Memória do projeto e Advogado do diabo, opinem'),
        'Memória do projeto',
      );
    });
  });

  group('allCalledByName and extractAllCallOccurrences', () {
    const names = [
      'Advogado do diabo',
      'Curador',
      'Memória do projeto',
      'Tradutor',
    ];

    test('returns all written-name calls in text position order', () {
      expect(
        allCalledByName<String>(
          'Memória do projeto e Advogado do diabo, opinem',
          names,
          nameOf: (n) => n,
        ),
        ['Memória do projeto', 'Advogado do diabo'],
      );
      expect(
        allCalledByName<String>(
          'Curador e Tradutor, o que acham?',
          names,
          nameOf: (n) => n,
        ),
        ['Curador', 'Tradutor'],
      );
      expect(
        allCalledByName<String>(
          'O que acham, Tradutor e Curador?',
          names,
          nameOf: (n) => n,
        ),
        ['Tradutor', 'Curador'],
      );
      expect(
        allCalledByName<String>(
          'Curador e Advogado do diabo, ajudem',
          names,
          nameOf: (n) => n,
        ),
        ['Curador', 'Advogado do diabo'],
      );
    });

    test('ignores common-noun uses of one-word names', () {
      expect(
        allCalledByName<String>(
          'O curador do museu falou com o tradutor ontem',
          names,
          nameOf: (n) => n,
        ),
        isEmpty,
      );
    });

    test('resolves @mentions and written names together by position', () {
      final candidates = [
        (id: 'advogado_diabo', name: 'Advogado do diabo'),
        (id: 'curador', name: 'Curador'),
        (id: 'tradutor', name: 'Tradutor'),
      ];
      final mixed = extractAllCallOccurrences(
        'Advogado do diabo e @curador, olhem com @tradutor',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(
        mixed.map((m) => m.candidate.id).toList(),
        ['advogado_diabo', 'curador', 'tradutor'],
      );

      final reversed = extractAllCallOccurrences(
        '@tradutor, pergunta para o Advogado do diabo',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(
        reversed.map((m) => m.candidate.id).toList(),
        ['tradutor', 'advogado_diabo'],
      );
    });
  });
}
