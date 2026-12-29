import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/note_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:path/path.dart' as p;

void main() {
  const userId = 'user-syn-notes';
  const pcDeviceId = 'dev-syn-pc-01';
  const phoneDeviceId = 'dev-syn-phone-01';

  late Directory tempDir;
  late FileSystemService fileService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('note_sync_handler_test_');
    fileService = FileSystemService.detached(dataRoot: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SyncEntityHandlerContext makeContext({
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.utc(2026, 12, 25, 12, 0, 0));
    return SyncEntityHandlerContext(
      userId: userId,
      deviceId: phoneDeviceId,
      nowMs: ts.millisecondsSinceEpoch,
      nowIso: ts.toIso8601String(),
    );
  }

  Map<String, dynamic> buildNotePayload({
    required String id,
    required String title,
    required int start,
    required int version,
    String startLocal = '2026-12-25 09:00',
    String? app = 'Teams',
    String status = 'ready',
    String? summary = 'Resumo sintético da reunião.',
    List<String>? keyPoints,
    List<Map<String, dynamic>>? todos,
    List<Map<String, dynamic>>? speakers,
    List<Map<String, dynamic>>? lines,
  }) =>
      {
        'id': id,
        'title': title,
        'title_edited': false,
        'start': start,
        'end': start + 1800000,
        'start_local': startLocal,
        'app': app,
        'status': status,
        'speakers': speakers ??
            [
              {'id': 'spk-1', 'name': 'Ana', 'color': 0, 'is_me': true},
            ],
        'lines': lines ??
            [
              {
                'id': 'ln-1',
                'speaker': 'spk-1',
                'start': 0.0,
                'end': 4.5,
                'text': 'Texto sintético de teste.',
              },
            ],
        'summary': summary,
        'key_points': keyPoints ?? ['Ponto sintético A'],
        'todos': todos ??
            [
              {
                'id': 'todo-1',
                'text': 'Revisar documento',
                'owner': 'Ana',
                'due': 'sexta',
                'done': false,
              },
            ],
        'version': version,
        'deleted_at': null,
      };

  SyncEnvelope wrapNoteEnvelope({
    required String mutationId,
    required String entityId,
    required int baseVersion,
    required int newVersion,
    required Map<String, dynamic> payload,
    Map<String, dynamic>? chunk,
    String updatedAt = '2026-12-25T12:00:00Z',
  }) =>
      SyncEnvelope(
        contractVersion: 1,
        mutationId: mutationId,
        deviceId: pcDeviceId,
        originRole: 'pc',
        entityType: 'note',
        entityId: entityId,
        baseVersion: baseVersion,
        newVersion: newVersion,
        updatedAt: updatedAt,
        payload: payload,
        chunk: chunk,
      );

  List<SyncEnvelope> buildChunkEnvelopes({
    required String mutationId,
    required String noteId,
    required int baseVersion,
    required int newVersion,
    required Map<String, dynamic> payload,
    String updatedAt = '2026-12-25T12:00:00Z',
  }) {
    final whole = SyncEnvelopeV11.fromJson({
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'note',
      'entity_id': noteId,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': payload,
    });
    return buildSyncParts(whole)
        .map((part) => SyncEnvelope.fromJson(part.toJson()))
        .toList();
  }

  test(
      'applies whole note into LumenNotes outside Cards/Facts and lists sorted',
      () async {
    final handler = NoteSyncHandler(fileService: fileService);

    final older = wrapNoteEnvelope(
      mutationId: 'mut-note-old-01',
      entityId: 'note-syn-01',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-syn-01',
        title: 'Reunião antiga',
        start: 1735000000000,
        version: 1,
      ),
    );
    final newer = wrapNoteEnvelope(
      mutationId: 'mut-note-new-01',
      entityId: 'note-syn-02',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-syn-02',
        title: 'Reunião recente',
        start: 1735100000000,
        version: 1,
      ),
    );

    expect(
      await handler.apply(older, makeContext()),
      SyncDispatchOutcome.applied,
    );
    expect(
      await handler.apply(newer, makeContext()),
      SyncDispatchOutcome.applied,
    );

    // Same or older version is ignored (§9.3 / §9.6).
    final stale = wrapNoteEnvelope(
      mutationId: 'mut-note-stale-1',
      entityId: 'note-syn-01',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-syn-01',
        title: 'Não deve sobrescrever',
        start: 1735000000000,
        version: 1,
      ),
    );
    expect(
      await handler.apply(stale, makeContext()),
      SyncDispatchOutcome.ignored,
    );

    // Non-ready note is rejected.
    final draft = wrapNoteEnvelope(
      mutationId: 'mut-note-draft-1',
      entityId: 'note-syn-03',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-syn-03',
        title: 'Rascunho',
        start: 1735200000000,
        version: 1,
        status: 'draft',
      ),
    );
    expect(
      await handler.apply(draft, makeContext()),
      SyncDispatchOutcome.poison,
    );

    final notes = await handler.listNotes(userId);
    expect(notes.map((n) => n.id).toList(), ['note-syn-02', 'note-syn-01']);
    expect(notes.last.title, 'Reunião antiga');

    // Stored strictly in LumenNotes/, never in Cards/ or Facts/.
    final notesDir = Directory(fileService.getLumenNotesPath(userId));
    expect(await notesDir.exists(), isTrue);
    expect(
      Directory(fileService.getCardsPath(userId)).existsSync(),
      isFalse,
    );
    expect(
      Directory(fileService.getFactsPath(userId)).existsSync(),
      isFalse,
    );
  });

  test(
      'reassembles large note from out-of-order and repeated chunks across restart',
      () async {
    // Build a payload large enough to exceed 45,000 bytes (3 chunks).
    final longLines = List.generate(
      420,
      (i) => {
        'id': 'ln-$i',
        'speaker': 'spk-1',
        'start': i * 2.5,
        'end': (i + 1) * 2.5,
        'text': 'Linha sintética número $i com conteúdo fictício para '
            'ultrapassar o limite de envelope e testar partes com acentuação: '
            'café, coração, reunião.',
      },
    );
    final payload = buildNotePayload(
      id: 'note-big-01',
      title: 'Nota grande sintética',
      start: 1735150000000,
      version: 1,
      lines: longLines,
    );

    final parts = buildChunkEnvelopes(
      mutationId: 'mut-note-big-001',
      noteId: 'note-big-01',
      baseVersion: 0,
      newVersion: 1,
      payload: payload,
    );
    expect(parts.length, greaterThanOrEqualTo(2));

    final handler1 = NoteSyncHandler(fileService: fileService);

    // Deliver last part first.
    expect(
      await handler1.apply(parts.last, makeContext()),
      SyncDispatchOutcome.incompleteChunk,
    );
    // Repeated part with identical content is ignored without breaking set.
    expect(
      await handler1.apply(parts.last, makeContext()),
      SyncDispatchOutcome.incompleteChunk,
    );
    // While incomplete, note must never appear in listNotes.
    expect(await handler1.listNotes(userId), isEmpty);

    // Simulate process restart/crash by instantiating a brand new handler.
    final handler2 = NoteSyncHandler(fileService: fileService);
    final middleParts = parts.sublist(0, parts.length - 1);
    for (var i = middleParts.length - 1; i >= 0; i--) {
      final isLastRemaining = i == 0;
      final outcome = await handler2.apply(middleParts[i], makeContext());
      expect(
        outcome,
        isLastRemaining
            ? SyncDispatchOutcome.applied
            : SyncDispatchOutcome.incompleteChunk,
      );
      if (!isLastRemaining) {
        expect(await handler2.listNotes(userId), isEmpty);
      }
    }

    final notes = await handler2.listNotes(userId);
    expect(notes, hasLength(1));
    expect(notes.first.id, 'note-big-01');
    expect(notes.first.lines, hasLength(longLines.length));
    expect(notes.first.lines.last.text, longLines.last['text']);

    final state = await handler2.loadState(userId);
    expect(state.pendingChunks, isEmpty);
    expect(state.records['note-big-01']?.version, 1);
  });

  test('discards chunk set on invalid sha256 or conflicting duplicate index',
      () async {
    final longText = List.filled(2200, 'bloco sintético de texto ').join();
    final payload = buildNotePayload(
      id: 'note-bad-01',
      title: 'Nota corrompida',
      start: 1735160000000,
      version: 1,
      summary: longText,
    );

    final parts = buildChunkEnvelopes(
      mutationId: 'mut-note-bad-001',
      noteId: 'note-bad-01',
      baseVersion: 0,
      newVersion: 1,
      payload: payload,
    );
    expect(parts.length, 2);

    final handler = NoteSyncHandler(fileService: fileService);

    // Case 1: duplicate index with different content discards whole set.
    expect(
      await handler.apply(parts[0], makeContext()),
      SyncDispatchOutcome.incompleteChunk,
    );
    final tamperedDup = SyncEnvelope(
      contractVersion: parts[0].contractVersion,
      mutationId: parts[0].mutationId,
      deviceId: parts[0].deviceId,
      originRole: parts[0].originRole,
      entityType: parts[0].entityType,
      entityId: parts[0].entityId,
      baseVersion: parts[0].baseVersion,
      newVersion: parts[0].newVersion,
      updatedAt: parts[0].updatedAt,
      payload: {'part': base64.encode(utf8.encode('conteudo-divergente'))},
      chunk: parts[0].chunk,
    );
    expect(
      await handler.apply(tamperedDup, makeContext()),
      SyncDispatchOutcome.poison,
    );
    expect((await handler.loadState(userId)).pendingChunks, isEmpty);
    expect(await handler.listNotes(userId), isEmpty);

    // Case 2: invalid sha256 discards whole set on reassembly.
    final badSha = '0' * 64;
    final badParts = [
      for (final part in parts)
        SyncEnvelope(
          contractVersion: part.contractVersion,
          mutationId: 'mut-note-sha-001',
          deviceId: part.deviceId,
          originRole: part.originRole,
          entityType: part.entityType,
          entityId: part.entityId,
          baseVersion: part.baseVersion,
          newVersion: part.newVersion,
          updatedAt: part.updatedAt,
          payload: part.payload,
          chunk: {
            'index': part.chunk!['index'],
            'count': part.chunk!['count'],
            'sha256': badSha,
          },
        ),
    ];
    expect(
      await handler.apply(badParts[0], makeContext()),
      SyncDispatchOutcome.incompleteChunk,
    );
    expect(
      await handler.apply(badParts[1], makeContext()),
      SyncDispatchOutcome.poison,
    );
    expect((await handler.loadState(userId)).pendingChunks, isEmpty);
    expect(await handler.listNotes(userId), isEmpty);
  });

  test('expires incomplete chunks after 30 days or when newer version arrives',
      () async {
    final longText = List.filled(2200, 'texto longo para chunk ').join();
    final parts = buildChunkEnvelopes(
      mutationId: 'mut-note-exp-001',
      noteId: 'note-exp-01',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-exp-01',
        title: 'Nota incompleta v1',
        start: 1735170000000,
        version: 1,
        summary: longText,
      ),
    );
    final handler = NoteSyncHandler(fileService: fileService);
    final t0 = DateTime.utc(2026, 11, 1, 12, 0, 0);

    expect(
      await handler.apply(parts[0], makeContext(now: t0)),
      SyncDispatchOutcome.incompleteChunk,
    );
    expect((await handler.loadState(userId)).pendingChunks, hasLength(1));

    // After 30 days, incomplete chunk buffer expires.
    final t30 = t0.add(const Duration(days: 30, seconds: 1));
    await handler.pruneExpired(userId, nowMs: t30.millisecondsSinceEpoch);
    expect((await handler.loadState(userId)).pendingChunks, isEmpty);

    // Re-add incomplete v1 chunk, then apply complete v2 note.
    expect(
      await handler.apply(parts[0], makeContext(now: t30)),
      SyncDispatchOutcome.incompleteChunk,
    );
    expect((await handler.loadState(userId)).pendingChunks, hasLength(1));

    final v2 = wrapNoteEnvelope(
      mutationId: 'mut-note-exp-v02',
      entityId: 'note-exp-01',
      baseVersion: 1,
      newVersion: 2,
      payload: buildNotePayload(
        id: 'note-exp-01',
        title: 'Nota completa v2',
        start: 1735170000000,
        version: 2,
      ),
    );
    expect(
      await handler.apply(v2, makeContext(now: t30)),
      SyncDispatchOutcome.applied,
    );
    expect((await handler.loadState(userId)).pendingChunks, isEmpty);
    final notes = await handler.listNotes(userId);
    expect(notes.single.version, 2);
    expect(notes.single.title, 'Nota completa v2');
  });

  test(
      'tombstone deletes note, blocks resurrection, clears chunks and calls callback',
      () async {
    final deletedIds = <String>[];
    final handler = NoteSyncHandler(
      fileService: fileService,
      onNoteDeleted: (noteId) => deletedIds.add(noteId),
    );

    final create = wrapNoteEnvelope(
      mutationId: 'mut-note-del-001',
      entityId: 'note-del-01',
      baseVersion: 0,
      newVersion: 1,
      payload: buildNotePayload(
        id: 'note-del-01',
        title: 'Nota para excluir',
        start: 1735180000000,
        version: 1,
      ),
    );
    expect(
      await handler.apply(create, makeContext()),
      SyncDispatchOutcome.applied,
    );
    expect(await handler.listNotes(userId), hasLength(1));

    // Pending chunk for v2 of the same note.
    final longText = List.filled(2200, 'pendente antes de excluir ').join();
    final v2Parts = buildChunkEnvelopes(
      mutationId: 'mut-note-del-v02',
      noteId: 'note-del-01',
      baseVersion: 1,
      newVersion: 2,
      payload: buildNotePayload(
        id: 'note-del-01',
        title: 'Nota v2 incompleta',
        start: 1735180000000,
        version: 2,
        summary: longText,
      ),
    );
    expect(
      await handler.apply(v2Parts[0], makeContext()),
      SyncDispatchOutcome.incompleteChunk,
    );
    expect((await handler.loadState(userId)).pendingChunks, hasLength(1));

    final tombstone = wrapNoteEnvelope(
      mutationId: 'mut-note-del-003',
      entityId: 'note-del-01',
      baseVersion: 1,
      newVersion: 3,
      payload: {
        'id': 'note-del-01',
        'version': 3,
        'deleted_at': '2026-12-25T12:10:00Z',
      },
    );
    expect(
      await handler.apply(tombstone, makeContext()),
      SyncDispatchOutcome.applied,
    );

    expect(deletedIds, ['note-del-01']);
    expect(await handler.listNotes(userId), isEmpty);
    expect(await handler.getNote(userId, 'note-del-01'), isNull);
    final noteFile = File(
      p.join(fileService.getLumenNotesPath(userId), 'note-del-01.json'),
    );
    expect(await noteFile.exists(), isFalse);
    expect((await handler.loadState(userId)).pendingChunks, isEmpty);

    // Resurrection attempt (even with higher version) is ignored (§9.3).
    final resurrect = wrapNoteEnvelope(
      mutationId: 'mut-note-res-004',
      entityId: 'note-del-01',
      baseVersion: 3,
      newVersion: 4,
      payload: buildNotePayload(
        id: 'note-del-01',
        title: 'Não deve voltar',
        start: 1735180000000,
        version: 4,
      ),
    );
    expect(
      await handler.apply(resurrect, makeContext()),
      SyncDispatchOutcome.ignored,
    );
    expect(await handler.listNotes(userId), isEmpty);
  });

  test(
      'countNotes matches listNotes across inserts, tombstones, resetForNewRoom, and corrupt/temp files',
      () async {
    final handler = NoteSyncHandler(fileService: fileService);

    // Missing directory returns 0.
    expect(await handler.countNotes(userId), 0);

    // Insert 20 notes (> 16-way isolate batch size) with mixed timestamps.
    for (var i = 0; i < 20; i++) {
      final id = 'note-batch-${i.toString().padLeft(2, '0')}';
      final start = 1735000000000 + ((i % 5) * 100000);
      final env = wrapNoteEnvelope(
        mutationId: 'mut-batch-$i',
        entityId: id,
        baseVersion: 0,
        newVersion: 1,
        payload: buildNotePayload(
          id: id,
          title: 'Nota $i',
          start: start,
          version: 1,
        ),
      );
      expect(
          await handler.apply(env, makeContext()), SyncDispatchOutcome.applied);
    }

    // Add stray temp, corrupt-prefixed, and malformed JSON files.
    final notesDir = Directory(fileService.getLumenNotesPath(userId));
    await File(p.join(notesDir.path, 'note-x.json.tmp-12345'))
        .writeAsString('{"id":"tmp"}');
    await File(p.join(notesDir.path, 'note-y.corrupt-12345.json'))
        .writeAsString('{broken');
    await File(p.join(notesDir.path, 'broken.json'))
        .writeAsString('{not valid json');

    final listedBeforeDelete = await handler.listNotes(userId);
    expect(listedBeforeDelete.length, 20);
    expect(await handler.countNotes(userId), listedBeforeDelete.length);

    // Verify deterministic sort: start desc, id asc on ties.
    for (var i = 1; i < listedBeforeDelete.length; i++) {
      final prev = listedBeforeDelete[i - 1];
      final curr = listedBeforeDelete[i];
      if (prev.start == curr.start) {
        expect(prev.id.compareTo(curr.id), lessThan(0));
      } else {
        expect(prev.start, greaterThan(curr.start));
      }
    }

    // Tombstone one note.
    final delEnv = wrapNoteEnvelope(
      mutationId: 'mut-batch-del',
      entityId: 'note-batch-03',
      baseVersion: 1,
      newVersion: 2,
      payload: {
        'id': 'note-batch-03',
        'version': 2,
        'deleted_at': '2026-12-25T13:00:00Z',
      },
    );
    expect(
      await handler.apply(delEnv, makeContext()),
      SyncDispatchOutcome.applied,
    );
    expect(await handler.listNotes(userId), hasLength(19));
    expect(await handler.countNotes(userId), 19);

    // After resetForNewRoom, state.records is cleared while files remain on disk.
    await handler.resetForNewRoom(
      userId: userId,
      roomDigest: 'new-room-digest',
    );
    expect((await handler.loadState(userId)).records, isEmpty);
    expect(await handler.listNotes(userId), hasLength(19));
    expect(await handler.countNotes(userId), 19);
  });
}
