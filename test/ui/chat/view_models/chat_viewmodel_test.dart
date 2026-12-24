import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/chat/view_models/chat_viewmodel.dart';

void main() {
  test('a conversation leaves the list only when it was really deleted',
      () async {
    final router = _Router();
    final viewModel = ChatViewModel(router: router)
      ..sessions = [
        {'session_id': 'a'},
        {'session_id': 'b'},
      ];
    addTearDown(viewModel.dispose);

    router.deletes = false;
    await expectLater(viewModel.deleteSession('a'), throwsStateError);
    expect(viewModel.sessions, hasLength(2));

    router.deletes = true;
    await viewModel.deleteSession('a');
    expect(viewModel.sessions.single['session_id'], 'b');
  });
}

class _Router implements MemexRouter {
  bool deletes = true;

  @override
  Future<bool> deleteChatSession(String sessionId) async => deletes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
