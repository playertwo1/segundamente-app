/// Finds [mention] only when it is standalone, not a prefix of a longer word.
///
/// `@Bob` matches in `hi @Bob` and `@Bob.`, but not in `@Bobby` or `mail@Bob`.
int indexOfStandaloneMention(String content, String mention) {
  if (mention.isEmpty) return -1;

  var start = 0;
  while (true) {
    final index = content.indexOf(mention, start);
    if (index < 0) return -1;
    if (_isStandaloneMentionAt(content, index, mention.length)) {
      return index;
    }
    start = index + 1;
  }
}

/// Lowercases [input] and strips common Portuguese diacritics for accent- and
/// case-insensitive matching across mentions and living memory deduplication.
String foldPtAscii(String input) {
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final codeUnit in lower.runes) {
    final ch = String.fromCharCode(codeUnit);
    switch (ch) {
      case 'á':
      case 'à':
      case 'â':
      case 'ã':
      case 'ä':
        buffer.write('a');
      case 'é':
      case 'è':
      case 'ê':
      case 'ë':
        buffer.write('e');
      case 'í':
      case 'ì':
      case 'î':
      case 'ï':
        buffer.write('i');
      case 'ó':
      case 'ò':
      case 'ô':
      case 'õ':
      case 'ö':
        buffer.write('o');
      case 'ú':
      case 'ù':
      case 'û':
      case 'ü':
        buffer.write('u');
      case 'ç':
        buffer.write('c');
      case 'ñ':
        buffer.write('n');
      case '’':
      case '‘':
        // Phone keyboards curl it; names in the catalog use the plain one.
        buffer.write("'");
      default:
        buffer.writeCharCode(codeUnit);
    }
  }
  return buffer.toString();
}

/// Finds `@needle` inside [text] (case- and accent-insensitive), respecting
/// lexical boundaries so e-mails such as `user@domain.com` and prefixes such
/// as `@Bob` inside `@Bobby` do not match.
int? indexOfFoldedStandaloneMention(String text, String needle) {
  final trimmed = needle.trim();
  final cleanNeedle = trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  if (cleanNeedle.isEmpty) return null;
  return _firstFoldedMentionPos(foldPtAscii(text), foldPtAscii(cleanNeedle));
}

/// One matched call site for [candidate] in folded text coordinates.
typedef CallOccurrence<T> = ({
  T candidate,
  int start,
  int end,
  bool isAtMention,
});

/// Represents an active `@query` mention token ending at the cursor.
typedef ActiveMentionQuery = ({
  int start,
  int end,
  String query,
});

/// Result of replacing an [ActiveMentionQuery] with a selected `@name` mention.
typedef MentionReplacement = ({
  String text,
  int cursorOffset,
});

final RegExp _mentionQueryChar = RegExp(r"^[\p{L}\p{N}_\-’']$", unicode: true);

/// Detects an active `@query` token ending at [cursorOffset] in [text].
///
/// Returns `null` if [cursorOffset] is invalid, if there is no `@` before the
/// cursor within the current token, or if `@` is immediately preceded by a
/// word character (ignoring email addresses such as `user@domain.com`).
ActiveMentionQuery? detectActiveMentionQuery(String text, int cursorOffset) {
  if (text.isEmpty || cursorOffset <= 0 || cursorOffset > text.length) {
    return null;
  }

  var i = cursorOffset - 1;
  while (i >= 0) {
    final ch = text[i];
    if (ch == '@') {
      if (i > 0 && (_isFoldedWordChar(text[i - 1]) || text[i - 1] == '@')) {
        return null;
      }
      return (
        start: i,
        end: cursorOffset,
        query: text.substring(i + 1, cursorOffset),
      );
    }
    if (!_mentionQueryChar.hasMatch(ch)) {
      return null;
    }
    i--;
  }
  return null;
}

/// Filters [candidates] by [query] against `id` and `name` using
/// accent- and case-insensitive [foldPtAscii] matching.
///
/// When [query] is empty, all [candidates] are returned in their original
/// order. Otherwise, prefix matches are ranked before substring matches while
/// preserving original order within each group.
List<T> filterMentionCandidates<T>(
  String query,
  Iterable<T> candidates, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
}) {
  final candidateList = candidates.toList(growable: false);
  if (candidateList.isEmpty) return const [];

  final foldedQuery = foldPtAscii(query.trim());
  if (foldedQuery.isEmpty) return candidateList;

  final prefixMatches = <T>[];
  final substringMatches = <T>[];

  for (final candidate in candidateList) {
    final rawId = foldPtAscii(idOf(candidate).trim());
    final rawName = foldPtAscii(nameOf(candidate).trim());
    final foldedId = rawId.startsWith('@') ? rawId.substring(1) : rawId;
    final foldedName = rawName.startsWith('@') ? rawName.substring(1) : rawName;

    final isPrefix =
        (foldedName.isNotEmpty && foldedName.startsWith(foldedQuery)) ||
            (foldedId.isNotEmpty && foldedId.startsWith(foldedQuery));
    if (isPrefix) {
      prefixMatches.add(candidate);
      continue;
    }

    final isSubstring =
        (foldedName.isNotEmpty && foldedName.contains(foldedQuery)) ||
            (foldedId.isNotEmpty && foldedId.contains(foldedQuery));
    if (isSubstring) {
      substringMatches.add(candidate);
    }
  }

  return [...prefixMatches, ...substringMatches];
}

/// Replaces [activeQuery] in [text] with `@<mentionName> ` and returns the
/// updated text with a collapsed cursor offset right after the trailing space.
///
/// Preserves surrounding text and avoids inserting a duplicate space when the
/// suffix already starts with a space.
MentionReplacement replaceActiveMentionQuery(
  String text,
  ActiveMentionQuery activeQuery,
  String mentionName,
) {
  final start = activeQuery.start.clamp(0, text.length);
  final end = activeQuery.end.clamp(start, text.length);
  final cleanName = mentionName.trim();
  final mention = cleanName.startsWith('@') ? cleanName : '@$cleanName';
  final before = text.substring(0, start);
  final after = text.substring(end);

  if (after.startsWith(' ')) {
    final updated = '$before$mention$after';
    return (
      text: updated,
      cursorOffset: before.length + mention.length + 1,
    );
  }

  final insertion = '$mention ';
  final updated = '$before$insertion$after';
  return (
    text: updated,
    cursorOffset: before.length + insertion.length,
  );
}

/// Extracts all candidates mentioned in [text], ordered by first appearance.
///
/// Matches `@id` and `@name` (case- and accent-insensitive) first, and falls
/// back to a unique `@first_name` (minimum 3 characters) when unique across
/// [candidates]. Ignores email addresses such as `a@dominio.com`.
List<T> extractAllMentions<T>(
  String text,
  Iterable<T> candidates, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
}) {
  if (text.isEmpty || !text.contains('@')) return const [];

  final candidateList = candidates.toList(growable: false);
  if (candidateList.isEmpty) return const [];

  final foldedText = foldPtAscii(text);
  final found = _findFirstAtMentionMatches(
    foldedText,
    candidateList,
    idOf: idOf,
    nameOf: nameOf,
  );
  found.sort((a, b) {
    final byPos = a.start.compareTo(b.start);
    return byPos != 0 ? byPos : a.order.compareTo(b.order);
  });
  return [for (final item in found) item.candidate];
}

/// Returns all candidates called by written name without `@`, ordered by first
/// position in [text].
///
/// Multi-word names match anywhere as standalone phrases. One-word names match
/// only when addressed directly (e.g. `Curador, ...`, `Curador e Tradutor, ...`,
/// or `..., Curador?`), so common nouns like `o curador do museu` do not match.
List<T> allCalledByName<T>(
  String text,
  Iterable<T> candidates, {
  required String Function(T) nameOf,
}) {
  final candidateList = candidates.toList(growable: false);
  if (text.trim().isEmpty || candidateList.isEmpty) return const [];

  final foldedText = foldPtAscii(text);
  final matches = _findWrittenNameMatches(
    foldedText,
    candidateList,
    nameOf: nameOf,
  );
  if (matches.isEmpty) return const [];

  final seen = <int>{};
  final result = <T>[];
  for (final match in matches) {
    if (seen.add(match.order)) {
      result.add(match.candidate);
    }
  }
  return result;
}

/// Finds the candidate that [text] calls by full name without `@`, or null.
///
/// A name with two or more words counts anywhere. A one-word name such as
/// "Curador" is also a common noun, so it only counts when the user addresses
/// it: "Curador, ..." or "..., Curador?". The first name in the text wins.
T? firstCalledByName<T>(
  String text,
  Iterable<T> candidates, {
  required String Function(T) nameOf,
}) =>
    allCalledByName<T>(text, candidates, nameOf: nameOf).firstOrNull;

/// Returns all `@mention` and written-name call occurrences in [text], ordered
/// by start position in `foldPtAscii(text)`.
List<CallOccurrence<T>> extractAllCallOccurrences<T>(
  String text,
  Iterable<T> candidates, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
}) {
  final candidateList = candidates.toList(growable: false);
  if (text.trim().isEmpty || candidateList.isEmpty) return const [];

  final foldedText = foldPtAscii(text);
  final all = <({
    T candidate,
    int start,
    int end,
    int order,
    bool isAtMention,
  })>[];

  if (foldedText.contains('@')) {
    all.addAll(
      _findAllAtMentionMatches(
        foldedText,
        candidateList,
        idOf: idOf,
        nameOf: nameOf,
      ),
    );
  }
  all.addAll(
    _findWrittenNameMatches(
      foldedText,
      candidateList,
      nameOf: nameOf,
    ),
  );

  all.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    final byLen = (b.end - b.start).compareTo(a.end - a.start);
    if (byLen != 0) return byLen;
    if (a.isAtMention != b.isAtMention) return a.isAtMention ? -1 : 1;
    return a.order.compareTo(b.order);
  });

  final accepted = <CallOccurrence<T>>[];
  for (final item in all) {
    final overlaps = accepted.any(
      (prev) => item.start < prev.end && item.end > prev.start,
    );
    if (overlaps) continue;
    accepted.add((
      candidate: item.candidate,
      start: item.start,
      end: item.end,
      isAtMention: item.isAtMention,
    ));
  }
  return accepted;
}

typedef _RawMatch<T> = ({
  T candidate,
  int start,
  int end,
  int order,
  bool isAtMention,
});

List<_RawMatch<T>> _findFirstAtMentionMatches<T>(
  String foldedText,
  List<T> candidateList, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
}) {
  final firstWordCounts = _uniqueFirstWordCounts(candidateList, nameOf);
  final found = <_RawMatch<T>>[];
  for (var i = 0; i < candidateList.length; i++) {
    final candidate = candidateList[i];
    final needles = _atMentionNeedles(
      candidate,
      idOf: idOf,
      nameOf: nameOf,
      firstWordCounts: firstWordCounts,
    );
    _RawMatch<T>? best;
    for (final needle in needles) {
      final idx = _firstFoldedMentionPos(foldedText, needle);
      if (idx != null) {
        final end = idx + 1 + needle.length;
        if (best == null || idx < best.start) {
          best = (
            candidate: candidate,
            start: idx,
            end: end,
            order: i,
            isAtMention: true,
          );
        }
      }
    }
    if (best != null) found.add(best);
  }
  return found;
}

List<_RawMatch<T>> _findAllAtMentionMatches<T>(
  String foldedText,
  List<T> candidateList, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
}) {
  final firstWordCounts = _uniqueFirstWordCounts(candidateList, nameOf);
  final found = <_RawMatch<T>>[];
  for (var i = 0; i < candidateList.length; i++) {
    final candidate = candidateList[i];
    final needles = _atMentionNeedles(
      candidate,
      idOf: idOf,
      nameOf: nameOf,
      firstWordCounts: firstWordCounts,
    );
    for (final needle in needles) {
      final pattern = '@$needle';
      var searchFrom = 0;
      while (true) {
        final start = foldedText.indexOf(pattern, searchFrom);
        if (start < 0) break;
        final end = start + pattern.length;
        final prevOk = start == 0 || !_isFoldedWordChar(foldedText[start - 1]);
        final nextOk =
            end == foldedText.length || !_isFoldedWordChar(foldedText[end]);
        if (prevOk && nextOk) {
          found.add((
            candidate: candidate,
            start: start,
            end: end,
            order: i,
            isAtMention: true,
          ));
        }
        searchFrom = end;
      }
    }
  }
  return found;
}

Map<String, int> _uniqueFirstWordCounts<T>(
  List<T> candidateList,
  String Function(T) nameOf,
) {
  final counts = <String, int>{};
  for (final candidate in candidateList) {
    final first = _firstWordOf(nameOf(candidate));
    if (first != null) {
      counts[first] = (counts[first] ?? 0) + 1;
    }
  }
  return counts;
}

String? _firstWordOf(String name) {
  final folded = foldPtAscii(name).trim();
  if (folded.isEmpty) return null;
  final firstWord = folded
      .split(RegExp(r'\s+'))
      .firstWhere((w) => w.isNotEmpty, orElse: () => '');
  return firstWord.length >= 3 ? firstWord : null;
}

List<String> _atMentionNeedles<T>(
  T candidate, {
  required String Function(T) idOf,
  required String Function(T) nameOf,
  required Map<String, int> firstWordCounts,
}) {
  final foldedId = foldPtAscii(idOf(candidate).trim());
  final foldedName = foldPtAscii(nameOf(candidate).trim());
  final primary = <String>{
    if (foldedId.isNotEmpty)
      foldedId.startsWith('@') ? foldedId.substring(1) : foldedId,
    if (foldedName.isNotEmpty)
      foldedName.startsWith('@') ? foldedName.substring(1) : foldedName,
  }.where((s) => s.isNotEmpty).toList();

  final first = _firstWordOf(nameOf(candidate));
  if (first != null &&
      (firstWordCounts[first] ?? 0) == 1 &&
      !primary.contains(first)) {
    return [...primary, first];
  }
  return primary;
}

List<_RawMatch<T>> _findWrittenNameMatches<T>(
  String foldedText,
  List<T> candidateList, {
  required String Function(T) nameOf,
}) {
  final matches = <_RawMatch<T>>[];
  final singleWordCandidates = <({int order, T candidate, String name})>[];

  for (var i = 0; i < candidateList.length; i++) {
    final candidate = candidateList[i];
    final name = foldPtAscii(nameOf(candidate)).trim();
    if (name.isEmpty) continue;
    final words = name.split(RegExp(r'\s+'));
    if (words.length > 1) {
      final phrase = words.map(RegExp.escape).join(r'\s+');
      final regex = RegExp(
        '(?<![\\p{L}\\p{N}_@])($phrase)(?![\\p{L}\\p{N}_])',
        unicode: true,
      );
      for (final m in regex.allMatches(foldedText)) {
        matches.add((
          candidate: candidate,
          start: m.start,
          end: m.end,
          order: i,
          isAtMention: false,
        ));
      }
    } else {
      singleWordCandidates
          .add((order: i, candidate: candidate, name: words[0]));
    }
  }

  if (singleWordCandidates.isNotEmpty) {
    final vocativeSpans = _findSingleWordVocativeMatches(
      foldedText,
      candidateList,
      nameOf: nameOf,
      singleWordCandidates: singleWordCandidates,
    );
    matches.addAll(vocativeSpans);
  }

  matches.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    if (byStart != 0) return byStart;
    final byLen = (b.end - b.start).compareTo(a.end - a.start);
    if (byLen != 0) return byLen;
    return a.order.compareTo(b.order);
  });

  // Remove overlapping matches (preferring earliest start, then longest match).
  final filtered = <_RawMatch<T>>[];
  for (final m in matches) {
    final overlaps = filtered.any(
      (prev) => m.start < prev.end && m.end > prev.start,
    );
    if (!overlaps) filtered.add(m);
  }
  return filtered;
}

final RegExp _leadingVocativeGreeting = RegExp(
  r'^\s*(?:(?:oi|ola|ei|e ai|bom dia|boa tarde|boa noite|hi|hey|hello|good morning|good afternoon|good evening)[,!]?\s+)?',
  unicode: true,
);

/// Scans start-of-message and end-of-message vocative chains so single-word
/// names match when addressed alone or in lists (`Curador e Tradutor, ...` /
/// `..., Curador e Tradutor?`), without matching common nouns mid-sentence.
List<_RawMatch<T>> _findSingleWordVocativeMatches<T>(
  String foldedText,
  List<T> candidateList, {
  required String Function(T) nameOf,
  required List<({int order, T candidate, String name})> singleWordCandidates,
}) {
  final singleByName =
      <String, List<({int order, T candidate, String name})>>{};
  for (final entry in singleWordCandidates) {
    singleByName.putIfAbsent(entry.name, () => []).add(entry);
  }

  final multiWordNames = <String>[];
  for (final c in candidateList) {
    final folded =
        foldPtAscii(nameOf(c)).trim().replaceAll(RegExp(r'\s+'), ' ');
    if (folded.contains(' ')) {
      multiWordNames.add(folded);
    }
  }
  multiWordNames.sort((a, b) => b.length.compareTo(a.length));

  final matches = <_RawMatch<T>>[];

  // 1. Start vocative chain: after optional greeting, one or more items
  // separated by `,`, `e`, or `and`, terminated by `,`, `:`, `!`, `?`, or end.
  final greetingMatch = _leadingVocativeGreeting.firstMatch(foldedText);
  final startCursor = greetingMatch?.end ?? 0;
  final startHits = _scanVocativeChainFrom(
    foldedText,
    startCursor,
    singleByName: singleByName,
    multiWordNames: multiWordNames,
  );
  matches.addAll(startHits);

  // 2. End vocative chain: `, <chain>[.!?]*$`
  final commaRegex = RegExp(r',\s*', unicode: true);
  for (final comma in commaRegex.allMatches(foldedText)) {
    final endHits = _scanVocativeChainFrom(
      foldedText,
      comma.end,
      singleByName: singleByName,
      multiWordNames: multiWordNames,
      requireEndOfText: true,
    );
    if (endHits.isNotEmpty) {
      matches.addAll(endHits);
    }
  }

  return matches;
}

List<_RawMatch<T>> _scanVocativeChainFrom<T>(
  String foldedText,
  int startPos, {
  required Map<String, List<({int order, T candidate, String name})>>
      singleByName,
  required List<String> multiWordNames,
  bool requireEndOfText = false,
}) {
  var pos = startPos;
  final hits = <_RawMatch<T>>[];
  final len = foldedText.length;

  while (pos < len) {
    while (pos < len && foldedText[pos].trim().isEmpty) {
      pos++;
    }
    if (pos >= len) break;

    var matchedLen = 0;
    List<({int order, T candidate, String name})>? singleMatches;

    // Check @mention token as a chain link (not added here; handled by @mention)
    if (foldedText[pos] == '@') {
      final tokenMatch = RegExp(r'^@[\p{L}\p{N}_]+', unicode: true)
          .firstMatch(foldedText.substring(pos));
      if (tokenMatch == null) return const [];
      matchedLen = tokenMatch.end;
    } else {
      // Check multi-word candidate name first so chains like
      // "Curador e Advogado do diabo, opinem" keep going cleanly.
      for (final mw in multiWordNames) {
        final mwPattern = RegExp(
            '^${mw.split(' ').map(RegExp.escape).join(r'\s+')}(?![\\p{L}\\p{N}_])',
            unicode: true);
        final m = mwPattern.firstMatch(foldedText.substring(pos));
        if (m != null) {
          matchedLen = m.end;
          break;
        }
      }
      if (matchedLen == 0) {
        final wordMatch = RegExp(r'^[\p{L}\p{N}_]+', unicode: true)
            .firstMatch(foldedText.substring(pos));
        if (wordMatch == null) return const [];
        final word = wordMatch.group(0)!;
        final cands = singleByName[word];
        if (cands == null) return const [];
        matchedLen = wordMatch.end;
        singleMatches = cands;
      }
    }

    final itemStart = pos;
    final itemEnd = pos + matchedLen;
    if (singleMatches != null) {
      for (final entry in singleMatches) {
        hits.add((
          candidate: entry.candidate,
          start: itemStart,
          end: itemEnd,
          order: entry.order,
          isAtMention: false,
        ));
      }
    }

    pos = itemEnd;
    final rest = foldedText.substring(pos);
    if (requireEndOfText) {
      if (RegExp(r'^\s*[.!?]*\s*$', unicode: true).hasMatch(rest)) {
        return hits;
      }
    } else {
      if (RegExp(r'^\s*(?:[,:!?]|\.(?:\s|$)|$)', unicode: true)
          .hasMatch(rest)) {
        // Check if there is another vocative link after `,` before returning.
        final commaNext = RegExp(r'^\s*,\s*', unicode: true).firstMatch(rest);
        if (commaNext == null) return hits;
        final afterComma = _scanVocativeChainFrom(
          foldedText,
          pos + commaNext.end,
          singleByName: singleByName,
          multiWordNames: multiWordNames,
        );
        return [...hits, ...afterComma];
      }
    }

    // Otherwise expect `,`, `e`, or `and` connecting to the next vocative item.
    final joiner = RegExp(
      r'^(?:\s*,\s*|\s+(?:e|and)\s+)',
      unicode: true,
    ).firstMatch(rest);
    if (joiner == null) return const [];
    pos += joiner.end;
  }

  return const [];
}

int? _firstFoldedMentionPos(String foldedText, String foldedNeedle) {
  if (foldedNeedle.isEmpty) return null;
  final pattern = '@$foldedNeedle';
  var searchFrom = 0;
  while (true) {
    final start = foldedText.indexOf(pattern, searchFrom);
    if (start < 0) return null;
    final end = start + pattern.length;
    final prevOk = start == 0 || !_isFoldedWordChar(foldedText[start - 1]);
    final nextOk =
        end == foldedText.length || !_isFoldedWordChar(foldedText[end]);
    if (prevOk && nextOk) {
      return start;
    }
    searchFrom = end;
  }
}

final RegExp _unicodeWordChar = RegExp(r'^[\p{L}\p{N}_]$', unicode: true);

bool _isFoldedWordChar(String ch) => _unicodeWordChar.hasMatch(ch);

bool _isStandaloneMentionAt(String content, int index, int length) {
  if (index > 0 && !_isMentionBoundary(content[index - 1])) {
    return false;
  }
  final end = index + length;
  if (end < content.length && !_isMentionBoundary(content[end])) {
    return false;
  }
  return true;
}

bool _isMentionBoundary(String character) {
  if (character.trim().isEmpty) return true;
  return _mentionPunctuation.contains(character);
}

const _mentionPunctuation =
    r'''!"#$%&'()*+,-./:;<=>?@[\]^`{|}~，。！？；：（）【】《》、“”‘’…—''';
