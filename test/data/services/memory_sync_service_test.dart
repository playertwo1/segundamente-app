import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/memory_sync_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('memex_memory_sync_');
    await FileSystemService.init(dir.path);
  });

  tearDown(() => dir.delete(recursive: true));

  File queueOf(String userId) => File(p.join(
        FileSystemService.instance.getSystemPath(userId),
        'memory',
        'memory_sync_pending.json',
      ));

  test('facts arriving together join the ones already waiting', () async {
    const user = 'memory-sync-together';
    final queue = queueOf(user);
    await queue.create(recursive: true);
    await queue.writeAsString(jsonEncode(['a']));

    await Future.wait([
      for (final fact in ['b', 'c'])
        MemorySyncService.instance.enqueueFact(user, fact),
    ]);

    expect(jsonDecode(await queue.readAsString()), ['a', 'b', 'c']);
  });

  test('a damaged queue is kept aside', () async {
    const user = 'memory-sync-damaged';
    final queue = queueOf(user);
    await queue.create(recursive: true);
    await queue.writeAsString('["a", ');

    await MemorySyncService.instance.enqueueFact(user, 'b');

    expect(jsonDecode(await queue.readAsString()), ['b']);
    final kept = await queue.parent
        .list()
        .where((e) => p.basename(e.path).contains('.corrupt-'))
        .toList();
    expect(await File(kept.single.path).readAsString(), '["a", ');
  });
}
