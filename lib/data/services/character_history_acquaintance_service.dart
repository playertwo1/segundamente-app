import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/db/daos/search_dao.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/character_history.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/logger.dart';

final _logger = getLogger('CharacterHistoryAcquaintanceService');
const int _cardReadBatchSize = 16;

Future<CharacterHistoryPage> _browseMomentsInWorker(
  String dataRoot,
  String userId,
  int page,
  int pageSize,
) {
  final fileSystem = FileSystemService.detached(dataRoot: dataRoot);
  return _browseMomentsOnCurrentIsolate(
    fileSystem: fileSystem,
    userId: userId,
    page: page,
    pageSize: pageSize,
  );
}

Future<CharacterHistoryPage> _browseMomentsOnCurrentIsolate({
  required FileSystemService fileSystem,
  required String userId,
  required int page,
  required int pageSize,
}) async {
  final files = await fileSystem.listAllCardFiles(userId);
  final start = (page - 1) * pageSize;
  if (start >= files.length) {
    return CharacterHistoryPage(
      page: page,
      pageSize: pageSize,
      total: files.length,
      moments: const [],
    );
  }

  final pageFiles = <String>[];
  for (final file in files.skip(start).take(pageSize)) {
    if (fileSystem.factIdFromCardPath(file) == null) continue;
    pageFiles.add(file);
  }

  final moments = <CharacterHistoryMoment>[];
  for (var i = 0; i < pageFiles.length; i += _cardReadBatchSize) {
    final end = (i + _cardReadBatchSize < pageFiles.length)
        ? i + _cardReadBatchSize
        : pageFiles.length;
    final batch = pageFiles.sublist(i, end);
    final cards = await Future.wait(
      batch.map(fileSystem.readCardFileAtPath),
    );
    for (final card in cards) {
      if (card == null ||
          card.deleted == true ||
          _contentOfCard(card).isEmpty) {
        continue;
      }
      moments.add(_toMomentFromCard(card));
    }
  }
  return CharacterHistoryPage(
    page: page,
    pageSize: pageSize,
    total: files.length,
    moments: moments,
  );
}

Future<List<CharacterHistoryMoment>> _searchMomentsInWorker(
  String dataRoot,
  String userId,
  List<String> candidateFactIds,
  String normalizedQuery,
  int limit,
) {
  final fileSystem = FileSystemService.detached(dataRoot: dataRoot);
  return _searchMomentsOnCurrentIsolate(
    fileSystem: fileSystem,
    userId: userId,
    candidateFactIds: candidateFactIds,
    normalizedQuery: normalizedQuery,
    limit: limit,
  );
}

Future<List<CharacterHistoryMoment>> _searchMomentsOnCurrentIsolate({
  required FileSystemService fileSystem,
  required String userId,
  required List<String> candidateFactIds,
  required String normalizedQuery,
  required int limit,
}) async {
  final results = <CharacterHistoryMoment>[];
  final checkedFactIds = <String>{};
  final matchedFactIds = <String>{};

  // Phase 1: Verify card_fts candidates with bounded concurrent disk reads.
  if (candidateFactIds.isNotEmpty) {
    final candidateEntries = <(String, String)>[];
    for (final factId in candidateFactIds) {
      if (!checkedFactIds.add(factId)) continue;
      try {
        candidateEntries.add((factId, fileSystem.getCardPath(userId, factId)));
      } on ArgumentError {
        continue;
      }
    }

    for (var i = 0; i < candidateEntries.length; i += _cardReadBatchSize) {
      final end = (i + _cardReadBatchSize < candidateEntries.length)
          ? i + _cardReadBatchSize
          : candidateEntries.length;
      final batch = candidateEntries.sublist(i, end);
      final cards = await Future.wait(
        batch.map((entry) => fileSystem.readCardFileAtPath(entry.$2)),
      );
      for (final card in cards) {
        if (card == null) continue;
        checkedFactIds.add(card.factId);
        if (card.deleted == true) continue;
        if (_matchesQuery(card, normalizedQuery) &&
            matchedFactIds.add(card.factId)) {
          results.add(_toMomentFromCard(card));
          if (results.length >= limit) {
            return results;
          }
        }
      }
    }
  }

  // Phase 2: Fall back to a 16-way batched vault scan when FTS is unavailable
  // or yields fewer than `limit` verified matches (for example, address-only
  // or partial-token substring queries).
  final files = await fileSystem.listAllCardFiles(userId);
  final remainingFiles = <String>[];
  for (final file in files) {
    final factId = fileSystem.factIdFromCardPath(file);
    if (factId == null || checkedFactIds.contains(factId)) continue;
    remainingFiles.add(file);
  }

  for (var i = 0; i < remainingFiles.length; i += _cardReadBatchSize) {
    final end = (i + _cardReadBatchSize < remainingFiles.length)
        ? i + _cardReadBatchSize
        : remainingFiles.length;
    final batch = remainingFiles.sublist(i, end);
    final cards = await Future.wait(
      batch.map(fileSystem.readCardFileAtPath),
    );
    for (final card in cards) {
      if (card == null || card.deleted == true) continue;
      if (_matchesQuery(card, normalizedQuery) &&
          matchedFactIds.add(card.factId)) {
        results.add(_toMomentFromCard(card));
        if (results.length >= limit) {
          return results;
        }
      }
    }
  }

  return results;
}

bool _matchesQuery(CardData card, String normalizedQuery) {
  final searchable = [
    card.title ?? '',
    _contentOfCard(card),
    card.address ?? '',
    ...card.tags,
  ].join('\n').toLowerCase();
  return searchable.contains(normalizedQuery);
}

CharacterHistoryMoment _toMomentFromCard(CardData card) {
  return CharacterHistoryMoment(
    factId: card.factId,
    timestamp: DateTime.fromMillisecondsSinceEpoch(
      card.timestamp * 1000,
      isUtc: true,
    ).toLocal(),
    title: card.title,
    content: _contentOfCard(card),
    tags: card.tags,
    address: card.address,
  );
}

String _contentOfCard(CardData card) {
  final fact = card.fact?.trim() ?? '';
  if (fact.isNotEmpty) return fact;
  return card.insight?.summary?.trim() ?? '';
}

class CharacterHistoryAcquaintanceService {
  CharacterHistoryAcquaintanceService._({
    FileSystemService? fileSystem,
    required CharacterWorkspaceService workspaceService,
    required LocalTaskExecutor taskExecutor,
    SearchDao? searchDao,
    bool useBackgroundIsolate = true,
  })  : _injectedFileSystem = fileSystem,
        _workspaceService = workspaceService,
        _taskExecutor = taskExecutor,
        _injectedSearchDao = searchDao,
        _useBackgroundIsolate = useBackgroundIsolate;

  static final CharacterHistoryAcquaintanceService instance =
      CharacterHistoryAcquaintanceService._(
    workspaceService: CharacterWorkspaceService.instance,
    taskExecutor: LocalTaskExecutor.instance,
  );

  @visibleForTesting
  factory CharacterHistoryAcquaintanceService.forTesting({
    required FileSystemService fileSystem,
    required CharacterWorkspaceService workspaceService,
    required LocalTaskExecutor taskExecutor,
    SearchDao? searchDao,
    bool useBackgroundIsolate = true,
  }) {
    return CharacterHistoryAcquaintanceService._(
      fileSystem: fileSystem,
      workspaceService: workspaceService,
      taskExecutor: taskExecutor,
      searchDao: searchDao,
      useBackgroundIsolate: useBackgroundIsolate,
    );
  }

  static const taskType = 'character_history_acquaintance_task';

  static String taskBizId(String characterId) =>
      'character_history_acquaintance:$characterId';

  final FileSystemService? _injectedFileSystem;
  final CharacterWorkspaceService _workspaceService;
  final LocalTaskExecutor _taskExecutor;
  final SearchDao? _injectedSearchDao;
  final bool _useBackgroundIsolate;

  FileSystemService get _fileSystem =>
      _injectedFileSystem ?? FileSystemService.instance;

  SearchDao? get _searchDao {
    if (_injectedSearchDao != null) return _injectedSearchDao;
    if (_injectedFileSystem != null) return null;
    return AppDatabase.isInitialized ? AppDatabase.instance.searchDao : null;
  }

  Future<bool> ensureScheduled({
    required String userId,
    required CharacterModel character,
  }) async {
    await _workspaceService.ensureInitialized(userId, character);
    if (await _workspaceService.isHistoryAcquaintanceComplete(
      userId,
      character.id,
    )) {
      return false;
    }

    final bizId = taskBizId(character.id);
    if (await _taskExecutor.hasActiveTask(taskType: taskType, bizId: bizId)) {
      return false;
    }
    await _taskExecutor.enqueueTask(
      userId: userId,
      taskType: taskType,
      payload: {'character_id': character.id},
      bizId: bizId,
      priority: 10,
      maxRetries: 3,
    );
    return true;
  }

  Future<CharacterHistoryPage> browseMoments({
    required String userId,
    required int page,
    required int pageSize,
  }) async {
    if (page < 1) throw ArgumentError.value(page, 'page');
    if (pageSize < 1 || pageSize > 30) {
      throw ArgumentError.value(pageSize, 'pageSize');
    }

    if (_useBackgroundIsolate) {
      final dataRoot = _fileSystem.dataRoot;
      return Isolate.run(
        () => _browseMomentsInWorker(dataRoot, userId, page, pageSize),
      );
    }

    return _browseMomentsOnCurrentIsolate(
      fileSystem: _fileSystem,
      userId: userId,
      page: page,
      pageSize: pageSize,
    );
  }

  Future<List<CharacterHistoryMoment>> searchMoments({
    required String userId,
    required String query,
    int limit = 12,
  }) async {
    final trimmed = query.trim();
    final normalized = trimmed.toLowerCase();
    if (normalized.isEmpty) return const [];
    if (limit < 1 || limit > 30) throw ArgumentError.value(limit, 'limit');

    final candidateFactIds = await _queryFtsCandidates(
      trimmed,
      candidateLimit: limit * 3,
    );

    if (_useBackgroundIsolate) {
      final dataRoot = _fileSystem.dataRoot;
      return Isolate.run(
        () => _searchMomentsInWorker(
          dataRoot,
          userId,
          candidateFactIds,
          normalized,
          limit,
        ),
      );
    }

    return _searchMomentsOnCurrentIsolate(
      fileSystem: _fileSystem,
      userId: userId,
      candidateFactIds: candidateFactIds,
      normalizedQuery: normalized,
      limit: limit,
    );
  }

  Future<List<String>> _queryFtsCandidates(
    String query, {
    required int candidateLimit,
  }) async {
    final dao = _searchDao;
    if (dao == null) return const [];
    try {
      final rows = await dao.searchCards(query, limit: candidateLimit);
      final seen = <String>{};
      final factIds = <String>[];
      for (final row in rows) {
        final factId = row['fact_id'];
        if (factId is String && factId.isNotEmpty && seen.add(factId)) {
          factIds.add(factId);
        }
      }
      return factIds;
    } catch (e) {
      _logger.warning('card_fts lookup failed, falling back to disk scan: $e');
      return const [];
    }
  }

  Future<CharacterHistoryMoment?> readMoment({
    required String userId,
    required String factId,
  }) async {
    final card = await _fileSystem.readCardFile(userId, factId);
    if (card == null || card.deleted == true || _contentOfCard(card).isEmpty) {
      return null;
    }
    return _toMomentFromCard(card);
  }
}
