import 'dart:isolate';

import 'package:path/path.dart' as path;
import 'package:memex/data/services/asset_reference_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

final _logger = getLogger('GetOnThisDayCardsEndpoint');

Future<List<OnThisDayCard>> _getOnThisDayCardsInWorker(
  String dataRoot,
  String userId,
  int month,
  int day,
  int currentYear,
  Duration? utcOffset,
) {
  final fileSystemService = FileSystemService.detached(dataRoot: dataRoot);
  return _loadOnThisDayCards(
    fileSystemService,
    userId,
    month,
    day,
    currentYear,
    utcOffset: utcOffset,
  );
}

/// Returns prior-year entries matching [month] and [day] across years strictly
/// earlier than [currentYear], using local timezone boundaries, sorted
/// newest-year first.
///
/// Leap-day (February 29) is handled gracefully: prior leap years match
/// February 29, while prior non-leap years match February 28 instead of rolling
/// over into March.
Future<List<OnThisDayCard>> getOnThisDayCards(
  int month,
  int day,
  int currentYear, {
  Duration? utcOffset,
  FileSystemService? fileSystemService,
  bool useBackgroundIsolate = true,
}) async {
  _logger.info(
    'getOnThisDayCards called: month=$month, day=$day, currentYear=$currentYear',
  );

  if (month < 1 || month > 12 || day < 1 || day > 31) {
    return [];
  }

  try {
    final userId = await UserStorage.getUserId();
    if (userId == null) {
      _logger.warning('No user ID found, returning empty on-this-day cards');
      return [];
    }

    final fs = fileSystemService ?? FileSystemService.instance;
    if (useBackgroundIsolate) {
      final dataRoot = fs.dataRoot;
      return await Isolate.run(
        () => _getOnThisDayCardsInWorker(
          dataRoot,
          userId,
          month,
          day,
          currentYear,
          utcOffset,
        ),
      );
    }

    return await _loadOnThisDayCards(
      fs,
      userId,
      month,
      day,
      currentYear,
      utcOffset: utcOffset,
    );
  } catch (e) {
    _logger.severe('Failed to get on-this-day cards: $e');
    return [];
  }
}

Future<List<OnThisDayCard>> _loadOnThisDayCards(
  FileSystemService fileSystemService,
  String userId,
  int month,
  int day,
  int currentYear, {
  Duration? utcOffset,
}) async {
  final discoveredYears = await fileSystemService.getCardYears(userId);
  if (discoveredYears.isEmpty) {
    return [];
  }

  // Build candidate prior years (< currentYear). Also account for
  // year-boundary timezone shifts (e.g., Dec 31 local filed under Jan 1 UTC
  // of currentYear, or Jan 1 local filed under Dec 31 UTC of year - 1).
  final candidateYears = <int>{};
  for (final y in discoveredYears) {
    if (y < currentYear) {
      candidateYears.add(y);
    }
    if (month == 12 && day == 31 && y == currentYear) {
      candidateYears.add(currentYear - 1);
    }
    if (month == 1 && day == 1 && y + 1 < currentYear) {
      candidateYears.add(y + 1);
    }
  }

  if (candidateYears.isEmpty) {
    return [];
  }

  final sortedCandidateYears = candidateYears.toList()
    ..sort((a, b) => b.compareTo(a));

  // Scan a +/-1 day file window around each target local date so entries near
  // midnight in non-UTC timezones are not missed. Deduplicate normalized paths
  // before reading YAML files.
  final candidateFiles = <String>{};
  for (final year in sortedCandidateYears) {
    final targetDay = _targetDayForYear(year, month, day);
    if (targetDay == null) continue;
    final targetDate = DateTime(year, month, targetDay);
    final files = await fileSystemService.getCardFilesInDateRange(
      userId,
      targetDate.subtract(const Duration(days: 1)),
      targetDate.add(const Duration(days: 1)),
    );
    for (final file in files) {
      candidateFiles.add(path.normalize(file));
    }
  }

  final matches = <OnThisDayCard>[];
  for (final cardFile in candidateFiles) {
    try {
      final factId = _parseFactId(cardFile);
      if (factId == null) continue;

      final cardData = await fileSystemService.readCardFileAtPath(cardFile);
      if (cardData == null || cardData.deleted == true) {
        continue;
      }

      final ts = cardData.userFixedTimestamp ?? cardData.timestamp;
      final cardWall = _wallClock(ts, utcOffset: utcOffset);

      if (cardWall.year >= currentYear) {
        continue;
      }

      final expectedDay = _targetDayForYear(cardWall.year, month, day);
      if (expectedDay == null ||
          cardWall.month != month ||
          cardWall.day != expectedDay) {
        continue;
      }

      final location = cardData.userFixedAddress ??
          cardData.userFixedLocation?.name ??
          cardData.address ??
          '';

      final thumbnailPath = await _extractThumbnailPath(
        fileSystemService,
        userId,
        cardData,
      );

      matches.add(
        OnThisDayCard(
          id: factId,
          timestamp: ts,
          year: cardWall.year,
          yearsAgo: currentYear - cardWall.year,
          title: _cardTitle(cardData),
          snippet: _cardSnippet(cardData),
          thumbnailPath: thumbnailPath,
          tags: List<String>.from(cardData.tags),
          location: location,
        ),
      );
    } catch (e) {
      _logger.warning('Error processing on-this-day card $cardFile: $e');
      continue;
    }
  }

  matches.sort((a, b) {
    final byYear = b.year.compareTo(a.year);
    if (byYear != 0) return byYear;
    final byTimestamp = b.timestamp.compareTo(a.timestamp);
    if (byTimestamp != 0) return byTimestamp;
    return a.id.compareTo(b.id);
  });

  return matches;
}

bool _isLeapYear(int year) {
  return (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
}

int? _targetDayForYear(int year, int month, int day) {
  if (month == 2 && day == 29) {
    return _isLeapYear(year) ? 29 : 28;
  }
  final maxDay = DateTime(year, month + 1, 0).day;
  if (day > maxDay) return null;
  return day;
}

String? _parseFactId(String cardFile) {
  final parts = path.split(cardFile);
  if (parts.length < 3) return null;
  final year = parts[parts.length - 3];
  final month = parts[parts.length - 2];
  final dayTsFile = parts[parts.length - 1];
  final dayTs = dayTsFile.replaceAll('.yaml', '');
  final dayTsParts = dayTs.split('_');
  if (dayTsParts.length < 2) return null;
  final day = dayTsParts[0];
  final tsPart = dayTsParts.sublist(1).join('_');
  return '$year/$month/$day.md#$tsPart';
}

DateTime _wallClock(int unixSeconds, {Duration? utcOffset}) {
  final utc = DateTime.fromMillisecondsSinceEpoch(
    unixSeconds * 1000,
    isUtc: true,
  );
  if (utcOffset == null) return utc.toLocal();
  return utc.add(utcOffset);
}

String _cardTitle(CardData card) {
  final title = card.title?.trim() ?? '';
  if (title.isNotEmpty) return title;
  for (final ui in card.uiConfigs) {
    final url = ui.templateId == 'link' ? ui.data['url'] : null;
    if (url is String && url.isNotEmpty) {
      return url.replaceFirst(RegExp(r'^https?://'), '');
    }
  }
  return 'Untitled';
}

String _cardSnippet(CardData card) {
  final fact = _cleanText(card.fact);
  if (fact.isNotEmpty) return fact;
  for (final ui in card.uiConfigs) {
    for (final key in const ['content', 'summary', 'description', 'text']) {
      final value = ui.data[key];
      if (value is String) {
        final cleaned = _cleanText(value);
        if (cleaned.isNotEmpty) return cleaned;
      }
    }
  }
  return '';
}

String _cleanText(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  return raw
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
      .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

Future<String?> _extractThumbnailPath(
  FileSystemService fileSystemService,
  String userId,
  CardData card,
) async {
  for (final ref in card.assets) {
    final asset = await AssetReferenceService.resolveExisting(
      userId: userId,
      reference: ref,
      fileSystemService: fileSystemService,
    );
    if (asset != null && asset.type == AssetReferenceType.image) {
      return asset.absolutePath;
    }
  }
  return null;
}
