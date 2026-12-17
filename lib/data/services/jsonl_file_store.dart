import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:memex/utils/logger.dart';

/// Low-level primitives for append-only JSONL stores.
///
/// Writers always append complete UTF-8 lines. Readers tolerate a process
/// dying during the final append by truncating only the unterminated tail.
/// Higher-level stores remain responsible for schema validation and locking.
class JsonlFileStore {
  JsonlFileStore({String loggerName = 'JsonlFileStore'})
      : _logger = getLogger(loggerName);

  final Logger _logger;

  Future<JsonlAppendResult> append(
    File file,
    List<Map<String, dynamic>> objects,
  ) async {
    if (objects.isEmpty) {
      final length = await file.exists() ? await file.length() : 0;
      return JsonlAppendResult(startOffset: length, endOffset: length);
    }
    await file.parent.create(recursive: true);
    final startOffset = await file.exists() ? await file.length() : 0;
    final bytes = utf8.encode('${objects.map(jsonEncode).join('\n')}\n');
    await file.writeAsBytes(bytes, mode: FileMode.append, flush: true);
    return JsonlAppendResult(
      startOffset: startOffset,
      endOffset: startOffset + bytes.length,
    );
  }

  Future<List<Map<String, dynamic>>> readAllRecoveringTail(File file) async {
    if (!await file.exists()) return const [];
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return const [];

    final result = <Map<String, dynamic>>[];
    var lineStart = 0;
    var lastValidOffset = 0;

    Future<void> decodeLine(int lineEnd, {required bool terminated}) async {
      final endOffset = terminated ? lineEnd + 1 : lineEnd;
      try {
        final text = utf8.decode(bytes.sublist(lineStart, lineEnd));
        if (text.trim().isEmpty) {
          lastValidOffset = endOffset;
          return;
        }
        final decoded = jsonDecode(text);
        if (decoded is! Map) {
          throw const FormatException('JSONL row is not an object');
        }
        result.add(Map<String, dynamic>.from(decoded));
        lastValidOffset = endOffset;
      } catch (error) {
        if (!terminated) {
          _logger.warning('Truncating incomplete JSONL tail in ${file.path}');
          await file.writeAsBytes(
            bytes.sublist(0, lastValidOffset),
            flush: true,
          );
          return;
        }
        _logger.warning('Skipping malformed JSONL row in ${file.path}: $error');
        lastValidOffset = endOffset;
      }
    }

    for (var index = 0; index < bytes.length; index++) {
      if (bytes[index] != 0x0A) continue;
      await decodeLine(index, terminated: true);
      lineStart = index + 1;
    }
    if (lineStart < bytes.length) {
      await decodeLine(bytes.length, terminated: false);
    }
    return result;
  }

  /// Reads the committed JSON object beginning at [startOffset].
  ///
  /// This is intended for small derived indexes that point into the JSONL
  /// file. The row remains authoritative: a stale or invalid pointer returns
  /// `null` instead of supplying a second copy of the object.
  Future<Map<String, dynamic>?> readObjectAt(
    File file,
    int startOffset,
  ) async {
    if (startOffset < 0 || !await file.exists()) return null;
    final length = await file.length();
    if (startOffset >= length) return null;

    final handle = await file.open();
    final bytes = <int>[];
    var terminated = false;
    try {
      await handle.setPosition(startOffset);
      while (startOffset + bytes.length < length) {
        final chunk = await handle.read(
          math.min(8192, length - startOffset - bytes.length),
        );
        if (chunk.isEmpty) break;
        final newline = chunk.indexOf(0x0A);
        if (newline >= 0) {
          bytes.addAll(chunk.sublist(0, newline));
          terminated = true;
          break;
        }
        bytes.addAll(chunk);
      }
    } finally {
      await handle.close();
    }
    return terminated ? _decodeObject(bytes) : null;
  }

  /// Finds the last committed row matching [predicate].
  ///
  /// This scans the file and is reserved for recovery after a process dies
  /// between appending a row and updating its derived index.
  Future<JsonlLocatedObject?> findLastObject(
    File file,
    bool Function(Map<String, dynamic> object) predicate,
  ) async {
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    JsonlLocatedObject? match;
    var lineStart = 0;
    for (var index = 0; index < bytes.length; index++) {
      if (bytes[index] != 0x0A) continue;
      final object = _decodeObject(bytes.sublist(lineStart, index));
      if (object != null && predicate(object)) {
        match = JsonlLocatedObject(
          startOffset: lineStart,
          value: object,
        );
      }
      lineStart = index + 1;
    }
    return match;
  }

  Map<String, dynamic>? _decodeObject(List<int> bytes) {
    if (bytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  static const int backwardReadChunkSize = 65536;

  /// Scans lines backwards from [beforeOffset] (or EOF), invoking [onLine]
  /// with each completed line's exact UTF-8 start byte offset and raw bytes
  /// (excluding the trailing LF `0x0A`).
  ///
  /// Scanning stops immediately when [onLine] returns `false` or offset `0`
  /// is reached. When [ignoreUnterminatedTailAtEof] is `true` and scanning
  /// starts at EOF, any trailing bytes after the last `0x0A` are ignored.
  Future<void> scanLinesBackwards(
    File file, {
    int? beforeOffset,
    bool ignoreUnterminatedTailAtEof = false,
    required bool Function(int startOffset, List<int> lineBytes) onLine,
  }) async {
    if (!await file.exists()) return;
    final length = await file.length();
    final endExclusive = beforeOffset == null
        ? length
        : math.max(0, math.min(length, beforeOffset));
    if (endExclusive <= 0) return;

    final buffer = Uint8List(math.min(backwardReadChunkSize, endExclusive));
    final carryChunks = <Uint8List>[];
    var carryLength = 0;
    var droppingUnterminatedTail =
        ignoreUnterminatedTailAtEof && endExclusive == length;
    var position = endExclusive;
    var keepScanning = true;

    List<int> assembleLine(Uint8List chunk, int start, int end) {
      final segmentLength = end - start;
      if (carryLength == 0) {
        return Uint8List.sublistView(chunk, start, end);
      }
      final combined = Uint8List(segmentLength + carryLength);
      if (segmentLength > 0) {
        combined.setRange(0, segmentLength, chunk, start);
      }
      var writeOffset = segmentLength;
      for (var index = carryChunks.length - 1; index >= 0; index--) {
        final part = carryChunks[index];
        combined.setRange(writeOffset, writeOffset + part.length, part);
        writeOffset += part.length;
      }
      carryChunks.clear();
      carryLength = 0;
      return combined;
    }

    final handle = await file.open();
    try {
      while (position > 0 && keepScanning) {
        final readSize = math.min(buffer.length, position);
        position -= readSize;
        await handle.setPosition(position);

        var bytesRead = 0;
        while (bytesRead < readSize) {
          final n = await handle.readInto(buffer, bytesRead, readSize);
          if (n <= 0) break;
          bytesRead += n;
        }
        if (bytesRead == 0) break;

        var segmentEnd = bytesRead;
        for (var i = bytesRead - 1; i >= 0; i--) {
          if (buffer[i] != 0x0A) continue;
          if (droppingUnterminatedTail) {
            droppingUnterminatedTail = false;
            carryChunks.clear();
            carryLength = 0;
            segmentEnd = i;
            continue;
          }
          final lineStart = i + 1;
          if (segmentEnd > lineStart || carryLength > 0) {
            final lineBytes = assembleLine(buffer, lineStart, segmentEnd);
            keepScanning = onLine(position + lineStart, lineBytes);
            if (!keepScanning) break;
          }
          segmentEnd = i;
        }

        if (!keepScanning) break;
        if (!droppingUnterminatedTail && segmentEnd > 0) {
          carryChunks.add(buffer.sublist(0, segmentEnd));
          carryLength += segmentEnd;
        }
      }

      if (keepScanning &&
          position == 0 &&
          !droppingUnterminatedTail &&
          carryLength > 0) {
        final combined = Uint8List(carryLength);
        var writeOffset = 0;
        for (var index = carryChunks.length - 1; index >= 0; index--) {
          final part = carryChunks[index];
          combined.setRange(writeOffset, writeOffset + part.length, part);
          writeOffset += part.length;
        }
        onLine(0, combined);
      }
    } finally {
      await handle.close();
    }
  }

  /// Reads at most [limit] JSONL rows backwards from [beforeOffset].
  ///
  /// The cursor is a UTF-8 byte offset and therefore remains independent of
  /// Dart string length and multi-byte characters.
  Future<JsonlPage> readPageBefore(
    File file, {
    required int limit,
    int? beforeOffset,
  }) async {
    if (limit <= 0) return JsonlPage.empty;

    final collected = <_DecodedLine>[];
    await scanLinesBackwards(
      file,
      beforeOffset: beforeOffset,
      // Writers terminate every committed row with a newline. Ignore an
      // incomplete final row here; readAllRecoveringTail owns physical repair.
      ignoreUnterminatedTailAtEof: true,
      onLine: (startOffset, lineBytes) {
        if (lineBytes.isEmpty) return true;
        try {
          final decoded = jsonDecode(utf8.decode(lineBytes));
          if (decoded is Map) {
            collected.add(
              _DecodedLine(
                startOffset: startOffset,
                value: Map<String, dynamic>.from(decoded),
              ),
            );
          }
        } catch (error) {
          _logger.warning('Skipping malformed JSONL page row: $error');
        }
        return collected.length < limit;
      },
    );

    if (collected.isEmpty) return JsonlPage.empty;
    final firstOffset = collected.last.startOffset;
    return JsonlPage(
      rows:
          collected.reversed.map((line) => line.value).toList(growable: false),
      olderOffset: firstOffset == 0 ? null : firstOffset,
    );
  }
}

class JsonlAppendResult {
  const JsonlAppendResult({
    required this.startOffset,
    required this.endOffset,
  });

  final int startOffset;
  final int endOffset;
}

class JsonlPage {
  const JsonlPage({required this.rows, required this.olderOffset});

  static const empty = JsonlPage(rows: [], olderOffset: null);

  final List<Map<String, dynamic>> rows;
  final int? olderOffset;
}

class JsonlLocatedObject {
  const JsonlLocatedObject({required this.startOffset, required this.value});

  final int startOffset;
  final Map<String, dynamic> value;
}

class _DecodedLine {
  const _DecodedLine({required this.startOffset, required this.value});

  final int startOffset;
  final Map<String, dynamic> value;
}
