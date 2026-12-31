import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/ui/knowledge/view_models/knowledge_base_viewmodel.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_base_screen.dart';
import 'package:memex/utils/user_storage.dart';

void main() {
  setUpAll(() async {
    await UserStorage.initL10n();
  });

  test('root listing helpers keep non-PARA folders and root files', () {
    final folders = additionalRootFoldersFromListing({
      'items': [
        {
          'name': 'Projects',
          'path': 'Projects',
          'is_directory': true,
        },
        {
          'name': 'Projects (Projekte)',
          'path': 'Projects (Projekte)',
          'is_directory': true,
        },
        {
          'name': 'Inbox',
          'path': 'Inbox',
          'is_directory': true,
        },
        {
          'name': 'Loose note.md',
          'path': 'Loose note.md',
          'is_directory': false,
        },
      ],
    });

    expect(
      folders.map((folder) => folder['path']),
      ['Inbox', 'Projects (Projekte)'],
    );

    final files = rootFilesFromListing({
      'items': [
        {
          'name': 'Projects',
          'path': 'Projects',
          'is_directory': true,
        },
        {
          'name': 'Loose note.md',
          'path': 'Loose note.md',
          'is_directory': false,
        },
      ],
    });

    expect(
      files.map((file) => file['path']),
      ['Loose note.md'],
    );
  });

  testWidgets(
      'renders additional root folders and files below fixed PARA cards',
      (tester) async {
    final viewModel = KnowledgeBaseViewModel(router: MemexRouter())
      ..categoryCounts = {
        'Projects': 0,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
        'Projects (Projekte)': 2,
      }
      ..additionalRootFolders = [
        {
          'name': 'Projects (Projekte)',
          'path': 'Projects (Projekte)',
          'is_directory': true,
          'item_count': 2,
        },
      ]
      ..rootLevelFiles = [
        {
          'name': 'Loose note.md',
          'path': 'Loose note.md',
          'is_directory': false,
          'is_ai_generated': false,
        },
      ];

    var menuTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: KnowledgeBaseScreen(
          viewModel: viewModel,
          onMenuTap: () => menuTaps++,
        ),
      ),
    );

    // P.A.R.A. is a grouped list (D-017): one labeled row per category.
    for (final label in [
      UserStorage.l10n.pkmCategoryProject,
      UserStorage.l10n.pkmCategoryArea,
      UserStorage.l10n.pkmCategoryResource,
      UserStorage.l10n.pkmCategoryArchive,
    ]) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(ListTile)),
        findsOneWidget,
      );
    }
    expect(find.byType(GridView), findsNothing);

    // Extra root folders keep their name and item count as a row.
    final folderRow = find.ancestor(
      of: find.text('Projects (Projekte)'),
      matching: find.byType(ListTile),
    );
    expect(folderRow, findsOneWidget);
    expect(
      find.descendant(of: folderRow, matching: find.text('2')),
      findsOneWidget,
    );
    expect(find.text('Loose note.md'), findsOneWidget);

    await tester.tap(find.byTooltip(UserStorage.l10n.navMenu));
    expect(menuTaps, 1);
  });

  testWidgets('groups existing guide files without changing their content',
      (tester) async {
    final viewModel = KnowledgeBaseViewModel(router: MemexRouter())
      ..categoryCounts = {
        'Projects': 0,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      }
      ..additionalRootFolders = [
        {
          'name': 'Guias',
          'path': 'Guias',
          'is_directory': true,
          'item_count': 1,
        },
      ]
      ..rootLevelFiles = [
        {
          'name': 'Anotação.md',
          'path': 'Anotação.md',
          'is_directory': false,
        },
      ]
      ..resourcesFiles = [
        {
          'name': 'Memex Guide.md',
          'path': 'Resources/Memex Guide.md',
          'is_directory': false,
        },
      ]
      ..recentFiles = [
        {
          'name': 'Memex Guide.md',
          'path': 'Resources/Memex Guide.md',
          'is_directory': false,
        },
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );

    expect(find.text(UserStorage.l10n.guides), findsOneWidget);
    expect(find.text(UserStorage.l10n.userGuideTitle), findsOneWidget);
    expect(find.text('Memex Guide.md'), findsNothing);
    expect(find.text('Guias'), findsOneWidget);
    expect(find.text('Anotação.md'), findsOneWidget);
    expect(
        find.text(UserStorage.l10n.noRecentChangesInThreeDays), findsOneWidget);
    expect(find.text(UserStorage.l10n.noGuidesSaved), findsNothing);
  });

  testWidgets('what changed comes first, with its date and its record',
      (tester) async {
    final viewModel = KnowledgeBaseViewModel(router: MemexRouter())
      ..recentFiles = [
        {
          'name': 'Horta.md',
          'path': 'Areas/Horta.md',
          'modified': DateTime(2026, 1, 20, 8).millisecondsSinceEpoch,
          'latest_fact_id': '2026/01/20.md#ts_5',
        },
        {
          'name': 'Solta.md',
          'path': 'Solta.md',
          'modified': DateTime(2026, 1, 19, 8).millisecondsSinceEpoch,
        },
      ];
    addTearDown(viewModel.dispose);
    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );

    final l10n = UserStorage.l10n;
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Horta.md'), lessThan(top(l10n.knowledgeFolders)));
    expect(top(l10n.knowledgeFolders), lessThan(top(l10n.pkmCategoryArea)));
    expect(find.text(l10n.knowledgeChangedOn('20/01/2026')), findsOneWidget);
    expect(find.text(l10n.pkmCategoryAreaSubtitle), findsOneWidget);
    // Only the file that cites a record offers to open one.
    expect(find.byTooltip(l10n.knowledgeSeeRecord), findsOneWidget);
    expect(find.text(l10n.aiGeneratedLabel), findsNothing);
  });

  testWidgets('recent files named like a guide stay listed outside GUIAS',
      (tester) async {
    final viewModel = KnowledgeBaseViewModel(router: MemexRouter())
      ..categoryCounts = {
        'Projects': 0,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      }
      ..recentFiles = [
        {
          'name': 'Guia de viagem.md',
          'path': 'Areas/Guia de viagem.md',
          'is_directory': false,
        },
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );

    expect(find.text('Guia de viagem.md'), findsOneWidget);
    expect(find.text(UserStorage.l10n.noGuidesSaved), findsOneWidget);
  });

  testWidgets('header controls meet tap target and label guidelines',
      (tester) async {
    final handle = tester.ensureSemantics();
    final viewModel = KnowledgeBaseViewModel(router: MemexRouter())
      ..categoryCounts = {
        'Projects': 0,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      };
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: KnowledgeBaseScreen(
          viewModel: viewModel,
          onMenuTap: () {},
        ),
      ),
    );

    final searchButton = find.ancestor(
      of: find.byTooltip(UserStorage.l10n.searchKnowledgeBase),
      matching: find.byType(IconButton),
    );
    expect(searchButton, findsOneWidget);
    final size = tester.getSize(searchButton);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('pins and unpins a document from the knowledge screen',
      (tester) async {
    final router = _PinFakeRouter();
    final viewModel = KnowledgeBaseViewModel(router: router)
      ..categoryCounts = {
        'Projects': 0,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      }
      ..recentFiles = [
        {
          'name': 'Roadmap.md',
          'path': 'Projects/Roadmap.md',
          'is_directory': false,
          'is_ai_generated': false,
        },
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );

    expect(
      find.text(UserStorage.l10n.pinnedDocuments),
      findsNothing,
    );

    await tester.tap(find.byTooltip(UserStorage.l10n.pinDocument));
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.pinnedDocuments),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('pinned_doc_Projects/Roadmap.md')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('pinned_doc_Projects/Roadmap.md')),
        matching: find.byTooltip(UserStorage.l10n.unpinDocument),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.pinnedDocuments),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('pinned_doc_Projects/Roadmap.md')),
      findsNothing,
    );
  });

  testWidgets('refreshes pinned section after pinning inside a folder',
      (tester) async {
    configureBundledGoogleFonts();
    final router = _PinFakeRouter(
      directoryItems: {
        'Projects': [
          {
            'name': 'Sprint.md',
            'path': 'Projects/Sprint.md',
            'is_directory': false,
            'is_ai_generated': false,
          },
        ],
      },
    );
    final viewModel = KnowledgeBaseViewModel(router: router)
      ..categoryCounts = {
        'Projects': 1,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      };
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('pinned_doc_Projects/Sprint.md')),
      findsNothing,
    );

    await tester.tap(find.text(UserStorage.l10n.pkmCategoryProject));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(find.text('Sprint.md'), findsOneWidget);
    await tester.tap(find.byTooltip(UserStorage.l10n.pinDocument));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(UserStorage.l10n.lockBack));
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.pinnedDocuments),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('pinned_doc_Projects/Sprint.md')),
      findsOneWidget,
    );
  });

  testWidgets('refreshes pinned section after pinning inside file reader',
      (tester) async {
    configureBundledGoogleFonts();
    final router = _PinFakeRouter(
      fileContents: {
        'Projects/Roadmap.md': '# Roadmap\n\nConteúdo.',
      },
    );
    final viewModel = KnowledgeBaseViewModel(router: router)
      ..categoryCounts = {
        'Projects': 1,
        'Areas': 0,
        'Resources': 0,
        'Archives': 0,
      }
      ..recentFiles = [
        {
          'name': 'Roadmap.md',
          'path': 'Projects/Roadmap.md',
          'is_directory': false,
          'is_ai_generated': false,
        },
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Roadmap.md'));
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('knowledge_file_pin_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(UserStorage.l10n.lockBack));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('pinned_doc_Projects/Roadmap.md')),
      findsOneWidget,
    );
  });

  testWidgets('section labels expose header semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final viewModel = KnowledgeBaseViewModel(router: _PinFakeRouter())
        ..pinnedFiles = [
          {
            'name': 'Pinned.md',
            'path': 'Projects/Pinned.md',
            'is_directory': false,
          },
        ];
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(
        MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
      );

      for (final label in [
        UserStorage.l10n.recentChanges,
        UserStorage.l10n.pinnedDocuments,
        UserStorage.l10n.knowledgeFolders,
        UserStorage.l10n.guides,
      ]) {
        final node = tester.getSemantics(find.text(label));
        expect(
          node.flagsCollection.isHeader,
          isTrue,
          reason: 'Expected "$label" to expose Semantics(header: true)',
        );
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('disables pin button while in flight and shows toast on error',
      (tester) async {
    final completer = Completer<Result<List<String>>>();
    final router = _PinFakeRouter(pinCompleter: completer);
    final viewModel = KnowledgeBaseViewModel(router: router)
      ..recentFiles = [
        {
          'name': 'Roadmap.md',
          'path': 'Projects/Roadmap.md',
          'is_directory': false,
          'is_ai_generated': false,
        },
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KnowledgeBaseScreen(viewModel: viewModel)),
    );

    final pinButtonFinder = find.ancestor(
      of: find.byTooltip(UserStorage.l10n.pinDocument),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(pinButtonFinder).onPressed, isNotNull);

    await tester.tap(pinButtonFinder);
    await tester.pump();

    expect(tester.widget<IconButton>(pinButtonFinder).onPressed, isNull);
    expect(router.setPinCalls, 1);

    completer.complete(Error(Exception('pin failed')));
    await tester.pumpAndSettle();

    expect(tester.widget<IconButton>(pinButtonFinder).onPressed, isNotNull);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(viewModel.isPinned('Projects/Roadmap.md'), isFalse);
  });
}

class _PinFakeRouter implements MemexRouter {
  _PinFakeRouter({
    this.directoryItems = const {},
    this.fileContents = const {},
    this.pinCompleter,
  });

  final Map<String, List<Map<String, dynamic>>> directoryItems;
  final Map<String, String> fileContents;
  final Completer<Result<List<String>>>? pinCompleter;
  final Set<String> pinned = {};
  int setPinCalls = 0;

  @override
  Future<Result<Map<String, dynamic>>> listPkmDirectory({String? path}) async =>
      Ok({'items': directoryItems[path] ?? const []});

  @override
  Future<Result<Map<String, int>>> countPkmItems(List<String> paths) async =>
      const Ok({});

  @override
  Future<Map<String, dynamic>> readPkmFile(String filePath) async => {
        'content': fileContents[filePath] ?? '# $filePath\n\nConteúdo.',
      };

  @override
  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async => Ok(
        pinned
            .map(
              (p) => {
                'name': p.split('/').last,
                'path': p,
                'is_directory': false,
                'is_ai_generated': false,
              },
            )
            .toList(),
      );

  @override
  Future<Result<List<String>>> setPkmFilePinned(
    String relativePath, {
    required bool pinned,
  }) async {
    setPinCalls++;
    if (pinCompleter != null) {
      return pinCompleter!.future;
    }
    if (pinned) {
      this.pinned.add(relativePath);
    } else {
      this.pinned.remove(relativePath);
    }
    return Ok(this.pinned.toList());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
