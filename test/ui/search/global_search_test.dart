import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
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
  List<TodoItem> todos = [];
  List<TagModel> tags = [];
  final queries = <String>[];
  final scanTokens = <PkmScanCancellationToken?>[];
  Future<Result<List<Map<String, dynamic>>>> Function(
    String query,
    PkmScanCancellationToken? cancelToken,
  )? onSearchPkmFiles;
  Future<Result<List<TodoItem>>> Function()? onLoadTodos;

  @override
  Future<Result<List<TodoItem>>> loadTodos({
    bool includeDeleted = false,
  }) {
    final handler = onLoadTodos;
    if (handler != null) {
      return handler();
    }
    return Future.value(Ok(todos));
  }

  @override
  Future<Result<List<TagModel>>> fetchTags() async => Ok(tags);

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

TimelineCardModel _card(
  String id,
  String title, {
  DateTime? timestamp,
  List<String> tags = const [],
  List<AssetData>? assets,
}) =>
    TimelineCardModel(
      id: id,
      timestamp: timestamp ?? DateTime(2026, 11, 4, 7, 32),
      tags: tags,
      status: 'completed',
      title: title,
      uiConfigs: const [],
      assets: assets,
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
    DateTime Function()? nowProvider,
  }) async {
    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 10),
      nowProvider: nowProvider,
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
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('global-search-results')),
        matching: find.text('Conhecimento'),
      ),
      findsOneWidget,
    );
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

  test(
      'viewmodel filters deterministically by scope, media, date preset, and tags',
      () async {
    final now = DateTime(2026, 12, 17, 12, 0);
    router.tags = [
      TagModel(name: 'Viagem'),
      TagModel(name: 'Saúde'),
      TagModel(name: 'viagem'),
    ];
    router.cards = [
      _card(
        'c-recent-photo-viagem',
        'Trilha recente com foto',
        timestamp: DateTime(2026, 12, 14, 10, 0),
        tags: const ['Viagem', 'Saúde'],
        assets: [AssetData(type: 'image', url: 'fs://img1.jpg')],
      ),
      _card(
        'c-20d-audio',
        'Nota de áudio de 20 dias atrás',
        timestamp: DateTime(2026, 11, 27, 9, 0),
        tags: const ['Saúde'],
        assets: [AssetData(type: 'audio', url: 'fs://aud1.m4a')],
      ),
      _card(
        'c-this-year-both',
        'Registro de março com foto e áudio',
        timestamp: DateTime(2026, 3, 10, 18, 0),
        tags: const ['Viagem'],
        assets: [
          AssetData(type: 'image', url: 'fs://img2.jpg'),
          AssetData(type: 'audio', url: 'fs://aud2.m4a'),
        ],
      ),
      _card(
        'c-last-year',
        'Registro do ano passado',
        timestamp: DateTime(2025, 8, 1, 8, 0),
        tags: const ['Viagem'],
      ),
    ];
    router.files = [
      {'name': 'Guia de viagem.md', 'path': 'Resources/viagem.md'},
    ];

    final vm = GlobalSearchViewModel(
      router: router,
      debounce: const Duration(milliseconds: 1),
      nowProvider: () => now,
    );
    addTearDown(vm.dispose);

    await vm.init();
    expect(vm.availableTags.map((t) => t.name).toList(), ['Saúde', 'Viagem']);

    await vm.search('registro');
    expect(vm.cards.length, 4);
    expect(vm.files.length, 1);

    // Scope: Knowledge only
    vm.setSourceScope(SearchSourceScope.knowledge);
    expect(vm.cards, isEmpty);
    expect(vm.files.length, 1);
    expect(vm.activeFilterCount, 1);

    // Scope: Timeline only
    vm.setSourceScope(SearchSourceScope.timeline);
    expect(vm.cards.length, 4);
    expect(vm.files, isEmpty);

    // Reset scope to All
    vm.setSourceScope(SearchSourceScope.all);
    expect(vm.files.length, 1);

    // Media: Has photo (hides PKM files automatically)
    vm.toggleHasPhoto();
    expect(
      vm.cards.map((c) => c.id).toList(),
      ['c-recent-photo-viagem', 'c-this-year-both'],
    );
    expect(vm.files, isEmpty);

    // Media: Has photo + Has audio
    vm.toggleHasAudio();
    expect(vm.cards.map((c) => c.id).toList(), ['c-this-year-both']);
    expect(vm.activeFilterCount, 2);

    // Clear media, test date presets
    vm.clearFilters();
    expect(vm.hasActiveFilters, isFalse);
    expect(vm.resultCount, 5);

    vm.toggleDatePreset(SearchDatePreset.last7Days);
    expect(vm.cards.map((c) => c.id).toList(), ['c-recent-photo-viagem']);
    expect(vm.files, isEmpty);

    vm.toggleDatePreset(SearchDatePreset.last30Days);
    expect(
      vm.cards.map((c) => c.id).toList(),
      ['c-recent-photo-viagem', 'c-20d-audio'],
    );

    vm.toggleDatePreset(SearchDatePreset.thisYear);
    expect(
      vm.cards.map((c) => c.id).toList(),
      ['c-recent-photo-viagem', 'c-20d-audio', 'c-this-year-both'],
    );

    // Combine with tag filter (case-insensitive)
    vm.toggleTag('viagem');
    expect(
      vm.cards.map((c) => c.id).toList(),
      ['c-recent-photo-viagem', 'c-this-year-both'],
    );
    expect(vm.activeFilterCount, 2);

    // Preserve active filters across query edits
    vm.onQueryChanged('nova busca');
    expect(vm.datePreset, SearchDatePreset.thisYear);
    expect(vm.isTagSelected('Viagem'), isTrue);
  });

  testWidgets(
      'selecionar chips de foto e tag filtra resultados imediatamente com contagem ativa',
      (tester) async {
    final now = DateTime(2026, 12, 17, 12, 0);
    router.tags = [
      TagModel(name: 'Viagem'),
      TagModel(name: 'Trabalho'),
    ];
    router.cards = [
      _card(
        'c1',
        'Serra com foto e viagem',
        timestamp: DateTime(2026, 12, 15, 10, 0),
        tags: const ['Viagem'],
        assets: [AssetData(type: 'image', url: 'fs://photo1.jpg')],
      ),
      _card(
        'c2',
        'Serra sem foto',
        timestamp: DateTime(2026, 12, 15, 11, 0),
        tags: const ['Viagem'],
      ),
      _card(
        'c3',
        'Serra com foto de trabalho',
        timestamp: DateTime(2026, 12, 15, 12, 0),
        tags: const ['Trabalho'],
        assets: [AssetData(type: 'image', url: 'fs://photo2.jpg')],
      ),
    ];
    router.files = [
      {'name': 'Notas da serra.md', 'path': 'Resources/serra.md'},
    ];

    await pump(tester, nowProvider: () => now);

    await tester.enterText(find.byType(TextField), 'serra');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('4 registros'), findsOneWidget);

    // Tap "Com foto" chip -> immediately updates without re-typing query
    final photoChip = find.byKey(const ValueKey('search-filter-media-photo'));
    await tester.ensureVisible(photoChip);
    await tester.tap(photoChip);
    await tester.pump();

    expect(find.byKey(const ValueKey('search-card-c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c2')), findsNothing);
    expect(find.byKey(const ValueKey('search-card-c3')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('search-file-Resources/serra.md')),
      findsNothing,
    );
    expect(find.text('1 filtro ativo'), findsOneWidget);

    // Open Tag picker and select "Viagem"
    final tagsChip = find.byKey(const ValueKey('search-filter-tags'));
    await tester.dragUntilVisible(
      tagsChip,
      find.descendant(
        of: find.byKey(const ValueKey('global-search-filter-bar')),
        matching: find.byType(SingleChildScrollView),
      ),
      const Offset(-150, 0),
    );
    await tester.tap(tagsChip);
    await tester.pumpAndSettle();

    expect(find.text('Filtrar por tags'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('search-tag-option-Viagem')));
    await tester.pump();

    // Close bottom sheet
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('search-card-c1')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c3')), findsNothing);
    expect(find.text('1 registro'), findsOneWidget);
    expect(find.text('2 filtros ativos'), findsOneWidget);
    expect(find.text('#Viagem'), findsOneWidget);
  });

  testWidgets(
      'escopo Conhecimento e janela de 30 dias ocultam seções não correspondentes e preservam filtros ao editar consulta',
      (tester) async {
    final now = DateTime(2026, 12, 17, 12, 0);
    router.cards = [
      _card(
        'c-recent',
        'Projeto recente',
        timestamp: DateTime(2026, 12, 10, 9, 0),
      ),
      _card(
        'c-old',
        'Projeto antigo',
        timestamp: DateTime(2026, 9, 1, 9, 0),
      ),
    ];
    router.files = [
      {'name': 'Projeto PKM.md', 'path': 'Projects/projeto.md'},
    ];

    await pump(tester, nowProvider: () => now);
    await tester.enterText(find.byType(TextField), 'projeto');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('3 registros'), findsOneWidget);

    // Toggle Knowledge scope chip
    final knowledgeChip =
        find.byKey(const ValueKey('search-filter-scope-knowledge'));
    await tester.tap(knowledgeChip);
    await tester.pump();

    expect(find.byKey(const ValueKey('search-card-c-recent')), findsNothing);
    expect(find.byKey(const ValueKey('search-card-c-old')), findsNothing);
    expect(
      find.byKey(const ValueKey('search-file-Projects/projeto.md')),
      findsOneWidget,
    );
    expect(find.text('Cartões'), findsNothing);

    // Toggle Knowledge off, select Last 30 days
    await tester.tap(knowledgeChip);
    await tester.pump();

    final last30Chip =
        find.byKey(const ValueKey('search-filter-date-last30Days'));
    await tester.dragUntilVisible(
      last30Chip,
      find.descendant(
        of: find.byKey(const ValueKey('global-search-filter-bar')),
        matching: find.byType(SingleChildScrollView),
      ),
      const Offset(-150, 0),
    );
    await tester.tap(last30Chip);
    await tester.pump();

    expect(find.byKey(const ValueKey('search-card-c-recent')), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c-old')), findsNothing);
    expect(
      find.byKey(const ValueKey('search-file-Projects/projeto.md')),
      findsNothing,
    );

    // Edit query -> filter remains active
    await tester.enterText(find.byType(TextField), 'projeto atualizado');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('1 filtro ativo'), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c-old')), findsNothing);

    // Tap "Limpar tudo" chip -> restores all unfiltered results
    final clearAllChip = find.byKey(const ValueKey('search-filter-clear-all'));
    await tester.dragUntilVisible(
      clearAllChip,
      find.descendant(
        of: find.byKey(const ValueKey('global-search-filter-bar')),
        matching: find.byType(SingleChildScrollView),
      ),
      const Offset(-150, 0),
    );
    await tester.tap(clearAllChip);
    await tester.pump();

    expect(find.text('3 registros'), findsOneWidget);
    expect(find.byKey(const ValueKey('search-card-c-old')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('search-file-Projects/projeto.md')),
      findsOneWidget,
    );
  });

  testWidgets(
      'estado vazio filtrado explica o motivo e restaura resultados em um toque',
      (tester) async {
    router.cards = [
      _card('c1', 'Caminhada sem mídia'),
    ];

    await pump(tester);
    await tester.enterText(find.byType(TextField), 'caminhada');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.byKey(const ValueKey('search-card-c1')), findsOneWidget);

    // Activate Has audio -> 0 results
    final audioChip = find.byKey(const ValueKey('search-filter-media-audio'));
    await tester.dragUntilVisible(
      audioChip,
      find.descendant(
        of: find.byKey(const ValueKey('global-search-filter-bar')),
        matching: find.byType(SingleChildScrollView),
      ),
      const Offset(-120, 0),
    );
    await tester.tap(audioChip);
    await tester.pump();

    expect(find.text('Nenhum registro encontrado'), findsOneWidget);
    expect(
      find.text(
        'Nenhum registro corresponde aos filtros ativos. Limpe os filtros para ver todos os resultados.',
      ),
      findsOneWidget,
    );
    final clearFiltersBtn =
        find.byKey(const ValueKey('search-empty-clear-filters'));
    expect(clearFiltersBtn, findsOneWidget);

    // One-tap recovery restores results immediately
    await tester.tap(clearFiltersBtn);
    await tester.pump();
    expect(find.byKey(const ValueKey('search-card-c1')), findsOneWidget);
  });

  testWidgets(
      'chips de filtro respeitam alvo de 48dp, ícone explícito de seleção e semântica',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await pump(tester);

      final photoChip = find.byKey(const ValueKey('search-filter-media-photo'));
      await tester.dragUntilVisible(
        photoChip,
        find.descendant(
          of: find.byKey(const ValueKey('global-search-filter-bar')),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(-100, 0),
      );

      // Verify >= 48dp touch target
      final chipSize = tester.getSize(photoChip);
      expect(chipSize.height, greaterThanOrEqualTo(48));

      // Unselected: no check icon, semantics button=true, selected=false
      expect(
        find.descendant(of: photoChip, matching: find.byIcon(Icons.check)),
        findsNothing,
      );
      expect(
        tester.getSemantics(photoChip),
        matchesSemantics(
          label: 'Com foto',
          isButton: true,
          isFocusable: true,
          isSelected: false,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      // Select chip: shows explicit Icons.check + semantics selected=true
      await tester.tap(photoChip);
      await tester.pump();

      expect(
        find.descendant(of: photoChip, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(photoChip),
        matchesSemantics(
          label: 'Com foto',
          isButton: true,
          isFocusable: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    } finally {
      semantics.dispose();
    }
  });

  group('V3-01 loadTodos isolation and date search', () {
    TodoItem todo(
      String id,
      String text, {
      String due = '',
      String? dueDate,
      String? plannedDay,
      String? deletedAt,
    }) =>
        TodoItem(
          id: id,
          text: text,
          due: due,
          dueDate: dueDate,
          plannedDay: plannedDay,
          done: false,
          createdAt: '2026-12-20T09:00:00Z',
          deletedAt: deletedAt,
        );

    test('Result.error from loadTodos preserves cards/files and clears stale todos',
        () async {
      router.cards = [_card('c1', 'Nota de projeto')];
      router.files = [
        {'name': 'projeto.md', 'path': 'Resources/projeto.md'},
      ];
      router.todos = [todo('t1', 'Revisar projeto')];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      // Seed a successful search containing stale todos.
      await vm.search('projeto');
      expect(vm.cards, hasLength(1));
      expect(vm.files, hasLength(1));
      expect(vm.todos, hasLength(1));

      // Now loadTodos returns Error; cards & files must survive, todos cleared.
      router.onLoadTodos = () async => Error(StateError('todo store offline'));
      await vm.search('projeto');

      expect(vm.cards.map((c) => c.id), ['c1']);
      expect(vm.files.map((f) => f['path']), ['Resources/projeto.md']);
      expect(vm.todos, isEmpty);
      expect(vm.searching, isFalse);
      expect(vm.searched, isTrue);
    });

    test('async exception from loadTodos preserves cards/files and clears stale todos',
        () async {
      router.cards = [_card('c1', 'Nota de projeto')];
      router.files = [
        {'name': 'projeto.md', 'path': 'Resources/projeto.md'},
      ];
      router.todos = [todo('t1', 'Revisar projeto')];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      await vm.search('projeto');
      expect(vm.todos, hasLength(1));

      router.onLoadTodos = () => Future<Result<List<TodoItem>>>.error(
            StateError('corrupted todo cache'),
          );
      await vm.search('projeto');

      expect(vm.cards.map((c) => c.id), ['c1']);
      expect(vm.files.map((f) => f['path']), ['Resources/projeto.md']);
      expect(vm.todos, isEmpty);
      expect(vm.searching, isFalse);
      expect(vm.searched, isTrue);
    });

    test('sync exception from loadTodos preserves cards/files and active scanToken cancellation',
        () async {
      final scanCompleter = Completer<Result<List<Map<String, dynamic>>>>();
      router.cards = [_card('c1', 'Nota de projeto')];
      router.onSearchPkmFiles = (query, token) => scanCompleter.future;
      router.todos = [todo('t1', 'Revisar projeto')];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      router.onLoadTodos = () => throw StateError('sync todo failure');

      final pendingSearch = vm.search('projeto');
      final activeToken = router.scanTokens.single!;
      expect(activeToken.isCancelled, isFalse);

      // Completing scan resolves the search with cards & files preserved.
      scanCompleter.complete(const Ok([
        {'name': 'projeto.md', 'path': 'Resources/projeto.md'},
      ]));
      await pendingSearch;

      expect(vm.cards.map((c) => c.id), ['c1']);
      expect(vm.files.map((f) => f['path']), ['Resources/projeto.md']);
      expect(vm.todos, isEmpty);
      expect(vm.searching, isFalse);
      expect(vm.searched, isTrue);

      // Also verify cancellation still works while scan is in flight.
      final secondScanCompleter =
          Completer<Result<List<Map<String, dynamic>>>>();
      router.onSearchPkmFiles = (query, token) => secondScanCompleter.future;
      final secondSearch = vm.search('novo');
      final secondToken = router.scanTokens.last!;
      expect(secondToken.isCancelled, isFalse);
      vm.onQueryChanged('outro');
      expect(secondToken.isCancelled, isTrue);
      secondScanCompleter.complete(const Ok([]));
      await secondSearch;
    });

    test('late loadTodos failure from older query does not overwrite newer results',
        () async {
      final oldTodoCompleter = Completer<Result<List<TodoItem>>>();
      final newTodoCompleter = Completer<Result<List<TodoItem>>>();
      var callCount = 0;

      router.cards = [_card('c1', 'Alfa')];
      router.onLoadTodos = () {
        callCount++;
        return callCount == 1
            ? oldTodoCompleter.future
            : newTodoCompleter.future;
      };

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      final firstSearch = vm.search('alfa');
      final secondSearch = vm.search('alfa');

      newTodoCompleter.complete(Ok([todo('t-new', 'Alfa nova')]));
      await secondSearch;
      expect(vm.todos.map((t) => t.id), ['t-new']);
      expect(vm.cards.map((c) => c.id), ['c1']);

      oldTodoCompleter.completeError(StateError('stale failure'));
      await firstSearch;

      expect(vm.todos.map((t) => t.id), ['t-new']);
      expect(vm.cards.map((c) => c.id), ['c1']);
    });

    test('search matches dueDate and plannedDay and excludes tombstoned todos',
        () async {
      router.todos = [
        todo('t-due', 'Entregar relatório', dueDate: '2026-12-25'),
        todo('t-plan', 'Organizar mesa', plannedDay: '2026-12-28'),
        todo(
          't-dead',
          'Tarefa removida',
          dueDate: '2026-12-25',
          plannedDay: '2026-12-28',
          deletedAt: '2026-12-20T12:00:00Z',
        ),
      ];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      await vm.search('2026-12-25');
      expect(vm.todos.map((t) => t.id), ['t-due']);

      await vm.search('2026-12-28');
      expect(vm.todos.map((t) => t.id), ['t-plan']);
    });

    test('datePreset filters todos by dueDate and plannedDay instead of hiding them',
        () async {
      router.todos = [
        todo('t-recent-due', 'Pagar conta', dueDate: '2026-12-18'),
        todo('t-recent-plan', 'Revisar pauta', plannedDay: '2026-12-19'),
        todo('t-old', 'Arquivo antigo', dueDate: '2025-11-01'),
        todo('t-nodate', 'Sem prazo'),
      ];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
        nowProvider: () => DateTime(2026, 12, 20, 12),
      );
      addTearDown(vm.dispose);

      await vm.search('a');
      vm.toggleDatePreset(SearchDatePreset.last7Days);

      expect(vm.todos.map((t) => t.id), ['t-recent-due', 't-recent-plan']);

      // Media filter hides todos and sets hasCardMediaOrTagFilters.
      vm.toggleHasPhoto();
      expect(vm.hasCardMediaOrTagFilters, isTrue);
      expect(vm.todos, isEmpty);
    });

    test(
        'last7Days and last30Days exclude future dates and respect midnight boundary',
        () async {
      router.cards = [
        _card(
          'c-today-late',
          'Nota de hoje à noite',
          timestamp: DateTime(2026, 12, 20, 23, 59),
        ),
        _card(
          'c-future',
          'Nota futura',
          timestamp: DateTime(2026, 12, 21, 0, 1),
        ),
      ];
      router.todos = [
        todo('t-today', 'Tarefa de hoje', dueDate: '2026-12-20'),
        todo('t-tomorrow', 'Tarefa de amanhã', dueDate: '2026-12-21'),
        todo('t-next-month', 'Tarefa futura', plannedDay: '2027-01-15'),
      ];

      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
        nowProvider: () => DateTime(2026, 12, 20, 8, 0),
      );
      addTearDown(vm.dispose);

      await vm.search('a');
      vm.toggleDatePreset(SearchDatePreset.last7Days);

      expect(vm.cards.map((c) => c.id), ['c-today-late']);
      expect(vm.todos.map((t) => t.id), ['t-today']);

      vm.toggleDatePreset(SearchDatePreset.last30Days);
      expect(vm.cards.map((c) => c.id), ['c-today-late']);
      expect(vm.todos.map((t) => t.id), ['t-today']);
    });

    testWidgets('Buscar title uses Horizonte serif display font (Gelasio)',
        (tester) async {
      final vm = GlobalSearchViewModel(
        router: router,
        debounce: const Duration(milliseconds: 5),
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: GlobalSearchScreen(
            viewModel: vm,
            onOpenCard: (_) {},
            onOpenFile: (_) {},
          ),
        ),
      );
      await tester.pump();

      final titleWidget =
          tester.widget<Text>(find.text(UserStorage.l10n.globalSearchTitle));
      expect(titleWidget.style?.fontFamily, 'Gelasio');
    });
  });
}
