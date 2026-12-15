/// Pure-Dart text folding utilities for case- and diacritic-insensitive search.
///
/// Handles both precomposed (NFC) Latin diacritics and combining diacritical
/// marks (NFD, `U+0300..U+036F`), while leaving CJK and other scripts intact.
library;

const Map<String, String> _diacriticMap = {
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

/// Returns true if [codeUnit] is a Unicode combining diacritical mark
/// (`U+0300..U+036F`).
bool isCombiningDiacritic(int codeUnit) =>
    codeUnit >= 0x0300 && codeUnit <= 0x036F;

/// Lowercases [input], strips NFD combining diacritical marks, and folds
/// precomposed Latin diacritics and ligatures (`œ` -> `oe`, `æ` -> `ae`).
String foldText(String input) {
  if (input.isEmpty) return input;
  final buffer = StringBuffer();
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
      buffer.write(_diacriticMap[lowerChar] ?? lowerChar);
    }
  }
  return buffer.toString();
}

/// Result of folding [original] into [folded] while retaining a UTF-16 index
/// map back to [original].
class FoldedText {
  const FoldedText({
    required this.original,
    required this.folded,
    required this.originalIndexes,
  });

  final String original;
  final String folded;

  /// Parallel to [folded.codeUnits]: `originalIndexes[k]` is the UTF-16 start
  /// index in [original] of the character that produced `folded[k]`.
  final List<int> originalIndexes;

  /// Maps a UTF-16 index in [folded] to the corresponding index in [original].
  int originalIndexAt(int foldedIndex) {
    if (folded.isEmpty || originalIndexes.isEmpty) {
      return 0;
    }
    if (foldedIndex <= 0) {
      return originalIndexes.first.clamp(0, original.length);
    }
    if (foldedIndex >= originalIndexes.length) {
      return original.length;
    }
    return originalIndexes[foldedIndex].clamp(0, original.length);
  }

  /// Maps a UTF-16 range `[foldedStart, foldedEnd)` in [folded] back to the
  /// corresponding `[start, end)` range in [original].
  ///
  /// Expands `end` across any trailing NFD combining marks (`U+0300..U+036F`)
  /// and clamps bounds to `[0, original.length]` so `original.substring` never
  /// throws [RangeError].
  ({int start, int end}) originalRange(int foldedStart, int foldedEnd) {
    if (folded.isEmpty || originalIndexes.isEmpty) {
      return (start: 0, end: 0);
    }
    final clampedStart = foldedStart.clamp(0, folded.length);
    final clampedEnd = foldedEnd.clamp(clampedStart, folded.length);
    if (clampedStart == clampedEnd) {
      final idx = originalIndexAt(clampedStart);
      return (start: idx, end: idx);
    }
    final start = originalIndexes[clampedStart].clamp(0, original.length);
    var end =
        (originalIndexes[clampedEnd - 1] + 1).clamp(start, original.length);
    while (end < original.length &&
        isCombiningDiacritic(original.codeUnitAt(end))) {
      end++;
    }
    return (start: start, end: end);
  }

  /// Finds the first occurrence of already-folded [foldedQuery] in [folded] and
  /// returns the corresponding `[start, end)` UTF-16 range in [original], or
  /// `null` if [foldedQuery] is empty or not found.
  ({int start, int end})? findFirstMatch(String foldedQuery) {
    if (foldedQuery.isEmpty) return null;
    final idx = folded.indexOf(foldedQuery);
    if (idx < 0) return null;
    return originalRange(idx, idx + foldedQuery.length);
  }
}

/// Folds [input] and returns a [FoldedText] with a UTF-16 index map back to
/// [input].
FoldedText foldTextWithMap(String input) {
  if (input.isEmpty) {
    return const FoldedText(original: '', folded: '', originalIndexes: []);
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
      final replacement = _diacriticMap[lowerChar] ?? lowerChar;
      buffer.write(replacement);
      for (var k = 0; k < replacement.length; k++) {
        originalIndexes.add(i);
      }
    }
  }
  return FoldedText(
    original: input,
    folded: buffer.toString(),
    originalIndexes: originalIndexes,
  );
}
