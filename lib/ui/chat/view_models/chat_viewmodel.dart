import 'package:flutter/foundation.dart';

import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/text_folding.dart';

/// ViewModel for the Chat history page. Holds session list and delegates to [MemexRouter].
class ChatViewModel extends ChangeNotifier {
  ChatViewModel({
    required MemexRouter router,
    this.agentName,
  }) : _router = router;

  final MemexRouter _router;
  final String? agentName;

  List<Map<String, dynamic>> sessions = [];
  bool isLoading = false;

  /// The last load failed. Sessions already on screen are kept.
  bool loadFailed = false;
  String query = '';

  Map<String, CharacterModel> _personas = const {};

  /// Deleted on screen while Undo is still offered; the files are untouched.
  final Set<String> _pendingDeletion = {};
  bool _disposed = false;

  /// Sessions that match [query] and are not waiting to be deleted.
  List<Map<String, dynamic>> get visibleSessions {
    final needle = foldText(query.trim());
    return [
      for (final session in sessions)
        if (!_pendingDeletion.contains(session['session_id']) &&
            (needle.isEmpty ||
                foldText(
                  '${session['title'] ?? ''}\n'
                  '${session['last_message_preview'] ?? ''}',
                ).contains(needle)))
          session,
    ];
  }

  /// Personas that spoke in [session], latest first. Deleted ones are skipped.
  List<CharacterModel> participantsOf(Map<String, dynamic> session) => [
        for (final id in (session['participants'] as List?) ?? const [])
          if (_personas[id] case final persona?) persona,
      ];

  void setQuery(String value) {
    if (value == query) return;
    query = value;
    _notify();
  }

  Future<void> loadSessions() async {
    isLoading = sessions.isEmpty;
    _notify();
    final result = await _router.fetchChatSessions(agentName: agentName);
    result.when(
      onOk: (list) {
        sessions = list;
        loadFailed = false;
      },
      onError: (_, __) => loadFailed = true,
    );
    isLoading = false;
    _notify();
  }

  Future<void> loadPersonas() async {
    final result = await _router.fetchCharacters();
    result.when(
      onOk: (list) {
        _personas = {for (final persona in list) persona.id: persona};
        _notify();
      },
      // Portraits are decoration here: the list works without them.
      onError: (_, __) {},
    );
  }

  /// Hides the session. Nothing is erased until [confirmDeletion].
  void hideForDeletion(String sessionId) {
    _pendingDeletion.add(sessionId);
    _notify();
  }

  void undoDeletion(String sessionId) {
    _pendingDeletion.remove(sessionId);
    _notify();
  }

  /// Erases a hidden session. On failure the session comes back to the list.
  Future<void> confirmDeletion(String sessionId) async {
    if (!_pendingDeletion.contains(sessionId)) return;
    try {
      await deleteSession(sessionId);
    } finally {
      undoDeletion(sessionId);
    }
  }

  Future<void> deleteSession(String sessionId) async {
    if (!await _router.deleteChatSession(sessionId)) {
      throw StateError('session was not deleted');
    }
    // The list may have changed meanwhile, so remove by id, not by position.
    sessions = [
      for (final session in sessions)
        if (session['session_id'] != sessionId) session,
    ];
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
