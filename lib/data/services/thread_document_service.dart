import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show min;

import 'package:memex/data/services/asset_reference_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/document_chart_renderer.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/session_report_export_service.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/session_report_export.dart';
import 'package:memex/domain/models/thread_document.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;

/// Stores F10 documents as `<id>/document.json`. Writes go to a temporary file
/// and are renamed, a version is only ever appended, and edits on the same
/// document run one at a time so a stale edit is detected, not overwritten.
class ThreadDocumentService {
  ThreadDocumentService({
    FileSystemService? files,
    Future<ReportExportFonts> Function()? loadFonts,
  })  : _files = files ?? FileSystemService.instance,
        _loadFonts = loadFonts ?? loadReportExportFonts;

  final FileSystemService _files;
  final Future<ReportExportFonts> Function() _loadFonts;
  final _logger = getLogger('ThreadDocumentService');
  static final _locks = <String, Future<void>>{};
  static const _indexFileName = 'index.json';
  static const _maxConcurrency = 16;
  static var _tempCounter = 0;

  Directory _dir(String userId, String id) {
    if (!_isValidDocumentId(id)) {
      throw ArgumentError.value(id, 'id', 'invalid document id');
    }
    return Directory(p.join(_files.getThreadDocumentsPath(userId), id));
  }

  File _indexFile(String userId) =>
      File(p.join(_files.getThreadDocumentsPath(userId), _indexFileName));

  Future<T> _exclusive<T>(String key, Future<T> Function() action) async {
    final previous = _locks[key] ?? Future<void>.value();
    final done = previous.then((_) => action());
    _locks[key] = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<ThreadDocument?> load(String userId, String id) async {
    final file = File(p.join(_dir(userId, id).path, 'document.json'));
    if (!await file.exists()) return null;
    try {
      return ThreadDocument.fromJson(jsonDecode(await file.readAsString()));
    } on FormatException catch (e, st) {
      _logger.severe('Unreadable document $id', e, st);
      final bad = File(
        '${file.path}.corrupt-${DateTime.now().microsecondsSinceEpoch}',
      );
      await file.rename(bad.path);
      return null;
    }
  }

  Future<List<ThreadDocument>> listAll(String userId) async {
    final root = Directory(_files.getThreadDocumentsPath(userId));
    if (!await root.exists()) return const [];
    final scanned = await _scanInBackground(root.path);
    return scanned.documents;
  }

  Future<List<ThreadDocument>> listForCard(
    String userId,
    String cardId,
  ) async {
    final index = await _loadOrRebuildIndex(userId);
    final matchingIds = [
      for (final entry in index.entries)
        if (entry.value.cardId == cardId) entry.key,
    ];
    if (matchingIds.isEmpty) return const [];

    var missingAny = false;
    final loaded = await _mapWithConcurrency(
      matchingIds,
      _maxConcurrency,
      (id) async {
        final doc = await load(userId, id);
        if (doc == null) {
          missingAny = true;
          return null;
        }
        return doc;
      },
    );
    if (missingAny) {
      await _rebuildIndexLocked(userId);
    }

    final docs = [
      for (final doc in loaded)
        if (doc != null && doc.cardId == cardId) doc,
    ];
    docs.sort(_compareDocuments);
    return docs;
  }

  /// Creates the first version. A repeated [requestId] (a retry after a
  /// restart) returns the document already made instead of a second one.
  Future<ThreadDocument> create({
    required String userId,
    required String requestId,
    required String cardId,
    required String title,
    required String content,
    required DateTime now,
    String? instruction,
    List<String> sourceCommentIds = const [],
    List<String> warnings = const [],
  }) {
    return _exclusive('$userId/create', () async {
      final index = await _loadOrRebuildIndex(userId);
      final existingId = _findDocumentIdByRequestId(index, requestId);
      if (existingId != null) {
        final existing = await load(userId, existingId);
        if (existing != null && existing.requestId == requestId) {
          return existing;
        }
        final rebuilt = await _rebuildIndexLocked(userId);
        final rebuiltId = _findDocumentIdByRequestId(rebuilt, requestId);
        if (rebuiltId != null) {
          final doc = await load(userId, rebuiltId);
          if (doc != null && doc.requestId == requestId) return doc;
        }
      }
      final doc = ThreadDocument(
        id: 'doc_${now.microsecondsSinceEpoch}',
        requestId: requestId,
        cardId: cardId,
        title: title,
        createdAt: now.toIso8601String(),
        versions: [
          DocumentVersion(
            number: 1,
            author: DocumentAuthor.model,
            content: content,
            createdAt: now.toIso8601String(),
            instruction: instruction,
            sourceCommentIds: sourceCommentIds,
            warnings: warnings,
          ),
        ],
      );
      await _write(userId, doc);
      await _upsertIndexEntry(userId, doc);
      return doc;
    });
  }

  /// Appends a version made from [expectedLatest]. If another edit got there
  /// first, nothing is written and [StaleDocumentEdit] is thrown.
  Future<ThreadDocument> addVersion({
    required String userId,
    required String id,
    required int expectedLatest,
    required DocumentAuthor author,
    required String content,
    required DateTime now,
    String? instruction,
    List<String> sourceCommentIds = const [],
    List<String> warnings = const [],
  }) {
    return _exclusive('$userId/$id', () async {
      final doc = await load(userId, id);
      if (doc == null) throw StateError('document missing');
      if (doc.latest.number != expectedLatest) {
        throw StaleDocumentEdit(expectedLatest, doc.latest.number);
      }
      final next = doc.withVersion(
        DocumentVersion(
          number: expectedLatest + 1,
          author: author,
          content: content,
          createdAt: now.toIso8601String(),
          instruction: instruction,
          sourceCommentIds: sourceCommentIds,
          warnings: warnings,
        ),
      );
      await _write(userId, next);
      return next;
    });
  }

  /// A manual edit, saved as the user's version with its photos checked
  /// against the record and the earlier warnings that still apply.
  Future<ThreadDocument> addUserEdit({
    required String userId,
    required String id,
    required int expectedLatest,
    required String content,
    required DateTime now,
  }) async {
    final doc = await load(userId, id);
    // Saved versions never change, so reading the base outside the lock is safe;
    // addVersion still refuses the edit if the latest moved on.
    final base = doc?.version(expectedLatest);
    final card = doc == null ? null : await _readCard(userId, doc.cardId);
    return addVersion(
      userId: userId,
      id: id,
      expectedLatest: expectedLatest,
      author: DocumentAuthor.user,
      content: content,
      now: now,
      warnings: userEditWarnings(
        content,
        previous: base?.warnings ?? const [],
        recordImages: card == null
            ? const {}
            : (await recordPhotos(userId, card)).toSet(),
      ),
    );
  }

  /// The record was deleted but the user kept the documents.
  Future<void> markOriginDeleted(String userId, String cardId) async {
    for (final doc in await listForCard(userId, cardId)) {
      await _exclusive('$userId/${doc.id}', () async {
        final fresh = await load(userId, doc.id);
        if (fresh != null) await _write(userId, fresh.withOriginDeleted());
      });
    }
  }

  /// The record is being deleted: keep its documents (marked as orphaned) or
  /// delete them with it.
  Future<void> resolveOrigin(
    String userId,
    String cardId, {
    required bool keep,
  }) async {
    if (keep) return markOriginDeleted(userId, cardId);
    for (final doc in await listForCard(userId, cardId)) {
      await delete(userId, doc.id);
    }
  }

  Future<void> delete(String userId, String id) =>
      _exclusive('$userId/$id', () async {
        final dir = _dir(userId, id);
        if (await dir.exists()) await dir.delete(recursive: true);
        await _removeIndexEntry(userId, id);
      });

  /// The document text with its charts and record photos drawn in.
  ///
  /// With [cardId], a `[c:ID]` citation reads as who said it instead of the
  /// raw comment id; the stored version keeps the id. Only photos that record
  /// holds are drawn; any other image block stays as written.
  Future<String> render(
    String userId,
    String markdown, {
    String? cardId,
  }) async {
    final card = await _readCard(userId, cardId);
    final photos = card == null
        ? const <String>{}
        : {for (final f in await recordPhotos(userId, card)) p.normalize(f)};
    return expandDocument(
      await _nameCitations(userId, card, markdown),
      readImage: (asset) async => photos.contains(p.normalize(asset))
          ? _files.readUserImageAssetBytes(userId: userId, relativePath: asset)
          : null,
    );
  }

  /// Null when there is no record or it cannot be read.
  Future<CardData?> _readCard(String userId, String? cardId) async {
    if (cardId == null) return null;
    try {
      return await _files.readCardFile(userId, cardId);
    } catch (_) {
      return null;
    }
  }

  /// Photos of the record a document may place, as paths inside the user's
  /// assets. A card holds `![image](fs://name.jpg)` markers; a plain relative
  /// path is accepted too.
  Future<List<String>> recordPhotos(String userId, CardData card) async {
    const photoExtensions = {'.jpg', '.jpeg', '.png'};
    final found = <String>[];
    for (final entry in card.assets) {
      final ref = await AssetReferenceService.resolveExisting(
        userId: userId,
        reference: entry,
      );
      final path = ref != null && ref.type == AssetReferenceType.image
          ? _files.toRelativePath(ref.absolutePath)
          : entry;
      if (photoExtensions.contains(p.extension(path).toLowerCase()) &&
          await _files.isUserImageAsset(userId: userId, relativePath: path)) {
        found.add(path);
      }
    }
    return found;
  }

  /// An id the record does not hold stays as written, so a citation the
  /// sources cannot back is still visible as one.
  Future<String> _nameCitations(
    String userId,
    CardData? card,
    String markdown,
  ) async {
    // A record that cannot be read leaves the ids as written.
    if (card == null || !markdown.contains('[c:')) return markdown;
    var names = <String, String>{};
    try {
      names = {
        for (final c
            in await CharacterService.instance.getAllCharacters(userId))
          c.id: c.name,
      };
    } catch (_) {} // no character list: the id of the persona is shown
    final byId = {for (final c in card.comments) c.id: c};
    return markdown.replaceAllMapped(RegExp(r'\[c:([^\]]+)\]'), (m) {
      final c = byId[m[1]!.trim()];
      if (c == null) return m[0]!;
      if (!c.isAi) return '[${UserStorage.l10n.documentCitationYou}]';
      final who = names[c.characterId] ?? c.characterId ?? 'IA';
      return '[${UserStorage.l10n.documentCitationFrom(who)}]';
    });
  }

  ExportMeta _exportMeta(String createdAt, int version, {bool draft = false}) {
    final pt = UserStorage.localeNotifier.value.languageCode == 'pt';
    final at = DateTime.tryParse(createdAt)?.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return ExportMeta(
      kindLabel: pt ? 'Documento' : 'Document',
      date: at == null
          ? null
          : pt
              ? '${two(at.day)}/${two(at.month)}/${at.year}'
              : '${at.year}-${two(at.month)}-${two(at.day)}',
      version: pt ? 'versão $version' : 'version $version',
      draftLabel: draft ? (pt ? 'Rascunho' : 'Draft') : null,
    );
  }

  /// Writes one version in Markdown, PDF or DOCX. The same text goes to every
  /// format, and an older version can be exported as long as it is named.
  Future<File> export({
    required String userId,
    required String id,
    required int version,
    required ReportExportFormat format,
    bool draft = false,
  }) async {
    final doc = await load(userId, id);
    final v = doc?.version(version);
    if (doc == null || v == null) throw StateError('version missing');
    final bytes = await exportMarkdownBytes(
      markdown: await render(userId, v.content, cardId: doc.cardId),
      format: format,
      fonts: format == ReportExportFormat.pdf ? await _loadFonts() : null,
      languageCode: UserStorage.localeNotifier.value.languageCode,
      meta: _exportMeta(v.createdAt, version, draft: draft),
    );
    final ext = const {
      ReportExportFormat.markdown: 'md',
      ReportExportFormat.pdf: 'pdf',
      ReportExportFormat.docx: 'docx',
    }[format]!;
    // Named after the document so the copy a user finds in Downloads says what it is.
    var name = doc.title.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    if (name.length > 60) name = name.substring(0, 60);
    if (name.isEmpty) name = 'documento';
    final file = File(
      p.join(_dir(userId, id).path, 'exports', '$name-v$version.$ext'),
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<void> _write(String userId, ThreadDocument doc) async {
    final dir = _dir(userId, doc.id);
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'document.json'));
    final temp =
        File('${file.path}.tmp-${DateTime.now().microsecondsSinceEpoch}');
    await temp.writeAsString(doc.toJsonString(), flush: true);
    await temp.rename(file.path);
  }

  String? _findDocumentIdByRequestId(
    Map<String, _ThreadDocumentIndexEntry> index,
    String requestId,
  ) {
    for (final entry in index.entries) {
      if (entry.value.requestId == requestId) return entry.key;
    }
    return null;
  }

  Future<Map<String, _ThreadDocumentIndexEntry>> _loadOrRebuildIndex(
    String userId,
  ) async {
    final root = Directory(_files.getThreadDocumentsPath(userId));
    if (!await root.exists()) return const {};
    final existing = await _tryReadIndexFile(_indexFile(userId));
    if (existing != null) return existing;

    return _exclusive('$userId/index', () async {
      if (!await root.exists()) return const {};
      final rechecked = await _tryReadIndexFile(_indexFile(userId));
      if (rechecked != null) return rechecked;
      return _rebuildIndexUnlocked(userId);
    });
  }

  Future<Map<String, _ThreadDocumentIndexEntry>> _rebuildIndexLocked(
    String userId,
  ) =>
      _exclusive('$userId/index', () => _rebuildIndexUnlocked(userId));

  Future<Map<String, _ThreadDocumentIndexEntry>> _rebuildIndexUnlocked(
    String userId,
  ) async {
    final root = Directory(_files.getThreadDocumentsPath(userId));
    if (!await root.exists()) return const {};
    final scanned = await _scanInBackground(root.path);
    final entries = <String, _ThreadDocumentIndexEntry>{
      for (final doc in scanned.documents)
        doc.id: _ThreadDocumentIndexEntry.fromDocument(doc),
    };
    await _writeIndexFile(userId, entries);
    return entries;
  }

  Future<void> _upsertIndexEntry(String userId, ThreadDocument doc) =>
      _exclusive('$userId/index', () async {
        final existing = await _tryReadIndexFile(_indexFile(userId));
        final entries = existing != null
            ? Map<String, _ThreadDocumentIndexEntry>.of(existing)
            : Map<String, _ThreadDocumentIndexEntry>.of(
                await _rebuildIndexUnlocked(userId),
              );
        entries[doc.id] = _ThreadDocumentIndexEntry.fromDocument(doc);
        await _writeIndexFile(userId, entries);
      });

  Future<void> _removeIndexEntry(String userId, String id) =>
      _exclusive('$userId/index', () async {
        final root = Directory(_files.getThreadDocumentsPath(userId));
        if (!await root.exists()) return;
        final indexFile = _indexFile(userId);
        if (!await indexFile.exists()) return;
        final existing = await _tryReadIndexFile(indexFile);
        if (existing == null) {
          await _rebuildIndexUnlocked(userId);
          return;
        }
        final updated = Map<String, _ThreadDocumentIndexEntry>.of(existing);
        if (updated.remove(id) != null) {
          await _writeIndexFile(userId, updated);
        }
      });

  Future<Map<String, _ThreadDocumentIndexEntry>?> _tryReadIndexFile(
    File file,
  ) async {
    if (!await file.exists()) return null;
    try {
      return _parseIndex(await file.readAsString());
    } on FormatException catch (e, st) {
      _logger.warning('Corrupt thread document index, rebuilding', e, st);
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _writeIndexFile(
    String userId,
    Map<String, _ThreadDocumentIndexEntry> entries,
  ) async {
    final file = _indexFile(userId);
    await file.parent.create(recursive: true);
    final temp = File(
      '${file.path}.tmp-${DateTime.now().microsecondsSinceEpoch}-${_tempCounter++}',
    );
    final encoded = jsonEncode({
      for (final entry in entries.entries) entry.key: entry.value.toJson(),
    });
    await temp.writeAsString(encoded, flush: true);
    await temp.rename(file.path);
  }

  Future<_ScannedThreadDocuments> _scanInBackground(String rootPath) async {
    final scanned = await Isolate.run(() => _scanDocumentsInIsolate(rootPath));
    for (final corrupt in scanned.corrupt) {
      _logger.severe('Unreadable document ${corrupt.id}', corrupt.error);
    }
    return scanned;
  }
}

class _ThreadDocumentIndexEntry {
  const _ThreadDocumentIndexEntry({
    required this.cardId,
    required this.requestId,
    required this.createdAt,
  });

  factory _ThreadDocumentIndexEntry.fromDocument(ThreadDocument doc) =>
      _ThreadDocumentIndexEntry(
        cardId: doc.cardId,
        requestId: doc.requestId,
        createdAt: doc.createdAt,
      );

  final String cardId;
  final String requestId;
  final String createdAt;

  Map<String, String> toJson() => {
        'card_id': cardId,
        'request_id': requestId,
        'created_at': createdAt,
      };

  static _ThreadDocumentIndexEntry fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('index entry is not an object');
    }
    final cardId = raw['card_id'];
    final requestId = raw['request_id'];
    final createdAt = raw['created_at'];
    if (cardId is! String || requestId is! String || createdAt is! String) {
      throw const FormatException('index entry has invalid fields');
    }
    return _ThreadDocumentIndexEntry(
      cardId: cardId,
      requestId: requestId,
      createdAt: createdAt,
    );
  }
}

typedef _CorruptThreadDocument = ({String id, String error});

typedef _ScannedThreadDocuments = ({
  List<ThreadDocument> documents,
  List<_CorruptThreadDocument> corrupt,
});

bool _isValidDocumentId(String id) =>
    id.isNotEmpty &&
    !id.contains('/') &&
    !id.contains('\\') &&
    !id.startsWith('.');

int _compareDocuments(ThreadDocument a, ThreadDocument b) {
  final byDate = a.createdAt.compareTo(b.createdAt);
  if (byDate != 0) return byDate;
  return a.id.compareTo(b.id);
}

Map<String, _ThreadDocumentIndexEntry> _parseIndex(String content) {
  final decoded = jsonDecode(content);
  if (decoded is! Map) {
    throw const FormatException('index root is not an object');
  }
  final entries = <String, _ThreadDocumentIndexEntry>{};
  for (final entry in decoded.entries) {
    final key = entry.key;
    if (key is! String || !_isValidDocumentId(key)) {
      throw const FormatException('index contains invalid document id');
    }
    entries[key] = _ThreadDocumentIndexEntry.fromJson(entry.value);
  }
  return entries;
}

Future<List<R>> _mapWithConcurrency<T, R>(
  List<T> items,
  int maxConcurrency,
  Future<R> Function(T item) task,
) async {
  if (items.isEmpty) return <R>[];
  final workerCount = min(maxConcurrency, items.length);
  final results = List<R?>.filled(items.length, null);
  var nextIndex = 0;

  Future<void> worker() async {
    while (true) {
      final index = nextIndex++;
      if (index >= items.length) return;
      results[index] = await task(items[index]);
    }
  }

  await Future.wait([for (var i = 0; i < workerCount; i++) worker()]);
  return [for (final r in results) r as R];
}

Future<_ScannedThreadDocuments> _scanDocumentsInIsolate(
  String rootPath,
) async {
  final root = Directory(rootPath);
  if (!await root.exists()) {
    return (
      documents: const <ThreadDocument>[],
      corrupt: const <_CorruptThreadDocument>[],
    );
  }
  final dirs = <Directory>[];
  await for (final entity in root.list()) {
    if (entity is! Directory) continue;
    if (!_isValidDocumentId(p.basename(entity.path))) continue;
    dirs.add(entity);
  }
  if (dirs.isEmpty) {
    return (
      documents: const <ThreadDocument>[],
      corrupt: const <_CorruptThreadDocument>[],
    );
  }

  final corrupt = <_CorruptThreadDocument>[];
  final loaded = await _mapWithConcurrency<Directory, ThreadDocument?>(
    dirs,
    ThreadDocumentService._maxConcurrency,
    (dir) async {
      final id = p.basename(dir.path);
      final file = File(p.join(dir.path, 'document.json'));
      if (!await file.exists()) return null;
      try {
        return ThreadDocument.fromJson(jsonDecode(await file.readAsString()));
      } on FormatException catch (e) {
        final bad = File(
          '${file.path}.corrupt-${DateTime.now().microsecondsSinceEpoch}',
        );
        try {
          await file.rename(bad.path);
        } on FileSystemException {
          // Best-effort quarantine if the file disappeared concurrently.
        }
        corrupt.add((id: id, error: e.toString()));
        return null;
      }
    },
  );

  final docs = [
    for (final d in loaded)
      if (d != null) d
  ];
  docs.sort(_compareDocuments);
  return (documents: docs, corrupt: corrupt);
}
