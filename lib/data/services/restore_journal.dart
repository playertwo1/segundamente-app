import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

/// Undo log for a backup restore.
///
/// The whole plan is on disk before the first file changes, and replaced files
/// are moved here instead of being deleted. Undoing is safe to repeat: a step
/// whose saved file is missing either never ran or was already undone.
///
/// Based on the restore rollback of memex-lab/memex#507 (GPL-3.0).
class RestoreJournal {
  RestoreJournal(this.directory);

  final Directory directory;

  File get _preferences => _file('preferences.json');
  File get _plan => _file('plan.json');
  File get _committed => _file('committed');

  File _file(String name) => File(path.join(directory.path, name));

  /// True while an unfinished restore still has to be undone.
  Future<bool> get isPending async =>
      await directory.exists() && !await _committed.exists();

  /// Starts the journal with the preference values to put back on failure.
  /// A null value means the key did not exist.
  Future<void> open(Map<String, dynamic> previousPreferences) async {
    await directory.create(recursive: true);
    await _writeAtomically(_preferences, jsonEncode(previousPreferences));
  }

  Future<Map<String, dynamic>> previousPreferences() async {
    if (!await _preferences.exists()) return const {};
    return jsonDecode(await _preferences.readAsString())
        as Map<String, dynamic>;
  }

  /// Saves every path in [moved] and [copied], then leaves the [moved] paths
  /// empty for the incoming files. [copied] files stay in place, for files
  /// that may be changed later without being replaced.
  Future<void> setAside({
    required Iterable<String> moved,
    required Iterable<String> copied,
  }) async {
    final steps = <Map<String, dynamic>>[];
    Future<void> plan(String target, {required bool keep}) async {
      final type = await FileSystemEntity.type(target, followLinks: false);
      steps.add({
        'path': target,
        if (type == FileSystemEntityType.link)
          'link': await Link(target).target()
        else if (type != FileSystemEntityType.notFound)
          'saved': '${steps.length}',
        'keep': keep,
      });
    }

    for (final target in moved) {
      await plan(target, keep: false);
    }
    for (final target in copied) {
      await plan(target, keep: true);
    }
    await _writeAtomically(_plan, jsonEncode(steps));

    for (final step in steps) {
      final target = step['path'] as String;
      final saved = step['saved'] as String?;
      if (saved != null) {
        if (step['keep'] == true) {
          await _copyAtomically(File(target), _file(saved).path);
        } else {
          try {
            await File(target).rename(_file(saved).path);
          } on FileSystemException {
            // Custom storage can be on another volume, where rename fails.
            await _copyAtomically(File(target), _file(saved).path);
            await _deleteWithRetry(File(target));
          }
        }
      } else if (step['link'] != null && step['keep'] != true) {
        await Link(target).delete();
      }
    }
  }

  /// Puts every file back the way it was before [setAside].
  Future<void> undoFiles() async {
    if (!await _plan.exists()) return;
    final steps = jsonDecode(await _plan.readAsString()) as List;
    for (final step in steps.cast<Map<String, dynamic>>()) {
      final target = step['path'] as String;
      final saved = step['saved'] as String?;
      final link = step['link'] as String?;
      if (saved != null) {
        final file = _file(saved);
        if (await file.exists()) await moveFileReplacing(file, target);
        continue;
      }
      final type = await FileSystemEntity.type(target, followLinks: false);
      if (type == FileSystemEntityType.link) {
        await Link(target).delete();
      } else if (type == FileSystemEntityType.file) {
        await _deleteWithRetry(File(target));
      }
      if (link != null) await Link(target).create(link, recursive: true);
    }
  }

  /// After this the restored data is the truth and is never undone.
  Future<void> commit() => _writeAtomically(_committed, '1');

  Future<void> discard() async {
    if (!await directory.exists()) return;
    // Retire the whole journal in one step. Deleting it in place could lose
    // the commit marker first and make the next launch undo a good restore.
    final retired = Directory('${directory.path}.finished');
    if (await retired.exists()) await retired.delete(recursive: true);
    await directory.rename(retired.path);
    await retired.delete(recursive: true);
  }

  static Future<void> _writeAtomically(File file, String content) async {
    final pending = File('${file.path}.tmp');
    await pending.writeAsString(content, flush: true);
    await pending.rename(file.path);
  }

  static Future<void> _copyAtomically(File source, String targetPath) async {
    final pending = await source.copy('$targetPath.tmp');
    final handle = await pending.open(mode: FileMode.append);
    try {
      await handle.flush();
    } finally {
      await handle.close();
    }
    await pending.rename(targetPath);
  }
}

/// Windows keeps a just-closed database file locked for a moment (errno 32),
/// so the delete is retried; any other failure, or the last attempt, throws.
Future<void> _deleteWithRetry(File file) async {
  for (var attempt = 0;; attempt++) {
    try {
      await file.delete();
      return;
    } on PathAccessException {
      if (attempt >= 4) rethrow;
      await Future<void>.delayed(Duration(milliseconds: 100 * (attempt + 1)));
    }
  }
}

Future<void> moveFileReplacing(File source, String targetPath) async {
  final targetDir = Directory(path.dirname(targetPath));
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final targetFile = File(targetPath);
  if (await targetFile.exists()) {
    await _deleteWithRetry(targetFile);
  }

  try {
    await source.rename(targetPath);
  } catch (_) {
    await source.openRead().pipe(targetFile.openWrite());
    if (await source.exists()) {
      await source.delete();
    }
  }
}
