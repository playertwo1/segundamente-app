import 'dart:io';

import 'package:memex/data/services/file_system_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Removes only this account's workspace and database files. The storage root
/// can be a folder the user chose, shared with other files and accounts.
/// Backup files stay: they do not say which account they belong to.
Future<void> deleteLocalAccountFiles(
  FileSystemService files,
  String userId,
) async {
  if (userId.trim().isEmpty || userId.contains(RegExp(r'[/\\\x00]'))) {
    throw ArgumentError('Invalid local account name');
  }
  final workspace = Directory(files.getWorkspacePath(userId));
  if (await FileSystemEntity.isLink(workspace.parent.path)) {
    throw const FileSystemException('Workspace container is a link');
  }

  final documents = (await getApplicationDocumentsDirectory()).path;
  final support = (await getApplicationSupportDirectory()).path;
  await _delete(workspace.path);
  for (final directory in {documents, support}) {
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      await _delete(p.join(directory, 'memex_local_$userId.sqlite$suffix'));
    }
  }
}

/// Deletes without following a link at [path] itself.
Future<void> _delete(String path) async {
  switch (await FileSystemEntity.type(path, followLinks: false)) {
    case FileSystemEntityType.notFound:
      return;
    case FileSystemEntityType.link:
      await Link(path).delete();
    case FileSystemEntityType.directory:
      await Directory(path).delete(recursive: true);
    default:
      await File(path).delete();
  }
}
