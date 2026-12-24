import 'dart:async';
import 'dart:io';

import 'package:synchronized/synchronized.dart';

final Map<String, Lock> _isolateLocks = {};

/// Runs [action] while no other isolate of the app does the same for [path].
///
/// The app and the WorkManager worker write the same files from different
/// isolates, where an in-memory lock is not shared. The `.lock.tmp` file next
/// to [path] is: creating it exclusively is atomic. (`.tmp` keeps it out of
/// backups.) A lock left by a dead process, or older than [staleAfter] without
/// a sign of life, is taken over.
///
/// Not reentrant: [action] must not ask for the same [path] again.
Future<T> withFileLock<T>(
  String path,
  FutureOr<T> Function() action, {
  Duration staleAfter = const Duration(seconds: 30),
  Duration retryEvery = const Duration(milliseconds: 20),
}) {
  final local = _isolateLocks.putIfAbsent(path, Lock.new);
  return local.synchronized(() async {
    final file = File('$path.lock.tmp');
    await _acquire(file, staleAfter, retryEvery);
    final alive = Timer.periodic(staleAfter ~/ 3, (_) {
      file.setLastModified(DateTime.now()).ignore();
    });
    try {
      return await action();
    } finally {
      alive.cancel();
      await _release(file, retryEvery);
    }
  });
}

/// Windows refuses to delete a file while a waiter is reading it. Giving up
/// there would leave the lock behind until it goes stale.
Future<void> _release(File file, Duration retryEvery) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    try {
      await file.delete();
      return;
    } on FileSystemException {
      // Already gone: taken over as stale or removed with its folder.
      if (!await file.exists()) return;
    }
    await Future<void>.delayed(retryEvery);
  }
}

Future<void> _acquire(
  File file,
  Duration staleAfter,
  Duration retryEvery,
) async {
  await file.parent.create(recursive: true);
  while (true) {
    try {
      await file.create(exclusive: true);
      await file.writeAsString('$pid');
      return;
    } on FileSystemException {
      // Without the file, the failure is not about somebody else holding it.
      if (!await file.exists() && !await file.parent.exists()) rethrow;
      if (await _isStale(file, staleAfter)) {
        try {
          await file.delete();
        } on FileSystemException {
          // Another waiter removed it first.
        }
        continue;
      }
    }
    await Future<void>.delayed(retryEvery);
  }
}

Future<bool> _isStale(File file, Duration staleAfter) async {
  try {
    final owner = int.tryParse(await file.readAsString());
    if (owner != null && owner != pid) return true;
    final age = DateTime.now().difference(await file.lastModified());
    return age > staleAfter;
  } on FileSystemException {
    return false;
  }
}
