import 'dart:io';
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/utils/file_lock.dart';
import 'package:path/path.dart' as p;

Future<void> _increment(String path, int times) async {
  final file = File(path);
  for (var i = 0; i < times; i++) {
    await withFileLock(path, () async {
      final value = int.parse(await file.readAsString());
      await file.writeAsString('${value + 1}', flush: true);
    });
  }
}

void main() {
  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('memex_file_lock_');
    path = p.join(dir.path, 'counter');
    await File(path).writeAsString('0');
  });

  tearDown(() => dir.delete(recursive: true));

  test('two isolates never lose an update', () async {
    final target = path;
    await Future.wait([
      _increment(target, 25),
      Isolate.run(() => _increment(target, 25)),
    ]);

    expect(await File(path).readAsString(), '50');
    expect(await File('$path.lock.tmp').exists(), isFalse);
  });

  test('a lock left by a dead process does not block', () async {
    await File('$path.lock.tmp').writeAsString('${pid + 1}');

    await _increment(path, 1).timeout(const Duration(seconds: 5));

    expect(await File(path).readAsString(), '1');
  });

  test('a failure releases the lock', () async {
    await expectLater(
      withFileLock(path, () => throw StateError('boom')),
      throwsStateError,
    );
    await _increment(path, 1).timeout(const Duration(seconds: 5));
    expect(await File(path).readAsString(), '1');
  });
}
