import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/memory_entry_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';

void main() {
  late Directory tempDir;
  late FileSystemService fs;
  late List<SyncEnvelope> enqueued;
  const userId = 'u_f12_08_mem';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('f12_08_mem_');
    fs = FileSystemService.detached(dataRoot: tempDir.path);
    enqueued = [];
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('enqueues persona memory_entry and increments version on update/delete',
      () async {
    final handler = MemoryEntrySyncHandler(
      fileService: fs,
      onEnqueueEnvelope: enqueued.add,
    );

    final v1 = await handler.enqueueMemoryEntry(
      userId: userId,
      deviceId: 'phone-1',
      characterId: 'char_1',
      label: 'rotina',
      content: 'Prefere treinar pela manhã.',
      salience: 0.9,
      createdAtIso: '2026-12-28T10:00:00.000Z',
      updatedAtIso: '2026-12-28T10:00:00.000Z',
    );
    expect(v1, isNotNull);
    expect(v1!.entityId, 'char_1:rotina');
    expect(v1.baseVersion, 0);
    expect(v1.newVersion, 1);

    final v2 = await handler.enqueueMemoryEntry(
      userId: userId,
      deviceId: 'phone-1',
      characterId: 'char_1',
      label: 'rotina',
      content: 'Prefere treinar às 7h.',
      salience: 0.95,
      updatedAtIso: '2026-12-28T11:00:00.000Z',
    );
    expect(v2!.baseVersion, 1);
    expect(v2.newVersion, 2);

    final v3 = await handler.enqueueMemoryDelete(
      userId: userId,
      deviceId: 'phone-1',
      characterId: 'char_1',
      label: 'rotina',
      deletedAtIso: '2026-12-28T12:00:00.000Z',
    );
    expect(v3!.baseVersion, 2);
    expect(v3.newVersion, 3);
    expect(v3.payload['deleted_at'], '2026-12-28T12:00:00.000Z');
    expect(enqueued.length, 3);
  });

  test('ignores incoming memory_entry because phone is source of truth',
      () async {
    final handler = MemoryEntrySyncHandler(fileService: fs);
    const ctx = SyncEntityHandlerContext(
      userId: userId,
      deviceId: 'phone-1',
      nowMs: 1766934000000,
      nowIso: '2026-12-28T15:00:00.000Z',
    );

    const incoming = SyncEnvelope(
      contractVersion: 1,
      mutationId: 'mut_mem_00000001',
      deviceId: 'lumen-pc-1',
      originRole: 'pc',
      entityType: 'memory_entry',
      entityId: 'char_1:rotina',
      baseVersion: 98,
      newVersion: 99,
      updatedAt: '2026-12-28T15:00:00.000Z',
      payload: {
        'id': 'char_1:rotina',
        'character_id': 'char_1',
        'label': 'rotina',
        'content': 'Tentativa do PC',
      },
    );

    expect(await handler.apply(incoming, ctx), SyncDispatchOutcome.ignored);
  });
}
