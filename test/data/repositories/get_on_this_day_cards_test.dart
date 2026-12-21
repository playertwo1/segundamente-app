import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/get_on_this_day_cards.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'on-this-day-test-user';

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.saveUser(userId);
    tempDir = await Directory.systemTemp.createTemp('memex_on_this_day_');
    await FileSystemService.init(tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> writeCard({
    required String factId,
    required int timestamp,
    required String title,
    String? fact,
    int? userFixedTimestamp,
    List<String> assets = const [],
    bool deleted = false,
  }) async {
    final cardPath = FileSystemService.instance.getCardPath(userId, factId);
    await File(cardPath).create(recursive: true);
    final buffer = StringBuffer()
      ..writeln('timestamp: $timestamp')
      ..writeln('status: completed')
      ..writeln('title: "$title"')
      ..writeln('tags: []');
    if (fact != null) {
      buffer.writeln('fact: "$fact"');
    }
    if (userFixedTimestamp != null) {
      buffer.writeln('user_fixed_timestamp: $userFixedTimestamp');
    }
    if (deleted) {
      buffer.writeln('deleted: true');
    }
    if (assets.isNotEmpty) {
      buffer.writeln('assets:');
      for (final asset in assets) {
        buffer.writeln('  - "$asset"');
      }
    }
    await File(cardPath).writeAsString(buffer.toString());
  }

  test(
      'matches multi-year entries, excludes current year, and sorts newest-year first',
      () async {
    // Current year (2026) - must be excluded.
    await writeCard(
      factId: '2026/08/15.md#ts_1',
      timestamp: DateTime.utc(2026, 8, 15, 10).millisecondsSinceEpoch ~/ 1000,
      title: 'Today in 2026',
    );
    // 2023 entry (3 years ago).
    await writeCard(
      factId: '2023/08/15.md#ts_1',
      timestamp: DateTime.utc(2023, 8, 15, 9).millisecondsSinceEpoch ~/ 1000,
      title: 'Summer 2023',
      fact: 'Walked by the beach at sunrise.',
    );
    // 2025 entries (1 year ago) - two entries on same day.
    await writeCard(
      factId: '2025/08/15.md#ts_1',
      timestamp: DateTime.utc(2025, 8, 15, 8).millisecondsSinceEpoch ~/ 1000,
      title: 'Morning coffee 2025',
    );
    await writeCard(
      factId: '2025/08/15.md#ts_2',
      timestamp: DateTime.utc(2025, 8, 15, 19).millisecondsSinceEpoch ~/ 1000,
      title: 'Dinner with friends 2025',
    );
    // 2024 entry (2 years ago).
    await writeCard(
      factId: '2024/08/15.md#ts_1',
      timestamp: DateTime.utc(2024, 8, 15, 14).millisecondsSinceEpoch ~/ 1000,
      title: 'Museum visit 2024',
    );
    // Different day in prior year - must be excluded.
    await writeCard(
      factId: '2025/08/16.md#ts_1',
      timestamp: DateTime.utc(2025, 8, 16, 12).millisecondsSinceEpoch ~/ 1000,
      title: 'Wrong day',
    );
    // Deleted entry on matching day - must be excluded.
    await writeCard(
      factId: '2024/08/15.md#ts_2',
      timestamp: DateTime.utc(2024, 8, 15, 16).millisecondsSinceEpoch ~/ 1000,
      title: 'Deleted memory',
      deleted: true,
    );

    final results = await getOnThisDayCards(
      8,
      15,
      2026,
      utcOffset: Duration.zero,
    );

    expect(
      results.map((c) => c.title).toList(),
      [
        'Dinner with friends 2025',
        'Morning coffee 2025',
        'Museum visit 2024',
        'Summer 2023',
      ],
    );
    expect(results.map((c) => c.year).toList(), [2025, 2025, 2024, 2023]);
    expect(results.map((c) => c.yearsAgo).toList(), [1, 1, 2, 3]);
    expect(results.last.snippet, 'Walked by the beach at sunrise.');
  });

  test('returns empty list when no prior-year entries match', () async {
    await writeCard(
      factId: '2026/08/15.md#ts_1',
      timestamp: DateTime.utc(2026, 8, 15, 12).millisecondsSinceEpoch ~/ 1000,
      title: 'Only this year',
    );

    final results = await getOnThisDayCards(
      8,
      15,
      2026,
      utcOffset: Duration.zero,
    );

    expect(results, isEmpty);
  });

  test('respects local timezone boundaries near midnight and year boundary',
      () async {
    const utcPlus4 = Duration(hours: 4);
    // 2025-10-01 01:30 at UTC+4 is 2025-09-30 21:30 UTC (filed under Sep 30).
    await writeCard(
      factId: '2025/09/30.md#ts_1',
      timestamp:
          DateTime.utc(2025, 9, 30, 21, 30).millisecondsSinceEpoch ~/ 1000,
      title: 'Late night Oct 1 in UTC+4',
    );

    final oct1 = await getOnThisDayCards(
      10,
      1,
      2026,
      utcOffset: utcPlus4,
    );
    expect(oct1, hasLength(1));
    expect(oct1.single.title, 'Late night Oct 1 in UTC+4');
    expect(oct1.single.year, 2025);

    const utcMinus4 = Duration(hours: -4);
    // 2025-12-31 22:00 at UTC-4 is 2026-01-01 02:00 UTC (filed under 2026/01/01).
    await writeCard(
      factId: '2026/01/01.md#ts_1',
      timestamp: DateTime.utc(2026, 1, 1, 2, 0).millisecondsSinceEpoch ~/ 1000,
      title: 'New Year Eve in UTC-4',
    );

    final dec31 = await getOnThisDayCards(
      12,
      31,
      2026,
      utcOffset: utcMinus4,
    );
    expect(dec31, hasLength(1));
    expect(dec31.single.title, 'New Year Eve in UTC-4');
    expect(dec31.single.year, 2025);
    expect(dec31.single.yearsAgo, 1);
  });

  test('handles leap day (February 29) across leap and non-leap prior years',
      () async {
    // Prior leap year (2024): Feb 29 entry should match.
    await writeCard(
      factId: '2024/02/29.md#ts_1',
      timestamp: DateTime.utc(2024, 2, 29, 12).millisecondsSinceEpoch ~/ 1000,
      title: 'Leap day 2024',
    );
    // Prior non-leap year (2025): Feb 28 entry should match, March 1 must not.
    await writeCard(
      factId: '2025/02/28.md#ts_1',
      timestamp: DateTime.utc(2025, 2, 28, 12).millisecondsSinceEpoch ~/ 1000,
      title: 'End of Feb 2025',
    );
    await writeCard(
      factId: '2025/03/01.md#ts_1',
      timestamp: DateTime.utc(2025, 3, 1, 12).millisecondsSinceEpoch ~/ 1000,
      title: 'March 1 should not match',
    );

    final results = await getOnThisDayCards(
      2,
      29,
      2028,
      utcOffset: Duration.zero,
    );

    expect(
      results.map((c) => c.title).toList(),
      ['End of Feb 2025', 'Leap day 2024'],
    );
    expect(results.map((c) => c.yearsAgo).toList(), [3, 4]);
  });

  test('resolves photo thumbnail from image assets', () async {
    final assetsDir = FileSystemService.instance.getAssetsPath(userId);
    final photoFile = File(p.join(assetsDir, 'sunset.jpg'));
    await photoFile.create(recursive: true);
    await photoFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);

    await writeCard(
      factId: '2025/05/10.md#ts_1',
      timestamp: DateTime.utc(2025, 5, 10, 18).millisecondsSinceEpoch ~/ 1000,
      title: 'Sunset photo',
      assets: ['![image](fs://sunset.jpg)'],
    );

    final results = await getOnThisDayCards(
      5,
      10,
      2026,
      utcOffset: Duration.zero,
    );

    expect(results, hasLength(1));
    expect(results.single.thumbnailPath, photoFile.path);
  });

  test(
    'background isolate matches in-isolate output, skips malformed YAML, and orders equal timestamps deterministically',
    () async {
      final assetsDir = FileSystemService.instance.getAssetsPath(userId);
      final photoFile = File(p.join(assetsDir, 'memory.jpg'));
      await photoFile.create(recursive: true);
      await photoFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);

      final sharedTs =
          DateTime.utc(2024, 2, 29, 12).millisecondsSinceEpoch ~/ 1000;
      // Two leap-day entries with identical timestamps to verify deterministic id tie-break.
      await writeCard(
        factId: '2024/02/29.md#ts_2',
        timestamp: sharedTs,
        title: 'Leap B',
      );
      await writeCard(
        factId: '2024/02/29.md#ts_1',
        timestamp: sharedTs,
        title: 'Leap A',
        assets: ['![image](fs://memory.jpg)'],
      );
      // Prior non-leap year Feb 28 fallback entry.
      await writeCard(
        factId: '2025/02/28.md#ts_1',
        timestamp: DateTime.utc(2025, 2, 28, 15).millisecondsSinceEpoch ~/ 1000,
        title: 'Non-leap fallback',
      );
      // Deleted card on matching day - must be excluded.
      await writeCard(
        factId: '2025/02/28.md#ts_2',
        timestamp: DateTime.utc(2025, 2, 28, 16).millisecondsSinceEpoch ~/ 1000,
        title: 'Deleted fallback',
        deleted: true,
      );
      // Malformed YAML file on matching day - must be skipped without failing.
      final badPath =
          FileSystemService.instance.getCardPath(userId, '2025/02/28.md#ts_3');
      await File(badPath).create(recursive: true);
      await File(badPath).writeAsString(':\n  - [invalid yaml');

      final bgResults = await getOnThisDayCards(
        2,
        29,
        2028,
        utcOffset: Duration.zero,
        useBackgroundIsolate: true,
      );
      final inlineResults = await getOnThisDayCards(
        2,
        29,
        2028,
        utcOffset: Duration.zero,
        useBackgroundIsolate: false,
      );

      expect(
        bgResults.map((c) => c.id).toList(),
        ['2025/02/28.md#ts_1', '2024/02/29.md#ts_1', '2024/02/29.md#ts_2'],
      );
      expect(
        bgResults.map((c) => c.id).toList(),
        inlineResults.map((c) => c.id).toList(),
      );
      expect(
        bgResults.map((c) => c.thumbnailPath).toList(),
        inlineResults.map((c) => c.thumbnailPath).toList(),
      );
      expect(bgResults[1].thumbnailPath, photoFile.path);
    },
  );
}
