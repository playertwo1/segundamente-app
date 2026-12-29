import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/ui/lumen_notes/view_models/lumen_notes_viewmodel.dart';
import 'package:memex/utils/result.dart';

SyncNote _note(String id, int start) => SyncNote.fromPayload({
      'id': id,
      'title': 'Note $id',
      'title_edited': false,
      'start': start,
      'end': start + 1000,
      'start_local': '2026-12-25 09:00',
      'app': 'Teams',
      'status': 'ready',
      'speakers': const [],
      'lines': const [],
      'summary': null,
      'key_points': const [],
      'todos': const [],
      'version': 1,
      'deleted_at': null,
    });

SyncNoteComment _comment(String id, String noteId, String content) =>
    SyncNoteComment.fromPayload({
      'id': id,
      'note_id': noteId,
      'character_id': 'socio_tecnico',
      'character_name': 'Sócio',
      'author_kind': 'persona',
      'content': content,
      'reply_to_id': null,
      'created_at': '2026-12-25T10:00:00.000Z',
      'version': 1,
      'deleted_at': null,
    });

class _StubRouter implements MemexRouter {
  Result<List<SyncNote>> notesResult = const Ok([]);
  Future<Result<List<SyncNoteComment>>> Function(String noteId)? commentsLoader;

  @override
  Future<Result<List<SyncNote>>> fetchLumenNotes() async => notesResult;

  @override
  Future<Result<List<SyncNoteComment>>> fetchLumenNoteComments(
    String noteId,
  ) {
    final loader = commentsLoader;
    if (loader != null) return loader(noteId);
    return Future.value(const Ok([]));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('loadNotes preserves router order and retains cached notes on error',
      () async {
    final router = _StubRouter();
    final n1 = _note('n1', 200);
    final n2 = _note('n2', 100);
    router.notesResult = Ok([n1, n2]);

    final vm = LumenNotesViewModel(router: router);
    addTearDown(vm.dispose);

    await vm.loadNotes();
    expect(vm.notes.map((n) => n.id), ['n1', 'n2']);
    expect(vm.errorMessage, isNull);

    router.notesResult = Error(StateError('read failed'));
    await vm.loadNotes();
    expect(vm.notes.map((n) => n.id), ['n1', 'n2']);
    expect(vm.errorMessage, isNotNull);
  });

  test(
      'loadComments tracks loading, records per-note error, and clears on retry',
      () async {
    final router = _StubRouter();
    final firstCompleter = Completer<Result<List<SyncNoteComment>>>();
    router.commentsLoader = (_) => firstCompleter.future;

    final vm = LumenNotesViewModel(router: router);
    addTearDown(vm.dispose);

    final pending = vm.loadComments('note-1');
    expect(vm.isLoadingComments('note-1'), isTrue);
    expect(vm.commentErrorFor('note-1'), isNull);

    firstCompleter.complete(Error(StateError('network error')));
    await pending;

    expect(vm.isLoadingComments('note-1'), isFalse);
    expect(vm.commentErrorFor('note-1'), contains('network error'));
    expect(vm.commentsFor('note-1'), isEmpty);

    // Retry clears error while loading and populates comments on success.
    final secondCompleter = Completer<Result<List<SyncNoteComment>>>();
    router.commentsLoader = (_) => secondCompleter.future;

    final retry = vm.loadComments('note-1');
    expect(vm.isLoadingComments('note-1'), isTrue);
    expect(vm.commentErrorFor('note-1'), isNull);

    secondCompleter.complete(Ok([_comment('c1', 'note-1', 'Loaded!')]));
    await retry;

    expect(vm.isLoadingComments('note-1'), isFalse);
    expect(vm.commentErrorFor('note-1'), isNull);
    expect(vm.commentsFor('note-1').map((c) => c.content), ['Loaded!']);
  });
}
