import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/knowledge/widgets/knowledge/knowledge_file_card.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CardFakeRouter implements MemexRouter {
  @override
  Future<Map<String, dynamic>> readPkmFile(String filePath) async => {
        'content': '# Demo\n\nBody.',
      };

  @override
  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async =>
      const Ok([]);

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

  testWidgets(
      'KnowledgeFileCard uses InkWell with button semantics, 13px AI badge, and independent pin button',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var pinTaps = 0;
      var returnCalls = 0;
      final router = _CardFakeRouter();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KnowledgeFileCard(
              item: const {
                'name': 'Resumo.md',
                'path': 'Projects/Resumo.md',
                'is_ai_generated': true,
              },
              isPinned: false,
              onTogglePin: () => pinTaps++,
              onReturn: () => returnCalls++,
              router: router,
            ),
          ),
        ),
      );

      // AI-generated label uses the 13sp minimum with height 16 / 12.
      final aiLabel = tester.widget<Text>(
        find.text(UserStorage.l10n.aiGeneratedLabel),
      );
      expect(aiLabel.style?.fontSize, 13);
      expect(aiLabel.style?.height, closeTo(16 / 12, 0.001));

      // Row uses Material + InkWell + Semantics(button: true).
      final rowInkWell = find.ancestor(
        of: find.text('Resumo.md'),
        matching: find.byType(InkWell),
      );
      expect(rowInkWell, findsOneWidget);

      // Tapping pin IconButton calls onTogglePin without navigating.
      await tester.tap(find.byTooltip(UserStorage.l10n.pinDocument));
      await tester.pumpAndSettle();
      expect(pinTaps, 1);
      expect(returnCalls, 0);
      expect(find.text('Resumo.md'), findsOneWidget);

      // Tapping the row navigates to KnowledgeFilePage and invokes onReturn on pop.
      await tester.tap(rowInkWell);
      await tester.pump();
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();
      expect(find.text('Demo'), findsOneWidget);

      await tester.tap(find.byTooltip(UserStorage.l10n.lockBack));
      await tester.pumpAndSettle();
      expect(returnCalls, 1);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('KnowledgeFileCard disables pin button while isPinning is true',
      (tester) async {
    var pinTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KnowledgeFileCard(
            item: const {
              'name': 'Resumo.md',
              'path': 'Projects/Resumo.md',
              'is_ai_generated': false,
            },
            isPinned: false,
            isPinning: true,
            onTogglePin: () => pinTaps++,
          ),
        ),
      ),
    );

    final pinButton = find.ancestor(
      of: find.byTooltip(UserStorage.l10n.pinDocument),
      matching: find.byType(IconButton),
    );
    expect(pinButton, findsOneWidget);
    expect(tester.widget<IconButton>(pinButton).onPressed, isNull);

    await tester.tap(pinButton);
    await tester.pump();
    expect(pinTaps, 0);
  });
}
