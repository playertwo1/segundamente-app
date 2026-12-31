import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_directory_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRouter implements MemexRouter {
  _FakeRouter({
    required this.results,
    List<Map<String, dynamic>>? initialPinned,
    this.failSetPinned = false,
    this.pinCompleter,
    this.fileContents = const {},
  }) : pinnedFiles = List<Map<String, dynamic>>.from(initialPinned ?? const []);

  final List<Result<Map<String, dynamic>>> results;
  final List<Map<String, dynamic>> pinnedFiles;
  final bool failSetPinned;
  final Completer<Result<List<String>>>? pinCompleter;
  final Map<String, String> fileContents;
  int listCalls = 0;
  int setPinCalls = 0;

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<Map<String, dynamic>>> listPkmDirectory({String? path}) async {
    final index = listCalls < results.length ? listCalls : results.length - 1;
    listCalls++;
    return results[index];
  }

  @override
  Future<Result<Map<String, int>>> countPkmItems(
    List<String> paths,
  ) async =>
      Ok({for (final p in paths) p: 2});

  @override
  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async =>
      Ok(List<Map<String, dynamic>>.from(pinnedFiles));

  @override
  Future<Result<List<String>>> setPkmFilePinned(
    String relativePath, {
    required bool pinned,
  }) async {
    setPinCalls++;
    if (pinCompleter != null) {
      return pinCompleter!.future;
    }
    if (failSetPinned) {
      return Error(Exception('pin failed'));
    }
    if (pinned) {
      pinnedFiles.removeWhere((item) => item['path'] == relativePath);
      pinnedFiles.insert(0, {
        'name': relativePath.split('/').last,
        'path': relativePath,
        'is_directory': false,
        'is_ai_generated': false,
      });
    } else {
      pinnedFiles.removeWhere((item) => item['path'] == relativePath);
    }
    return Ok(pinnedFiles.map((item) => item['path'] as String).toList());
  }

  @override
  Future<Map<String, dynamic>> readPkmFile(String filePath) async => {
        'content': fileContents[filePath] ?? '# $filePath\n\nConteúdo.',
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Future<void> pumpPage(WidgetTester tester, _FakeRouter router) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KnowledgeDirectoryPage(
          path: 'Projetos',
          router: router,
        ),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();
  }

  testWidgets('shows localized error instead of emptyFolder and retries on tap',
      (tester) async {
    final router = _FakeRouter(
      results: [
        Error(Exception('RAW_DIR_FAILURE_TOKEN')),
        const Ok({
          'items': [
            {
              'name': 'Subpasta',
              'path': 'Projetos/Subpasta',
              'is_directory': true,
            },
          ],
        }),
      ],
    );

    await pumpPage(tester, router);

    expect(
      find.text(UserStorage.l10n.knowledgeDirectoryLoadFailed),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.emptyFolder), findsNothing);
    expect(find.textContaining('RAW_DIR_FAILURE_TOKEN'), findsNothing);

    final retryButton = find.widgetWithText(TextButton, UserStorage.l10n.retry);
    expect(retryButton, findsOneWidget);
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));
    expect(
      tester.widget<Text>(find.text(UserStorage.l10n.retry)).style?.color,
      AppColors.primary,
    );

    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(router.listCalls, 2);
    expect(find.text('Subpasta'), findsOneWidget);
    expect(find.text(UserStorage.l10n.knowledgeItemsCount(2)), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.knowledgeDirectoryLoadFailed),
      findsNothing,
    );
  });

  testWidgets('pull-to-refresh recovers after transient directory load error',
      (tester) async {
    final router = _FakeRouter(
      results: [
        Error(Exception('RAW_DIR_PULL_ERROR')),
        const Ok({
          'items': [
            {
              'name': 'Notas',
              'path': 'Projetos/Notas',
              'is_directory': true,
            },
          ],
        }),
      ],
    );

    await pumpPage(tester, router);

    expect(
      find.text(UserStorage.l10n.knowledgeDirectoryLoadFailed),
      findsOneWidget,
    );
    await tester.fling(
      find.text(UserStorage.l10n.knowledgeDirectoryLoadFailed),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(router.listCalls, 2);
    expect(find.text('Notas'), findsOneWidget);
  });

  testWidgets('pins and unpins a file directly inside directory listing',
      (tester) async {
    final router = _FakeRouter(
      results: [
        const Ok({
          'items': [
            {
              'name': 'Roadmap.md',
              'path': './Projetos\\Roadmap.md',
              'is_directory': false,
              'is_ai_generated': false,
            },
          ],
        }),
      ],
    );

    await pumpPage(tester, router);

    expect(find.byTooltip(UserStorage.l10n.pinDocument), findsOneWidget);
    expect(find.byTooltip(UserStorage.l10n.unpinDocument), findsNothing);

    await tester.tap(find.byTooltip(UserStorage.l10n.pinDocument));
    await tester.pumpAndSettle();

    expect(find.byTooltip(UserStorage.l10n.unpinDocument), findsOneWidget);
    expect(router.pinnedFiles.map((f) => f['path']), ['Projetos/Roadmap.md']);

    await tester.tap(find.byTooltip(UserStorage.l10n.unpinDocument));
    await tester.pumpAndSettle();

    expect(find.byTooltip(UserStorage.l10n.pinDocument), findsOneWidget);
    expect(router.pinnedFiles, isEmpty);
  });

  testWidgets('keeps prior pin state when setPkmFilePinned fails in folder',
      (tester) async {
    final router = _FakeRouter(
      failSetPinned: true,
      results: [
        const Ok({
          'items': [
            {
              'name': 'Roadmap.md',
              'path': 'Projetos/Roadmap.md',
              'is_directory': false,
              'is_ai_generated': false,
            },
          ],
        }),
      ],
    );

    await pumpPage(tester, router);

    await tester.tap(find.byTooltip(UserStorage.l10n.pinDocument));
    await tester.pumpAndSettle();

    expect(find.byTooltip(UserStorage.l10n.pinDocument), findsOneWidget);
    expect(find.byTooltip(UserStorage.l10n.unpinDocument), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('refreshes pinned state when returning from KnowledgeFilePage',
      (tester) async {
    final router = _FakeRouter(
      results: [
        const Ok({
          'items': [
            {
              'name': 'Roadmap.md',
              'path': 'Projetos/Roadmap.md',
              'is_directory': false,
              'is_ai_generated': false,
            },
          ],
        }),
      ],
      fileContents: const {
        'Projetos/Roadmap.md': '# Roadmap\n\nDetalhes.',
      },
    );

    await pumpPage(tester, router);
    expect(find.byTooltip(UserStorage.l10n.pinDocument), findsOneWidget);

    await tester.tap(find.text('Roadmap.md'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('knowledge_file_pin_button')));
    await tester.pumpAndSettle();
    expect(find.byTooltip(UserStorage.l10n.unpinDocument), findsOneWidget);

    await tester.tap(find.byTooltip(UserStorage.l10n.lockBack));
    await tester.pumpAndSettle();

    expect(find.byTooltip(UserStorage.l10n.unpinDocument), findsOneWidget);
    expect(find.byTooltip(UserStorage.l10n.pinDocument), findsNothing);
  });

  testWidgets('folder rows expose InkWell and Semantics(button: true)',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final router = _FakeRouter(
        results: [
          const Ok({
            'items': [
              {
                'name': 'Subpasta',
                'path': 'Projetos/Subpasta',
                'is_directory': true,
              },
            ],
          }),
        ],
      );

      await pumpPage(tester, router);

      final folderInkWell = find.ancestor(
        of: find.text('Subpasta'),
        matching: find.byType(InkWell),
      );
      expect(folderInkWell, findsOneWidget);

      final node = tester.getSemantics(find.text('Subpasta'));
      expect(node.flagsCollection.isButton, isTrue);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('disables pin button while request is in flight in folder',
      (tester) async {
    final completer = Completer<Result<List<String>>>();
    final router = _FakeRouter(
      pinCompleter: completer,
      results: [
        const Ok({
          'items': [
            {
              'name': 'Roadmap.md',
              'path': 'Projetos/Roadmap.md',
              'is_directory': false,
              'is_ai_generated': false,
            },
          ],
        }),
      ],
    );

    await pumpPage(tester, router);

    final pinButtonFinder = find.ancestor(
      of: find.byTooltip(UserStorage.l10n.pinDocument),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(pinButtonFinder).onPressed, isNotNull);

    await tester.tap(pinButtonFinder);
    await tester.pump();

    expect(tester.widget<IconButton>(pinButtonFinder).onPressed, isNull);
    expect(router.setPinCalls, 1);

    completer.complete(const Ok(['Projetos/Roadmap.md']));
    await tester.pumpAndSettle();

    final unpinButtonFinder = find.ancestor(
      of: find.byTooltip(UserStorage.l10n.unpinDocument),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(unpinButtonFinder).onPressed, isNotNull);
  });
}
