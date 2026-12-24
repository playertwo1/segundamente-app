import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/asset_reference_service.dart';
import 'package:memex/data/services/asset_safety_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:yaml/yaml.dart';

/// Typed progress stages emitted by [JournalMarkdownExportService].
enum JournalMarkdownExportProgressStage {
  scanningEntries,
  scanningKnowledge,
  packingArchive,
}

typedef JournalMarkdownExportProgressCallback = void Function(
  JournalMarkdownExportProgressStage stage,
);

/// Thrown when the active workspace has no timeline entries or knowledge notes
/// to export into a portable Markdown archive.
class EmptyJournalExportException implements Exception {
  final String message;

  const EmptyJournalExportException([
    this.message = 'No journal entries or knowledge notes to export.',
  ]);

  @override
  String toString() => message;
}

/// Summary of a generated portable Markdown `.zip` export archive.
class JournalMarkdownExportResult {
  final String archivePath;
  final int entryCount;
  final int knowledgeCount;
  final int assetCount;
  final int sizeBytes;

  const JournalMarkdownExportResult({
    required this.archivePath,
    required this.entryCount,
    required this.knowledgeCount,
    required this.assetCount,
    required this.sizeBytes,
  });
}

const _storeWithoutCompressionExtensions = <String>{
  '.7z',
  '.aac',
  '.avi',
  '.bz2',
  '.gif',
  '.gz',
  '.heic',
  '.heif',
  '.jpeg',
  '.jpg',
  '.m4a',
  '.m4v',
  '.mkv',
  '.mov',
  '.mp3',
  '.mp4',
  '.ogg',
  '.opus',
  '.pdf',
  '.png',
  '.rar',
  '.webm',
  '.webp',
  '.zip',
};

final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');
final RegExp _factIdRegex = RegExp(r'(\d{4})/(\d{2})/(\d{2})\.md#ts_(\d+)$');
final RegExp _markdownFsLinkRegex = RegExp(r'\(fs://([^)]+)\)');
final RegExp _bareFsRefRegex = RegExp(r'(?<!\()fs://([^\s)\]]+)');

/// Exports user-authored timeline journal entries, PKM knowledge notes, and
/// referenced media assets into a portable `.zip` archive of Markdown files.
///
/// Strictly excludes internal SQLite databases, API keys, preferences,
/// `_System/`, `_UserSettings/`, `ChatSessions/`, and `Backups/`.
class JournalMarkdownExportService {
  JournalMarkdownExportService._();

  static final Logger _logger = getLogger('JournalMarkdownExportService');
  static const zipMimeType = 'application/zip';

  /// Generates a dated `.zip` archive containing:
  /// - `entries/`: timeline journal entries formatted as Markdown with YAML
  ///   frontmatter and relative links (`../assets/<file>`).
  /// - `knowledge/`: PKM `.md` notes preserving folder hierarchy with rewritten
  ///   relative asset links.
  /// - `assets/`: deduplicated media files referenced by exported entries or
  ///   knowledge notes.
  ///
  /// Throws [EmptyJournalExportException] when no entries or knowledge notes
  /// exist in the workspace.
  static Future<JournalMarkdownExportResult> exportArchive({
    JournalMarkdownExportProgressCallback? onProgress,
    String? outputDirectory,
    String filePrefix = 'segunda_mente_markdown',
    String? userId,
    FileSystemService? fileSystemService,
    DateTime? exportedAt,
  }) async {
    final resolvedUserId = userId ?? await UserStorage.getUserId();
    if (resolvedUserId == null || resolvedUserId.isEmpty) {
      throw Exception('No user logged in');
    }

    final fs = fileSystemService ?? FileSystemService.instance;
    final cardsPath = fs.getCardsPath(resolvedUserId);
    final pkmPath = fs.getPkmPath(resolvedUserId);
    final assetsPath = fs.getAssetsPath(resolvedUserId);

    final createdAt = exportedAt ?? DateTime.now();
    final fileName = '${filePrefix}_${_timestampForFile(createdAt)}.zip';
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
      pkmPath: pkmPath,
      assetsPath: assetsPath,
      tempOutputPath: tempOutputPath,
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

    final result = JournalMarkdownExportResult(
      archivePath: outputPath,
      entryCount: isolateResult.entryCount,
      knowledgeCount: isolateResult.knowledgeCount,
      assetCount: isolateResult.assetCount,
      sizeBytes: isolateResult.sizeBytes,
    );
    _logger.info(
      'Markdown journal archive created: ${result.archivePath} '
      '(${result.entryCount} entries, ${result.knowledgeCount} knowledge notes, '
      '${result.assetCount} assets, ${result.sizeBytes} bytes)',
    );
    return result;
  }

  static Future<_ExportIsolateResult> _runExportInIsolate({
    required String cardsPath,
    required String pkmPath,
    required String assetsPath,
    required String tempOutputPath,
    JournalMarkdownExportProgressCallback? onProgress,
  }) async {
    final receivePort = ReceivePort();
    final errorPort = ReceivePort();
    final exitPort = ReceivePort();
    final completer = Completer<_ExportIsolateResult>();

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
            stageIndex < JournalMarkdownExportProgressStage.values.length) {
          onProgress?.call(
            JournalMarkdownExportProgressStage.values[stageIndex],
          );
        }
      } else if (type == 'done') {
        if (!completer.isCompleted) {
          completer.complete(
            _ExportIsolateResult(
              entryCount: message['entryCount'] as int,
              knowledgeCount: message['knowledgeCount'] as int,
              assetCount: message['assetCount'] as int,
              sizeBytes: message['sizeBytes'] as int,
            ),
          );
        }
      } else if (type == 'empty') {
        if (!completer.isCompleted) {
          completer.completeError(const EmptyJournalExportException());
        }
      } else if (type == 'error') {
        if (!completer.isCompleted) {
          completer.completeError(
            Exception(message['message']?.toString() ?? 'Export failed'),
          );
        }
      }
    });

    errorSub = errorPort.listen((dynamic errorPayload) {
      if (!completer.isCompleted) {
        completer.completeError(
          Exception('Markdown export isolate error: $errorPayload'),
        );
      }
    });

    exitSub = exitPort.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(
          Exception('Markdown export isolate exited unexpectedly'),
        );
      }
    });

    try {
      await Isolate.spawn<_ExportIsolateRequest>(
        _exportIsolateMain,
        _ExportIsolateRequest(
          replyPort: receivePort.sendPort,
          cardsPath: cardsPath,
          pkmPath: pkmPath,
          assetsPath: assetsPath,
          tempOutputPath: tempOutputPath,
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

class _ExportIsolateRequest {
  final SendPort replyPort;
  final String cardsPath;
  final String pkmPath;
  final String assetsPath;
  final String tempOutputPath;

  const _ExportIsolateRequest({
    required this.replyPort,
    required this.cardsPath,
    required this.pkmPath,
    required this.assetsPath,
    required this.tempOutputPath,
  });
}

class _ExportIsolateResult {
  final int entryCount;
  final int knowledgeCount;
  final int assetCount;
  final int sizeBytes;

  const _ExportIsolateResult({
    required this.entryCount,
    required this.knowledgeCount,
    required this.assetCount,
    required this.sizeBytes,
  });
}

class _PreparedMarkdownFile {
  final String archivePath;
  final String content;

  const _PreparedMarkdownFile({
    required this.archivePath,
    required this.content,
  });
}

class _ParsedCardRecord {
  final String factId;
  final CardData card;
  final DateTime effectiveDate;
  final String fallbackFileStem;

  const _ParsedCardRecord({
    required this.factId,
    required this.card,
    required this.effectiveDate,
    required this.fallbackFileStem,
  });
}

Future<void> _exportIsolateMain(_ExportIsolateRequest request) async {
  try {
    final referencedAssets = <String>{};

    request.replyPort.send({
      'type': 'progress',
      'stage': JournalMarkdownExportProgressStage.scanningEntries.index,
    });
    final entries = await _collectJournalEntries(
      cardsPath: request.cardsPath,
      referencedAssets: referencedAssets,
    );

    request.replyPort.send({
      'type': 'progress',
      'stage': JournalMarkdownExportProgressStage.scanningKnowledge.index,
    });
    final knowledgeFiles = await _collectKnowledgeFiles(
      pkmPath: request.pkmPath,
      referencedAssets: referencedAssets,
    );

    if (entries.isEmpty && knowledgeFiles.isEmpty) {
      request.replyPort.send({'type': 'empty'});
      return;
    }

    request.replyPort.send({
      'type': 'progress',
      'stage': JournalMarkdownExportProgressStage.packingArchive.index,
    });

    final packResult = await _writeMarkdownZipArchive(
      tempOutputPath: request.tempOutputPath,
      entries: entries,
      knowledgeFiles: knowledgeFiles,
      assetsPath: request.assetsPath,
      referencedAssets: referencedAssets,
    );

    request.replyPort.send({
      'type': 'done',
      'entryCount': entries.length,
      'knowledgeCount': knowledgeFiles.length,
      'assetCount': packResult.assetCount,
      'sizeBytes': packResult.sizeBytes,
    });
  } catch (e) {
    request.replyPort.send({
      'type': 'error',
      'message': e.toString(),
    });
  }
}

Future<List<_PreparedMarkdownFile>> _collectJournalEntries({
  required String cardsPath,
  required Set<String> referencedAssets,
}) async {
  final cardsDir = Directory(cardsPath);
  if (!await cardsDir.exists()) return const [];

  final records = <_ParsedCardRecord>[];
  await for (final entity
      in cardsDir.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.relative(entity.path, from: cardsPath);
    if (_hasHiddenSegment(relative)) continue;
    if (p.extension(entity.path).toLowerCase() != '.yaml') continue;

    final CardData card;
    try {
      final rawText = await entity.readAsString();
      final parsed = _parseYamlMapSafe(rawText);
      if (parsed.isEmpty) continue;

      card = CardData.fromJson(parsed);
    } catch (e, st) {
      getLogger('JournalMarkdownExportService').warning(
        'Skipping unreadable or malformed card during Markdown export: ${entity.path}',
        e,
        st,
      );
      continue;
    }
    if (card.deleted == true) continue;

    final factId = card.factId.trim().isNotEmpty
        ? card.factId.trim()
        : (_factIdFromCardPath(entity.path) ??
            p.basenameWithoutExtension(entity.path));
    final effectiveDate = _resolveEntryDate(card, factId);
    records.add(
      _ParsedCardRecord(
        factId: factId,
        card: card,
        effectiveDate: effectiveDate,
        fallbackFileStem: p.basenameWithoutExtension(entity.path),
      ),
    );
  }

  records.sort((a, b) {
    final dateCompare = a.effectiveDate.compareTo(b.effectiveDate);
    if (dateCompare != 0) return dateCompare;
    return a.factId.compareTo(b.factId);
  });

  final usedNames = <String>{};
  final prepared = <_PreparedMarkdownFile>[];
  for (final record in records) {
    final fileName = _allocateEntryFileName(record, usedNames);
    final markdown = _renderCardMarkdown(
      record: record,
      referencedAssets: referencedAssets,
    );
    prepared.add(
      _PreparedMarkdownFile(
        archivePath: 'entries/$fileName',
        content: markdown,
      ),
    );
  }
  return prepared;
}

Future<List<_PreparedMarkdownFile>> _collectKnowledgeFiles({
  required String pkmPath,
  required Set<String> referencedAssets,
}) async {
  final pkmDir = Directory(pkmPath);
  if (!await pkmDir.exists()) return const [];

  final files = <({String relativePosix, File file})>[];
  await for (final entity in pkmDir.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.relative(entity.path, from: pkmPath);
    if (_hasHiddenSegment(relative)) continue;
    if (p.extension(entity.path).toLowerCase() != '.md') continue;
    final relativePosix = p.split(relative).join('/');
    files.add((relativePosix: relativePosix, file: entity));
  }

  files.sort((a, b) => a.relativePosix.compareTo(b.relativePosix));

  final prepared = <_PreparedMarkdownFile>[];
  for (final item in files) {
    final rawContent = await item.file.readAsString();
    final segments = item.relativePosix.split('/');
    // knowledge/<subpath>: top-level knowledge/foo.md needs ../assets/,
    // knowledge/Projects/foo.md needs ../../assets/.
    final parentDepth = segments.length - 1;
    final assetPrefix = '${'../' * (parentDepth + 1)}assets/';
    final rewritten = _rewriteAssetLinks(
      rawContent,
      assetPrefix: assetPrefix,
      referencedAssets: referencedAssets,
    );
    prepared.add(
      _PreparedMarkdownFile(
        archivePath: 'knowledge/${item.relativePosix}',
        content: rewritten,
      ),
    );
  }
  return prepared;
}

Future<({int assetCount, int sizeBytes})> _writeMarkdownZipArchive({
  required String tempOutputPath,
  required List<_PreparedMarkdownFile> entries,
  required List<_PreparedMarkdownFile> knowledgeFiles,
  required String assetsPath,
  required Set<String> referencedAssets,
}) async {
  final encoder = ZipFileEncoder();
  var assetCount = 0;

  try {
    encoder.create(tempOutputPath, level: ZipFileEncoder.gzip);

    for (final entry in entries) {
      final bytes = utf8.encode(entry.content);
      encoder.addArchiveFile(
        ArchiveFile.bytes(entry.archivePath, bytes),
      );
    }

    for (final note in knowledgeFiles) {
      final bytes = utf8.encode(note.content);
      encoder.addArchiveFile(
        ArchiveFile.bytes(note.archivePath, bytes),
      );
    }

    final sortedAssets = referencedAssets.toList()..sort();
    final normalizedAssetsRoot = p.normalize(assetsPath);
    for (final fileName in sortedAssets) {
      final cleanName = _sanitizeAssetFileName(fileName);
      if (cleanName == null) continue;
      final absolutePath = p.normalize(p.join(normalizedAssetsRoot, cleanName));
      if (!p.isWithin(normalizedAssetsRoot, absolutePath)) continue;
      final assetFile = File(absolutePath);
      if (!await assetFile.exists()) continue;

      final ext = p.extension(cleanName).toLowerCase();
      final level = _storeWithoutCompressionExtensions.contains(ext)
          ? ZipFileEncoder.store
          : ZipFileEncoder.gzip;
      await encoder.addFile(assetFile, 'assets/$cleanName', level);
      assetCount += 1;
    }

    await encoder.close();
  } catch (_) {
    try {
      await encoder.close();
    } catch (_) {}
    final partial = File(tempOutputPath);
    if (await partial.exists()) {
      await partial.delete();
    }
    rethrow;
  }

  final sizeBytes = await File(tempOutputPath).length();
  return (assetCount: assetCount, sizeBytes: sizeBytes);
}

String _renderCardMarkdown({
  required _ParsedCardRecord record,
  required Set<String> referencedAssets,
}) {
  final card = record.card;
  final title = _resolveEntryTitle(card, record.effectiveDate);
  final location = _resolveEntryLocation(card);
  final dateIso = record.effectiveDate.toIso8601String();
  final tags = card.tags
      .map((tag) => tag.trim())
      .where((tag) => tag.isNotEmpty)
      .toList();

  final buffer = StringBuffer()
    ..writeln('---')
    ..writeln('date: ${_yamlQuote(dateIso)}')
    ..writeln('title: ${_yamlQuote(title)}');

  if (tags.isEmpty) {
    buffer.writeln('tags: []');
  } else {
    buffer.writeln('tags:');
    for (final tag in tags) {
      buffer.writeln('  - ${_yamlQuote(tag)}');
    }
  }

  if (location != null && location.isNotEmpty) {
    buffer.writeln('location: ${_yamlQuote(location)}');
  }
  if (record.factId.isNotEmpty) {
    buffer.writeln('fact_id: ${_yamlQuote(record.factId)}');
  }
  buffer
    ..writeln('---')
    ..writeln()
    ..writeln('# $title');

  const entryAssetPrefix = '../assets/';
  final bodyReferencedAssets = <String>{};
  final rawBody = _resolveEntryBody(card);
  if (rawBody.isNotEmpty) {
    final rewrittenBody = _rewriteAssetLinks(
      rawBody,
      assetPrefix: entryAssetPrefix,
      referencedAssets: bodyReferencedAssets,
    );
    referencedAssets.addAll(bodyReferencedAssets);
    buffer
      ..writeln()
      ..writeln(rewrittenBody);
  }

  final extraAttachmentLines = <String>[];
  for (final rawAsset in card.assets) {
    final trimmed = rawAsset.trim();
    if (trimmed.isEmpty) continue;

    final fileName = _extractSafeAssetFileName(trimmed);
    if (fileName == null) continue;
    referencedAssets.add(fileName);
    if (bodyReferencedAssets.contains(fileName)) continue;
    bodyReferencedAssets.add(fileName);

    if (_markdownFsLinkRegex.hasMatch(trimmed)) {
      extraAttachmentLines.add(
        _rewriteAssetLinks(
          trimmed,
          assetPrefix: entryAssetPrefix,
          referencedAssets: referencedAssets,
        ),
      );
    } else {
      extraAttachmentLines.add(
        _formatAssetMarkdownLink(fileName, assetPrefix: entryAssetPrefix),
      );
    }
  }

  if (extraAttachmentLines.isNotEmpty) {
    buffer.writeln();
    for (final line in extraAttachmentLines) {
      buffer.writeln(line);
    }
  }

  return '${buffer.toString().trimRight()}\n';
}

String _rewriteAssetLinks(
  String text, {
  required String assetPrefix,
  required Set<String> referencedAssets,
}) {
  var result = text.replaceAllMapped(_markdownFsLinkRegex, (match) {
    final rawName = match.group(1);
    final cleanName = _sanitizeAssetFileName(rawName);
    if (cleanName == null) return match.group(0)!;
    referencedAssets.add(cleanName);
    return '($assetPrefix${_encodeRelativeLinkPath(cleanName)})';
  });

  result = result.replaceAllMapped(_bareFsRefRegex, (match) {
    final rawName = match.group(1);
    final cleanName = _sanitizeAssetFileName(rawName);
    if (cleanName == null) return match.group(0)!;
    referencedAssets.add(cleanName);
    return '$assetPrefix${_encodeRelativeLinkPath(cleanName)}';
  });

  return result;
}

String _formatAssetMarkdownLink(
  String fileName, {
  required String assetPrefix,
}) {
  final encoded = _encodeRelativeLinkPath(fileName);
  final ext = p.extension(fileName).toLowerCase();
  if (AssetSafetyService.imageExtensions.contains(ext)) {
    return '![$fileName]($assetPrefix$encoded)';
  }
  return '[$fileName]($assetPrefix$encoded)';
}

String _encodeRelativeLinkPath(String fileName) {
  return fileName.replaceAll(' ', '%20');
}

String? _extractSafeAssetFileName(String reference) {
  final fromService = AssetReferenceService.extractFileNameFromReference(
    reference,
  );
  if (fromService != null) return _sanitizeAssetFileName(fromService);
  final mdMatch = _markdownFsLinkRegex.firstMatch(reference);
  if (mdMatch != null) return _sanitizeAssetFileName(mdMatch.group(1));
  if (reference.startsWith('fs://')) {
    return _sanitizeAssetFileName(reference.substring('fs://'.length));
  }
  return _sanitizeAssetFileName(reference);
}

String? _sanitizeAssetFileName(String? raw) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  if (p.isAbsolute(trimmed)) return null;
  if (trimmed.contains('/') || trimmed.contains('\\')) return null;
  final normalized = p.normalize(trimmed);
  if (normalized == '.' ||
      normalized == '..' ||
      normalized.startsWith('..') ||
      normalized != p.basename(normalized)) {
    return null;
  }
  return normalized;
}

String _resolveEntryTitle(CardData card, DateTime date) {
  final title = card.title?.trim();
  if (title != null && title.isNotEmpty) return title;

  for (final config in card.uiConfigs) {
    final candidate = config.data['title']?.toString().trim();
    if (candidate != null && candidate.isNotEmpty) return candidate;
  }

  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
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
  final match = _factIdRegex.firstMatch(factId);
  if (match != null) {
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }
  return DateTime.fromMillisecondsSinceEpoch(0);
}

String _allocateEntryFileName(
  _ParsedCardRecord record,
  Set<String> usedNames,
) {
  final match = _factIdRegex.firstMatch(record.factId);
  String baseStem;
  if (match != null) {
    baseStem =
        '${match.group(1)}-${match.group(2)}-${match.group(3)}_ts_${match.group(4)}';
  } else {
    final d = record.effectiveDate;
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final safeStem = record.fallbackFileStem
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    baseStem = safeStem.isEmpty ? '$y-$m-$day' : '$y-$m-${day}_$safeStem';
  }

  var candidate = '$baseStem.md';
  var suffix = 2;
  while (!usedNames.add(candidate)) {
    candidate = '${baseStem}_$suffix.md';
    suffix += 1;
  }
  return candidate;
}

String? _factIdFromCardPath(String cardFilePath) {
  final parts = p.split(cardFilePath);
  if (parts.length < 3) return null;
  final year = parts[parts.length - 3];
  final month = parts[parts.length - 2];
  if (!_digitsOnlyRegex.hasMatch(year) || !_digitsOnlyRegex.hasMatch(month)) {
    return null;
  }
  final dayTs = p.basenameWithoutExtension(parts.last);
  final separator = dayTs.indexOf('_');
  if (separator <= 0) return null;
  final day = dayTs.substring(0, separator);
  final tsPart = dayTs.substring(separator + 1);
  if (!_digitsOnlyRegex.hasMatch(day) || !tsPart.startsWith('ts_')) {
    return null;
  }
  return '$year/$month/$day.md#$tsPart';
}

bool _hasHiddenSegment(String relativePath) {
  return p.split(relativePath).any((segment) => segment.startsWith('.'));
}

String _yamlQuote(String value) {
  final escaped = value
      .replaceAll('\\', '\\\\')
      .replaceAll('"', '\\"')
      .replaceAll('\r', '\\r')
      .replaceAll('\n', '\\n')
      .replaceAll('\t', '\\t');
  return '"$escaped"';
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
