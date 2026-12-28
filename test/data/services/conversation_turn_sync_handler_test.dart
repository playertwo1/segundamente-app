import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/conversation_turn_sync_handler.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';

void main() {
  late Directory tempDir;
  late FileSystemService fs;
  late List<SyncEnvelope> enqueued;
  const userId = 'u_f12_08_conv';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('f12_08_conv_');
    fs = FileSystemService.detached(dataRoot: tempDir.path);
    enqueued = [];
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('applies valid conversation_turn once and deduplicates replay',
      () async {
    final received = <SyncedConversationTurn>[];
    final handler = ConversationTurnSyncHandler(
      fileService: fs,
      onEnqueueEnvelope: enqueued.add,
      onTurnReceived: received.add,
    );

    const envelope = SyncEnvelope(
      contractVersion: 1,
      mutationId: 'mut_conv_00000001',
      deviceId: 'lumen-pc-1',
      originRole: 'pc',
      entityType: 'conversation_turn',
      entityId: '11111111-1111-4111-8111-111111111111',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-28T15:00:00.000Z',
      payload: {
        'id': '11111111-1111-4111-8111-111111111111',
        'thread_id': 'chat:char_1',
        'character_id': 'char_1',
        'sender': 'persona',
        'message_type': 'chat',
        'content': 'Bom dia! Como foi o treino?',
        'created_at': '2026-12-28T15:00:00.000Z',
      },
    );

    const ctx = SyncEntityHandlerContext(
      userId: userId,
      deviceId: 'phone-1',
      nowMs: 1766934000000,
      nowIso: '2026-12-28T15:00:00.000Z',
    );

    final first = await handler.apply(envelope, ctx);
    final replay = await handler.apply(envelope, ctx);

    expect(first, SyncDispatchOutcome.applied);
    expect(replay, SyncDispatchOutcome.ignored);
    expect(received.length, 1);

    final turns = await handler.listTurnsForCharacter(userId, 'char_1');
    expect(turns.length, 1);
    expect(turns.first.content, 'Bom dia! Como foi o treino?');
  });

  test('rejects malformed payload as poison and ignores delete payload',
      () async {
    final handler = ConversationTurnSyncHandler(fileService: fs);
    const ctx = SyncEntityHandlerContext(
      userId: userId,
      deviceId: 'phone-1',
      nowMs: 1766934000000,
      nowIso: '2026-12-28T15:00:00.000Z',
    );

    const badThread = SyncEnvelope(
      contractVersion: 1,
      mutationId: 'mut_conv_00000002',
      deviceId: 'lumen-pc-1',
      originRole: 'pc',
      entityType: 'conversation_turn',
      entityId: '22222222-2222-4222-8222-222222222222',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-28T15:00:00.000Z',
      payload: {
        'id': '22222222-2222-4222-8222-222222222222',
        'thread_id': 'wrong:char_1',
        'character_id': 'char_1',
        'sender': 'user',
        'message_type': 'chat',
        'content': 'Oi',
        'created_at': '2026-12-28T15:00:00.000Z',
      },
    );
    expect(await handler.apply(badThread, ctx), SyncDispatchOutcome.poison);

    const deletePayload = SyncEnvelope(
      contractVersion: 1,
      mutationId: 'mut_conv_00000003',
      deviceId: 'lumen-pc-1',
      originRole: 'pc',
      entityType: 'conversation_turn',
      entityId: '22222222-2222-4222-8222-222222222222',
      baseVersion: 1,
      newVersion: 2,
      updatedAt: '2026-12-28T15:01:00.000Z',
      payload: {
        'id': '22222222-2222-4222-8222-222222222222',
        'deleted_at': '2026-12-28T15:01:00.000Z',
      },
    );
    expect(
      await handler.apply(deletePayload, ctx),
      SyncDispatchOutcome.ignored,
    );
  });

  test('enqueues local turn and persists locally', () async {
    final handler = ConversationTurnSyncHandler(
      fileService: fs,
      onEnqueueEnvelope: enqueued.add,
    );

    final env = await handler.enqueueLocalTurn(
      userId: userId,
      deviceId: 'phone-1',
      characterId: 'char_2',
      sender: 'user',
      content: 'Vamos revisar as metas da semana.',
      createdAtIso: '2026-12-28T15:05:00.000Z',
    );

    expect(env, isNotNull);
    expect(env!.entityType, 'conversation_turn');
    expect(env.payload['thread_id'], 'chat:char_2');
    expect(enqueued.length, 1);

    final turns = await handler.listTurnsForCharacter(userId, 'char_2');
    expect(turns.length, 1);
    expect(turns.first.id, env.entityId);
  });
}
