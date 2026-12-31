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

  group('detectActiveMentionQuery', () {
    test('detects bare @ and active query at start, after space, or newline',
        () {
      expect(
        detectActiveMentionQuery('@', 1),
        (start: 0, end: 1, query: ''),
      );
      expect(
        detectActiveMentionQuery('Oi @cur', 7),
        (start: 3, end: 7, query: 'cur'),
      );
      expect(
        detectActiveMentionQuery('Linha 1\n@memória', 16),
        (start: 8, end: 16, query: 'memória'),
      );
      expect(
        detectActiveMentionQuery('(@advogado_diabo', 16),
        (start: 1, end: 16, query: 'advogado_diabo'),
      );
    });

    test('detects active query in the middle of a draft', () {
      const text = 'Fala @li sobre isso';
      expect(
        detectActiveMentionQuery(text, 8),
        (start: 5, end: 8, query: 'li'),
      );
    });

    test('ignores email addresses and word-preceded @ tokens', () {
      expect(detectActiveMentionQuery('user@', 5), isNull);
      expect(detectActiveMentionQuery('user@domain', 11), isNull);
      expect(detectActiveMentionQuery('user@domain.com', 15), isNull);
      expect(detectActiveMentionQuery('abc123@lia', 10), isNull);
      expect(detectActiveMentionQuery('@@lia', 5), isNull);
    });

    test('returns null after whitespace, punctuation, or invalid offset', () {
      expect(detectActiveMentionQuery('Oi @lia ', 8), isNull);
      expect(detectActiveMentionQuery('Oi @lia,', 8), isNull);
      expect(detectActiveMentionQuery('Oi @lia.', 8), isNull);
      expect(detectActiveMentionQuery('@lia', 0), isNull);
      expect(detectActiveMentionQuery('@lia', -1), isNull);
      expect(detectActiveMentionQuery('@lia', 10), isNull);
      expect(detectActiveMentionQuery('', 0), isNull);
    });
  });

  group('filterMentionCandidates', () {
    final candidates = [
      (id: 'advogado_diabo', name: 'Advogado do diabo'),
      (id: 'memoria_projeto', name: 'Memória do projeto'),
      (id: 'cassia', name: 'Cássia'),
      (id: 'curador', name: 'Curador'),
    ];

    test('returns all candidates in order when query is empty', () {
      final result = filterMentionCandidates(
        '',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(result.map((c) => c.id).toList(), [
        'advogado_diabo',
        'memoria_projeto',
        'cassia',
        'curador',
      ]);
    });

    test('matches Portuguese accents and case insensitively by name and id',
        () {
      final byAccent = filterMentionCandidates(
        'memoria',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(byAccent.map((c) => c.id).toList(), ['memoria_projeto']);

      final byAccentedQuery = filterMentionCandidates(
        'Cáss',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(byAccentedQuery.map((c) => c.id).toList(), ['cassia']);

      final byId = filterMentionCandidates(
        'advogado_d',
        candidates,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(byId.map((c) => c.id).toList(), ['advogado_diabo']);
    });

    test('ranks prefix matches ahead of substring matches', () {
      final result = filterMentionCandidates(
        'ca',
        [
          (id: 'educacao', name: 'Educação'),
          (id: 'cassia', name: 'Cássia'),
        ],
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      expect(result.map((c) => c.id).toList(), ['cassia', 'educacao']);
    });
  });

  group('replaceActiveMentionQuery', () {
    test('replaces @query at end of text with trailing space and cursor offset',
        () {
      const text = 'Oi @mem';
      final active = detectActiveMentionQuery(text, text.length)!;
      final replaced =
          replaceActiveMentionQuery(text, active, 'Memória do projeto');
      expect(replaced.text, 'Oi @Memória do projeto ');
      expect(replaced.cursorOffset, replaced.text.length);
    });

    test(
        'preserves surrounding text when inserting mid-draft without double space',
        () {
      const text = 'Pergunta @li sobre o plano';
      final active = detectActiveMentionQuery(text, 12)!;
      final replaced = replaceActiveMentionQuery(text, active, 'Lia');
      expect(replaced.text, 'Pergunta @Lia sobre o plano');
      expect(replaced.cursorOffset, 14);
      expect(
        replaced.text.substring(replaced.cursorOffset),
        'sobre o plano',
      );
    });

    test('inserts trailing space when suffix starts with non-space text', () {
      const text = 'Oi @li, tudo bem?';
      final active = detectActiveMentionQuery(text, 6)!;
      final replaced = replaceActiveMentionQuery(text, active, 'Lia');
      expect(replaced.text, 'Oi @Lia , tudo bem?');
      expect(replaced.cursorOffset, 8);
    });
  });
}
