import 'dart:io';

/// Writes [content] next to [file] and renames it into place, so a crash in
/// the middle leaves either the old file or the new one, never half of one.
Future<void> writeStringAtomically(File file, String content) async {
  await file.parent.create(recursive: true);
  final pending =
      File('${file.path}.tmp-${DateTime.now().microsecondsSinceEpoch}');
  try {
    await pending.writeAsString(content, flush: true);
    await pending.rename(file.path);
  } catch (_) {
    if (await pending.exists()) await pending.delete();
    rethrow;
  }
}
