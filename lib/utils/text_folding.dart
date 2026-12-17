/// Pure-Dart text folding utilities for case- and diacritic-insensitive search.
///
/// Handles both precomposed (NFC) Latin diacritics and combining diacritical
/// marks (NFD, `U+0300..U+036F`), while leaving CJK and other scripts intact.
library;

import 'dart:typed_data';

const Map<int, String> _diacriticCodeUnits = {
  0x00E1: 'a', // á
  0x00E0: 'a', // à
  0x00E2: 'a', // â
  0x00E3: 'a', // ã
  0x00E4: 'a', // ä
  0x00E5: 'a', // å
  0x00E9: 'e', // é
  0x00E8: 'e', // è
  0x00EA: 'e', // ê
  0x00EB: 'e', // ë
  0x00ED: 'i', // í
  0x00EC: 'i', // ì
  0x00EE: 'i', // î
  0x00EF: 'i', // ï
  0x00F3: 'o', // ó
  0x00F2: 'o', // ò
  0x00F4: 'o', // ô
  0x00F5: 'o', // õ
  0x00F6: 'o', // ö
  0x00FA: 'u', // ú
  0x00F9: 'u', // ù
  0x00FB: 'u', // û
  0x00FC: 'u', // ü
  0x00E7: 'c', // ç
  0x00F1: 'n', // ñ
  0x00FD: 'y', // ý
  0x00FF: 'y', // ÿ
  0x0153: 'oe', // œ
  0x00E6: 'ae', // æ
};

/// Direct lookup table for Latin-1 Supplement (`0x80..0xFF`).
///
/// Each entry holds the single folded UTF-16 code unit, or `0` as a sentinel
/// for multi-code-unit expansions (`Æ`/`æ` -> `ae`).
final Uint16List _latin1FoldTable = _buildLatin1FoldTable();

Uint16List _buildLatin1FoldTable() {
  final table = Uint16List(128);
  for (var codeUnit = 0x80; codeUnit <= 0xFF; codeUnit++) {
    final lowered =
        (codeUnit >= 0xC0 && codeUnit <= 0xD6) ||
            (codeUnit >= 0xD8 && codeUnit <= 0xDE)
        ? codeUnit + 32
        : codeUnit;
    final replacement = _diacriticCodeUnits[lowered];
    if (replacement == null) {
      table[codeUnit - 0x80] = lowered;
    } else if (replacement.length == 1) {
      table[codeUnit - 0x80] = replacement.codeUnitAt(0);
    } else {
      table[codeUnit - 0x80] = 0;
    }
  }
  return table;
}

Uint16List _growUint16(Uint16List buffer, int used, int minCapacity) {
  var nextCapacity = buffer.length * 2;
  if (nextCapacity < minCapacity) {
    nextCapacity = minCapacity;
  }
  final grown = Uint16List(nextCapacity);
  grown.setRange(0, used, buffer);
  return grown;
}

Int32List _growInt32(Int32List buffer, int used, int minCapacity) {
  var nextCapacity = buffer.length * 2;
  if (nextCapacity < minCapacity) {
    nextCapacity = minCapacity;
  }
  final grown = Int32List(nextCapacity);
  grown.setRange(0, used, buffer);
  return grown;
}

/// Returns true if [codeUnit] is a Unicode combining diacritical mark
/// (`U+0300..U+036F`).
bool isCombiningDiacritic(int codeUnit) =>
    codeUnit >= 0x0300 && codeUnit <= 0x036F;

/// Lowercases [input], strips NFD combining diacritical marks, and folds
/// precomposed Latin diacritics and ligatures (`œ` -> `oe`, `æ` -> `ae`).
String foldText(String input) {
  final length = input.length;
  if (length == 0) return input;

  var out = Uint16List(length);
  var outLen = 0;
  final latin1Table = _latin1FoldTable;

  for (var i = 0; i < length; i++) {
    final codeUnit = input.codeUnitAt(i);
    if (codeUnit < 0x80) {
      if (outLen == out.length) {
        out = _growUint16(out, outLen, outLen + 1);
      }
      out[outLen++] = (codeUnit >= 0x41 && codeUnit <= 0x5A)
          ? codeUnit + 32
          : codeUnit;
      continue;
    }

    if (codeUnit <= 0xFF) {
      final mapped = latin1Table[codeUnit - 0x80];
      if (mapped != 0) {
        if (outLen == out.length) {
          out = _growUint16(out, outLen, outLen + 1);
        }
        out[outLen++] = mapped;
      } else {
        if (outLen + 2 > out.length) {
          out = _growUint16(out, outLen, outLen + 2);
        }
        out[outLen++] = 0x61; // 'a'
        out[outLen++] = 0x65; // 'e'
      }
      continue;
    }

    if (isCombiningDiacritic(codeUnit)) {
      continue;
    }

    if (codeUnit == 0x0152 || codeUnit == 0x0153) {
      if (outLen + 2 > out.length) {
        out = _growUint16(out, outLen, outLen + 2);
      }
      out[outLen++] = 0x6F; // 'o'
      out[outLen++] = 0x65; // 'e'
      continue;
    }

    if (codeUnit >= 0xD800 && codeUnit <= 0xDFFF) {
      if (outLen == out.length) {
        out = _growUint16(out, outLen, outLen + 1);
      }
      out[outLen++] = codeUnit;
      continue;
    }

    final lowered = String.fromCharCode(codeUnit).toLowerCase();
    for (var j = 0; j < lowered.length; j++) {
      final lowerUnit = lowered.codeUnitAt(j);
      if (isCombiningDiacritic(lowerUnit)) {
        continue;
      }
      final replacement = _diacriticCodeUnits[lowerUnit];
      if (replacement != null) {
        final repLen = replacement.length;
        if (outLen + repLen > out.length) {
          out = _growUint16(out, outLen, outLen + repLen);
        }
        for (var k = 0; k < repLen; k++) {
          out[outLen++] = replacement.codeUnitAt(k);
        }
      } else {
        if (outLen == out.length) {
          out = _growUint16(out, outLen, outLen + 1);
        }
        out[outLen++] = lowerUnit;
      }
    }
  }

  if (outLen == 0) return '';
  return String.fromCharCodes(out, 0, outLen);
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
    var end = (originalIndexes[clampedEnd - 1] + 1).clamp(
      start,
      original.length,
    );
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
  final length = input.length;
  if (length == 0) {
    return const FoldedText(original: '', folded: '', originalIndexes: []);
  }

  var out = Uint16List(length);
  var indexes = Int32List(length);
  var outLen = 0;
  final latin1Table = _latin1FoldTable;

  for (var i = 0; i < length; i++) {
    final codeUnit = input.codeUnitAt(i);
    if (codeUnit < 0x80) {
      if (outLen == out.length) {
        out = _growUint16(out, outLen, outLen + 1);
        indexes = _growInt32(indexes, outLen, outLen + 1);
      }
      out[outLen] = (codeUnit >= 0x41 && codeUnit <= 0x5A)
          ? codeUnit + 32
          : codeUnit;
      indexes[outLen++] = i;
      continue;
    }

    if (codeUnit <= 0xFF) {
      final mapped = latin1Table[codeUnit - 0x80];
      if (mapped != 0) {
        if (outLen == out.length) {
          out = _growUint16(out, outLen, outLen + 1);
          indexes = _growInt32(indexes, outLen, outLen + 1);
        }
        out[outLen] = mapped;
        indexes[outLen++] = i;
      } else {
        if (outLen + 2 > out.length) {
          out = _growUint16(out, outLen, outLen + 2);
          indexes = _growInt32(indexes, outLen, outLen + 2);
        }
        out[outLen] = 0x61; // 'a'
        indexes[outLen++] = i;
        out[outLen] = 0x65; // 'e'
        indexes[outLen++] = i;
      }
      continue;
    }

    if (isCombiningDiacritic(codeUnit)) {
      continue;
    }

    if (codeUnit == 0x0152 || codeUnit == 0x0153) {
      if (outLen + 2 > out.length) {
        out = _growUint16(out, outLen, outLen + 2);
        indexes = _growInt32(indexes, outLen, outLen + 2);
      }
      out[outLen] = 0x6F; // 'o'
      indexes[outLen++] = i;
      out[outLen] = 0x65; // 'e'
      indexes[outLen++] = i;
      continue;
    }

    if (codeUnit >= 0xD800 && codeUnit <= 0xDFFF) {
      if (outLen == out.length) {
        out = _growUint16(out, outLen, outLen + 1);
        indexes = _growInt32(indexes, outLen, outLen + 1);
      }
      out[outLen] = codeUnit;
      indexes[outLen++] = i;
      continue;
    }

    final lowered = String.fromCharCode(codeUnit).toLowerCase();
    for (var j = 0; j < lowered.length; j++) {
      final lowerUnit = lowered.codeUnitAt(j);
      if (isCombiningDiacritic(lowerUnit)) {
        continue;
      }
      final replacement = _diacriticCodeUnits[lowerUnit];
      if (replacement != null) {
        final repLen = replacement.length;
        if (outLen + repLen > out.length) {
          out = _growUint16(out, outLen, outLen + repLen);
          indexes = _growInt32(indexes, outLen, outLen + repLen);
        }
        for (var k = 0; k < repLen; k++) {
          out[outLen] = replacement.codeUnitAt(k);
          indexes[outLen++] = i;
        }
      } else {
        if (outLen == out.length) {
          out = _growUint16(out, outLen, outLen + 1);
          indexes = _growInt32(indexes, outLen, outLen + 1);
        }
        out[outLen] = lowerUnit;
        indexes[outLen++] = i;
      }
    }
  }

  if (outLen == 0) {
    return FoldedText(
      original: input,
      folded: '',
      originalIndexes: const <int>[],
    );
  }

  final originalIndexes = outLen == indexes.length
      ? indexes
      : Int32List.sublistView(indexes, 0, outLen);
  return FoldedText(
    original: input,
    folded: String.fromCharCodes(out, 0, outLen),
    originalIndexes: originalIndexes,
  );
}
