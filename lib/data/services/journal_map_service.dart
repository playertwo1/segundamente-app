import 'dart:io';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/utils/async_pool.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:yaml/yaml.dart';

const int _mapScanConcurrency = 16;
const int _mapScanIsolateThreshold = 32;

/// Scans non-deleted timeline card YAML files for entries with valid
/// [UserFixedLocation] coordinates.
///
/// Larger vaults are scanned inside a background [Isolate] with bounded file
/// concurrency so initial load stays responsive within the UI frame budget.
class JournalMapService {
  JournalMapService({
    Future<String?> Function()? getUserId,
    Future<List<String>> Function(String userId)? listCardFiles,
    String? Function(String cardPath)? factIdFromCardPath,
  })  : _getUserId = getUserId ?? UserStorage.getUserId,
        _listCardFiles = listCardFiles ?? _defaultListCardFiles,
        _factIdFromCardPath = factIdFromCardPath ?? _defaultFactIdFromCardPath;

  static final Logger _logger = getLogger('JournalMapService');

  final Future<String?> Function() _getUserId;
  final Future<List<String>> Function(String userId) _listCardFiles;
  final String? Function(String cardPath) _factIdFromCardPath;

  static Future<List<String>> _defaultListCardFiles(String userId) =>
      FileSystemService.instance.listAllCardFiles(userId);

  static String? _defaultFactIdFromCardPath(String cardPath) =>
      FileSystemService.instance.factIdFromCardPath(cardPath);

  /// Returns all non-deleted geotagged journal entries sorted newest-first.
  Future<List<JournalMapEntry>> listAll() async {
    final userId = await _getUserId();
    if (userId == null || userId.isEmpty) return const [];

    final cardFiles = await _listCardFiles(userId);
    if (cardFiles.isEmpty) return const [];

    final candidates = <({String cardPath, String? fallbackFactId})>[];
    for (final cardPath in cardFiles) {
      candidates.add((
        cardPath: cardPath,
        fallbackFactId: _factIdFromCardPath(cardPath),
      ));
    }

    final scanResult = candidates.length >= _mapScanIsolateThreshold
        ? await Isolate.run(
            () => _scanCardFilesSync(candidates),
          )
        : await _scanCardFilesForMapEntries(
            candidates,
            concurrency: _mapScanConcurrency,
          );

    for (final warning in scanResult.warnings) {
      _logger.warning(warning);
    }

    return scanResult.entries;
  }
}

({List<JournalMapEntry> entries, List<String> warnings}) _scanCardFilesSync(
  List<({String cardPath, String? fallbackFactId})> candidates,
) {
  final warnings = <String>[];
  final entries = <JournalMapEntry>[];
  for (final candidate in candidates) {
    try {
      final raw = File(candidate.cardPath).readAsStringSync();
      final entry = _parseMapEntryFromRaw(raw, candidate.fallbackFactId);
      if (entry != null) {
        entries.add(entry);
      }
    } catch (e) {
      warnings.add('Failed to scan map entry ${candidate.cardPath}: $e');
    }
  }
  entries.sort((a, b) {
    final cmp = b.timestamp.compareTo(a.timestamp);
    return cmp != 0 ? cmp : a.id.compareTo(b.id);
  });
  return (
    entries: List<JournalMapEntry>.unmodifiable(entries),
    warnings: warnings,
  );
}

Future<({List<JournalMapEntry> entries, List<String> warnings})>
    _scanCardFilesForMapEntries(
  List<({String cardPath, String? fallbackFactId})> candidates, {
  required int concurrency,
}) async {
  final warnings = <String>[];
  final parsed = await mapWithLimit(
    candidates,
    (candidate) async {
      try {
        final raw = await File(candidate.cardPath).readAsString();
        return _parseMapEntryFromRaw(raw, candidate.fallbackFactId);
      } catch (e) {
        warnings.add('Failed to scan map entry ${candidate.cardPath}: $e');
        return null;
      }
    },
    limit: concurrency,
  );

  final entries = parsed.whereType<JournalMapEntry>().toList()
    ..sort((a, b) {
      final cmp = b.timestamp.compareTo(a.timestamp);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

  return (
    entries: List<JournalMapEntry>.unmodifiable(entries),
    warnings: warnings,
  );
}

JournalMapEntry? _parseMapEntryFromRaw(String raw, String? fallbackFactId) {
  // Fast path: skip YAML parsing entirely when no fixed location exists.
  if (!raw.contains('user_fixed_location')) {
    return null;
  }
  final yamlMap = _parseYamlMap(raw);
  if (yamlMap.isEmpty) return null;

  final card = CardData.fromJson(yamlMap);
  if (card.deleted == true) return null;

  final loc = card.userFixedLocation;
  if (loc == null || !isValidMapCoordinate(loc.lat, loc.lng)) {
    return null;
  }

  final factId = card.factId.trim().isNotEmpty
      ? card.factId.trim()
      : (fallbackFactId ?? '');
  if (factId.isEmpty) return null;

  final placeName = _resolvePlaceName(card);
  final title = _resolveTitle(card);
  final preview = _resolvePreview(card, title);
  final timestamp = card.userFixedTimestamp ?? card.timestamp;

  return JournalMapEntry(
    id: factId,
    title: title,
    preview: preview,
    timestamp: timestamp,
    latitude: loc.lat!,
    longitude: loc.lng!,
    placeName: placeName,
    tags: List<String>.unmodifiable(card.tags),
  );
}

String _resolvePlaceName(CardData card) {
  final candidates = [
    card.userFixedLocation?.name,
    card.userFixedAddress,
    card.address,
  ];
  for (final candidate in candidates) {
    final trimmed = candidate?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
  }
  return '';
}

String _resolveTitle(CardData card) {
  final explicitTitle = card.title?.trim() ?? '';
  if (explicitTitle.isNotEmpty) return explicitTitle;

  final fact = card.fact?.trim() ?? '';
  if (fact.isEmpty) return '';

  for (final line in fact.split('\n')) {
    final cleaned = line.trim();
    if (cleaned.isNotEmpty) {
      return cleaned.length > 80 ? '${cleaned.substring(0, 80)}…' : cleaned;
    }
  }
  return '';
}

String? _resolvePreview(CardData card, String title) {
  final fact = card.fact?.trim() ?? '';
  if (fact.isEmpty) return null;

  final normalized = fact.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (normalized.isEmpty || normalized == title) return null;
  if (normalized.length <= 120) return normalized;
  return '${normalized.substring(0, 120)}…';
}

Map<String, dynamic> _parseYamlMap(String yamlStr) {
  final yamlDoc = loadYaml(yamlStr);
  return _yamlToMap(yamlDoc);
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
  return yaml is Map<String, dynamic> ? yaml : const {};
}

dynamic _yamlToValue(dynamic value) {
  if (value == null) return null;
  if (value is YamlMap) return _yamlToMap(value);
  if (value is YamlList) return value.map(_yamlToValue).toList();
  return value;
}
