import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/journal_pdf_export_service.dart';
import 'package:path/path.dart' as p;

import '../../helpers/report_export_fonts.dart';

void main() {
  late Directory tempDir;
  late FileSystemService fs;
  const userId = 'pdf_export_user';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('journal_pdf_export_test_');
    fs = FileSystemService.detached(dataRoot: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> writeCardYaml(
    String relativePath, {
    required String factId,
    required int timestampSeconds,
    required String title,
    required String fact,
    List<String> tags = const [],
    bool deleted = false,
  }) async {
    final file = File(p.join(fs.getCardsPath(userId), relativePath));
    await file.parent.create(recursive: true);
    final tagsYaml =
        tags.isEmpty ? '[]' : '\n${tags.map((t) => '  - "$t"').join('\n')}';
    await file.writeAsString('''
fact_id: "$factId"
timestamp: $timestampSeconds
title: "$title"
fact: "$fact"
tags: $tagsYaml
deleted: $deleted
''');
  }

  test('buildJournalPdfBytes produces valid non-empty PDF bytes', () async {
    final fonts = await testReportExportFonts();
    final bytes = await JournalPdfExportService.buildJournalPdfBytes(
      entries: [
        JournalPdfEntry(
          factId: '2026/05/10.md#ts_1',
          effectiveDate: DateTime(2026, 5, 10, 9, 30),
          title: 'Morning reflection',
          body: 'Started the week with a quiet walk.\n\nFocused on deep work.',
          tags: const ['reflection', 'focus'],
          location: 'São Paulo',
        ),
      ],
      fonts: fonts,
      exportedAt: DateTime(2026, 5, 16, 10),
    );

    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test(
      'exportPdf filters by date range, skips deleted cards, and emits progress stages',
      () async {
    final fonts = await testReportExportFonts();
    final outputDir = p.join(tempDir.path, 'out');

    await writeCardYaml(
      '2026/01/15_ts_1.yaml',
      factId: '2026/01/15.md#ts_1',
      timestampSeconds:
          DateTime(2026, 1, 15, 8, 0).millisecondsSinceEpoch ~/ 1000,
      title: 'January entry',
      fact: 'Winter planning session.',
      tags: const ['planning'],
    );
    await writeCardYaml(
      '2026/05/10_ts_2.yaml',
      factId: '2026/05/10.md#ts_2',
      timestampSeconds:
          DateTime(2026, 5, 10, 14, 15).millisecondsSinceEpoch ~/ 1000,
      title: 'May entry',
      fact:
          'Spring journaling note with ![photo](fs://photo_1.jpg) attachment.',
      tags: const ['journal', 'spring'],
    );
    await writeCardYaml(
      '2026/05/12_ts_3.yaml',
      factId: '2026/05/12.md#ts_3',
      timestampSeconds:
          DateTime(2026, 5, 12, 18, 0).millisecondsSinceEpoch ~/ 1000,
      title: 'Deleted May entry',
      fact: 'Should never be exported.',
      deleted: true,
    );

    final stages = <JournalPdfExportProgressStage>[];
    final result = await JournalPdfExportService.exportPdf(
      options: JournalPdfExportOptions(
        startDate: DateTime(2026, 5, 1),
        endDate: DateTime(2026, 5, 31),
      ),
      onProgress: stages.add,
      outputDirectory: outputDir,
      userId: userId,
      fileSystemService: fs,
      exportedAt: DateTime(2026, 5, 16, 10, 0),
      fonts: fonts,
    );

    expect(result.entryCount, 1);
    expect(result.sizeBytes, greaterThan(500));
    expect(File(result.pdfPath).existsSync(), isTrue);
    final bytes = await File(result.pdfPath).readAsBytes();
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(
      stages,
      containsAllInOrder([
        JournalPdfExportProgressStage.scanningEntries,
        JournalPdfExportProgressStage.compilingPdf,
        JournalPdfExportProgressStage.writingFile,
      ]),
    );
  });

  test(
      'exportPdf throws EmptyJournalExportException when workspace or date range has no entries',
      () async {
    final fonts = await testReportExportFonts();
    final outputDir = p.join(tempDir.path, 'out_empty');

    // 1. Empty workspace
    await expectLater(
      JournalPdfExportService.exportPdf(
        outputDirectory: outputDir,
        userId: userId,
        fileSystemService: fs,
        fonts: fonts,
      ),
      throwsA(isA<EmptyJournalExportException>()),
    );

    // 2. Non-empty workspace, empty date range
    await writeCardYaml(
      '2026/01/15_ts_1.yaml',
      factId: '2026/01/15.md#ts_1',
      timestampSeconds:
          DateTime(2026, 1, 15, 8, 0).millisecondsSinceEpoch ~/ 1000,
      title: 'January entry',
      fact: 'Outside selected range.',
    );

    await expectLater(
      JournalPdfExportService.exportPdf(
        options: JournalPdfExportOptions(
          startDate: DateTime(2026, 6, 1),
          endDate: DateTime(2026, 6, 30),
        ),
        outputDirectory: outputDir,
        userId: userId,
        fileSystemService: fs,
        fonts: fonts,
      ),
      throwsA(isA<EmptyJournalExportException>()),
    );

    // Ensure no empty PDF file was left behind.
    final outDir = Directory(outputDir);
    if (await outDir.exists()) {
      expect(
        outDir.listSync().where((e) => e.path.endsWith('.pdf')),
        isEmpty,
      );
    }
  });

  group('directory pruning and batched card reads', () {
    Future<List<String>> relativeCandidates(
      JournalPdfExportOptions options,
    ) async {
      final cardsPath = fs.getCardsPath(userId);
      final files =
          await JournalPdfExportService.collectCandidateCardFilesForTesting(
        cardsPath: cardsPath,
        options: options,
      );
      return files
          .map((filePath) => p.posix.joinAll(
                p.split(p.relative(filePath, from: cardsPath)),
              ))
          .toList()
        ..sort();
    }

    test('last30Days prunes out-of-range year and month directories', () async {
      await writeCardYaml(
        '2025/12/20_ts_1.yaml',
        factId: '2025/12/20.md#ts_1',
        timestampSeconds:
            DateTime(2025, 12, 20, 10, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Old 2025 entry',
        fact: 'Should be pruned by year.',
      );
      await writeCardYaml(
        '2026/02/10_ts_2.yaml',
        factId: '2026/02/10.md#ts_2',
        timestampSeconds:
            DateTime(2026, 2, 10, 10, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'February entry',
        fact: 'Should be pruned by month.',
      );
      await writeCardYaml(
        '2026/04/20_ts_3.yaml',
        factId: '2026/04/20.md#ts_3',
        timestampSeconds:
            DateTime(2026, 4, 20, 10, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Late April entry',
        fact: 'Inside last 30 days.',
      );
      await writeCardYaml(
        '2026/05/10_ts_4.yaml',
        factId: '2026/05/10.md#ts_4',
        timestampSeconds:
            DateTime(2026, 5, 10, 10, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'May entry',
        fact: 'Inside last 30 days.',
      );
      await writeCardYaml(
        '2026/07/05_ts_5.yaml',
        factId: '2026/07/05.md#ts_5',
        timestampSeconds:
            DateTime(2026, 7, 5, 10, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'July entry',
        fact: 'Should be pruned by month.',
      );

      final today = DateTime(2026, 5, 15);
      final last30DaysOptions = JournalPdfExportOptions(
        startDate: today.subtract(const Duration(days: 29)), // 2026-04-16
        endDate: today, // 2026-05-15
      );

      final candidates = await relativeCandidates(last30DaysOptions);
      expect(
        candidates,
        equals(['2026/04/20_ts_3.yaml', '2026/05/10_ts_4.yaml']),
      );

      final entries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: last30DaysOptions,
      );
      expect(
        entries.map((e) => e.factId).toList(),
        equals(['2026/04/20.md#ts_3', '2026/05/10.md#ts_4']),
      );
    });

    test('thisYear prunes other years and future months outside bounds',
        () async {
      await writeCardYaml(
        '2024/06/15_ts_1.yaml',
        factId: '2024/06/15.md#ts_1',
        timestampSeconds:
            DateTime(2024, 6, 15, 9, 0).millisecondsSinceEpoch ~/ 1000,
        title: '2024 entry',
        fact: 'Old year.',
      );
      await writeCardYaml(
        '2025/12/31_ts_2.yaml',
        factId: '2025/12/31.md#ts_2',
        timestampSeconds:
            DateTime(2025, 12, 31, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Dec 2025 entry',
        fact: 'Adjacent month checked via 1-day pad then filtered by date.',
      );
      await writeCardYaml(
        '2026/01/05_ts_3.yaml',
        factId: '2026/01/05.md#ts_3',
        timestampSeconds:
            DateTime(2026, 1, 5, 9, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Jan 2026 entry',
        fact: 'In thisYear.',
      );
      await writeCardYaml(
        '2026/05/10_ts_4.yaml',
        factId: '2026/05/10.md#ts_4',
        timestampSeconds:
            DateTime(2026, 5, 10, 9, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'May 2026 entry',
        fact: 'In thisYear.',
      );
      await writeCardYaml(
        '2026/09/01_ts_5.yaml',
        factId: '2026/09/01.md#ts_5',
        timestampSeconds:
            DateTime(2026, 9, 1, 9, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Sep 2026 entry',
        fact: 'Future month pruned.',
      );

      final thisYearOptions = JournalPdfExportOptions(
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 5, 15),
      );

      final candidates = await relativeCandidates(thisYearOptions);
      expect(candidates, isNot(contains('2024/06/15_ts_1.yaml')));
      expect(candidates, isNot(contains('2026/09/01_ts_5.yaml')));
      // 2025/12 is scanned because 2026-01-01 minus 1 day = 2025-12-31.
      expect(
        candidates,
        equals([
          '2025/12/31_ts_2.yaml',
          '2026/01/05_ts_3.yaml',
          '2026/05/10_ts_4.yaml',
        ]),
      );

      final entries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: thisYearOptions,
      );
      expect(
        entries.map((e) => e.factId).toList(),
        equals(['2026/01/05.md#ts_3', '2026/05/10.md#ts_4']),
      );
    });

    test('custom, open-ended, and all options select expected candidates',
        () async {
      await writeCardYaml(
        '2024/03/10_ts_1.yaml',
        factId: '2024/03/10.md#ts_1',
        timestampSeconds:
            DateTime(2024, 3, 10, 8, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Mar 2024',
        fact: 'Entry 1.',
      );
      await writeCardYaml(
        '2025/06/15_ts_2.yaml',
        factId: '2025/06/15.md#ts_2',
        timestampSeconds:
            DateTime(2025, 6, 15, 8, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Jun 2025',
        fact: 'Entry 2.',
      );
      await writeCardYaml(
        '2026/08/20_ts_3.yaml',
        factId: '2026/08/20.md#ts_3',
        timestampSeconds:
            DateTime(2026, 8, 20, 8, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Aug 2026',
        fact: 'Entry 3.',
      );

      // all (unbounded)
      final allEntries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: const JournalPdfExportOptions(),
      );
      expect(
        allEntries.map((e) => e.factId).toList(),
        equals([
          '2024/03/10.md#ts_1',
          '2025/06/15.md#ts_2',
          '2026/08/20.md#ts_3',
        ]),
      );

      // custom bounded
      final customOptions = JournalPdfExportOptions(
        startDate: DateTime(2025, 6, 10),
        endDate: DateTime(2025, 6, 20),
      );
      expect(
        await relativeCandidates(customOptions),
        equals(['2025/06/15_ts_2.yaml']),
      );

      // startDate-only open-ended
      final startOnlyOptions = JournalPdfExportOptions(
        startDate: DateTime(2025, 6, 10),
      );
      expect(
        await relativeCandidates(startOnlyOptions),
        equals(['2025/06/15_ts_2.yaml', '2026/08/20_ts_3.yaml']),
      );

      // endDate-only open-ended
      final endOnlyOptions = JournalPdfExportOptions(
        endDate: DateTime(2025, 6, 20),
      );
      expect(
        await relativeCandidates(endOnlyOptions),
        equals(['2024/03/10_ts_1.yaml', '2025/06/15_ts_2.yaml']),
      );
    });

    test('cross-year range spans Dec to Jan while pruning other months',
        () async {
      await writeCardYaml(
        '2025/10/15_ts_1.yaml',
        factId: '2025/10/15.md#ts_1',
        timestampSeconds:
            DateTime(2025, 10, 15, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Oct 2025',
        fact: 'Pruned.',
      );
      await writeCardYaml(
        '2025/12/28_ts_2.yaml',
        factId: '2025/12/28.md#ts_2',
        timestampSeconds:
            DateTime(2025, 12, 28, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Dec 2025',
        fact: 'Included.',
      );
      await writeCardYaml(
        '2026/01/05_ts_3.yaml',
        factId: '2026/01/05.md#ts_3',
        timestampSeconds:
            DateTime(2026, 1, 5, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Jan 2026',
        fact: 'Included.',
      );
      await writeCardYaml(
        '2026/03/10_ts_4.yaml',
        factId: '2026/03/10.md#ts_4',
        timestampSeconds:
            DateTime(2026, 3, 10, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'Mar 2026',
        fact: 'Pruned.',
      );

      final crossYearOptions = JournalPdfExportOptions(
        startDate: DateTime(2025, 12, 20),
        endDate: DateTime(2026, 1, 10),
      );

      expect(
        await relativeCandidates(crossYearOptions),
        equals(['2025/12/28_ts_2.yaml', '2026/01/05_ts_3.yaml']),
      );

      final entries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: crossYearOptions,
      );
      expect(
        entries.map((e) => e.factId).toList(),
        equals(['2025/12/28.md#ts_2', '2026/01/05.md#ts_3']),
      );
    });

    test(
        '1-day boundary padding preserves cards across month edges due to timezone offsets',
        () async {
      // Card stored under 2026/04/30 (e.g. UTC date) whose local timestamp is
      // 2026-05-01 00:30 (first day of May range).
      await writeCardYaml(
        '2026/04/30_ts_1.yaml',
        factId: '2026/04/30.md#ts_1',
        timestampSeconds:
            DateTime(2026, 5, 1, 0, 30).millisecondsSinceEpoch ~/ 1000,
        title: 'Start boundary UTC-shifted card',
        fact: 'Must not be dropped when startDate is 2026-05-01.',
      );
      // Card stored under 2026/06/01 (e.g. UTC date) whose local timestamp is
      // 2026-05-31 23:30 (last day of May range).
      await writeCardYaml(
        '2026/06/01_ts_2.yaml',
        factId: '2026/06/01.md#ts_2',
        timestampSeconds:
            DateTime(2026, 5, 31, 23, 30).millisecondsSinceEpoch ~/ 1000,
        title: 'End boundary UTC-shifted card',
        fact: 'Must not be dropped when endDate is 2026-05-31.',
      );
      // Truly out-of-range months must still be pruned.
      await writeCardYaml(
        '2026/03/15_ts_3.yaml',
        factId: '2026/03/15.md#ts_3',
        timestampSeconds:
            DateTime(2026, 3, 15, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'March card',
        fact: 'Pruned.',
      );
      await writeCardYaml(
        '2026/07/15_ts_4.yaml',
        factId: '2026/07/15.md#ts_4',
        timestampSeconds:
            DateTime(2026, 7, 15, 12, 0).millisecondsSinceEpoch ~/ 1000,
        title: 'July card',
        fact: 'Pruned.',
      );

      final mayOptions = JournalPdfExportOptions(
        startDate: DateTime(2026, 5, 1),
        endDate: DateTime(2026, 5, 31),
      );

      final candidates = await relativeCandidates(mayOptions);
      expect(candidates, isNot(contains('2026/03/15_ts_3.yaml')));
      expect(candidates, isNot(contains('2026/07/15_ts_4.yaml')));
      expect(
        candidates,
        equals(['2026/04/30_ts_1.yaml', '2026/06/01_ts_2.yaml']),
      );

      final entries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: mayOptions,
      );
      expect(
        entries.map((e) => e.factId).toList(),
        equals(['2026/04/30.md#ts_1', '2026/06/01.md#ts_2']),
      );
    });

    test(
        'preserves fallback root and non-numeric paths while skipping hidden files and directories',
        () async {
      final mayTs = DateTime(2026, 5, 15, 12, 0).millisecondsSinceEpoch ~/ 1000;

      // Valid fallback paths
      await writeCardYaml(
        'legacy_root.yaml',
        factId: 'legacy_root',
        timestampSeconds: mayTs,
        title: 'Root legacy card',
        fact: 'Directly under Cards/.',
      );
      await writeCardYaml(
        'custom_folder/nested/custom_card.yaml',
        factId: 'custom_card',
        timestampSeconds: mayTs + 10,
        title: 'Custom folder card',
        fact: 'Under non-numeric directory.',
      );
      await writeCardYaml(
        '2026/misc/year_misc_card.yaml',
        factId: 'year_misc_card',
        timestampSeconds: mayTs + 20,
        title: 'Year misc card',
        fact: 'Under non-month subdir in 2026/.',
      );

      // Hidden files and directories that must always be skipped
      await writeCardYaml(
        '.root_hidden.yaml',
        factId: 'hidden_root',
        timestampSeconds: mayTs,
        title: 'Hidden root file',
        fact: 'Skip.',
      );
      await writeCardYaml(
        '.hidden_dir/2026/05/15_ts_1.yaml',
        factId: 'hidden_top_dir',
        timestampSeconds: mayTs,
        title: 'Hidden top dir',
        fact: 'Skip.',
      );
      await writeCardYaml(
        '.2026/05/15_ts_2.yaml',
        factId: 'hidden_year_dir',
        timestampSeconds: mayTs,
        title: 'Hidden year dir',
        fact: 'Skip.',
      );
      await writeCardYaml(
        '2026/.05/15_ts_3.yaml',
        factId: 'hidden_month_dir',
        timestampSeconds: mayTs,
        title: 'Hidden month dir',
        fact: 'Skip.',
      );
      await writeCardYaml(
        '2026/05/.draft_ts_4.yaml',
        factId: 'hidden_card_file',
        timestampSeconds: mayTs,
        title: 'Hidden card file',
        fact: 'Skip.',
      );

      final boundedOptions = JournalPdfExportOptions(
        startDate: DateTime(2026, 5, 1),
        endDate: DateTime(2026, 5, 31),
      );

      for (final options in [
        boundedOptions,
        const JournalPdfExportOptions(),
      ]) {
        final entries =
            await JournalPdfExportService.collectFilteredEntriesForTesting(
          cardsPath: fs.getCardsPath(userId),
          options: options,
        );
        expect(
          entries.map((e) => e.factId).toList(),
          equals(['legacy_root', 'custom_card', 'year_misc_card']),
        );
      }
    });

    test(
        'batched concurrent reads (>16 cards) preserve all entries and deterministic sort order',
        () async {
      const totalCards = 40;
      for (var i = 0; i < totalCards; i++) {
        final day = (i % 28) + 1;
        final dayStr = day.toString().padLeft(2, '0');
        final ts = DateTime(2026, 5, day, 8, i).millisecondsSinceEpoch ~/ 1000;
        await writeCardYaml(
          '2026/05/${dayStr}_ts_$i.yaml',
          factId: '2026/05/$dayStr.md#ts_${i.toString().padLeft(2, '0')}',
          timestampSeconds: ts,
          title: 'Entry $i',
          fact: 'Body $i',
        );
      }

      final ascEntries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: JournalPdfExportOptions(
          startDate: DateTime(2026, 5, 1),
          endDate: DateTime(2026, 5, 31),
          sortOrder: JournalPdfSortOrder.chronological,
        ),
      );
      expect(ascEntries.length, totalCards);
      for (var i = 1; i < ascEntries.length; i++) {
        final prev = ascEntries[i - 1];
        final curr = ascEntries[i];
        final cmp = prev.effectiveDate.compareTo(curr.effectiveDate);
        expect(
          cmp < 0 || (cmp == 0 && prev.factId.compareTo(curr.factId) <= 0),
          isTrue,
        );
      }

      final descEntries =
          await JournalPdfExportService.collectFilteredEntriesForTesting(
        cardsPath: fs.getCardsPath(userId),
        options: JournalPdfExportOptions(
          startDate: DateTime(2026, 5, 1),
          endDate: DateTime(2026, 5, 31),
          sortOrder: JournalPdfSortOrder.reverseChronological,
        ),
      );
      expect(descEntries.length, totalCards);
      expect(
        descEntries.map((e) => e.factId).toList(),
        equals(ascEntries.reversed.map((e) => e.factId).toList()),
      );
    });
  });

  group('per-card read and parse error isolation', () {
    test(
      'skips malformed cards with invalid field types and still exports valid entries',
      () async {
        await writeCardYaml(
          '2026/05/10_ts_valid.yaml',
          factId: '2026/05/10.md#ts_valid',
          timestampSeconds:
              DateTime(2026, 5, 10, 9, 0).millisecondsSinceEpoch ~/ 1000,
          title: 'Valid May entry',
          fact: 'This entry should be exported.',
        );

        final badTimestampFile = File(
          p.join(fs.getCardsPath(userId), '2026/05/11_ts_bad_ts.yaml'),
        );
        await badTimestampFile.parent.create(recursive: true);
        await badTimestampFile.writeAsString('''
fact_id: "2026/05/11.md#ts_bad_ts"
timestamp: "not-an-int"
status: "completed"
title: "Bad timestamp"
fact: "Should be skipped."
tags: []
ui_configs: []
''');

        final badDeletedFile = File(
          p.join(fs.getCardsPath(userId), '2026/05/12_ts_bad_del.yaml'),
        );
        await badDeletedFile.parent.create(recursive: true);
        await badDeletedFile.writeAsString('''
fact_id: "2026/05/12.md#ts_bad_del"
timestamp: 1778580000
status: "completed"
deleted: "not-a-bool"
title: "Bad deleted flag"
fact: "Should be skipped."
tags: []
ui_configs: []
''');

        final entries =
            await JournalPdfExportService.collectFilteredEntriesForTesting(
          cardsPath: fs.getCardsPath(userId),
          options: JournalPdfExportOptions(
            startDate: DateTime(2026, 5, 1),
            endDate: DateTime(2026, 5, 31),
          ),
        );

        expect(entries.map((e) => e.factId).toList(), [
          '2026/05/10.md#ts_valid',
        ]);
      },
    );

    test(
      'returns empty entries list when all cards in range are malformed',
      () async {
        final badFile = File(
          p.join(fs.getCardsPath(userId), '2026/05/11_ts_bad.yaml'),
        );
        await badFile.parent.create(recursive: true);
        await badFile.writeAsString('''
fact_id: "2026/05/11.md#ts_bad"
timestamp: "invalid"
deleted: "invalid"
status: "completed"
''');

        final entries =
            await JournalPdfExportService.collectFilteredEntriesForTesting(
          cardsPath: fs.getCardsPath(userId),
        );

        expect(entries, isEmpty);
      },
    );
  });
}
