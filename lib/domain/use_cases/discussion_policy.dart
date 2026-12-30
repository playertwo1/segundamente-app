import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/use_cases/character_affinity.dart';
import 'package:memex/utils/mention_parser.dart';

/// Why a persona was invited to speak.
enum InviteReason {
  /// Called by `@name` or by written name.
  called,

  /// The user opened the floor ("o que vocês acham?", "todos podem opinar").
  openFloor,

  /// Its interests cover something in the message nobody else covers.
  coverage,

  /// Nobody matched; it answers so the message is not left alone (D-090).
  fallback,

  /// Another persona questioned it by name and it has not answered yet.
  questioned,

  /// The talk raised a subject only this persona covers.
  newTopic,
}

typedef DiscussionInvite = ({CharacterModel character, InviteReason reason});

/// Who may speak in a turn, in order. [exclusive] closes the group: nobody
/// outside [invites] may join later in the turn.
typedef DiscussionPlan = ({List<DiscussionInvite> invites, bool exclusive});

/// Local, pure decisions about who speaks in the main chat. No model call, no
/// I/O. There is no participant cap: a persona enters when it adds something.
abstract final class DiscussionPolicy {
  /// Chooses the opening group for [message] among [enabled] personas.
  ///
  /// [recentUserMessages] (oldest first) supply the subject when [message] only
  /// points back to it ("e no domingo?"). [recentSpeakerIds] lets a request for
  /// "outro ponto de vista" bring someone who has not spoken yet.
  static DiscussionPlan open({
    required String message,
    required List<CharacterModel> enabled,
    List<String> recentUserMessages = const [],
    List<String> recentSpeakerIds = const [],
  }) {
    final trimmed = message.trim();
    if (enabled.isEmpty || trimmed.isEmpty) {
      return (invites: const [], exclusive: false);
    }

    // Sort once by ID so the outcome never depends on input order of [enabled].
    final catalog = [...enabled]..sort((a, b) => a.id.compareTo(b.id));
    final excludedIds = _extractExcludedIds(trimmed, catalog);
    final eligible = [
      for (final c in catalog)
        if (!excludedIds.contains(c.id)) c,
    ];
    if (eligible.isEmpty) {
      return (invites: const [], exclusive: true);
    }

    // Rule 2: exclusivity ("só a Ana", "só vocês duas", "only Ana").
    final exclusivePlan = _resolveExclusivity(
      trimmed,
      catalog: catalog,
      eligible: eligible,
      recentUserMessages: recentUserMessages,
      recentSpeakerIds: recentSpeakerIds,
    );
    if (exclusivePlan != null) {
      return exclusivePlan;
    }

    // Rule 1 & 3: resolve @mentions and written names together by position.
    final occurrences = extractAllCallOccurrences<CharacterModel>(
      trimmed,
      eligible,
      idOf: (c) => c.id,
      nameOf: (c) => c.name,
    );
    final folded = foldPtAscii(trimmed);
    final citedIds = <String>{};
    final called = <CharacterModel>[];
    final seenCalledIds = <String>{};

    for (final occ in occurrences) {
      // "sem memória de contexto" uses the words, it does not call anyone.
      if (_withoutPrefix.hasMatch(folded.substring(0, occ.start))) continue;
      if (_isCitationContext(folded, occ.start, occ.end)) {
        citedIds.add(occ.candidate.id);
      } else if (seenCalledIds.add(occ.candidate.id)) {
        called.add(occ.candidate);
      }
    }
    // Also detect cited personas written without vocative comma (e.g. "da ideia
    // da Ana?") so they can participate when the floor stays open.
    citedIds.addAll(_extractCitedIds(folded, eligible));

    if (called.isNotEmpty) {
      return (
        invites: [
          for (final c in called) (character: c, reason: InviteReason.called),
        ],
        exclusive: false,
      );
    }

    // Resolve effective text for follow-up vs topic change (Rule 4).
    final ignoresPast = _isTopicChange(folded);
    final effectiveText = (!ignoresPast &&
            recentUserMessages.isNotEmpty &&
            _refersToPreviousTopic(trimmed, folded, eligible))
        ? _combineWithRecentContext(trimmed, recentUserMessages)
        : trimmed;

    // Rule 4: greeting, simple command, or pure venting -> exactly one.
    if (_isPureGreeting(folded)) {
      return (
        invites: [_pickSingleInvite(eligible, trimmed)],
        exclusive: false,
      );
    }
    if (_isTranslationRequest(folded)) {
      final translator = _findTranslator(eligible);
      if (translator != null) {
        return (
          invites: [(character: translator, reason: InviteReason.coverage)],
          exclusive: false,
        );
      }
      return (
        invites: [_pickSingleInvite(eligible, effectiveText)],
        exclusive: false,
      );
    }
    if (_isSimpleCommand(trimmed, folded, eligible)) {
      return (
        invites: [_pickSingleInvite(eligible, effectiveText)],
        exclusive: false,
      );
    }
    if (_isVenting(folded, trimmed, eligible)) {
      return (
        invites: [_pickSingleInvite(eligible, effectiveText)],
        exclusive: false,
      );
    }

    // Rule 6: "outro ponto de vista" / "another point of view".
    if (_asksAnotherPointOfView(folded)) {
      final nonRecent = [
        for (final c in eligible)
          if (!recentSpeakerIds.contains(c.id)) c,
      ];
      final pool = nonRecent.isNotEmpty ? nonRecent : eligible;
      final povText = !ignoresPast && recentUserMessages.isNotEmpty
          ? _combineWithRecentContext(trimmed, recentUserMessages)
          : effectiveText;
      return (
        invites: [_pickSingleInvite(pool, povText)],
        exclusive: false,
      );
    }

    // Rule 5: substantive subject (open floor or marginal coverage, no cap).
    final ranked = _rankByAffinity(eligible, effectiveText);
    if (_isOpenFloor(folded)) {
      final invites = <DiscussionInvite>[];
      final addedIds = <String>{};

      for (final entry in ranked) {
        if (entry.score <= 0) break;
        if (addedIds.add(entry.character.id)) {
          invites.add(
            (character: entry.character, reason: InviteReason.openFloor),
          );
        }
      }
      for (final c in eligible) {
        if (citedIds.contains(c.id) && addedIds.add(c.id)) {
          invites.add((character: c, reason: InviteReason.openFloor));
        }
      }
      while (invites.length < 2 && invites.length < eligible.length) {
        final next = _pickCompletionCandidate(eligible, ranked, addedIds);
        if (next == null) break;
        addedIds.add(next.id);
        invites.add((character: next, reason: InviteReason.openFloor));
      }
      return (invites: invites, exclusive: false);
    }

    final covered = <String>{};
    final coverageInvites = <DiscussionInvite>[];
    for (final entry in ranked) {
      if (entry.score <= 0) break;
      final units = matchedAffinityUnits(entry.character, effectiveText);
      if (units.any((u) => !covered.contains(u))) {
        coverageInvites.add(
          (character: entry.character, reason: InviteReason.coverage),
        );
        covered.addAll(units);
      }
    }
    if (coverageInvites.isNotEmpty) {
      return (invites: coverageInvites, exclusive: false);
    }

    // Rule 7: fallback -> primary companion, then escuta_atenta, then first ID.
    return (
      invites: [
        (character: _fallbackCharacter(eligible), reason: InviteReason.fallback)
      ],
      exclusive: false,
    );
  }

  /// Reassesses the whole catalog after [segments] and returns the one persona
  /// worth a further model call, or null when the talk is done.
  ///
  /// [attempted] holds the `personaId|reason` keys already tried in this turn;
  /// the same key never returns, so the talk always ends.
  static DiscussionInvite? next({
    required String message,
    required DiscussionPlan plan,
    required List<DiscussionSegment> segments,
    required List<CharacterModel> enabled,
    required Set<String> attempted,
  }) {
    if (enabled.isEmpty || segments.isEmpty) return null;

    final last = segments.last;
    // A closing question belongs to the user, unless it names a persona.
    final closesWithQuestion =
        last.replyTo == null && last.text.trim().endsWith('?');
    if (closesWithQuestion &&
        !extractAllCallOccurrences<CharacterModel>(
          last.text,
          enabled,
          idOf: (c) => c.id,
          nameOf: (c) => c.name,
        ).any((occ) => !_isAuthor(last, occ.candidate, enabled))) {
      return null;
    }

    if (segments.length >= 2 &&
        isRedundant(last.text, segments.sublist(0, segments.length - 1))) {
      return null;
    }

    final catalog = [...enabled]..sort((a, b) => a.id.compareTo(b.id));
    final excludedIds = _extractExcludedIds(message, catalog);
    final allowedIds = plan.exclusive
        ? {for (final invite in plan.invites) invite.character.id}
        : null;
    bool isEligible(CharacterModel c) {
      if (excludedIds.contains(c.id)) return false;
      if (_isAuthor(last, c, catalog)) return false;
      if (allowedIds != null && !allowedIds.contains(c.id)) return false;
      return true;
    }

    final eligible = [
      for (final c in catalog)
        if (isEligible(c)) c,
    ];
    if (eligible.isEmpty) return null;

    // 1. Questioned: another persona questioned it (by name or replyTo + "?")
    // and it has not answered afterwards.
    final questioned = _findNextQuestioned(
      segments: segments,
      catalog: catalog,
      eligible: eligible,
      attempted: attempted,
    );
    if (questioned != null) {
      return (character: questioned, reason: InviteReason.questioned);
    }
    if (closesWithQuestion) return null;

    // 2. New topic: persona that has not spoken yet in this turn, with affinity
    // to terms raised in [segments] that were absent from [message] and are not
    // yet covered by anyone who already spoke.
    final newTopicCandidate = _findNextNewTopic(
      message: message,
      segments: segments,
      catalog: catalog,
      eligible: eligible,
      attempted: attempted,
    );
    if (newTopicCandidate != null) {
      return (character: newTopicCandidate, reason: InviteReason.newTopic);
    }

    return null;
  }

  /// Whether [text] only repeats what [earlier] segments already said. Numbers,
  /// negations and exceptions count as new information.
  static bool isRedundant(String text, List<DiscussionSegment> earlier) {
    if (earlier.isEmpty) return false;
    final normText = _normalizeForRedundancy(text);
    if (normText.isEmpty) return true;

    for (final prev in earlier) {
      final normPrev = _normalizeForRedundancy(prev.text);
      if (normPrev == normText) return true;
    }

    final textNumbers = _extractNumbers(text);
    final textNegations = _extractCueSet(text, _negationMarkers);
    final textExceptions = _extractCueSet(text, _exceptionMarkers);
    final textContent = _extractContentTerms(text);
    if (textContent.length < 3) return false;

    for (final prev in earlier) {
      final prevNumbers = _extractNumbers(prev.text);
      if (textNumbers.isNotEmpty && !_setEquals(textNumbers, prevNumbers)) {
        continue;
      }

      final prevNegations = _extractCueSet(prev.text, _negationMarkers);
      if (!_setEquals(textNegations, prevNegations)) {
        continue;
      }

      final prevExceptions = _extractCueSet(prev.text, _exceptionMarkers);
      if (textExceptions.any((e) => !prevExceptions.contains(e))) {
        continue;
      }

      final prevContent = _extractContentTerms(prev.text);
      if (prevContent.isEmpty) continue;

      final shared = textContent.where(prevContent.contains).length;
      final novel = textContent.length - shared;
      final ratio = shared / textContent.length;
      final maxNovel = textContent.length >= 4 ? 1 : 0;
      if (ratio >= 0.8 && novel <= maxNovel) {
        return true;
      }
    }

    return false;
  }

  // ---------------------------------------------------------------------------
  // Exclusions & Exclusivity
  // ---------------------------------------------------------------------------

  static double _affinity(CharacterModel c, String text) =>
      scoreCharacterAffinity(c, dropWordsWithoutSubject(text));

  static final _withoutPrefix = RegExp(
    r'(?<![\p{L}\p{N}_])(?:sem|without)\s+'
    r'(?:(?:a|an|o|the|um|uma|any|nenhum|nenhuma|qualquer)\s+)?$',
    unicode: true,
  );

  static Set<String> _extractExcludedIds(
    String message,
    List<CharacterModel> catalog,
  ) {
    final folded = foldPtAscii(message);
    final excluded = <String>{};
    for (final c in catalog) {
      for (final needle in _candidateNamePatterns(
        c,
        catalog,
        strict: true,
        writtenIn: message,
      )) {
        final pattern = RegExp(
          '(?<![\\p{L}\\p{N}_])(?:'
          'sem\\s+(?:a\\s+|o\\s+|participacao\\s+d[ao]\\s+)?|'
          'menos\\s+(?:a\\s+|o\\s+)?|'
          'exceto\\s+(?:a\\s+|o\\s+)?|'
          'tirando\\s+(?:a\\s+|o\\s+)?|'
          'nao\\s+quero\\s+(?:ouvir|falar\\s+com|ver)\\s+(?:a\\s+|o\\s+)?|'
          'nao\\s+(?:chama|chame|convida|convide)\\s+(?:a\\s+|o\\s+)?|'
          'without\\s+(?:the\\s+)?|'
          'except\\s+(?:for\\s+)?(?:the\\s+)?|'
          'excluding\\s+(?:the\\s+)?|'
          'leave\\s+out\\s+(?:the\\s+)?|'
          '(?:dont|do\\s+not)\\s+want\\s+to\\s+hear\\s+(?:from\\s+)?(?:the\\s+)?'
          ')$needle(?![\\p{L}\\p{N}_])',
          unicode: true,
        );
        if (pattern.hasMatch(_stripApostrophes(folded))) {
          excluded.add(c.id);
          break;
        }
      }
    }
    return excluded;
  }

  static DiscussionPlan? _resolveExclusivity(
    String message, {
    required List<CharacterModel> catalog,
    required List<CharacterModel> eligible,
    required List<String> recentUserMessages,
    required List<String> recentSpeakerIds,
  }) {
    final folded = _stripApostrophes(foldPtAscii(message));

    // 1. Named exclusivity: "só a Ana", "only Ana", "só quero falar com..."
    final namedMatches = <({CharacterModel character, int pos})>[];
    var hasNamedExclusiveCue = false;

    for (final c in catalog) {
      for (final needle in _candidateNamePatterns(
        c,
        catalog,
        strict: true,
        writtenIn: message,
      )) {
        final pattern = RegExp(
          '(?<![\\p{L}\\p{N}_])(?:'
          '(?:so|somente|apenas)\\s+(?:quero\\s+falar\\s+com\\s+)?(?:a\\s+|o\\s+)?|'
          '(?:quero\\s+)?falar\\s+so\\s+com\\s+(?:a\\s+|o\\s+)?|'
          '(?:only|just)\\s+(?:want\\s+to\\s+(?:talk\\s+to|hear\\s+from)\\s+)?(?:the\\s+)?|'
          'talk\\s+only\\s+to\\s+(?:the\\s+)?'
          ')($needle)(?![\\p{L}\\p{N}_])',
          unicode: true,
        );
        final match = pattern.firstMatch(folded);
        if (match != null) {
          hasNamedExclusiveCue = true;
          if (eligible.any((e) => e.id == c.id)) {
            namedMatches.add((character: c, pos: match.start));
          }
          break;
        }
      }
    }

    if (hasNamedExclusiveCue) {
      namedMatches.sort((a, b) {
        final byPos = a.pos.compareTo(b.pos);
        return byPos != 0 ? byPos : a.character.id.compareTo(b.character.id);
      });
      final invites = <DiscussionInvite>[];
      final seen = <String>{};
      for (final item in namedMatches) {
        if (seen.add(item.character.id)) {
          invites.add(
            (character: item.character, reason: InviteReason.called),
          );
        }
      }
      // Also capture additional names listed right after ("só a Ana e a Bia").
      if (invites.isNotEmpty) {
        final occurrences = extractAllCallOccurrences<CharacterModel>(
          message,
          eligible,
          idOf: (c) => c.id,
          nameOf: (c) => c.name,
        );
        for (final occ in occurrences) {
          if (seen.add(occ.candidate.id)) {
            invites.add(
              (character: occ.candidate, reason: InviteReason.called),
            );
          }
        }
      }
      return (invites: invites, exclusive: true);
    }

    // 2. Group-size exclusivity: "só vocês duas", "only you two", "só vocês".
    final groupCount = _detectExclusiveGroupCount(folded);
    if (groupCount == null && !_isExclusiveYouPlural(folded)) {
      return null;
    }

    final targetCount = groupCount ?? 2;
    final invites = <DiscussionInvite>[];
    final addedIds = <String>{};
    final effectiveText = (!_isTopicChange(folded) &&
            recentUserMessages.isNotEmpty &&
            _refersToPreviousTopic(message, folded, eligible))
        ? _combineWithRecentContext(message, recentUserMessages)
        : message;

    // Prefer recent speakers when user says "só vocês duas" without new terms.
    for (final recentId in recentSpeakerIds) {
      if (invites.length >= targetCount) break;
      final match = eligible.where((c) => c.id == recentId).firstOrNull;
      if (match != null && addedIds.add(match.id)) {
        final score = _affinity(match, effectiveText);
        invites.add((
          character: match,
          reason: score > 0 ? InviteReason.coverage : InviteReason.openFloor,
        ));
      }
    }

    final ranked = _rankByAffinity(eligible, effectiveText);
    for (final entry in ranked) {
      if (invites.length >= targetCount) break;
      if (entry.score <= 0) break;
      if (addedIds.add(entry.character.id)) {
        invites
            .add((character: entry.character, reason: InviteReason.coverage));
      }
    }

    while (invites.length < targetCount && invites.length < eligible.length) {
      final next = _pickCompletionCandidate(eligible, ranked, addedIds);
      if (next == null) break;
      addedIds.add(next.id);
      invites.add((
        character: next,
        reason:
            invites.isEmpty ? InviteReason.fallback : InviteReason.openFloor,
      ));
    }

    return (invites: invites, exclusive: true);
  }

  /// A bare number is not a group: "tenho só duas horas" keeps the floor open.
  static int? _detectExclusiveGroupCount(String folded) {
    if (RegExp(
      r'(?<![\p{L}\p{N}_])(?<!(?:nao|not)\s(?:\p{L}+\s)?)(?:(?:so|somente|apenas)\s+(?:voces\s+(?:duas|dois)|(?:as\s+duas|os\s+dois)(?=\s*(?:$|[:,.!?;]|opin|fal|respond|convers|discut)))|(?:only|just)\s+(?:you\s+two|the\s+two\s+of\s+you))(?![\p{L}\p{N}_])',
      unicode: true,
    ).hasMatch(folded)) {
      return 2;
    }
    if (RegExp(
      r'(?<![\p{L}\p{N}_])(?<!(?:nao|not)\s(?:\p{L}+\s)?)(?:(?:so|somente|apenas)\s+(?:voces\s+tres|(?:as|os)\s+tres(?=\s*(?:$|[:,.!?;]|opin|fal|respond|convers|discut)))|(?:only|just)\s+(?:you\s+three|the\s+three\s+of\s+you))(?![\p{L}\p{N}_])',
      unicode: true,
    ).hasMatch(folded)) {
      return 3;
    }
    if (RegExp(
      r'(?<![\p{L}\p{N}_])(?<!(?:nao|not)\s(?:\p{L}+\s)?)(?:(?:so|somente|apenas)\s+voce|(?:only|just)\s+you)(?![\p{L}\p{N}_])(?=\s*(?:$|[:,.!?;]|opin|fal|respond|convers|discut))',
      unicode: true,
    ).hasMatch(folded)) {
      return 1;
    }
    return null;
  }

  static bool _isExclusiveYouPlural(String folded) => RegExp(
        r'(?<![\p{L}\p{N}_])(?<!(?:nao|not)\s(?:\p{L}+\s)?)(?:(?:so|somente|apenas)\s+voces)(?![\p{L}\p{N}_])(?=\s*(?:$|[:,.!?;]|opin|fal|respond|convers|discut))',
        unicode: true,
      ).hasMatch(folded);

  /// Regex sources that name [c]. With [strict], used to close the group or to
  /// leave someone out, a lone first word counts only with article and pause,
  /// and a name made of common words needs an article or its capital letter in
  /// [writtenIn]. Strict sources carry no apostrophes.
  static List<String> _candidateNamePatterns(
    CharacterModel c,
    List<CharacterModel> catalog, {
    bool strict = false,
    String writtenIn = '',
  }) {
    final foldedId = foldPtAscii(c.id).trim();
    final plainName = foldPtAscii(c.name).trim();
    final foldedName = strict ? _stripApostrophes(plainName) : plainName;
    final needsArticle = strict &&
        foldedName.contains(' ') &&
        !_stripApostrophes(writtenIn)
            .contains(_stripApostrophes(c.name.trim()));
    final patterns = <String>[
      if (foldedName.isNotEmpty)
        '${needsArticle ? _afterArticle : ''}'
            '${foldedName.split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+')}',
      if (foldedId.isNotEmpty) '@${RegExp.escape(foldedId)}',
      if (foldedName.isNotEmpty)
        '@${foldedName.split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+')}',
    ];

    final firstWord = _uniqueFirstWord(c, catalog);
    if (firstWord != null) {
      final word = RegExp.escape(
        strict ? _stripApostrophes(firstWord) : firstWord,
      );
      patterns.add('@$word');
      if (strict && foldedName.contains(' ')) {
        // "sem memória de contexto" is not about the persona "Memória de
        // contexto"; "sem a memória." is.
        patterns.add(
          '$_afterArticle$word(?=\\s*(?:\$|[,.;:!?]))',
        );
      } else {
        patterns.add(word);
      }
    }
    return patterns;
  }

  static const _afterArticle = '(?<=(?<![\\p{L}\\p{N}_])(?:a|o|the)\\s)';

  static String? _uniqueFirstWord(
    CharacterModel target,
    List<CharacterModel> catalog,
  ) {
    String? firstWordOf(CharacterModel c) {
      final words = foldPtAscii(c.name).trim().split(RegExp(r'\s+'));
      if (words.isEmpty || words.first.length < 3) return null;
      return words.first;
    }

    final first = firstWordOf(target);
    if (first == null) return null;
    final matches = catalog.where((c) => firstWordOf(c) == first).length;
    return matches == 1 ? first : null;
  }

  // ---------------------------------------------------------------------------
  // Citation Detection ("o que acham da ideia da Ana?")
  // ---------------------------------------------------------------------------

  static bool _isCitationContext(String folded, int start, int end) {
    final prefix = folded.substring(0, start);
    if (RegExp(
      r'(?:ideia|sugestao|proposta|ponto|visao|fala|opiniao|comentario|hipotese|avaliacao)\s+d[aeo]s?\s+$',
      unicode: true,
    ).hasMatch(prefix)) {
      return true;
    }
    if (RegExp(
      r'(?:idea|suggestion|point|view|comment|proposal)\s+(?:of|from|by)\s+(?:the\s+)?$',
      unicode: true,
    ).hasMatch(prefix)) {
      return true;
    }
    final suffix = folded.substring(end);
    if (RegExp(
      r"^'s\s+(?:idea|suggestion|point|view|comment|proposal)\b",
      unicode: true,
    ).hasMatch(suffix)) {
      return true;
    }
    return false;
  }

  static Set<String> _extractCitedIds(
    String folded,
    List<CharacterModel> eligible,
  ) {
    final cited = <String>{};
    for (final c in eligible) {
      for (final needle in _candidateNamePatterns(c, eligible)) {
        final ptPattern = RegExp(
          '(?:ideia|sugestao|proposta|ponto|visao|fala|opiniao|comentario|hipotese|avaliacao)\\s+d[aeo]s?\\s+$needle(?![\\p{L}\\p{N}_])',
          unicode: true,
        );
        final enPattern = RegExp(
          "(?:(?:idea|suggestion|point|view|comment|proposal)\\s+(?:of|from|by)\\s+(?:the\\s+)?$needle(?![\\p{L}\\p{N}_])|(?<![\\p{L}\\p{N}_])$needle's\\s+(?:idea|suggestion|point|view|comment|proposal))",
          unicode: true,
        );
        if (ptPattern.hasMatch(folded) || enPattern.hasMatch(folded)) {
          cited.add(c.id);
          break;
        }
      }
    }
    return cited;
  }

  // ---------------------------------------------------------------------------
  // Intent & Follow-up Classifiers (small PT & EN pattern lists)
  // ---------------------------------------------------------------------------

  static bool _isTopicChange(String folded) => RegExp(
        r'(?<![\p{L}\p{N}_])(?:'
        r'mudando de assunto|trocando de assunto|outro assunto|mudando o foco|'
        r'changing the subject|change of subject|changing topics|on another note|new topic'
        r')(?![\p{L}\p{N}_])',
        unicode: true,
      ).hasMatch(folded);

  static bool _refersToPreviousTopic(
    String raw,
    String folded,
    List<CharacterModel> eligible,
  ) {
    if (_isPureGreeting(folded)) return false;
    final hasFollowupPrefix = RegExp(
      r'^(?:e\s+(?:no|na|nos|nas|o|a|os|as|se|quanto|sobre)\b|mas\s+e\b|what\s+about\b|how\s+about\b|what\s+if\b|and\s+(?:on|about|the)\b)',
      unicode: true,
    ).hasMatch(folded.trim());
    if (hasFollowupPrefix) return true;

    final hasAnaphora = RegExp(
      r'\b(?:disso|nisso|isso|aquilo|aquela|aquele|anterior|mesmo assunto|that|this|those)\b',
      unicode: true,
    ).hasMatch(folded);
    final hasOwnAffinity = eligible.any(
      (c) => _affinity(c, raw) > 0,
    );
    return hasAnaphora && !hasOwnAffinity;
  }

  static String _combineWithRecentContext(
    String current,
    List<String> recentUserMessages,
  ) {
    var start = 0;
    for (var i = recentUserMessages.length - 1; i >= 0; i--) {
      if (_isTopicChange(foldPtAscii(recentUserMessages[i]))) {
        start = i;
        break;
      }
    }
    // Repeated "outro ponto de vista" requests must not push the subject out.
    final slice = [
      for (final text in recentUserMessages.sublist(start))
        if (text.length > 60 || !_asksAnotherPointOfView(foldPtAscii(text)))
          text,
    ];
    final tail = slice.length > 3 ? slice.sublist(slice.length - 3) : slice;
    return '${tail.join(' ')} $current';
  }

  static bool _isPureGreeting(String folded) {
    final cleaned = folded
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return false;
    return RegExp(
      r'^(?:'
      r'oi+|ola|opa|fala|e ai|salve|bom dia|boa tarde|boa noite|tudo bem|como vai|'
      r'hi+|hey+|hello|good morning|good afternoon|good evening|how are you|whats up|sup'
      r')(?:\s+(?:'
      r'oi+|ola|bom dia|boa tarde|boa noite|tudo bem|como vai|pessoal|galera|gente|turma|'
      r'guys|everyone|folks|there|all|how are you'
      r'))*$',
      unicode: true,
    ).hasMatch(_stripApostrophes(cleaned));
  }

  static bool _isTranslationRequest(String folded) => RegExp(
        r'(?<![\p{L}\p{N}_])(?:'
        r'como (?:digo|se diz|falo|escrevo)\b.*\bem\s+\p{L}+|'
        r'(?<!se )traduza\b(?!-se|\s+(?:em|bem|mal)\b)|'
        // In the middle of a sentence "traduz" and "traduzir" describe, they do
        // not ask.
        r'(?<=(?:^|[.!?,:;])\s*(?:(?:por favor|agora|ei|oi|pode|poderia|consegue|'
        r'voce|me|e|entao|eu|quero|queria|gostaria|preciso|ajuda|ajude|vamos|'
        r'tem como|da|a|de|para|pra)[,\s]+)*)'
        r'traduz(?:ir)?\b(?!-se|\s+(?:em|bem|mal)\b)|'
        r'how do (?:i|you) say\b.*\bin\s+\p{L}+|'
        r'(?<=^(?:(?:please|can you|could you|hey|now)[,\s]+)*)translate\b'
        r')',
        unicode: true,
      ).hasMatch(folded.trim());

  static CharacterModel? _findTranslator(List<CharacterModel> eligible) {
    for (final c in eligible) {
      final id = foldPtAscii(c.id);
      final name = foldPtAscii(c.name);
      if (id == 'tradutor' || name == 'tradutor' || name == 'translator') {
        return c;
      }
    }
    return null;
  }

  static bool _isSimpleCommand(
    String raw,
    String folded,
    List<CharacterModel> eligible,
  ) {
    if (_isOpenFloor(folded) || _asksAnotherPointOfView(folded)) return false;

    final cleaned = _stripApostrophes(
      folded
          .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' '),
    );
    // Short acknowledgments / closings.
    if (RegExp(
      r'^(?:ok|okay|blz|beleza|valeu|obrigad[oa]|entendi|combinado|perfeito|certo|'
      r'thanks|thank you|got it|sounds good|cool|nice)$',
      unicode: true,
    ).hasMatch(cleaned)) {
      return true;
    }

    // Simple single-action command with at most one persona domain matched.
    final isImperativeSimple = RegExp(
      r'^(?:me lembra|anota ai|resume|resuma|define|defina|converte|converta|'
      r'remind me|note this|summarize|define|convert)\b',
      unicode: true,
    ).hasMatch(cleaned);
    if (!isImperativeSimple) return false;
    if (raw.length > 120) return false;

    final matchedUnitGroups = {
      for (final c in eligible)
        if (_affinity(c, raw) > 0) c.id,
    };
    return matchedUnitGroups.length <= 1;
  }

  static bool _isVenting(
    String folded,
    String raw,
    List<CharacterModel> eligible,
  ) {
    if (_isOpenFloor(folded) || _asksAnotherPointOfView(folded)) return false;

    final stripped = _stripApostrophes(folded);
    // Explicit "just venting / no advice" request.
    if (RegExp(
      r'(?<![\p{L}\p{N}_])(?:'
      r'so quero desabafar|preciso desabafar|so desabafando|nao quero conselho|'
      r'just venting|need to vent|dont want advice|do not want advice'
      r')(?![\p{L}\p{N}_])',
      unicode: true,
    ).hasMatch(stripped)) {
      return true;
    }

    // Implicit emotional/fatigue venting without substantive non-emotional topics.
    final matchedBuckets = <String>{};
    var hasNonEmotionalTopicMatch = false;
    final lower = normalizeAffinityText(raw);
    for (final c in eligible) {
      final units = matchedAffinityUnits(c, raw);
      if (units.isEmpty) continue;
      for (final u in units) {
        if (u == 'signal:health' ||
            u == 'signal:venting' ||
            u == 'signal:emotional') {
          matchedBuckets.add(u);
        } else {
          // A tag/interest like "decisão", "gasto", "prazo" signals a
          // substantive topic rather than pure venting.
          final isEmotionalTag = const {
            'sono',
            'cansaço',
            'ritmo',
            'emoção',
            'relações',
            'apoio',
            'humor',
            'sleep',
            'tiredness',
            'pace',
            'emotion',
            'relationships',
            'support',
          }.contains(u);
          if (!isEmotionalTag) {
            hasNonEmotionalTopicMatch = true;
          }
        }
      }
    }
    return matchedBuckets.length == 1 &&
        !hasNonEmotionalTopicMatch &&
        !lower.contains('decisao') &&
        !raw.contains('?');
  }

  static bool _asksAnotherPointOfView(String folded) => RegExp(
        r'(?<![\p{L}\p{N}_])(?:'
        r'outro ponto de vista|outra perspectiva|outra opiniao|outra visao|'
        r'another point of view|another perspective|different perspective|another view|someone else'
        r')(?![\p{L}\p{N}_])',
        unicode: true,
      ).hasMatch(folded);

  static bool _isOpenFloor(String folded) => RegExp(
        r'(?<![\p{L}\p{N}_])(?:'
        r'todos podem opinar|todo mundo pode opinar|qualquer um pode opinar|'
        r'o que voces acham|o que acham|o que pensam|debatam|discutam|'
        r'opiniao de cada|cada uma opina|cada um opina|quero ouvir tod[oa]s|falem tod[oa]s|abram o debate|'
        r'everyone can (?:chime|weigh) in|anyone can (?:chime|weigh) in|what do you all think|'
        r'what do you think|debate this|discuss this|each of you|open floor|weigh in'
        r')(?![\p{L}\p{N}_])',
        unicode: true,
      ).hasMatch(folded);

  // ---------------------------------------------------------------------------
  // Ranking & Selection Helpers
  // ---------------------------------------------------------------------------

  static List<({CharacterModel character, double score})> _rankByAffinity(
    List<CharacterModel> eligible,
    String text,
  ) {
    final ranked = [
      for (final c in eligible) (character: c, score: _affinity(c, text)),
    ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        if (a.character.isPrimaryCompanion != b.character.isPrimaryCompanion) {
          return a.character.isPrimaryCompanion ? -1 : 1;
        }
        return a.character.id.compareTo(b.character.id);
      });
    return ranked;
  }

  static DiscussionInvite _pickSingleInvite(
    List<CharacterModel> eligible,
    String text,
  ) {
    final ranked = _rankByAffinity(eligible, text);
    if (ranked.first.score > 0) {
      return (character: ranked.first.character, reason: InviteReason.coverage);
    }
    return (
      character: _fallbackCharacter(eligible),
      reason: InviteReason.fallback,
    );
  }

  static CharacterModel? _pickCompletionCandidate(
    List<CharacterModel> eligible,
    List<({CharacterModel character, double score})> ranked,
    Set<String> excludedIds,
  ) {
    for (final c in eligible) {
      if (c.isPrimaryCompanion && !excludedIds.contains(c.id)) {
        return c;
      }
    }
    for (final entry in ranked) {
      if (!excludedIds.contains(entry.character.id)) {
        return entry.character;
      }
    }
    return null;
  }

  static CharacterModel _fallbackCharacter(List<CharacterModel> eligible) {
    for (final c in eligible) {
      if (c.isPrimaryCompanion) return c;
    }
    for (final c in eligible) {
      if (c.id == 'escuta_atenta') return c;
    }
    return eligible.first;
  }

  // ---------------------------------------------------------------------------
  // Next-turn Evaluation
  // ---------------------------------------------------------------------------

  static String? _resolveSegmentAuthorId(
    DiscussionSegment segment,
    List<CharacterModel> catalog,
  ) {
    if (segment.authorId != null && segment.authorId!.isNotEmpty) {
      return segment.authorId;
    }
    final name = segment.authorName?.trim();
    if (name == null || name.isEmpty) return null;
    final key = foldPtAscii(name);
    final matches = catalog.where((c) => foldPtAscii(c.name) == key).toList();
    return matches.length == 1 ? matches.first.id : null;
  }

  /// Whether [c] may have said [segment]. A name shared by two personas has no
  /// ID, so it counts for both and neither answers itself.
  static bool _isAuthor(
    DiscussionSegment segment,
    CharacterModel c,
    List<CharacterModel> catalog,
  ) {
    final id = _resolveSegmentAuthorId(segment, catalog);
    if (id != null) return id == c.id;
    final name = segment.authorName;
    return name != null &&
        foldPtAscii(name.trim()) == foldPtAscii(c.name.trim());
  }

  static CharacterModel? _findNextQuestioned({
    required List<DiscussionSegment> segments,
    required List<CharacterModel> catalog,
    required List<CharacterModel> eligible,
    required Set<String> attempted,
  }) {
    final byId = {for (final c in catalog) c.id: c};
    final eligibleIds = {for (final c in eligible) c.id};
    final segById = {for (final s in segments) s.id: s};

    for (var i = segments.length - 1; i >= 0; i--) {
      final seg = segments[i];
      if (!seg.text.contains('?')) continue;

      final speakerId = _resolveSegmentAuthorId(seg, catalog);
      final targets = <CharacterModel>[];
      final seenTargets = <String>{};

      // Case A: replyTo points to an earlier segment's author.
      if (seg.replyTo != null) {
        final targetSeg = segById[seg.replyTo];
        if (targetSeg != null) {
          final targetId = _resolveSegmentAuthorId(targetSeg, catalog);
          if (targetId != null &&
              targetId != speakerId &&
              seenTargets.add(targetId)) {
            final targetChar = byId[targetId];
            if (targetChar != null) targets.add(targetChar);
          }
        }
      }

      // Case B: questioned by @mention or written name inside the segment.
      final mentioned = extractAllCallOccurrences<CharacterModel>(
        seg.text,
        catalog,
        idOf: (c) => c.id,
        nameOf: (c) => c.name,
      );
      for (final occ in mentioned) {
        if (occ.candidate.id != speakerId &&
            seenTargets.add(occ.candidate.id)) {
          targets.add(occ.candidate);
        }
      }

      for (final target in targets) {
        if (!eligibleIds.contains(target.id)) continue;
        final answeredLater = segments.sublist(i + 1).any(
              (later) => _resolveSegmentAuthorId(later, catalog) == target.id,
            );
        if (answeredLater) continue;
        final key = '${target.id}|${InviteReason.questioned.name}';
        if (attempted.contains(key)) continue;
        return target;
      }
    }
    return null;
  }

  static CharacterModel? _findNextNewTopic({
    required String message,
    required List<DiscussionSegment> segments,
    required List<CharacterModel> catalog,
    required List<CharacterModel> eligible,
    required Set<String> attempted,
  }) {
    final spokenIds = {
      for (final c in catalog)
        if (segments.any((seg) => _isAuthor(seg, c, catalog))) c.id,
    };

    final segText = [for (final s in segments) s.text].join('\n');
    final alreadyCoveredBySpeakers = <String>{};
    for (final speaker in catalog) {
      if (!spokenIds.contains(speaker.id)) continue;
      alreadyCoveredBySpeakers.addAll(matchedAffinityUnits(speaker, message));
      alreadyCoveredBySpeakers.addAll(matchedAffinityUnits(speaker, segText));
    }

    final candidates = <({
      CharacterModel character,
      int newUnitCount,
      double segScore,
    })>[];

    for (final c in eligible) {
      if (spokenIds.contains(c.id)) continue;
      final key = '${c.id}|${InviteReason.newTopic.name}';
      if (attempted.contains(key)) continue;

      final msgUnits = matchedAffinityUnits(c, message);
      final segUnits = matchedAffinityUnits(c, segText);
      final uncoveredNewUnits = segUnits
          .where(
            (u) =>
                !msgUnits.contains(u) && !alreadyCoveredBySpeakers.contains(u),
          )
          .toSet();
      if (uncoveredNewUnits.isEmpty) continue;

      final segScore = _affinity(c, segText);
      candidates.add((
        character: c,
        newUnitCount: uncoveredNewUnits.length,
        segScore: segScore,
      ));
    }

    if (candidates.isEmpty) return null;

    candidates.sort((a, b) {
      final byUnits = b.newUnitCount.compareTo(a.newUnitCount);
      if (byUnits != 0) return byUnits;
      final byScore = b.segScore.compareTo(a.segScore);
      if (byScore != 0) return byScore;
      if (a.character.isPrimaryCompanion != b.character.isPrimaryCompanion) {
        return a.character.isPrimaryCompanion ? -1 : 1;
      }
      return a.character.id.compareTo(b.character.id);
    });
    return candidates.first.character;
  }

  // ---------------------------------------------------------------------------
  // Redundancy Helpers
  // ---------------------------------------------------------------------------

  static String _normalizeForRedundancy(String text) => foldPtAscii(text)
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static Set<String> _extractNumbers(String text) {
    final folded = _stripApostrophes(foldPtAscii(text));
    final nums = <String>{};
    for (final m in RegExp(r'\d+(?:[.,]\d+)?').allMatches(folded)) {
      nums.add(m.group(0)!.replaceAll(',', '.'));
    }
    for (final m
        in RegExp(r'(?<![\p{L}\p{N}_])[\p{L}]+(?![\p{L}\p{N}_])', unicode: true)
            .allMatches(folded)) {
      final mapped = _numberWords[m.group(0)!];
      if (mapped != null) nums.add(mapped);
    }
    return nums;
  }

  static Set<String> _extractCueSet(String text, Map<String, String> cues) {
    final folded = _stripApostrophes(foldPtAscii(text));
    final found = <String>{};
    for (final entry in cues.entries) {
      final pattern = RegExp(
        '(?<![\\p{L}\\p{N}_])${entry.key}(?![\\p{L}\\p{N}_])',
        unicode: true,
      );
      if (pattern.hasMatch(folded)) {
        found.add(entry.value);
      }
    }
    return found;
  }

  static Set<String> _extractContentTerms(String text) {
    final norm = _normalizeForRedundancy(text);
    if (norm.isEmpty) return const {};
    final terms = <String>{};
    for (final token in norm.split(' ')) {
      if (token.length <= 2) continue;
      if (_redundancyStopWords.contains(token)) continue;
      if (_numberWords.containsKey(token)) continue;
      if (RegExp(r'^\d+$').hasMatch(token)) continue;
      final canonical = (token.length > 4 && token.endsWith('s'))
          ? token.substring(0, token.length - 1)
          : token;
      terms.add(canonical);
    }
    return terms;
  }

  static bool _setEquals<T>(Set<T> a, Set<T> b) =>
      a.length == b.length && a.containsAll(b);

  static String _stripApostrophes(String input) =>
      input.replaceAll("'", '').replaceAll('’', '');

  static const _numberWords = {
    'zero': '0',
    'dois': '2',
    'duas': '2',
    'two': '2',
    'tres': '3',
    'three': '3',
    'quatro': '4',
    'four': '4',
    'cinco': '5',
    'five': '5',
    'seis': '6',
    'six': '6',
    'sete': '7',
    'seven': '7',
    'oito': '8',
    'eight': '8',
    'nove': '9',
    'nine': '9',
    'dez': '10',
    'ten': '10',
    'cem': '100',
    'hundred': '100',
    'mil': '1000',
    'thousand': '1000',
  };

  static const _negationMarkers = {
    'nao': 'neg',
    'nem': 'neg',
    'nunca': 'neg',
    'jamais': 'neg',
    'nenhum': 'neg',
    'nenhuma': 'neg',
    'nada': 'neg',
    'sem': 'neg',
    'impossivel': 'neg',
    'discordo': 'neg',
    'errado': 'neg',
    'falso': 'neg',
    'not': 'neg',
    'no': 'neg',
    'never': 'neg',
    'neither': 'neg',
    'nor': 'neg',
    'none': 'neg',
    'nothing': 'neg',
    'without': 'neg',
    'impossible': 'neg',
    'disagree': 'neg',
    'wrong': 'neg',
    'false': 'neg',
    'dont': 'neg',
    'doesnt': 'neg',
    'didnt': 'neg',
    'wont': 'neg',
    'cant': 'neg',
    'cannot': 'neg',
    'shouldnt': 'neg',
    'wouldnt': 'neg',
    'isnt': 'neg',
    'arent': 'neg',
  };

  static const _exceptionMarkers = {
    'exceto': 'exceto',
    'salvo': 'salvo',
    'menos': 'menos',
    'a menos que': 'a_menos_que',
    'a nao ser': 'a_nao_ser',
    'so se': 'so_se',
    'apenas se': 'apenas_se',
    'contanto': 'contanto',
    'desde que': 'desde_que',
    'porem': 'porem',
    'entretanto': 'entretanto',
    'todavia': 'todavia',
    'apesar': 'apesar',
    'embora': 'embora',
    'ressalva': 'ressalva',
    'condicao': 'condicao',
    'mas': 'mas',
    'except': 'except',
    'unless': 'unless',
    'only if': 'only_if',
    'provided that': 'provided_that',
    'as long as': 'as_long_as',
    'however': 'however',
    'although': 'although',
    'though': 'though',
    'despite': 'despite',
    'but': 'but',
    'caveat': 'caveat',
    'condition': 'condition',
  };

  static const _redundancyStopWords = {
    // PT
    'que', 'para', 'por', 'com', 'sem', 'uma', 'uns', 'umas', 'ele', 'ela',
    'eles', 'elas', 'isso', 'isto', 'aquilo', 'esse', 'essa', 'este', 'esta',
    'disso', 'nisso', 'desse', 'dessa', 'neste', 'nesta', 'como', 'quando',
    'onde', 'quem', 'qual', 'quais', 'mais', 'muito', 'muita', 'tambem',
    'ainda', 'agora', 'antes', 'depois', 'entao', 'assim', 'aqui', 'ali',
    'ter', 'tem', 'teve', 'tinha', 'ser', 'sao', 'foi', 'era', 'estar',
    'estao', 'vai', 'vao', 'pode', 'podem', 'fazer', 'faz', 'bem',
    'bom', 'boa', 'mesmo', 'mesma', 'sobre', 'entre', 'ate', 'cada', 'todo',
    'toda', 'todos', 'todas', 'dos', 'das', 'nos', 'nas', 'pelos', 'pelas',
    'bastante', 'melhor', 'concordo', 'acho', 'parece',
    // EN
    'the', 'and', 'for', 'that', 'this', 'with', 'from', 'about', 'into',
    'like', 'just', 'only', 'also', 'more', 'than', 'when', 'will', 'what',
    'which', 'their', 'them', 'they', 'have', 'has', 'had', 'been', 'are',
    'was', 'were', 'can', 'could', 'would', 'should', 'may', 'might', 'very',
    'still', 'now', 'before', 'after', 'then', 'here', 'there', 'too', 'same',
    'agree', 'think', 'seems', 'its', 'your', 'you', 'our',
  };
}
