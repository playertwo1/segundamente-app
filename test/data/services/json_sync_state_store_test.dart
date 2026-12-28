import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:path/path.dart' as p;

class _SampleState {
  final int counter;
  final String label;

  const _SampleState({this.counter = 0, this.label = ''});

  Map<String, dynamic> toJson() => {
        'counter': counter,
        'label': label,
      };

  static _SampleState fromJson(Map<String, dynamic> json) => _SampleState(
        counter: (json['counter'] as num?)?.toInt() ?? 0,
        label: json['label']?.toString() ?? '',
      );
}

class _SampleStateStore extends JsonSyncStateStore<_SampleState> {
  const _SampleStateStore();

  @override
  _SampleState createEmpty() => const _SampleState();

  @override
  _SampleState fromJson(Map<String, dynamic> json) =>
      _SampleState.fromJson(json);

  @override
  Map<String, dynamic> toJson(_SampleState state) => state.toJson();
}

void main() {
  late Directory tempDir;
  const store = _SampleStateStore();

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('json_sync_state_store_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'writeAtomic creates parent dirs, replaces file atomically, and leaves no tmp files',
      () async {
    final nestedPath = p.join(tempDir.path, 'nested', 'dir', 'state.json');

    await store.writeAtomic(
      nestedPath,
      const _SampleState(counter: 1, label: 'first'),
    );
    var loaded = await store.readOrInit(nestedPath);
    expect(loaded.counter, 1);
    expect(loaded.label, 'first');

    await store.writeAtomic(
      nestedPath,
      const _SampleState(counter: 2, label: 'second'),
    );
    loaded = await store.readOrInit(nestedPath);
    expect(loaded.counter, 2);
    expect(loaded.label, 'second');

    final siblings = await Directory(p.dirname(nestedPath)).list().toList();
    expect(
      siblings.where((e) => p.basename(e.path).contains('.tmp-')),
      isEmpty,
    );
  });

  test(
      'readOrInit quarantines corrupt JSON file with .corrupt- suffix and returns empty state',
      () async {
    final filePath = p.join(tempDir.path, 'state.json');
    await File(filePath).writeAsString('{broken json');

    final loaded = await store.readOrInit(filePath);
    expect(loaded.counter, 0);
    expect(loaded.label, '');
    expect(await File(filePath).exists(), isFalse);

    final quarantined = await tempDir
        .list()
        .where((e) => p.basename(e.path).startsWith('state.json.corrupt-'))
        .toList();
    expect(quarantined, hasLength(1));
    expect(
      await File(quarantined.single.path).readAsString(),
      '{broken json',
    );
  });

  test('readOrInit rethrows FileSystemException instead of quarantining',
      () async {
    final filePath = p.join(tempDir.path, 'unreadable.json');
    await File(filePath).writeAsString('{"counter": 1}');
    final chmodResult = await Process.run('chmod', ['000', filePath]);
    expect(chmodResult.exitCode, 0);
    addTearDown(() => Process.run('chmod', ['644', filePath]));

    await expectLater(
      () => store.readOrInit(filePath),
      throwsA(isA<FileSystemException>()),
    );
    expect(await File(filePath).exists(), isTrue);
    final quarantined = await tempDir
        .list()
        .where((e) => p.basename(e.path).contains('.corrupt-'))
        .toList();
    expect(quarantined, isEmpty);
  }, skip: Platform.isWindows ? 'chmod does not block reads here' : false);

  test(
      'SyncV11StateStore.enqueueEnvelope resets on room change and upserts outbox',
      () async {
    const v11Store = SyncV11StateStore();
    final v11Path = v11Store.filePathForTodoDir(tempDir.path);

    SyncEnvelope makeEnv(String id, int version) => SyncEnvelope(
          contractVersion: todoSyncContractVersion,
          mutationId: 'mut-$id-$version',
          deviceId: 'dev-phone-1',
          originRole: 'phone',
          entityType: 'persona',
          entityId: id,
          baseVersion: version - 1,
          newVersion: version,
          updatedAt: '2026-12-26T10:00:00Z',
          payload: {'id': id, 'version': version},
        );

    await v11Store.enqueueEnvelope(
      filePath: v11Path,
      roomDigest: 'room-a',
      envelope: makeEnv('p-1', 1),
      queuedAtMs: 1000,
    );
    var state = await v11Store.readOrInit(v11Path);
    expect(state.pairedRoom, 'room-a');
    expect(state.outbox, hasLength(1));

    // Switching rooms resets prior outbox entries.
    await v11Store.enqueueEnvelope(
      filePath: v11Path,
      roomDigest: 'room-b',
      envelope: makeEnv('p-2', 1),
      queuedAtMs: 2000,
    );
    state = await v11Store.readOrInit(v11Path);
    expect(state.pairedRoom, 'room-b');
    expect(state.outbox.map((e) => e.entityId), ['p-2']);
  });
}
