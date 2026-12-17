import 'package:flutter_test/flutter_test.dart';
import 'package:memex/utils/text_folding.dart';

const Map<String, String> _referenceDiacriticMap = {
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'å': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
  'ý': 'y',
  'ÿ': 'y',
  'œ': 'oe',
  'æ': 'ae',
};

({String folded, List<int> indexes}) _referenceFoldTextWithMap(String input) {
  if (input.isEmpty) {
    return (folded: '', indexes: const <int>[]);
  }
  final buffer = StringBuffer();
  final originalIndexes = <int>[];
  for (var i = 0; i < input.length; i++) {
    final codeUnit = input.codeUnitAt(i);
    if (isCombiningDiacritic(codeUnit)) {
      continue;
    }
    final lowered = String.fromCharCode(codeUnit).toLowerCase();
    for (var j = 0; j < lowered.length; j++) {
      final lowerUnit = lowered.codeUnitAt(j);
      if (isCombiningDiacritic(lowerUnit)) {
        continue;
      }
      final lowerChar = String.fromCharCode(lowerUnit);
      final replacement = _referenceDiacriticMap[lowerChar] ?? lowerChar;
      buffer.write(replacement);
      for (var k = 0; k < replacement.length; k++) {
        originalIndexes.add(i);
      }
    }
  }
  return (folded: buffer.toString(), indexes: originalIndexes);
}

void main() {
  group('foldText and foldTextWithMap', () {
    test('handles empty string and pure ASCII text', () {
      expect(foldText(''), '');
      final emptyMapped = foldTextWithMap('');
      expect(emptyMapped.original, '');
      expect(emptyMapped.folded, '');
      expect(emptyMapped.originalIndexes, isEmpty);
      expect(emptyMapped.originalIndexAt(0), 0);
      expect(emptyMapped.originalRange(0, 0), (start: 0, end: 0));
      expect(emptyMapped.findFirstMatch('a'), isNull);

      const ascii = 'Hello, WORLD! 0123456789 _-[]{}()@#\$%^&*+=/\\|~`\t\n';
      final expected = ascii.toLowerCase();
      expect(foldText(ascii), expected);

      final mapped = foldTextWithMap(ascii);
      expect(mapped.folded, expected);
      expect(
        mapped.originalIndexes,
        List<int>.generate(ascii.length, (i) => i),
      );
      final match = mapped.findFirstMatch('world');
      expect(match, (start: 7, end: 12));
      expect(ascii.substring(match!.start, match.end), 'WORLD');
    });

    test('folds Portuguese and Latin-1 diacritics in both cases', () {
      const sample =
          'ÁÀÂÃÄÅ áàâãäå ÉÈÊË éèêë ÍÌÎÏ íìîï ÓÒÔÕÖ óòôõö ÚÙÛÜ úùûü Çç Ññ Ýý Ÿÿ';
      const expected =
          'aaaaaa aaaaaa eeee eeee iiii iiii ooooo ooooo uuuu uuuu cc nn yy yy';

      expect(foldText(sample), expected);
      final mapped = foldTextWithMap(sample);
      expect(mapped.folded, expected);
      expect(mapped.originalIndexes.length, expected.length);

      final ref = _referenceFoldTextWithMap(sample);
      expect(mapped.folded, ref.folded);
      expect(mapped.originalIndexes, ref.indexes);
    });

    test('strips NFD combining marks and preserves index mapping', () {
      const onlyMarks = '\u0300\u0301\u0303\u0327\u036F';
      expect(foldText(onlyMarks), '');
      final onlyMarksMapped = foldTextWithMap(onlyMarks);
      expect(onlyMarksMapped.folded, '');
      expect(onlyMarksMapped.originalIndexes, isEmpty);
      expect(onlyMarksMapped.originalIndexAt(0), 0);
      expect(onlyMarksMapped.originalRange(0, 0), (start: 0, end: 0));

      const nfd = 'Anotac\u0327o\u0303es de Pre\u0301via\u0301\u0308';
      final mapped = foldTextWithMap(nfd);
      final ref = _referenceFoldTextWithMap(nfd);
      expect(foldText(nfd), ref.folded);
      expect(mapped.folded, ref.folded);
      expect(mapped.originalIndexes, ref.indexes);

      final range = mapped.findFirstMatch('previa');
      expect(range, isNotNull);
      expect(
        nfd.substring(range!.start, range.end),
        'Pre\u0301via\u0301\u0308',
      );
    });

    test('handles multi-code-unit expansions and sharp-s parity', () {
      const sample = 'Cœur, Œuvre, Æther, æon, Straße, ß';
      final ref = _referenceFoldTextWithMap(sample);

      expect(foldText(sample), ref.folded);
      expect(foldText(sample), 'coeur, oeuvre, aether, aeon, straße, ß');

      final mapped = foldTextWithMap(sample);
      expect(mapped.folded, ref.folded);
      expect(mapped.originalIndexes, ref.indexes);

      // Force multiple buffer resizes when folded length doubles input length.
      final repeatedLigatures = 'ÆæŒœ' * 40;
      final expectedExpanded = 'aeaeoeoe' * 40;
      expect(foldText(repeatedLigatures), expectedExpanded);

      final expandedMapped = foldTextWithMap(repeatedLigatures);
      expect(expandedMapped.folded, expectedExpanded);
      expect(expandedMapped.originalIndexes.length, expectedExpanded.length);
      for (var i = 0; i < repeatedLigatures.length; i++) {
        expect(expandedMapped.originalIndexes[i * 2], i);
        expect(expandedMapped.originalIndexes[i * 2 + 1], i);
      }

      // Single-character ligature triggers resize from initial capacity 1 to 2.
      expect(foldText('æ'), 'ae');
      final singleMapped = foldTextWithMap('æ');
      expect(singleMapped.folded, 'ae');
      expect(singleMapped.originalIndexes, [0, 0]);
      expect(singleMapped.findFirstMatch('ae'), (start: 0, end: 1));
    });

    test(
      'handles UTF-16 surrogate pairs, Turkish dotted I, and CJK scripts',
      () {
        // Surrogate pairs (2 UTF-16 code units each) mixed with accents & ligatures.
        const text = '🚀 Café 😀 Œuvre 日本語 İstanbul 🎵 Fim';
        final ref = _referenceFoldTextWithMap(text);

        expect(foldText(text), ref.folded);
        final mapped = foldTextWithMap(text);
        expect(mapped.folded, ref.folded);
        expect(mapped.originalIndexes, ref.indexes);

        // Verify exact original ranges around surrogate pairs.
        final cafeRange = mapped.findFirstMatch('cafe');
        expect(cafeRange, isNotNull);
        expect(text.substring(cafeRange!.start, cafeRange.end), 'Café');

        final oeuvreRange = mapped.findFirstMatch('oeuvre');
        expect(oeuvreRange, isNotNull);
        expect(text.substring(oeuvreRange!.start, oeuvreRange.end), 'Œuvre');

        final istanbulRange = mapped.findFirstMatch('istanbul');
        expect(istanbulRange, isNotNull);
        expect(
          text.substring(istanbulRange!.start, istanbulRange.end),
          'İstanbul',
        );

        final fimRange = mapped.findFirstMatch('fim');
        expect(fimRange, isNotNull);
        expect(text.substring(fimRange!.start, fimRange.end), 'Fim');

        final emojiRange = mapped.findFirstMatch('😀');
        expect(emojiRange, isNotNull);
        expect(text.substring(emojiRange!.start, emojiRange.end), '😀');
      },
    );

    test('matches reference implementation across all BMP code units', () {
      final allBmp = String.fromCharCodes(
        List<int>.generate(0x10000, (cu) => cu),
      );
      final ref = _referenceFoldTextWithMap(allBmp);

      expect(foldText(allBmp), ref.folded);
      final mapped = foldTextWithMap(allBmp);
      expect(mapped.folded, ref.folded);
      expect(mapped.originalIndexes, ref.indexes);
    });
  });
}
