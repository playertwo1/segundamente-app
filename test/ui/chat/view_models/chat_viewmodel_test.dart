import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/chat/view_models/chat_viewmodel.dart';
import 'package:memex/utils/result.dart';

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

  group('visibleSessions search filtering', () {
    late _Router router;
    late ChatViewModel viewModel;

    setUp(() {
      router = _Router();
      viewModel = ChatViewModel(router: router)
        ..sessions = [
          {
            'session_id': 'reuniao',
            'title': 'Reunião de planejamento',
            'last_message_preview': 'Definir próximos passos',
          },
          {
            'session_id': 'cafe',
            'title': 'Cafe com a equipe',
            'last_message_preview': 'Ação rápida sobre o relatório',
          },
          {
            'session_id': 'nfd',
            'title': 'Reunia\u0303o trimestral',
            'last_message_preview': 'Revisar orçamento',
          },
          {
            'session_id': 'empty_fields',
            'title': null,
            'last_message_preview': null,
          },
        ];
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('returns all sessions when query is blank or whitespace', () {
      expect(viewModel.visibleSessions, hasLength(4));

      viewModel.setQuery('   ');
      expect(viewModel.visibleSessions, hasLength(4));
    });

    test('filters by title and last_message_preview case-insensitively', () {
      viewModel.setQuery('EQUIPE');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['cafe'],
      );

      viewModel.setQuery('PASSOS');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['reuniao'],
      );
    });

    test('matches Portuguese diacritics accent-insensitively (NFC and NFD)',
        () {
      viewModel.setQuery('reuniao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['reuniao', 'nfd'],
      );

      viewModel.setQuery('café');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['cafe'],
      );

      viewModel.setQuery('acao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['cafe'],
      );

      viewModel.setQuery('orcamento');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['nfd'],
      );
    });

    test('handles sessions with null or empty title and preview safely', () {
      viewModel.setQuery('inexistente');
      expect(viewModel.visibleSessions, isEmpty);

      viewModel.setQuery('');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        contains('empty_fields'),
      );
    });

    test('clearing the query restores all sessions', () {
      viewModel.setQuery('reuniao');
      expect(viewModel.visibleSessions, hasLength(2));

      viewModel.setQuery('');
      expect(viewModel.visibleSessions, hasLength(4));
    });

    test('deleting and undoing a session preserves active search filter',
        () async {
      viewModel.setQuery('reuniao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['reuniao', 'nfd'],
      );

      viewModel.hideForDeletion('reuniao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['nfd'],
      );
      expect(viewModel.query, 'reuniao');

      viewModel.undoDeletion('reuniao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['reuniao', 'nfd'],
      );

      viewModel.hideForDeletion('reuniao');
      await viewModel.confirmDeletion('reuniao');
      expect(viewModel.query, 'reuniao');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['nfd'],
      );
    });

    test('loadSessions preserves active search query', () async {
      viewModel.setQuery('relatorio');
      router.fetchedSessions = [
        {
          'session_id': 'fresh_1',
          'title': 'Relatório financeiro',
          'last_message_preview': 'Fechamento',
        },
        {
          'session_id': 'fresh_2',
          'title': 'Notas pessoais',
          'last_message_preview': 'Ideias',
        },
      ];

      await viewModel.loadSessions();
      expect(viewModel.query, 'relatorio');
      expect(
        viewModel.visibleSessions.map((s) => s['session_id']),
        ['fresh_1'],
      );
    });
  });
}

class _Router implements MemexRouter {
  bool deletes = true;
  List<Map<String, dynamic>> fetchedSessions = const [];

  @override
  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async =>
      Ok(fetchedSessions);

  @override
  Future<bool> deleteChatSession(String sessionId) async => deletes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
