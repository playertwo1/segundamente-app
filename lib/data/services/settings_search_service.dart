import 'package:memex/data/services/settings_registry.dart';
import 'package:memex/domain/models/settings_item.dart';

/// Settings search service. Pure local keyword search.
class SettingsSearchService {
  SettingsSearchService._();
  static final SettingsSearchService instance = SettingsSearchService._();

  /// Static Latin diacritic map for dependency-free folding.
  static const Map<String, String> _diacriticMap = {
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

  /// Normalizes text for diacritic- and case-insensitive search matching.
  /// Handles both precomposed (NFC) Latin diacritics and combining marks (NFD).
  static String normalizeText(String input) {
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final codeUnit in lower.codeUnits) {
      // Strip Unicode combining diacritical marks (U+0300..U+036F).
      if (codeUnit >= 0x0300 && codeUnit <= 0x036F) {
        continue;
      }
      final char = String.fromCharCode(codeUnit);
      buffer.write(_diacriticMap[char] ?? char);
    }
    return buffer.toString();
  }

  /// Local keyword search. Matches against title, description, and keywords
  /// using case- and diacritic-insensitive matching across Portuguese and
  /// English content regardless of current locale.
  /// Empty query returns all items. Results sorted by relevanceScore descending.
  List<SettingsSearchResult> localSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return SettingsRegistry.allItems
          .map((item) => SettingsSearchResult(item: item))
          .toList();
    }

    final normalizedQuery = normalizeText(trimmed);
    final results = <SettingsSearchResult>[];

    for (final item in SettingsRegistry.allItems) {
      final score = _calculateRelevance(item, normalizedQuery);
      if (score > 0) {
        results.add(SettingsSearchResult(
          item: item,
          relevanceScore: score,
        ));
      }
    }

    results.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));
    return results;
  }

  /// Calculate relevance score for a settings item against the normalized query.
  /// Title match = 1.0, keyword match = 0.8, description match = 0.5.
  double _calculateRelevance(SettingsItem item, String normalizedQuery) {
    // Title match has highest weight
    if (normalizeText(item.title).contains(normalizedQuery)) {
      return 1.0;
    }
    // Keyword match is next
    for (final keyword in item.keywords) {
      final normalizedKeyword = normalizeText(keyword);
      if (normalizedKeyword.isEmpty) continue;
      if (normalizedKeyword.contains(normalizedQuery) ||
          normalizedQuery.contains(normalizedKeyword)) {
        return 0.8;
      }
    }
    // Description match has lowest weight
    if (normalizeText(item.description).contains(normalizedQuery)) {
      return 0.5;
    }
    return 0.0;
  }
}
