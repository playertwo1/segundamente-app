import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/user_memory.dart';
import 'package:path/path.dart' as p;
import 'package:synchronized/synchronized.dart';

final _logger = Logger('UserMemoryStore');

/// The memory changed since it was shown, so the edit was not applied.
class UserMemoryChangedException implements Exception {
  const UserMemoryChangedException();
}

/// Where a forgotten memory was, so that it can be put back.
class ForgottenMemory {
  const ForgottenMemory._({
    required this.index,
    required this.declared,
    this.item,
    this.line,
    this.origin,
  });

  final int index;
  final bool declared;
  final Map<String, dynamic>? item;
  final String? line;
  final Object? origin;
}

/// Owner of `memory.json`: one access at a time, atomic writes, and the
/// changes the person makes to what is remembered.
class UserMemoryStore {
  UserMemoryStore({required this.userId, FileSystemService? fileSystem})
      : _fileSystem = fileSystem ?? FileSystemService.instance;

  final String userId;
  final FileSystemService _fileSystem;

  // Shared by every instance, so agents and the screen never overlap.
  static final Map<String, Lock> _locks = {};

  String get _path =>
      p.join(_fileSystem.getSystemPath(userId), 'memory', 'memory.json');

  Future<T> locked<T>(Future<T> Function() operation) =>
      _locks.putIfAbsent(_path, Lock.new).synchronized(operation);

  Map<String, dynamic> _empty() => {
        'user_id': userId,
        'last_updated': DateTime.now().toIso8601String(),
        'next_mem_id': 101,
        'archived_memory': '',
        'recent_buffer': [],
      };

  /// Reads the stored memory. A read error propagates, so a caller never
  /// writes an empty memory over a file it could not read. Unparseable
  /// content is moved aside before starting over.
  Future<Map<String, dynamic>> load() async {
    final path = _path;
    final file = File(path);
    if (!await file.exists()) return _empty();

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return _empty();
    try {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (e, st) {
      final kept = '$path.corrupt-${DateTime.now().microsecondsSinceEpoch}';
      _logger.severe('Unreadable memory.json kept as ${p.basename(kept)}',
          e.runtimeType, st);
      await file.rename(kept);
      return _empty();
    }
  }

  Future<void> write(Map<String, dynamic> memory) async {
    final path = _path;
    final file = File(path);
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }

    memory['last_updated'] = DateTime.now().toIso8601String();

    const encoder = JsonEncoder.withIndent('  ');
    final temporary =
        File('$path.${DateTime.now().microsecondsSinceEpoch}.tmp');
    try {
      await temporary.writeAsString(encoder.convert(memory), flush: true);
      await temporary.rename(path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  /// Appends a user-declared memory to `recent_buffer`. From then on a new
  /// summary of the profile may not drop it.
  Future<void> add(String text) => locked(() async {
        final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (clean.isEmpty) return;
        final memory = await load();
        final nextId = (memory['next_mem_id'] as int?) ?? 101;
        final items = _recent(memory);
        items.add({
          'memory_id': 'mem_$nextId',
          'content': clean,
          'declared': true,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
        memory['next_mem_id'] = nextId + 1;
        memory['recent_buffer'] = items;
        await write(memory);
      });

  /// Replaces the text of [entry] with what the person wrote. From then on a
  /// new summary of the profile may not drop it.
  Future<void> correct(UserMemoryEntry entry, String text) => locked(() async {
        final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
        if (clean.isEmpty || clean == entry.text) return;
        final memory = await load();
        if (entry.isRecent) {
          final items = _recent(memory);
          final index = _recentIndex(items, entry);
          items[index] = {...items[index], 'content': clean, 'declared': true};
          memory['recent_buffer'] = items;
        } else {
          final lines = _profileLines(memory);
          final index = _lineIndex(lines, entry);
          // Marks are dropped by the projection, so compare the same way.
          final plain = plainMemoryLine(clean);
          lines[index] = '${memoryLinePrefix(lines[index])}$clean';
          memory['archived_memory'] = lines.join('\n');
          final origins = _origins(memory);
          final origin = origins.remove(entry.text);
          if (origin != null) origins[plain] = origin;
          memory['profile_origins'] = origins;
          memory['declared_lines'] = [
            ..._declared(memory).where((l) => l != entry.text && l != plain),
            plain,
          ];
        }
        _closeReview(memory);
        await write(memory);
      });

  /// Removes [entry]. Keep the result to put it back with [restore].
  Future<ForgottenMemory> forget(UserMemoryEntry entry) => locked(() async {
        final memory = await load();
        final ForgottenMemory forgotten;
        if (entry.isRecent) {
          final items = _recent(memory);
          final index = _recentIndex(items, entry);
          forgotten = ForgottenMemory._(
            index: index,
            declared: entry.declared,
            item: items.removeAt(index),
          );
          memory['recent_buffer'] = items;
        } else {
          final lines = _profileLines(memory);
          final index = _lineIndex(lines, entry);
          final origins = _origins(memory);
          forgotten = ForgottenMemory._(
            index: index,
            declared: entry.declared,
            line: lines.removeAt(index),
            origin: origins.remove(entry.text),
          );
          memory['archived_memory'] = lines.join('\n');
          memory['profile_origins'] = origins;
          memory['declared_lines'] =
              _declared(memory).where((l) => l != entry.text).toList();
        }
        _closeReview(memory);
        await write(memory);
        return forgotten;
      });

  Future<void> restore(ForgottenMemory forgotten) => locked(() async {
        final memory = await load();
        final item = forgotten.item;
        final line = forgotten.line;
        if (item != null) {
          final items = _recent(memory);
          items.insert(forgotten.index.clamp(0, items.length), item);
          memory['recent_buffer'] = items;
        } else if (line != null) {
          final text = plainMemoryLine(line);
          final lines = _profileLines(memory);
          lines.insert(forgotten.index.clamp(0, lines.length), line);
          memory['archived_memory'] = lines.join('\n');
          if (forgotten.origin != null) {
            memory['profile_origins'] = {
              ..._origins(memory),
              text: forgotten.origin,
            };
          }
          if (forgotten.declared) {
            memory['declared_lines'] = [..._declared(memory), text];
          }
        }
        await write(memory);
      });

  /// Closes the pending review of the profile. When [keepNew] is false the
  /// previous profile comes back, and what had been learned since is added to
  /// it as separate lines, so nothing is lost.
  Future<void> resolveUpdate({required bool keepNew}) => locked(() async {
        final memory = await load();
        final review = memory['profile_review'];
        if (review is! Map || review['previous_profile'] is! String) return;
        if (!keepNew) {
          final previous = (review['previous_profile'] as String).trimRight();
          final known = memoryProfileLines(previous).toSet();
          final origins = Map<String, dynamic>.from(
            review['previous_origins'] as Map? ?? const {},
          );
          final added = StringBuffer(previous);
          for (final raw in (review['because'] as List? ?? const [])) {
            final item = Map<String, dynamic>.from(raw as Map);
            final text = plainMemoryLine('${item['content'] ?? ''}');
            if (text.isEmpty || !known.add(text)) continue;
            added.write('\n- $text');
            origins[text] = memoryOrigin(item);
          }
          memory['archived_memory'] = added.toString();
          memory['profile_origins'] = origins;
        }
        _closeReview(memory);
        await write(memory);
      });

  /// Replaces the profile with [profile], made from [consumed]. Lines the
  /// person wrote are kept even when the summary dropped them, the origin
  /// follows each line that survived word for word, and what the previous
  /// profile said stays available for review.
  static void applyNewProfile(
    Map<String, dynamic> memory,
    String profile,
    List<Map<String, dynamic>> consumed,
  ) {
    final previous = memory['archived_memory'] as String? ?? '';
    final previousOrigins = _origins(memory);
    final declared = {
      ..._declared(memory),
      for (final item in consumed)
        if (item['declared'] == true) plainMemoryLine('${item['content']}'),
    };

    var next = profile.trimRight();
    final present = memoryProfileLines(next).toSet();
    for (final line in declared) {
      if (present.add(line)) next = '$next\n- $line';
    }

    final origins = {
      ...previousOrigins,
      for (final item in consumed)
        plainMemoryLine('${item['content']}'): memoryOrigin(item),
    }..removeWhere((text, _) => !present.contains(text));

    memory['archived_memory'] = next;
    memory['profile_origins'] = origins;
    memory['declared_lines'] = declared.toList();
    memory['recent_buffer'] = <Map<String, dynamic>>[];

    // An update nobody looked at yet keeps the oldest profile as the "before".
    final open = memory['profile_review'];
    final opened = open is Map && open['previous_profile'] is String;
    if (previous.trim().isEmpty && !opened) return;
    memory['profile_review'] = {
      'at': DateTime.now().toIso8601String(),
      'previous_profile': opened ? open['previous_profile'] : previous,
      'previous_origins': opened ? open['previous_origins'] : previousOrigins,
      'because': [
        if (opened) ...(open['because'] as List? ?? const []),
        ...consumed,
      ],
    };
  }

  /// What is kept about where a memory came from.
  static Map<String, dynamic> memoryOrigin(Map<String, dynamic> item) => {
        for (final key in ['source_fact_id', 'source_agent', 'created_at'])
          if (item[key] != null) key: item[key],
      };

  static void _closeReview(Map<String, dynamic> memory) =>
      memory.remove('profile_review');

  static List<Map<String, dynamic>> _recent(Map<String, dynamic> memory) => [
        for (final item in memory['recent_buffer'] as List? ?? const [])
          Map<String, dynamic>.from(item as Map),
      ];

  static List<String> _profileLines(Map<String, dynamic> memory) =>
      (memory['archived_memory'] as String? ?? '').split('\n');

  static Map<String, dynamic> _origins(Map<String, dynamic> memory) =>
      Map<String, dynamic>.from(memory['profile_origins'] as Map? ?? const {});

  static List<String> _declared(Map<String, dynamic> memory) =>
      (memory['declared_lines'] as List? ?? const [])
          .whereType<String>()
          .toList();

  static int _recentIndex(
    List<Map<String, dynamic>> items,
    UserMemoryEntry entry,
  ) {
    final index = items.indexWhere(
      (item) =>
          (item['memory_id'] ?? '') == entry.memoryId &&
          '${item['content']}'.trim() == entry.text,
    );
    if (index < 0) throw const UserMemoryChangedException();
    return index;
  }

  static int _lineIndex(List<String> lines, UserMemoryEntry entry) {
    final index = lines.indexOf(entry.profileLine!);
    if (index < 0) throw const UserMemoryChangedException();
    return index;
  }
}
