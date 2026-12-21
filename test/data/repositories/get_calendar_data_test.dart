import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/get_calendar_data.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'calendar-local-day-user';
  const utcPlus4 = Duration(hours: 4);

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.saveUser(userId);
    tempDir = await Directory.systemTemp.createTemp('memex_calendar_day_');
    await FileSystemService.init(tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('a card just after local midnight stays on that local day', () async {
    // 2026-10-01 02:00 at UTC+4 is 2026-09-30 22:00 UTC. Bucketing by the UTC
    // date files this card under 30 Sep, which the October grid never shows.
    final cardInstant = DateTime.utc(2026, 9, 30, 22);
    final timestamp = cardInstant.millisecondsSinceEpoch ~/ 1000;
    const factId = '2026/10/01.md#ts_1';
    final cardPath = FileSystemService.instance.getCardPath(userId, factId);
    await File(cardPath).create(recursive: true);
    await File(cardPath).writeAsString('''
timestamp: $timestamp
status: completed
title: Night note
tags: []
''');

    final from = DateTime.utc(2026, 9, 30, 20).millisecondsSinceEpoch ~/ 1000;
    final to =
        DateTime.utc(2026, 10, 31, 19, 59, 59).millisecondsSinceEpoch ~/ 1000;

    final days = await getCalendarData(from, to, utcOffset: utcPlus4);
    final occupied = days.where((day) => day.cards.isNotEmpty).toList();

    final expectedDay =
        DateTime.utc(2026, 10, 1).subtract(utcPlus4).millisecondsSinceEpoch ~/
            1000;

    expect(occupied, hasLength(1));
    expect(occupied.single.timestamp, expectedDay);
    expect(occupied.single.cards.single.title, 'Night note');
    expect(occupied.single.cards.single.id, factId);
  });

  test('a link card without a title shows its address', () async {
    final instant = DateTime.utc(2026, 10, 1, 12);
    final timestamp = instant.millisecondsSinceEpoch ~/ 1000;
    const factId = '2026/10/01.md#ts_2';
    final cardPath = FileSystemService.instance.getCardPath(userId, factId);
    await File(cardPath).create(recursive: true);
    await File(cardPath).writeAsString('''
timestamp: $timestamp
status: completed
title: ""
tags: []
ui_configs:
  - template_id: link
    data:
      url: https://example.com/a/b
''');

    final days = await getCalendarData(
      DateTime.utc(2026, 10, 1).millisecondsSinceEpoch ~/ 1000,
      DateTime.utc(2026, 10, 1, 23, 59, 59).millisecondsSinceEpoch ~/ 1000,
      utcOffset: Duration.zero,
    );
    final cards = days.expand((d) => d.cards).toList();

    expect(cards.single.title, 'example.com/a/b');
  });

  test(
    'background isolate matches in-isolate grouping, excludes deleted and malformed cards, and orders deterministically',
    () async {
      Future<void> writeRaw(String factId, String content) async {
        final cardPath = FileSystemService.instance.getCardPath(userId, factId);
        await File(cardPath).create(recursive: true);
        await File(cardPath).writeAsString(content);
      }

      final ts1 = DateTime.utc(2026, 10, 1, 10).millisecondsSinceEpoch ~/ 1000;
      final ts2 = DateTime.utc(2026, 10, 1, 14).millisecondsSinceEpoch ~/ 1000;
      final ts3 = DateTime.utc(2026, 10, 2, 9).millisecondsSinceEpoch ~/ 1000;

      // Two cards with identical timestamps to verify deterministic id tie-break.
      await writeRaw('2026/10/01.md#ts_2', '''
timestamp: $ts1
status: completed
title: Same-time B
tags:
  - work
address: Office
''');
      await writeRaw('2026/10/01.md#ts_1', '''
timestamp: $ts1
status: completed
title: Same-time A
tags:
  - personal
''');
      // Later card on Oct 1.
      await writeRaw('2026/10/01.md#ts_3', '''
timestamp: $ts2
status: completed
title: Afternoon note
tags: []
''');
      // Deleted card on Oct 1 - must be excluded.
      await writeRaw('2026/10/01.md#ts_4', '''
timestamp: $ts2
status: completed
title: Deleted card
deleted: true
tags: []
''');
      // Malformed YAML on Oct 1 - must be skipped without failing the batch.
      await writeRaw('2026/10/01.md#ts_5', ':\n  - [unclosed yaml');
      // Valid card on Oct 2.
      await writeRaw('2026/10/02.md#ts_1', '''
timestamp: $ts3
status: completed
title: Next day note
tags:
  - journal
''');

      final from = DateTime.utc(2026, 10, 1).millisecondsSinceEpoch ~/ 1000;
      final to =
          DateTime.utc(2026, 10, 3, 23, 59, 59).millisecondsSinceEpoch ~/ 1000;

      final bgDays = await getCalendarData(
        from,
        to,
        utcOffset: Duration.zero,
        useBackgroundIsolate: true,
      );
      final inlineDays = await getCalendarData(
        from,
        to,
        utcOffset: Duration.zero,
        useBackgroundIsolate: false,
      );

      expect(bgDays, hasLength(3));
      expect(bgDays.map((d) => d.timestamp).toList(),
          inlineDays.map((d) => d.timestamp).toList());
      expect(bgDays.map((d) => d.total).toList(), [3, 1, 0]);
      expect(bgDays.map((d) => d.total).toList(),
          inlineDays.map((d) => d.total).toList());

      // Oct 1 cards: deterministic order (ts_1 before ts_2 at same timestamp, then ts_3).
      expect(
        bgDays[0].cards.map((c) => c.id).toList(),
        ['2026/10/01.md#ts_1', '2026/10/01.md#ts_2', '2026/10/01.md#ts_3'],
      );
      expect(
        bgDays[0].cards.map((c) => c.id).toList(),
        inlineDays[0].cards.map((c) => c.id).toList(),
      );
      expect(bgDays[0].cards[1].location, 'Office');
      expect(bgDays[0].cards[1].tags, ['work']);
      expect(bgDays[1].cards.single.title, 'Next day note');
      expect(bgDays[2].cards, isEmpty);
    },
  );
}
