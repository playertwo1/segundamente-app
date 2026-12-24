import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/session_report_export_service.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/session_report_export.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:meta/meta.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:yaml/yaml.dart';

/// Typed progress stages emitted by [JournalPdfExportService].
enum JournalPdfExportProgressStage {
  scanningEntries,
  compilingPdf,
  writingFile,
}

typedef JournalPdfExportProgressCallback = void Function(
  JournalPdfExportProgressStage stage,
);

/// Date-range presets presented in the Backup & Restore PDF export dialog.
enum JournalPdfDateRangePreset {
  all,
  last30Days,
  thisYear,
  custom,
}

/// Ordering for entries inside the exported journal PDF book.
enum JournalPdfSortOrder {
  chronological,
  reverseChronological,
}

/// Filter and formatting options for a journal PDF book export.
class JournalPdfExportOptions {
  final DateTime? startDate;
  final DateTime? endDate;
  final JournalPdfSortOrder sortOrder;

  const JournalPdfExportOptions({
    this.startDate,
    this.endDate,
    this.sortOrder = JournalPdfSortOrder.chronological,
  });

  /// Returns whether [entryDate] falls within the inclusive local-day bounds.
  bool includesDate(DateTime entryDate) {
    final local = entryDate.toLocal();
    if (startDate != null) {
      final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
      if (local.isBefore(start)) return false;
    }
    if (endDate != null) {
      final endExclusive = DateTime(endDate!.year, endDate!.month, endDate!.day)
          .add(const Duration(days: 1));
      if (!local.isBefore(endExclusive)) return false;
    }
    return true;
  }
}

/// Summary of a generated journal PDF book file.
class JournalPdfExportResult {
  final String pdfPath;
  final int entryCount;
  final int sizeBytes;

  const JournalPdfExportResult({
    required this.pdfPath,
    required this.entryCount,
    required this.sizeBytes,
  });
}

/// Normalized journal entry rendered into the PDF book.
class JournalPdfEntry {
  final String factId;
  final DateTime effectiveDate;
  final String title;
  final String body;
  final List<String> tags;
  final String? location;

  const JournalPdfEntry({
    required this.factId,
    required this.effectiveDate,
    required this.title,
    required this.body,
    this.tags = const [],
    this.location,
  });
}

const _pdfCardReadBatchSize = 16;

final RegExp _pdfDigitsOnlyRegex = RegExp(r'^\d+$');
final RegExp _pdfYearDirRegex = RegExp(r'^\d{4}$');
final RegExp _pdfMonthDirRegex = RegExp(r'^\d{2}$');
final RegExp _pdfFactIdRegex = RegExp(r'(\d{4})/(\d{2})/(\d{2})\.md#ts_(\d+)$');
final RegExp _pdfMarkdownFsImageRegex = RegExp(r'!\[[^\]]*\]\(fs://[^)]+\)');
final RegExp _pdfMarkdownFsLinkRegex = RegExp(r'\[([^\]]+)\]\(fs://[^)]+\)');
final RegExp _pdfBareFsRefRegex = RegExp(r'fs://[^\s)\]]+');

const _pdfInk = PdfColor.fromInt(0xFF1F2937);
const _pdfAccent = PdfColor.fromInt(0xFFB45309);
const _pdfMuted = PdfColor.fromInt(0xFF6B7280);
const _pdfBorder = PdfColor.fromInt(0xFFE5E7EB);
const _pdfTagFill = PdfColor.fromInt(0xFFF3F4F6);

/// Exports date-filtered user-authored timeline journal entries into a readable
/// A4 PDF book off the main UI isolate.
class JournalPdfExportService {
  JournalPdfExportService._();

  static final Logger _logger = getLogger('JournalPdfExportService');
  static const pdfMimeType = 'application/pdf';

  /// Scans journal cards for the active user, applies [options] date filtering
  /// and ordering, compiles a PDF book in a background isolate, and writes it
  /// to a dated `.pdf` file.
  ///
  /// Throws [EmptyJournalExportException] when no entries match the selected
  /// range.
  static Future<JournalPdfExportResult> exportPdf({
    JournalPdfExportOptions options = const JournalPdfExportOptions(),
    JournalPdfExportProgressCallback? onProgress,
    String? outputDirectory,
    String filePrefix = 'segunda_mente_journal',
    String? userId,
    FileSystemService? fileSystemService,
    DateTime? exportedAt,
    ReportExportFonts? fonts,
    String? bookTitle,
  }) async {
    final resolvedUserId = userId ?? await UserStorage.getUserId();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      throw Exception('No user logged in');
    }

    final fs = fileSystemService ?? FileSystemService.instance;
    final cardsPath = fs.getCardsPath(resolvedUserId);

    // Load bundled Inter TTF fonts on the main isolate before spawning.
    final resolvedFonts = fonts ?? await loadReportExportFonts();
    final regularFontBytes = Uint8List.fromList(
      resolvedFonts.regular.buffer.asUint8List(
        resolvedFonts.regular.offsetInBytes,
        resolvedFonts.regular.lengthInBytes,
      ),
    );
    final boldFontBytes = Uint8List.fromList(
      resolvedFonts.bold.buffer.asUint8List(
        resolvedFonts.bold.offsetInBytes,
        resolvedFonts.bold.lengthInBytes,
      ),
    );

    final createdAt = exportedAt ?? DateTime.now();
    final fileName = '${filePrefix}_${_timestampForFile(createdAt)}.pdf';
    final targetDir = outputDirectory == null
        ? await getTemporaryDirectory()
        : Directory(outputDirectory);
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final outputPath = p.join(targetDir.path, fileName);
    final tempOutputPath = outputDirectory == null
        ? outputPath
        : p.join(targetDir.path, '.$fileName.tmp');

    final isolateResult = await _runExportInIsolate(
      cardsPath: cardsPath,
      tempOutputPath: tempOutputPath,
      startDateMs: options.startDate?.millisecondsSinceEpoch,
      endDateMs: options.endDate?.millisecondsSinceEpoch,
      reverseChronological:
          options.sortOrder == JournalPdfSortOrder.reverseChronological,
      regularFontBytes: regularFontBytes,
      boldFontBytes: boldFontBytes,
      exportedAtMs: createdAt.millisecondsSinceEpoch,
      bookTitle: bookTitle ?? 'Segunda Mente',
      onProgress: onProgress,
    );

    if (outputDirectory != null) {
      final tempFile = File(tempOutputPath);
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        await outputFile.delete();
      }
      await tempFile.rename(outputPath);
    }

    final result = JournalPdfExportResult(
      pdfPath: outputPath,
      entryCount: isolateResult.entryCount,
      sizeBytes: isolateResult.sizeBytes,
    );
    _logger.info(
      'Journal PDF book created: ${result.pdfPath} '
      '(${result.entryCount} entries, ${result.sizeBytes} bytes)',
    );
    return result;
  }

  /// Compiles a list of [JournalPdfEntry] items into valid PDF bytes.
  ///
  /// Exposed for deterministic unit testing and direct rendering.
  static Future<Uint8List> buildJournalPdfBytes({
    required List<JournalPdfEntry> entries,
    required ReportExportFonts fonts,
    String bookTitle = 'Segunda Mente',
    DateTime? startDate,
    DateTime? endDate,
    DateTime? exportedAt,
  }) async {
    final regularBytes = Uint8List.fromList(
      fonts.regular.buffer.asUint8List(
        fonts.regular.offsetInBytes,
        fonts.regular.lengthInBytes,
      ),
    );
    final boldBytes = Uint8List.fromList(
      fonts.bold.buffer.asUint8List(
        fonts.bold.offsetInBytes,
        fonts.bold.lengthInBytes,
      ),
    );
    return _compilePdfDocument(
      entries: entries,
      regularFontBytes: regularBytes,
      boldFontBytes: boldBytes,
      bookTitle: bookTitle,
      startDate: startDate,
      endDate: endDate,
      exportedAt: exportedAt ?? DateTime.now(),
    );
  }

  /// Exposes candidate `.yaml` file discovery for unit testing directory pruning.
  @visibleForTesting
  static Future<List<String>> collectCandidateCardFilesForTesting({
    required String cardsPath,
    JournalPdfExportOptions options = const JournalPdfExportOptions(),
  }) async {
    final cardsDir = Directory(cardsPath);
    if (!await cardsDir.exists()) return const [];
    final files = await _collectCandidateCardFiles(
      cardsDir: cardsDir,
      options: options,
    );
    return files.map((file) => file.path).toList(growable: false);
  }

  /// Exposes filtered entry collection for deterministic unit testing.
  @visibleForTesting
  static Future<List<JournalPdfEntry>> collectFilteredEntriesForTesting({
    required String cardsPath,
    JournalPdfExportOptions options = const JournalPdfExportOptions(),
  }) {
    return _collectFilteredEntries(cardsPath: cardsPath, options: options);
  }

  static Future<_PdfExportIsolateResult> _runExportInIsolate({
    required String cardsPath,
    required String tempOutputPath,
    required int? startDateMs,
    required int? endDateMs,
    required bool reverseChronological,
    required Uint8List regularFontBytes,
    required Uint8List boldFontBytes,
    required int exportedAtMs,
    required String bookTitle,
    JournalPdfExportProgressCallback? onProgress,
  }) async {
    final receivePort = ReceivePort();
    final errorPort = ReceivePort();
    final exitPort = ReceivePort();
    final completer = Completer<_PdfExportIsolateResult>();

    late final StreamSubscription<dynamic> messageSub;
    late final StreamSubscription<dynamic> errorSub;
    late final StreamSubscription<dynamic> exitSub;

    messageSub = receivePort.listen((dynamic message) {
      if (message is! Map) return;
      final type = message['type'];
      if (type == 'progress') {
        final stageIndex = message['stage'] as int?;
        if (stageIndex != null &&
            stageIndex >= 0 &&
            stageIndex < JournalPdfExportProgressStage.values.length) {
          onProgress?.call(JournalPdfExportProgressStage.values[stageIndex]);
        }
      } else if (type == 'done') {
        if (!completer.isCompleted) {
          completer.complete(
            _PdfExportIsolateResult(
              entryCount: message['entryCount'] as int,
              sizeBytes: message['sizeBytes'] as int,
            ),
          );
        }
      } else if (type == 'empty') {
        if (!completer.isCompleted) {
          completer.completeError(
            const EmptyJournalExportException(
              'No journal entries match the selected date range.',
            ),
          );
        }
      } else if (type == 'error') {
        if (!completer.isCompleted) {
          completer.completeError(
            Exception(message['message']?.toString() ?? 'PDF export failed'),
          );
        }
      }
    });

    errorSub = errorPort.listen((dynamic errorPayload) {
      if (!completer.isCompleted) {
        completer.completeError(
          Exception('PDF export isolate error: $errorPayload'),
        );
      }
    });

    exitSub = exitPort.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(
          Exception('PDF export isolate exited unexpectedly'),
        );
      }
    });

    try {
      await Isolate.spawn<_PdfExportIsolateRequest>(
        _pdfExportIsolateMain,
        _PdfExportIsolateRequest(
          replyPort: receivePort.sendPort,
          cardsPath: cardsPath,
          tempOutputPath: tempOutputPath,
          startDateMs: startDateMs,
          endDateMs: endDateMs,
          reverseChronological: reverseChronological,
          regularFontBytes: regularFontBytes,
          boldFontBytes: boldFontBytes,
          exportedAtMs: exportedAtMs,
          bookTitle: bookTitle,
        ),
        onError: errorPort.sendPort,
        onExit: exitPort.sendPort,
      );
      return await completer.future;
    } finally {
      await messageSub.cancel();
      await errorSub.cancel();
      await exitSub.cancel();
      receivePort.close();
      errorPort.close();
      exitPort.close();
    }
  }

  static String _timestampForFile(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$y-$m-${d}T$h-$min-$s';
  }
}

class _PdfExportIsolateRequest {
  final SendPort replyPort;
  final String cardsPath;
  final String tempOutputPath;
  final int? startDateMs;
  final int? endDateMs;
  final bool reverseChronological;
  final Uint8List regularFontBytes;
  final Uint8List boldFontBytes;
  final int exportedAtMs;
  final String bookTitle;

  const _PdfExportIsolateRequest({
    required this.replyPort,
    required this.cardsPath,
    required this.tempOutputPath,
    required this.startDateMs,
    required this.endDateMs,
    required this.reverseChronological,
    required this.regularFontBytes,
    required this.boldFontBytes,
    required this.exportedAtMs,
    required this.bookTitle,
  });
}

class _PdfExportIsolateResult {
  final int entryCount;
  final int sizeBytes;

  const _PdfExportIsolateResult({
    required this.entryCount,
    required this.sizeBytes,
  });
}

Future<void> _pdfExportIsolateMain(_PdfExportIsolateRequest request) async {
  try {
    request.replyPort.send({
      'type': 'progress',
      'stage': JournalPdfExportProgressStage.scanningEntries.index,
    });

    final startDate = request.startDateMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(request.startDateMs!);
    final endDate = request.endDateMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(request.endDateMs!);
    final options = JournalPdfExportOptions(
      startDate: startDate,
      endDate: endDate,
      sortOrder: request.reverseChronological
          ? JournalPdfSortOrder.reverseChronological
          : JournalPdfSortOrder.chronological,
    );

    final entries = await _collectFilteredEntries(
      cardsPath: request.cardsPath,
      options: options,
    );

    if (entries.isEmpty) {
      request.replyPort.send({'type': 'empty'});
      return;
    }

    request.replyPort.send({
      'type': 'progress',
      'stage': JournalPdfExportProgressStage.compilingPdf.index,
    });

    final pdfBytes = await _compilePdfDocument(
      entries: entries,
      regularFontBytes: request.regularFontBytes,
      boldFontBytes: request.boldFontBytes,
      bookTitle: request.bookTitle,
      startDate: startDate,
      endDate: endDate,
      exportedAt: DateTime.fromMillisecondsSinceEpoch(request.exportedAtMs),
    );

    request.replyPort.send({
      'type': 'progress',
      'stage': JournalPdfExportProgressStage.writingFile.index,
    });

    final outputFile = File(request.tempOutputPath);
    await outputFile.writeAsBytes(pdfBytes, flush: true);

    request.replyPort.send({
      'type': 'done',
      'entryCount': entries.length,
      'sizeBytes': pdfBytes.length,
    });
  } catch (e) {
    final partial = File(request.tempOutputPath);
    if (await partial.exists()) {
      try {
        await partial.delete();
      } catch (_) {}
    }
    request.replyPort.send({
      'type': 'error',
      'message': e.toString(),
    });
  }
}

Future<List<JournalPdfEntry>> _collectFilteredEntries({
  required String cardsPath,
  required JournalPdfExportOptions options,
}) async {
  final cardsDir = Directory(cardsPath);
  if (!await cardsDir.exists()) return const [];

  final candidateFiles = await _collectCandidateCardFiles(
    cardsDir: cardsDir,
    options: options,
  );
  if (candidateFiles.isEmpty) return const [];

  final entries = <JournalPdfEntry>[];
  for (var i = 0; i < candidateFiles.length; i += _pdfCardReadBatchSize) {
    final end = i + _pdfCardReadBatchSize < candidateFiles.length
        ? i + _pdfCardReadBatchSize
        : candidateFiles.length;
    final batch = candidateFiles.sublist(i, end);
    final batchEntries = await Future.wait(
      batch.map((file) => _readAndParseCardEntry(file, options)),
    );
    for (final entry in batchEntries) {
      if (entry != null) {
        entries.add(entry);
      }
    }
  }

  entries.sort((a, b) {
    final cmp = a.effectiveDate.compareTo(b.effectiveDate);
    final ordered =
        options.sortOrder == JournalPdfSortOrder.reverseChronological
            ? -cmp
            : cmp;
    if (ordered != 0) return ordered;
    return a.factId.compareTo(b.factId);
  });

  return entries;
}

Future<List<File>> _collectCandidateCardFiles({
  required Directory cardsDir,
  required JournalPdfExportOptions options,
}) async {
  final candidates = <File>[];
  if (options.startDate == null && options.endDate == null) {
    await _collectYamlFilesRecursively(cardsDir, candidates);
    return candidates;
  }

  // Pad inclusive calendar bounds by 1 day on each edge so UTC-vs-local
  // timezone offsets across month or year boundaries never drop valid cards.
  final paddedStart = options.startDate == null
      ? null
      : DateTime(
          options.startDate!.year,
          options.startDate!.month,
          options.startDate!.day - 1,
        );
  final paddedEnd = options.endDate == null
      ? null
      : DateTime(
          options.endDate!.year,
          options.endDate!.month,
          options.endDate!.day + 1,
        );

  final minYear = paddedStart?.year;
  final maxYear = paddedEnd?.year;
  final minYearMonth =
      paddedStart == null ? null : paddedStart.year * 12 + paddedStart.month;
  final maxYearMonth =
      paddedEnd == null ? null : paddedEnd.year * 12 + paddedEnd.month;

  await for (final entity
      in cardsDir.list(recursive: false, followLinks: false)) {
    final name = p.basename(entity.path);
    if (name.startsWith('.')) continue;

    if (entity is File) {
      if (p.extension(entity.path).toLowerCase() == '.yaml') {
        candidates.add(entity);
      }
      continue;
    }

    if (entity is! Directory) continue;

    if (!_pdfYearDirRegex.hasMatch(name)) {
      // Preserve fallback scanning for non-numeric/legacy subdirectories.
      await _collectYamlFilesRecursively(entity, candidates);
      continue;
    }

    final year = int.parse(name);
    if (minYear != null && year < minYear) continue;
    if (maxYear != null && year > maxYear) continue;

    await for (final monthEntity
        in entity.list(recursive: false, followLinks: false)) {
      final monthName = p.basename(monthEntity.path);
      if (monthName.startsWith('.')) continue;

      if (monthEntity is File) {
        if (p.extension(monthEntity.path).toLowerCase() == '.yaml') {
          candidates.add(monthEntity);
        }
        continue;
      }

      if (monthEntity is! Directory) continue;

      if (_pdfMonthDirRegex.hasMatch(monthName)) {
        final month = int.parse(monthName);
        if (month >= 1 && month <= 12) {
          final yearMonth = year * 12 + month;
          if (minYearMonth != null && yearMonth < minYearMonth) continue;
          if (maxYearMonth != null && yearMonth > maxYearMonth) continue;
          await _collectYamlFilesRecursively(monthEntity, candidates);
          continue;
        }
      }

      // Preserve fallback scanning for non-month subdirectories under YYYY/.
      await _collectYamlFilesRecursively(monthEntity, candidates);
    }
  }

  return candidates;
}

Future<void> _collectYamlFilesRecursively(
  Directory dir,
  List<File> out,
) async {
  await for (final entity in dir.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.relative(entity.path, from: dir.path);
    if (_hasHiddenSegment(relative)) continue;
    if (p.extension(entity.path).toLowerCase() != '.yaml') continue;
    out.add(entity);
  }
}

Future<JournalPdfEntry?> _readAndParseCardEntry(
  File file,
  JournalPdfExportOptions options,
) async {
  final CardData card;
  try {
    final rawText = await file.readAsString();
    final parsed = _parseYamlMapSafe(rawText);
    if (parsed.isEmpty) return null;

    card = CardData.fromJson(parsed);
  } catch (e, st) {
    getLogger('JournalPdfExportService').warning(
      'Skipping unreadable or malformed card during PDF export: ${file.path}',
      e,
      st,
    );
    return null;
  }
  if (card.deleted == true) return null;

  final factId = card.factId.trim().isNotEmpty
      ? card.factId.trim()
      : (_factIdFromCardPath(file.path) ??
          p.basenameWithoutExtension(file.path));
  final effectiveDate = _resolveEntryDate(card, factId);
  if (!options.includesDate(effectiveDate)) return null;

  final title = _resolveEntryTitle(card, effectiveDate);
  final rawBody = _resolveEntryBody(card);
  final body = _sanitizeBodyForPdf(rawBody);
  final tags = card.tags
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList(growable: false);
  final location = _resolveEntryLocation(card);

  return JournalPdfEntry(
    factId: factId,
    effectiveDate: effectiveDate,
    title: title,
    body: body,
    tags: tags,
    location: location,
  );
}

Future<Uint8List> _compilePdfDocument({
  required List<JournalPdfEntry> entries,
  required Uint8List regularFontBytes,
  required Uint8List boldFontBytes,
  required String bookTitle,
  required DateTime? startDate,
  required DateTime? endDate,
  required DateTime exportedAt,
}) async {
  final regularFont = pw.Font.ttf(ByteData.sublistView(regularFontBytes));
  final boldFont = pw.Font.ttf(ByteData.sublistView(boldFontBytes));

  final document = pw.Document(
    title: bookTitle,
    creator: 'Segunda Mente',
    theme: pw.ThemeData.withFont(
      base: regularFont,
      bold: boldFont,
    ),
  );

  final rangeSubtitle = _formatDateRangeLabel(startDate, endDate);
  final exportedDateLabel = _formatIsoDate(exportedAt);

  final contentWidgets = <pw.Widget>[
    pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 18),
      margin: const pw.EdgeInsets.only(bottom: 20),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _pdfBorder, width: 1),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            bookTitle,
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              color: _pdfInk,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            [
              if (rangeSubtitle != null) rangeSubtitle,
              '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
              exportedDateLabel,
            ].join(' · '),
            style: const pw.TextStyle(
              fontSize: 9.5,
              color: _pdfMuted,
            ),
          ),
        ],
      ),
    ),
  ];

  String? currentDateGroup;
  for (var i = 0; i < entries.length; i++) {
    final entry = entries[i];
    final localDate = entry.effectiveDate.toLocal();
    final dateHeader = _formatIsoDate(localDate);
    final timeLabel = _formatTime(localDate);

    if (dateHeader != currentDateGroup) {
      currentDateGroup = dateHeader;
      contentWidgets.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(top: i == 0 ? 0 : 14, bottom: 8),
          child: pw.Text(
            dateHeader,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              letterSpacing: 0.8,
              color: _pdfAccent,
            ),
          ),
        ),
      );
    }

    contentWidgets.add(
      pw.Text(
        entry.title,
        style: pw.TextStyle(
          fontSize: 14,
          fontWeight: pw.FontWeight.bold,
          color: _pdfInk,
        ),
      ),
    );

    final metaParts = <String>[
      timeLabel,
      if (entry.location != null && entry.location!.isNotEmpty) entry.location!,
    ];
    contentWidgets.add(
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2, bottom: 6),
        child: pw.Text(
          metaParts.join(' · '),
          style: const pw.TextStyle(
            fontSize: 8.5,
            color: _pdfMuted,
          ),
        ),
      ),
    );

    if (entry.body.isNotEmpty) {
      final paragraphs = entry.body
          .split(RegExp(r'\r?\n\s*\r?\n'))
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty);
      for (final paragraph in paragraphs) {
        contentWidgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Text(
              paragraph,
              style: const pw.TextStyle(
                fontSize: 10.5,
                lineSpacing: 3.5,
                color: _pdfInk,
              ),
            ),
          ),
        );
      }
    }

    if (entry.tags.isNotEmpty) {
      contentWidgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2, bottom: 6),
          child: pw.Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final tag in entry.tags)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: pw.BoxDecoration(
                    color: _pdfTagFill,
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    '#$tag',
                    style: const pw.TextStyle(
                      fontSize: 8.5,
                      color: _pdfMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (i < entries.length - 1) {
      contentWidgets.add(
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 6, bottom: 12),
          height: 0.5,
          color: _pdfBorder,
        ),
      );
    }
  }

  document.addPage(
    pw.MultiPage(
      maxPages: 1000,
      pageTheme: const pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.fromLTRB(56, 52, 56, 56),
      ),
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox()
          : pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Text(
                bookTitle,
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: const pw.TextStyle(fontSize: 8, color: _pdfMuted),
              ),
            ),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 12),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: _pdfBorder, width: 0.5),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Segunda Mente',
              style: const pw.TextStyle(fontSize: 8, color: _pdfMuted),
            ),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _pdfMuted),
            ),
          ],
        ),
      ),
      build: (_) => contentWidgets,
    ),
  );

  return document.save();
}

String? _formatDateRangeLabel(DateTime? startDate, DateTime? endDate) {
  if (startDate == null && endDate == null) return null;
  final start = startDate == null ? '...' : _formatIsoDate(startDate);
  final end = endDate == null ? '...' : _formatIsoDate(endDate);
  return '$start – $end';
}

String _formatIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String _formatTime(DateTime dt) {
  final h = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '$h:$min';
}

String _sanitizeBodyForPdf(String text) {
  if (text.isEmpty) return '';
  var cleaned = text.replaceAll(_pdfMarkdownFsImageRegex, '');
  cleaned = cleaned.replaceAllMapped(
    _pdfMarkdownFsLinkRegex,
    (match) => match.group(1) ?? '',
  );
  cleaned = cleaned.replaceAll(_pdfBareFsRefRegex, '');
  cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return cleaned.trim();
}

String _resolveEntryTitle(CardData card, DateTime date) {
  final title = card.title?.trim();
  if (title != null && title.isNotEmpty) return title;

  for (final config in card.uiConfigs) {
    final candidate = config.data['title']?.toString().trim();
    if (candidate != null && candidate.isNotEmpty) return candidate;
  }

  return _formatIsoDate(date.toLocal());
}

String? _resolveEntryLocation(CardData card) {
  final fixedAddress = card.userFixedAddress?.trim();
  if (fixedAddress != null && fixedAddress.isNotEmpty) return fixedAddress;
  final fixedLocationName = card.userFixedLocation?.name?.trim();
  if (fixedLocationName != null && fixedLocationName.isNotEmpty) {
    return fixedLocationName;
  }
  final address = card.address?.trim();
  if (address != null && address.isNotEmpty) return address;
  return null;
}

String _resolveEntryBody(CardData card) {
  final fact = card.fact?.trim();
  if (fact != null && fact.isNotEmpty) return fact;

  for (final config in card.uiConfigs) {
    for (final key in const ['content', 'text', 'body', 'summary']) {
      final candidate = config.data[key]?.toString().trim();
      if (candidate != null && candidate.isNotEmpty) return candidate;
    }
  }
  return '';
}

DateTime _resolveEntryDate(CardData card, String factId) {
  final effectiveTs = card.userFixedTimestamp ?? card.timestamp;
  if (effectiveTs > 0) {
    return DateTime.fromMillisecondsSinceEpoch(effectiveTs * 1000);
  }
  final match = _pdfFactIdRegex.firstMatch(factId);
  if (match != null) {
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }
  return DateTime.fromMillisecondsSinceEpoch(0);
}

String? _factIdFromCardPath(String cardFilePath) {
  final parts = p.split(cardFilePath);
  if (parts.length < 3) return null;
  final year = parts[parts.length - 3];
  final month = parts[parts.length - 2];
  if (!_pdfDigitsOnlyRegex.hasMatch(year) ||
      !_pdfDigitsOnlyRegex.hasMatch(month)) {
    return null;
  }
  final dayTs = p.basenameWithoutExtension(parts.last);
  final separator = dayTs.indexOf('_');
  if (separator <= 0) return null;
  final day = dayTs.substring(0, separator);
  final tsPart = dayTs.substring(separator + 1);
  if (!_pdfDigitsOnlyRegex.hasMatch(day) || !tsPart.startsWith('ts_')) {
    return null;
  }
  return '$year/$month/$day.md#$tsPart';
}

bool _hasHiddenSegment(String relativePath) {
  return p.split(relativePath).any((segment) => segment.startsWith('.'));
}

Map<String, dynamic> _parseYamlMapSafe(String yamlStr) {
  try {
    final doc = loadYaml(yamlStr);
    return _yamlToMap(doc);
  } catch (_) {
    return const {};
  }
}

Map<String, dynamic> _yamlToMap(dynamic yaml) {
  if (yaml == null) return const {};
  if (yaml is YamlMap) {
    final result = <String, dynamic>{};
    yaml.forEach((key, value) {
      result[key.toString()] = _yamlToValue(value);
    });
    return result;
  }
  if (yaml is Map) {
    return yaml.map(
      (key, value) => MapEntry(key.toString(), _yamlToValue(value)),
    );
  }
  return const {};
}

dynamic _yamlToValue(dynamic value) {
  if (value == null) return null;
  if (value is YamlMap || value is Map) return _yamlToMap(value);
  if (value is YamlList) return value.map(_yamlToValue).toList();
  return value;
}
