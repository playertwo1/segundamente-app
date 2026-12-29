import 'package:memex/domain/models/character_model.dart';

/// Scores how well [char] matches [content] using tags, positive interest
/// keywords, and emotional tone signals. Higher is better.
double scoreCharacterAffinity(CharacterModel char, String content) {
  final lower = normalizeAffinityText(content);
  var score = 0.0;

  for (final tag in char.tags) {
    if (containsAffinityPhrase(lower, tag)) {
      score += 3.0;
    }
  }

  final interestKeywords = extractInterestKeywords(
    char.interestFilter?.trim().isNotEmpty == true
        ? char.interestFilter!
        : char.persona,
  );
  for (final keyword in interestKeywords) {
    if (containsAffinityPhrase(lower, keyword)) {
      score += 2.0;
    }
  }

  score += _emotionalAffinity(char, lower);

  return score;
}

/// Returns the distinct message terms and emotional signal buckets covered by
/// [char] in [content]. Used for marginal coverage checks so two personas do
/// not enter only to cover the exact same topic signal.
Set<String> matchedAffinityUnits(CharacterModel char, String content) {
  final lower = dropWordsWithoutSubject(content);
  if (lower.isEmpty) return const {};

  final units = <String>{};

  for (final tag in char.tags) {
    if (containsAffinityPhrase(lower, tag)) {
      final normTag = normalizeAffinityText(tag);
      final tokens = normTag
          .split(' ')
          .where((w) => w.length > 1 && !_stopWords.contains(w))
          .toList();
      if (tokens.isNotEmpty) {
        units.addAll(tokens);
      } else if (normTag.isNotEmpty) {
        units.add(normTag);
      }
    }
  }

  final interestKeywords = extractInterestKeywords(
    char.interestFilter?.trim().isNotEmpty == true
        ? char.interestFilter!
        : char.persona,
  );
  for (final keyword in interestKeywords) {
    if (containsAffinityPhrase(lower, keyword)) {
      units.add(keyword);
    }
  }

  for (final bucket in _matchedEmotionalBuckets(char, lower)) {
    units.add('signal:$bucket');
  }

  return units;
}

/// Normalized [content] without the everyday uses of words that are also tags
/// and say nothing about the subject: the verb "conta" ("me conta o prazo") and
/// "dia"/"day" as a date ("é no dia 12"). "Meu dia", "dia longo" and "a conta
/// de luz" stay.
String dropWordsWithoutSubject(String content) =>
    normalizeAffinityText(content).replaceAll(_wordsWithoutSubject, ' ');

final RegExp _wordsWithoutSubject = RegExp(
  r'(?<![\p{L}\p{N}])(?:'
  r'me conta|'
  r'(?<!(?<![\p{L}\p{N}])(?:a|uma|minha|essa|esta|outra|cada) )conta (?:aí|ai|mais|pra|para|como|que|sobre|isso|tudo|o|os|as|a(?! (?:pagar|receber)))|'
  r'(?<!(?:meu|nosso|seu|teu|dia a|longo|péssimo|pessimo|ótimo|otimo|um bom|mau) )dia'
  r'(?! (?:a dia|longo|cheio|corrido|cansativo|pesado|puxado|difícil|dificil|'
  r'ruim|péssimo|pessimo|horrível|horrivel|ótimo|otimo|bom|foi|hoje))|'
  r'(?<!(?:my|our|your|long|hard|rough|bad|awful|great|busy) )day'
  r'(?! (?:to day|was|today|long|busy|hard|rough|bad|awful|great))'
  r')(?![\p{L}\p{N}])',
  unicode: true,
);

/// Normalizes [text] for word-boundary affinity matching while preserving
/// Portuguese diacritics (to keep affinity scoring behavior exact).
String normalizeAffinityText(String text) => text
    .toLowerCase()
    .replaceAll('和', ' ')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

/// Whether [normalizedText] contains [phrase] on word boundaries.
bool containsAffinityPhrase(String normalizedText, String phrase) {
  final normalizedPhrase = normalizeAffinityText(phrase);
  return normalizedPhrase.isNotEmpty &&
      (' $normalizedText ').contains(' $normalizedPhrase ');
}

/// Extracts positive interest keywords from a character's interest filter or
/// legacy persona text, ignoring topics listed after "Ignore".
List<String> extractInterestKeywords(String text) {
  final keywords = <String>[];

  if (!text.contains('\n') && !text.contains('#')) {
    return _tokenizeInterestKeywords(text);
  }

  final filterMatch = RegExp(
    r'(?:PKM Interest Filter|Focus on)[:\s]*(.*?)(?:\n#|\n\n|$)',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(text);

  if (filterMatch != null) {
    final filterText = filterMatch.group(1) ?? '';
    keywords.addAll(_tokenizeInterestKeywords(filterText));
  } else {
    keywords.addAll(_tokenizeInterestKeywords(text));
  }

  return keywords;
}

List<String> _tokenizeInterestKeywords(String text) {
  final focusText = text
      .split(
        RegExp(
          r'\b(?:ignore|do not focus on|não foque em|nao foque em)\b',
          caseSensitive: false,
        ),
      )
      .first;
  return normalizeAffinityText(focusText)
      .split(' ')
      .where((w) => w.length > 1)
      .where((w) => !_stopWords.contains(w.toLowerCase()))
      .toList();
}

double _emotionalAffinity(CharacterModel char, String lowerContent) =>
    _matchedEmotionalBuckets(char, lowerContent).length * 4.0;

List<String> _matchedEmotionalBuckets(
  CharacterModel char,
  String lowerContent,
) {
  final positiveInterests = extractInterestKeywords(
    char.interestFilter ?? '',
  ).join(' ');
  final charLower =
      '${char.id} ${char.name} ${char.tags.join(' ')} $positiveInterests'
          .toLowerCase();
  final matched = <String>[];

  if (_matchesAny(lowerContent, _healthSignals) &&
      _matchesAny(charLower, _healthProfileSignals)) {
    matched.add('health');
  }
  if (_matchesAny(lowerContent, _ventingSignals) &&
      _matchesAny(charLower, _ventingProfileSignals)) {
    matched.add('venting');
  }
  if (_matchesAny(lowerContent, _reflectiveSignals) &&
      _matchesAny(charLower, _reflectiveProfileSignals)) {
    matched.add('reflective');
  }
  if (_matchesAny(lowerContent, _emotionalSignals) &&
      _matchesAny(charLower, _emotionalProfileSignals)) {
    matched.add('emotional');
  }
  return matched;
}

bool _matchesAny(String text, List<String> patterns) {
  final normalizedText = normalizeAffinityText(text);
  return patterns.any(
    (pattern) => pattern.endsWith('*')
        ? ' $normalizedText'
            .contains(' ${pattern.substring(0, pattern.length - 1)}')
        : containsAffinityPhrase(normalizedText, pattern),
  );
}

const _healthProfileSignals = [
  'care',
  'health',
  'warmth',
  'energy',
  'guardiao_energia',
  'sono',
  'cansaço',
  'ritmo',
  'saúde',
  '关心',
  '健康',
];

const _ventingProfileSignals = [
  'bestie',
  'venting',
  'company',
  'amigo_bar',
  'informal',
  'humor',
  'desabafo',
  'companhia',
  '闺蜜',
  '吐槽',
];

const _reflectiveProfileSignals = [
  'wisdom',
  'mentor',
  'validation',
  '导师',
  '智慧',
];

const _emotionalProfileSignals = [
  'escuta_atenta',
  'attentive listener',
  'apoio',
  'support',
  'beauty',
  'nostalgia',
  'distant',
  'poetic',
  '诗意',
  '月光',
];

const _healthSignals = [
  'tired',
  'exhausted',
  'sick',
  'headache',
  'sleep',
  'insomnia',
  'hospital',
  'doctor',
  'medicine',
  'pain',
  'fever',
  'cold',
  'cansa*',
  'exaust*',
  'dorm*',
  'sono',
  'insônia',
  'febre',
  'doente',
  'madrugada',
  '累',
  '困',
  '生病',
  '头疼',
  '失眠',
  '医院',
  '吃药',
  '发烧',
  '感冒',
  '加班',
  '熬夜',
  '疲惫',
  '身体',
];

const _ventingSignals = [
  'angry',
  'annoyed',
  'frustrated',
  'hate',
  'ugh',
  'wtf',
  'unfair',
  'stupid',
  'ridiculous',
  'done with',
  'fed up',
  'pissed',
  'irritado',
  'irritada',
  'frustrado',
  'frustrada',
  'raiva',
  'odeio',
  'injusto',
  'injusta',
  'absurdo',
  'absurda',
  'de saco cheio',
  'que saco',
  'que droga',
  '烦',
  '气死',
  '无语',
  '崩溃',
  '受不了',
  '讨厌',
  '垃圾',
  '傻逼',
  '操',
  '吐了',
  '服了',
  '离谱',
];

const _reflectiveSignals = [
  'thinking about',
  'wondering',
  'realize',
  'perspective',
  'growth',
  'decision',
  'career',
  'future',
  'meaning',
  'purpose',
  'goal',
  'pensando sobre',
  'refletindo',
  'percebi',
  'decisão',
  'decidir',
  'carreira',
  'futuro',
  'sentido',
  'propósito',
  'objetivo',
  'escolha',
  'rumo',
  '思考',
  '反思',
  '成长',
  '方向',
  '意义',
  '目标',
  '选择',
  '人生',
  '职业',
  '未来',
];

const _emotionalSignals = [
  'miss',
  'remember',
  'nostalgia',
  'rain',
  'sunset',
  'music',
  'lonely',
  'quiet',
  'dream',
  'memory',
  'beautiful',
  'melancholy',
  'saudade',
  'lembrei',
  'chuva',
  'pôr do sol',
  'música',
  'sozinho',
  'sozinha',
  'silêncio',
  'sonho',
  'memória',
  'tristeza',
  'melancolia',
  '想念',
  '回忆',
  '孤独',
  '安静',
  '梦',
  '月亮',
  '雨',
  '夕阳',
  '音乐',
  '美',
  '忧伤',
  '感慨',
];

const _stopWords = {
  'the',
  'and',
  'for',
  'that',
  'this',
  'with',
  'from',
  'about',
  'into',
  'like',
  'just',
  'only',
  'also',
  'more',
  'than',
  'when',
  'will',
  'what',
  'which',
  'their',
  'them',
  'they',
  'have',
  'been',
  'focus',
  'ignore',
  'on',
  'to',
  'as',
  'at',
  'of',
  'in',
  'or',
  'by',
  'be',
  'is',
  'unless',
  'based',
  'user',
  'de',
  'do',
  'da',
  'dos',
  'das',
  'em',
  'no',
  'na',
  'nos',
  'nas',
  'para',
  'por',
  'com',
  'que',
  'quando',
  'uma',
  'uns',
  'umas',
  'foco',
  'foque',
  'registros',
  'assuntos',
};
