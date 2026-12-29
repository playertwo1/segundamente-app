import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/utils/result.dart';

/// ViewModel managing synced read-only Lumen notes and their comments.
class LumenNotesViewModel extends ChangeNotifier {
  LumenNotesViewModel({required MemexRouter router}) : _router = router;

  final MemexRouter _router;

  List<SyncNote> notes = const [];
  bool isLoading = false;
  String? errorMessage;

  final Map<String, List<SyncNoteComment>> _commentsByNote = {};
  final Set<String> _loadingCommentsFor = {};
  final Map<String, String> _commentErrorsByNote = {};

  /// Returns the currently loaded comments for [noteId] sorted chronologically.
  List<SyncNoteComment> commentsFor(String noteId) =>
      List.unmodifiable(_commentsByNote[noteId] ?? const <SyncNoteComment>[]);

  bool isLoadingComments(String noteId) => _loadingCommentsFor.contains(noteId);

  /// Returns the latest comment load error for [noteId], or null if none.
  String? commentErrorFor(String noteId) => _commentErrorsByNote[noteId];

  Future<void> loadNotes() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    final result = await _router.fetchLumenNotes();
    result.when(
      onOk: (items) {
        notes = List<SyncNote>.unmodifiable(items);
      },
      onError: (error, _) {
        errorMessage = '$error';
      },
    );

    isLoading = false;
    notifyListeners();
  }

  /// Pull-to-refresh: exchanges with Lumen, then reloads what is stored. A sync
  /// failure still shows the notes already on this device. Returns whether the
  /// exchange worked.
  Future<bool> refresh() async {
    final result = await _router.syncLumenNow();
    await loadNotes();
    return result.isOk;
  }

  Future<void> loadComments(String noteId) async {
    _loadingCommentsFor.add(noteId);
    _commentErrorsByNote.remove(noteId);
    notifyListeners();

    final result = await _router.fetchLumenNoteComments(noteId);
    result.when(
      onOk: (items) {
        _commentsByNote[noteId] = _sortComments(items);
        _commentErrorsByNote.remove(noteId);
      },
      onError: (error, _) {
        _commentErrorsByNote[noteId] = '$error';
      },
    );

    _loadingCommentsFor.remove(noteId);
    notifyListeners();
  }

  Future<Result<SyncNoteComment>> sendReply({
    required String noteId,
    required String content,
    String? replyToId,
  }) async {
    final result = await _router.replyToLumenNote(
      noteId: noteId,
      content: content,
      replyToId: replyToId,
    );
    result.when(
      onOk: (comment) {
        final current = [
          for (final existing
              in _commentsByNote[noteId] ?? const <SyncNoteComment>[])
            if (existing.id != comment.id) existing,
          comment,
        ];
        _commentsByNote[noteId] = _sortComments(current);
        notifyListeners();
      },
      onError: (_, __) {},
    );
    return result;
  }

  Future<Result<void>> deleteComment({
    required String noteId,
    required String commentId,
  }) async {
    final result = await _router.deleteLumenNoteComment(
      noteId: noteId,
      commentId: commentId,
    );
    result.when(
      onOk: (_) {
        final current = _commentsByNote[noteId];
        if (current != null) {
          _commentsByNote[noteId] = [
            for (final existing in current)
              if (existing.id != commentId) existing,
          ];
          notifyListeners();
        }
      },
      onError: (_, __) {},
    );
    return result;
  }

  static List<SyncNoteComment> _sortComments(List<SyncNoteComment> raw) {
    final copy = [...raw]..sort((a, b) {
        final ta = DateTime.tryParse(a.createdAt)?.toUtc();
        final tb = DateTime.tryParse(b.createdAt)?.toUtc();
        if (ta != null && tb != null) {
          final cmp = ta.compareTo(tb);
          if (cmp != 0) return cmp;
        } else {
          final cmp = a.createdAt.compareTo(b.createdAt);
          if (cmp != 0) return cmp;
        }
        return a.id.compareTo(b.id);
      });
    return copy;
  }
}
