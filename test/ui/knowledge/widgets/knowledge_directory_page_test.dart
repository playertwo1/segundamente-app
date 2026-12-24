import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_directory_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRouter implements MemexRouter {
  _FakeRouter({required this.results});

  final List<Result<Map<String, dynamic>>> results;
  int listCalls = 0;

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
}
