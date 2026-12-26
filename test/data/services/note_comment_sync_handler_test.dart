import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/note_comment_sync_handler.dart';
import 'package:memex/data/services/note_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:path/path.dart' as p;

void main() {
  const userId = 'user-syn-comments';
  const pcDeviceId = 'dev-syn-pc-01';
  const phoneDeviceId = 'dev-syn-phone-01';

  late Directory tempDir;
  late FileSystemService fileService;
  late List<SyncEnvelope> enqueued;
  late NoteSyncHandler noteHandler;
  late NoteCommentSyncHandler commentHandler;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('note_comment_sync_test_');
    fileService = FileSystemService.detached(dataRoot: tempDir.path);
    enqueued = [];

    noteHandler = NoteSyncHandler(
      fileService: fileService,
      onNoteStored: (noteId) => commentHandler.flushOrphansForNote(
        userId,
        noteId,
        nowMs: DateTime.utc(2026, 12, 25, 12, 0, 0).millisecondsSinceEpoch,
      ),
      onNoteDeleted: (noteId) => commentHandler.deleteAllForNote(
        userId,
        noteId,
      ),
    );
    commentHandler = NoteCommentSyncHandler(
      fileService: fileService,
      noteSyncHandler: noteHandler,
      onEnqueueEnvelope: (envelope) => enqueued.add(envelope),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SyncEntityHandlerContext makeContext({DateTime? now}) {
    final ts = (now ?? DateTime.utc(2026, 12, 25, 12, 0, 0));
    return SyncEntityHandlerContext(
      userId: userId,
      deviceId: phoneDeviceId,
      nowMs: ts.millisecondsSinceEpoch,
      nowIso: ts.toIso8601String(),
    );
  }

  SyncEnvelope makeNoteEnvelope({
    required String mutationId,
    required String noteId,
    int baseVersion = 0,
    int newVersion = 1,
    String title = 'Reunião sintética',
    String? deletedAt,
  }) =>
      SyncEnvelope(
        contractVersion: 1,
        mutationId: mutationId,
        deviceId: pcDeviceId,
        originRole: 'pc',
        entityType: 'note',
        entityId: noteId,
        baseVersion: baseVersion,
        newVersion: newVersion,
        updatedAt: deletedAt ?? '2026-12-25T12:00:00Z',
        payload: deletedAt != null
            ? {
                'id': noteId,
                'version': newVersion,
                'deleted_at': deletedAt,
              }
            : {
                'id': noteId,
                'title': title,
                'title_edited': false,
                'start': 1735100000000,
                'end': 1735101800000,
                'start_local': '2026-12-25 09:00',
                'app': 'Teams',
                'status': 'ready',
                'speakers': [
                  {'id': 'spk-1', 'name': 'Ana', 'color': 0, 'is_me': true},
                ],
                'lines': [
                  {
                    'id': 'ln-1',
                    'speaker': 'spk-1',
                    'start': 0.0,
                    'end': 3.5,
                    'text': 'Texto sintético.',
                  },
                ],
                'summary': 'Resumo sintético.',
                'key_points': ['Ponto A'],
                'todos': const [],
                'version': newVersion,
                'deleted_at': null,
              },
      );

  SyncEnvelope makeCommentEnvelope({
    required String mutationId,
    required String commentId,
    required String noteId,
    String characterId = 'socio_tecnico',
    String characterName = 'Sócio Técnico',
    String authorKind = 'persona',
    String content = 'Vale confirmar o prazo antes da sprint.',
    String? replyToId,
    String createdAt = '2026-12-25T12:01:00.123Z',
  }) =>
      SyncEnvelope(
        contractVersion: 1,
        mutationId: mutationId,
        deviceId: pcDeviceId,
        originRole: 'pc',
        entityType: 'note_comment',
        entityId: commentId,
        baseVersion: 0,
        newVersion: 1,
        updatedAt: createdAt,
        payload: {
          'id': commentId,
          'note_id': noteId,
          'character_id': characterId,
          'character_name': characterName,
          'author_kind': authorKind,
          'content': content,
          'reply_to_id': replyToId,
          'created_at': createdAt,
          'version': 1,
          'deleted_at': null,
        },
      );

  SyncEnvelope makeCommentDeleteEnvelope({
    required String mutationId,
    required String commentId,
    required String noteId,
    String deletedAt = '2026-12-25T12:05:00.456Z',
  }) =>
      SyncEnvelope(
        contractVersion: 1,
        mutationId: mutationId,
        deviceId: pcDeviceId,
        originRole: 'pc',
        entityType: 'note_comment',
        entityId: commentId,
        baseVersion: 1,
        newVersion: 2,
        updatedAt: deletedAt,
        payload: {
          'id': commentId,
          'note_id': noteId,
          'version': 2,
          'deleted_at': deletedAt,
        },
      );

  test(
      'persona comment arrives once, replay is ignored, user reply uses '
      'author_kind user with ISO UTC millis, and delete works on both sides',
      () async {
    expect(
      await noteHandler.apply(
        makeNoteEnvelope(mutationId: 'mut-note-001', noteId: 'note-syn-1'),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );

    final personaComment = makeCommentEnvelope(
      mutationId: 'mut-cmt-001',
      commentId: 'cmt-persona-1',
      noteId: 'note-syn-1',
    );
    expect(
      await commentHandler.apply(personaComment, makeContext()),
      SyncDispatchOutcome.applied,
    );
    // Replay with same comment id (even with a different mutation id) is ignored.
    final replay = makeCommentEnvelope(
      mutationId: 'mut-cmt-002',
      commentId: 'cmt-persona-1',
      noteId: 'note-syn-1',
      content: 'Conteúdo repetido não pode entrar.',
    );
    expect(
      await commentHandler.apply(replay, makeContext()),
      SyncDispatchOutcome.ignored,
    );

    var comments =
        await commentHandler.listCommentsForNote(userId, 'note-syn-1');
    expect(comments.length, 1);
    expect(comments.first.id, 'cmt-persona-1');
    expect(comments.first.authorKind, 'persona');
    expect(comments.first.content, 'Vale confirmar o prazo antes da sprint.');

    // Owner reply from phone.
    final replyEnv = await commentHandler.createUserReply(
      userId: userId,
      deviceId: phoneDeviceId,
      noteId: 'note-syn-1',
      content: 'Confirmado, fecha amanhã.',
      characterName: 'Rafa',
      replyToId: 'cmt-persona-1',
      commentId: 'cmt-user-1',
      mutationId: 'mut-cmt-user-1',
      now: DateTime.utc(2026, 12, 25, 12, 2, 3, 45),
    );
    expect(replyEnv.entityType, 'note_comment');
    expect(replyEnv.originRole, 'phone');
    expect(replyEnv.baseVersion, 0);
    expect(replyEnv.newVersion, 1);
    expect(replyEnv.payload['author_kind'], 'user');
    expect(replyEnv.payload['character_id'], 'user');
    expect(replyEnv.payload['character_name'], 'Rafa');
    expect(replyEnv.payload['reply_to_id'], 'cmt-persona-1');
    expect(replyEnv.payload['created_at'], '2026-12-25T12:02:03.045Z');
    // Valid contract payload.
    expect(SyncNoteComment.fromPayload(replyEnv.payload).id, 'cmt-user-1');
    expect(enqueued.length, 1);

    comments = await commentHandler.listCommentsForNote(userId, 'note-syn-1');
    expect(comments.map((c) => c.id).toList(), ['cmt-persona-1', 'cmt-user-1']);

    // Delete from PC removes persona comment; replay of delete is ignored.
    final pcDelete = makeCommentDeleteEnvelope(
      mutationId: 'mut-cmt-del-pc',
      commentId: 'cmt-persona-1',
      noteId: 'note-syn-1',
    );
    expect(
      await commentHandler.apply(pcDelete, makeContext()),
      SyncDispatchOutcome.applied,
    );
    expect(
      await commentHandler.apply(pcDelete, makeContext()),
      SyncDispatchOutcome.ignored,
    );
    // Recreating a tombstoned comment is ignored.
    expect(
      await commentHandler.apply(personaComment, makeContext()),
      SyncDispatchOutcome.ignored,
    );

    // Delete from phone emits short tombstone with note_id and version 2.
    final phoneDelete = await commentHandler.deleteComment(
      userId: userId,
      deviceId: phoneDeviceId,
      noteId: 'note-syn-1',
      commentId: 'cmt-user-1',
      mutationId: 'mut-cmt-del-ph',
      now: DateTime.utc(2026, 12, 25, 12, 6, 0, 7),
    );
    expect(phoneDelete.baseVersion, 1);
    expect(phoneDelete.newVersion, 2);
    expect(phoneDelete.payload.keys.toSet(), {
      'id',
      'note_id',
      'version',
      'deleted_at',
    });
    expect(phoneDelete.payload['id'], 'cmt-user-1');
    expect(phoneDelete.payload['note_id'], 'note-syn-1');
    expect(phoneDelete.payload['version'], 2);
    expect(phoneDelete.payload['deleted_at'], '2026-12-25T12:06:00.007Z');
    expect(enqueued.length, 2);

    comments = await commentHandler.listCommentsForNote(userId, 'note-syn-1');
    expect(comments, isEmpty);

    // Stored in separate state file sync_note_comments_state.json.
    final stateFile = File(
      p.join(
        fileService.getLumenNotesPath(userId),
        noteCommentSyncStateFileName,
      ),
    );
    expect(await stateFile.exists(), isTrue);
  });

  test(
      'comment before note waits in pending orphans and promotes on note arrival; '
      'orphan > 30 days is discarded; comment for tombstoned note is ignored',
      () async {
    final t0 = DateTime.utc(2026, 12, 1, 10, 0, 0);

    // Arrives before note-early.
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-orphan-1',
          commentId: 'cmt-early-1',
          noteId: 'note-early',
          createdAt: '2026-12-01T10:00:00.000Z',
        ),
        makeContext(now: t0),
      ),
      SyncDispatchOutcome.applied,
    );
    // Duplicate orphan is ignored.
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-orphan-dup',
          commentId: 'cmt-early-1',
          noteId: 'note-early',
        ),
        makeContext(now: t0),
      ),
      SyncDispatchOutcome.ignored,
    );
    // Orphan that will expire after 30 days.
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-orphan-old',
          commentId: 'cmt-old-1',
          noteId: 'note-never-arrived',
          createdAt: '2026-12-01T10:01:00.000Z',
        ),
        makeContext(now: t0),
      ),
      SyncDispatchOutcome.applied,
    );

    expect(
      await commentHandler.pendingOrphanCount(
        userId,
        nowMs: t0.millisecondsSinceEpoch,
      ),
      2,
    );
    expect(
      await commentHandler.listCommentsForNote(userId, 'note-early'),
      isEmpty,
    );

    // When note-early arrives, onNoteStored automatically promotes cmt-early-1.
    expect(
      await noteHandler.apply(
        makeNoteEnvelope(mutationId: 'mut-note-early', noteId: 'note-early'),
        makeContext(now: t0.add(const Duration(minutes: 5))),
      ),
      SyncDispatchOutcome.applied,
    );
    final promoted =
        await commentHandler.listCommentsForNote(userId, 'note-early');
    expect(promoted.map((c) => c.id).toList(), ['cmt-early-1']);
    expect(
      await commentHandler.pendingOrphanCount(
        userId,
        nowMs: t0.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
      ),
      1,
    );

    // After > 30 days, remaining orphan is discarded.
    final after31Days = t0.add(const Duration(days: 31));
    expect(
      await commentHandler.pendingOrphanCount(
        userId,
        nowMs: after31Days.millisecondsSinceEpoch,
      ),
      0,
    );

    // Delete a note with tombstone; subsequent comment for it is ignored.
    expect(
      await noteHandler.apply(
        makeNoteEnvelope(
          mutationId: 'mut-note-del-1',
          noteId: 'note-deleted',
          baseVersion: 1,
          newVersion: 2,
          deletedAt: '2026-12-25T12:00:00Z',
        ),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-cmt-dead',
          commentId: 'cmt-for-deleted',
          noteId: 'note-deleted',
        ),
        makeContext(),
      ),
      SyncDispatchOutcome.ignored,
    );
    expect(await commentHandler.pendingOrphanCount(userId), 0);
    expect(
      await commentHandler.listCommentsForNote(userId, 'note-deleted'),
      isEmpty,
    );
  });

  test('deleting a note removes all its comments and orphans without mutations',
      () async {
    expect(
      await noteHandler.apply(
        makeNoteEnvelope(mutationId: 'mut-note-casc', noteId: 'note-cascade'),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-cmt-c1',
          commentId: 'cmt-c1',
          noteId: 'note-cascade',
        ),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );
    expect(
      await commentHandler.apply(
        makeCommentEnvelope(
          mutationId: 'mut-cmt-c2',
          commentId: 'cmt-c2',
          noteId: 'note-cascade',
          authorKind: 'user',
          characterId: 'user',
          characterName: 'Rafa',
          replyToId: 'cmt-c1',
        ),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );
    expect(
      (await commentHandler.listCommentsForNote(userId, 'note-cascade')).length,
      2,
    );

    enqueued.clear();

    // Tombstone note triggers onNoteDeleted -> deleteAllForNote.
    expect(
      await noteHandler.apply(
        makeNoteEnvelope(
          mutationId: 'mut-note-casc-d',
          noteId: 'note-cascade',
          baseVersion: 1,
          newVersion: 2,
          deletedAt: '2026-12-25T13:00:00Z',
        ),
        makeContext(),
      ),
      SyncDispatchOutcome.applied,
    );

    expect(
      await commentHandler.listCommentsForNote(userId, 'note-cascade'),
      isEmpty,
    );
    expect(enqueued, isEmpty);
  });
}
