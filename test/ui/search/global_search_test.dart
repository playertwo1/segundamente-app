import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/search/view_models/global_search_viewmodel.dart';
import 'package:memex/ui/search/widgets/global_search_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  List<TimelineCardModel> cards = [];
  List<Map<String, dynamic>> files = [];
  final queries = <String>[];
  final scanTokens = <PkmScanCancellationToken?>[];
  Future<Result<List<Map<String, dynamic>>>> Function(
    String query,
    PkmScanCancellationToken? cancelToken,
  )? onSearchPkmFiles;

  @override
  Future<Result<List<TimelineCardModel>>> searchCards(
    String query, {
    int limit = 50,
  }) async {
    queries.add(query);
    return Ok(cards);
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> searchPkmFiles(
    String query, {
    PkmScanCancellationToken? cancelToken,
  }) async {
    scanTokens.add(cancelToken);
    final handler = onSearchPkmFiles;
    if (handler != null) {
      return handler(query, cancelToken);
    }
    return Ok(files);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TimelineCardModel _card(String id, String title) => TimelineCardModel(
      id: id,
      timestamp: DateTime(2026, 11, 4, 7, 32),
      tags: const [],
      status: 'completed',
      title: title,
      uiConfigs: const [],
    );

void main() {
  late _FakeRouter router;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    router = _FakeRouter();
  });

  Future<GlobalSearchViewModel> pump(
    WidgetTester tester, {
    void Function(TimelineCardModel)? onCard,
    void Function(String)? onFile,
  }) async {
    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 10),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: GlobalSearchScreen(
          viewModel: vm,
          onOpenCard: onCard ?? (_) {},
          onOpenFile: onFile ?? (_) {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    return vm;
  }

  testWidgets('sem busca mostra as recentes e limpa a lista', (tester) async {
    SharedPreferences.setMockInitialValues({
      'language': 'pt',
      'global_search_recent': ['caminhada', 'ideias do projeto'],
    });
    await pump(tester);

    expect(find.text('Buscar em tudo'), findsOneWidget);
    expect(find.text('Buscas recentes'), findsOneWidget);
    expect(find.text('caminhada'), findsOneWidget);

    await tester.tap(find.text('Limpar recentes'));
    await tester.pump();
    expect(find.text('Buscas recentes'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('global_search_recent'), isNull);
  });

  testWidgets('resultados agrupados por tipo, com contagem', (tester) async {
    router.cards = [_card('c1', 'Caminhada na serra')];
    router.files = [
      {'name': 'Rotina de caminhada.md', 'path': 'Resources/rotina.md'},
    ];
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'caminhada');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('Resultados'), findsOneWidget);
    expect(find.text('2 registros'), findsOneWidget);
    expect(find.text('Cartões'), findsOneWidget);
    expect(find.text('Conhecimento'), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('search-file-Resources/rotina.md')),
      findsOneWidget,
    );
  });

  testWidgets('tocar num resultado abre o item e guarda a busca',
      (tester) async {
    router.cards = [_card('c1', 'Caminhada na serra')];
    TimelineCardModel? opened;
    await pump(tester, onCard: (c) => opened = c);

    await tester.enterText(find.byType(TextField), 'caminhada');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('search-card-c1')));
    await tester.pump();

    expect(opened?.id, 'c1');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('global_search_recent'), ['caminhada']);
  });

  testWidgets('sem resultados mostra o estado vazio e limpa a busca',
      (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'astronomia');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.text('Nenhum registro encontrado'), findsOneWidget);
    await tester.tap(find.text('Limpar busca'));
    await tester.pump();
    expect(find.text('Nenhum registro encontrado'), findsNothing);
  });

  test('uma busca nova descarta a resposta da anterior', () async {
    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 1),
    );
    router.cards = [_card('c1', 'A')];
    final first = vm.search('a');
    final second = vm.search('ab');
    await Future.wait([first, second]);
    expect(router.queries, ['a', 'ab']);
    expect(vm.searching, isFalse);
    vm.dispose();
  });

  test('recentes guardam no máximo oito, sem repetir', () async {
    final vm = GlobalSearchViewModel(router: router);
    for (var i = 0; i < 10; i++) {
      await vm.remember('q$i');
    }
    await vm.remember('q5');
    expect(vm.recents.length, GlobalSearchViewModel.maxRecent);
    expect(vm.recents.first, 'q5');
    expect(vm.recents.where((r) => r == 'q5').length, 1);
    vm.dispose();
  });

  test('onQueryChanged cancels prior scan token and ignores stale results',
      () async {
    final firstCompleter = Completer<Result<List<Map<String, dynamic>>>>();
    final secondCompleter = Completer<Result<List<Map<String, dynamic>>>>();
    var callCount = 0;

    router.onSearchPkmFiles = (query, token) {
      callCount++;
      return callCount == 1 ? firstCompleter.future : secondCompleter.future;
    };

    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 5),
    );

    final firstSearch = vm.search('alpha');
    expect(router.scanTokens, hasLength(1));
    final firstToken = router.scanTokens.first!;
    expect(firstToken.isCancelled, isFalse);

    // Typing a new query cancels the in-flight scan immediately.
    vm.onQueryChanged('beta');
    expect(firstToken.isCancelled, isTrue);

    // Trigger second search.
    final secondSearch = vm.search('beta');
    expect(router.scanTokens, hasLength(2));
    final secondToken = router.scanTokens.last!;
    expect(secondToken.isCancelled, isFalse);

    // Second search completes first with fresh results.
    secondCompleter.complete(const Ok([
      {'name': 'beta.md', 'path': 'Resources/beta.md'},
    ]));
    await secondSearch;
    expect(vm.files.map((f) => f['path']).toList(), ['Resources/beta.md']);

    // Stale first search completes later and must not overwrite results.
    firstCompleter.complete(const Ok([
      {'name': 'alpha.md', 'path': 'Resources/alpha.md'},
    ]));
    await firstSearch;
    expect(vm.files.map((f) => f['path']).toList(), ['Resources/beta.md']);

    vm.dispose();
  });

  test('submit and dispose cancel active scan tokens', () async {
    final firstCompleter = Completer<Result<List<Map<String, dynamic>>>>();
    final secondCompleter = Completer<Result<List<Map<String, dynamic>>>>();
    var callCount = 0;

    router.onSearchPkmFiles = (query, token) {
      callCount++;
      return callCount == 1 ? firstCompleter.future : secondCompleter.future;
    };

    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 5),
    );

    final firstSearch = vm.search('first');
    final firstToken = router.scanTokens.first!;
    expect(firstToken.isCancelled, isFalse);

    final submitFuture = vm.submit('second');
    expect(firstToken.isCancelled, isTrue);

    // Allow remember() to finish and second search to start.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(router.scanTokens, hasLength(2));
    final secondToken = router.scanTokens.last!;
    expect(secondToken.isCancelled, isFalse);

    vm.dispose();
    expect(secondToken.isCancelled, isTrue);

    firstCompleter.complete(const Ok([]));
    secondCompleter.complete(const Ok([]));
    await Future.wait([firstSearch, submitFuture]);
  });

  testWidgets(
      'destaca termos acentuados em âmbar para NFC, NFD e ligaduras sem RangeError',
      (tester) async {
    router.cards = [
      _card('c-nfc', 'Consulta médica com Maria'),
      _card('c-nfd', 'Pre\u0301via da localizac\u0327a\u0303o'),
      _card('c-lig', 'Cœur aberto'),
    ];
    await pump(tester);

    String? highlightedTextForCard(String cardId) {
      final rowFinder = find.byKey(ValueKey('search-card-$cardId'));
      final textWidget = tester.widget<Text>(
        find.descendant(of: rowFinder, matching: find.byType(Text)).first,
      );
      final span = textWidget.textSpan;
      if (span is! TextSpan || span.children == null) return null;
      for (final child in span.children!) {
        if (child is TextSpan && child.style?.color == AppColors.primary) {
          return child.text;
        }
      }
      return null;
    }

    // 1. Unaccented query with surrounding spaces highlights accented NFC word
    await tester.enterText(find.byType(TextField), '  medica  ');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(highlightedTextForCard('c-nfc'), 'médica');

    // 2. Prefix query on NFD text expands highlight end across trailing combining accent
    await tester.enterText(find.byType(TextField), 'pre');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(highlightedTextForCard('c-nfd'), 'Pre\u0301');

    // 3. Folded ligature query highlights original ligature character safely
    await tester.enterText(find.byType(TextField), 'coeur');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(highlightedTextForCard('c-lig'), 'Cœur');
  });
}
