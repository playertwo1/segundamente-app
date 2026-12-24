import 'dart:isolate';

import 'package:path/path.dart' as path;
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/data/services/file_system_service.dart';

final _logger = getLogger('GetCalendarDataEndpoint');

Future<List<CalendarDay>> _getCalendarDataInWorker(
  String dataRoot,
  String userId,
  int fromTimestamp,
  int toTimestamp,
  Duration? utcOffset,
) {
  final fileSystemService = FileSystemService.detached(dataRoot: dataRoot);
  return _loadCalendarData(
    fileSystemService,
    userId,
    fromTimestamp,
    toTimestamp,
    utcOffset: utcOffset,
  );
}

/// Get calendar data
/// Maps to backend GET /cards/calendar
Future<List<CalendarDay>> getCalendarData(
  int fromTimestamp,
  int toTimestamp, {
  Duration? utcOffset,
  FileSystemService? fileSystemService,
  bool useBackgroundIsolate = true,
}) async {
  _logger.info(
    'getCalendarData called: fromTimestamp=$fromTimestamp, toTimestamp=$toTimestamp',
  );

  try {
    final userId = await UserStorage.getUserId();
    if (userId == null) {
      _logger.warning('No user ID found, returning empty calendar data');
      return [];
    }

    final fs = fileSystemService ?? FileSystemService.instance;
    if (useBackgroundIsolate) {
      final dataRoot = fs.dataRoot;
      return await Isolate.run(
        () => _getCalendarDataInWorker(
          dataRoot,
          userId,
          fromTimestamp,
          toTimestamp,
          utcOffset,
        ),
      );
    }

    return await _loadCalendarData(
      fs,
      userId,
      fromTimestamp,
      toTimestamp,
      utcOffset: utcOffset,
    );
  } catch (e) {
    _logger.severe('Failed to get calendar data: $e');
    return [];
  }
}

Future<List<CalendarDay>> _loadCalendarData(
  FileSystemService fileSystemService,
  String userId,
  int fromTimestamp,
  int toTimestamp, {
  Duration? utcOffset,
}) async {
  // Convert timestamps to the device's local calendar days. Card files and
  // the calendar UI both use local dates; UTC year/month/day drops cards
  // that fall on the previous UTC day (for example 02:00 in UTC+4).
  final startWall = _calendarWallClock(fromTimestamp, utcOffset: utcOffset);
  final endWall = _calendarWallClock(toTimestamp, utcOffset: utcOffset);
  final startDate = DateTime(startWall.year, startWall.month, startWall.day);
  final endDate = DateTime(endWall.year, endWall.month, endWall.day);

  // Use FileSystemService to find files in range
  final cardFiles = await fileSystemService.getCardFilesInDateRange(
    userId,
    startDate,
    endDate,
  );

  // Group data by date
  final dailyData = <int, List<CalendarCard>>{};

  // Init container per day (ensure empty list even when no cards)
  var currentDate = startDate;
  while (
      currentDate.isBefore(endDate) || currentDate.isAtSameMomentAs(endDate)) {
    final ts = _calendarDayStartUnix(
      currentDate.year,
      currentDate.month,
      currentDate.day,
      utcOffset: utcOffset,
    );
    dailyData[ts] = [];
    currentDate = DateTime(
      currentDate.year,
      currentDate.month,
      // Calendar arithmetic: 24 hours is not a day when the clock changes.
      currentDate.day + 1,
    );
  }

  // Process card files
  for (final cardFile in cardFiles) {
    try {
      // Parse fact_id from path
      // Path format: Cards/YYYY/MM/DD_ts_X.yaml
      final parts = path.split(cardFile);
      if (parts.length < 3) {
        continue;
      }
      final year = parts[parts.length - 3];
      final month = parts[parts.length - 2];
      final dayTsFile = parts[parts.length - 1];
      final dayTs = dayTsFile.replaceAll('.yaml', '');
      final dayTsParts = dayTs.split('_');
      if (dayTsParts.length < 2) {
        continue;
      }
      final day = dayTsParts[0];
      final tsPart = dayTsParts.sublist(1).join('_');
      final factId = '$year/$month/$day.md#$tsPart';

      // Read card data directly without redundant exists() checks
      final cardData = await fileSystemService.readCardFileAtPath(cardFile);
      if (cardData == null) {
        continue;
      }

      if (cardData.deleted == true) {
        continue;
      }

      final ts = cardData.userFixedTimestamp ?? cardData.timestamp;

      // Assign to the local calendar day, matching CalendarViewModel.
      final cardWall = _calendarWallClock(ts, utcOffset: utcOffset);
      final dayStartTs = _calendarDayStartUnix(
        cardWall.year,
        cardWall.month,
        cardWall.day,
        utcOffset: utcOffset,
      );

      if (dailyData.containsKey(dayStartTs)) {
        final location = cardData.userFixedAddress ??
            cardData.userFixedLocation?.name ??
            cardData.address ??
            '';

        final calCard = CalendarCard(
          id: factId,
          timestamp: ts,
          title: _calendarTitle(cardData),
          tags: List<String>.from(cardData.tags),
          location: location,
        );
        dailyData[dayStartTs]!.add(calCard);
      }
    } catch (e) {
      _logger.warning('Error processing card file $cardFile: $e');
      continue;
    }
  }

  // Build result list
  final result = <CalendarDay>[];

  // Sort by time
  final sortedDays = dailyData.keys.toList()..sort();

  for (final dayTs in sortedDays) {
    final cards = dailyData[dayTs]!;
    // Sort day's cards deterministically by time, then id
    cards.sort((a, b) {
      final byTimestamp = a.timestamp.compareTo(b.timestamp);
      if (byTimestamp != 0) return byTimestamp;
      return a.id.compareTo(b.id);
    });

    result.add(
      CalendarDay(timestamp: dayTs, cards: cards, total: cards.length),
    );
  }

  return result;
}

/// Wall-clock time for a unix timestamp. [utcOffset] is for tests; production
/// uses the device zone, including the offset that applied at that instant.
DateTime _calendarWallClock(int unixSeconds, {Duration? utcOffset}) {
  final utc = DateTime.fromMillisecondsSinceEpoch(
    unixSeconds * 1000,
    isUtc: true,
  );
  if (utcOffset == null) return utc.toLocal();
  return utc.add(utcOffset);
}

/// Unix seconds for local midnight of a civil date.
int _calendarDayStartUnix(int year, int month, int day, {Duration? utcOffset}) {
  if (utcOffset == null) {
    return DateTime(year, month, day).millisecondsSinceEpoch ~/ 1000;
  }
  return DateTime.utc(
        year,
        month,
        day,
      ).subtract(utcOffset).millisecondsSinceEpoch ~/
      1000;
}

/// A link card saved without a title is shown by its address, as on the timeline.
String _calendarTitle(CardData card) {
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
