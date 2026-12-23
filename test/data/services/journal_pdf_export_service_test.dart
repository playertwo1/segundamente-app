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
}
