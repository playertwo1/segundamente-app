import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_search_delegate.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeKnowledgeRouter implements MemexRouter {
  final queries = <String>[];
  final tokens = <PkmScanCancellationToken?>[];
  final completers = <Completer<Result<List<Map<String, dynamic>>>>>[];

  @override
  Future<Result<List<Map<String, dynamic>>>> searchPkmFiles(
    String query, {
    PkmScanCancellationToken? cancelToken,
  }) {
    queries.add(query);
    tokens.add(cancelToken);
    final completer = Completer<Result<List<Map<String, dynamic>>>>();
    completers.add(completer);
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets(
      'rapid query edits cancel prior scan token and never render stale results',
      (tester) async {
    final router = _FakeKnowledgeRouter();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showSearch(
                  context: context,
                  delegate: KnowledgeSearchDelegate(
                    router: router,
                    debounce: const Duration(milliseconds: 20),
                  ),
                );
              },
              child: const Text('Open Search'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Search'));
    await tester.pumpAndSettle();

    // Enter first query and wait for debounce to trigger search.
    await tester.enterText(find.byType(TextField), 'alpha');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    expect(router.queries, ['alpha']);
    expect(router.tokens, hasLength(1));
    final firstToken = router.tokens[0]!;
    expect(firstToken.isCancelled, isFalse);

    // Rapidly edit query to 'beta' — prior token must be cancelled immediately.
    await tester.enterText(find.byType(TextField), 'beta');
    await tester.pump();
    expect(firstToken.isCancelled, isTrue);

    // Wait for second debounce to fire.
    await tester.pump(const Duration(milliseconds: 30));
    expect(router.queries, ['alpha', 'beta']);
    expect(router.tokens, hasLength(2));
    final secondToken = router.tokens[1]!;
    expect(secondToken.isCancelled, isFalse);

    // Resolve second query first.
    router.completers[1].complete(const Ok([
      {
        'name': 'beta_note.md',
        'path': 'Notes/beta_note.md',
        'is_directory': false,
        'snippet': 'fresh beta snippet',
        'name_match': true,
      },
    ]));
    await tester.pump();
    expect(find.text('beta_note.md'), findsOneWidget);

    // Now resolve the stale first query — it must not overwrite the UI.
    router.completers[0].complete(const Ok([
      {
        'name': 'alpha_stale.md',
        'path': 'Notes/alpha_stale.md',
        'is_directory': false,
        'snippet': 'stale alpha snippet',
        'name_match': true,
      },
    ]));
    await tester.pump();
    expect(find.text('beta_note.md'), findsOneWidget);
    expect(find.text('alpha_stale.md'), findsNothing);
  });

  testWidgets('disposing search delegate cancels active scan token',
      (tester) async {
    final router = _FakeKnowledgeRouter();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showSearch(
                  context: context,
                  delegate: KnowledgeSearchDelegate(
                    router: router,
                    debounce: const Duration(milliseconds: 20),
                  ),
                );
              },
              child: const Text('Open Search'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Search'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'gamma');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));

    expect(router.tokens, hasLength(1));
    final activeToken = router.tokens.single!;
    expect(activeToken.isCancelled, isFalse);

    // Pop the search route to dispose _SearchResultsWidget.
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await tester.pumpAndSettle();

    expect(activeToken.isCancelled, isTrue);

    // Completing after dispose must not throw.
    router.completers.single.complete(const Ok([]));
    await tester.pump();
  });
}
