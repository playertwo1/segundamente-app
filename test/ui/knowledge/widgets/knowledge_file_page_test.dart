import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_file_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:memex/utils/result.dart';

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.content) : _responses = null;

  _FakeRouter.sequence(List<Object> responses)
      : content = '',
        _responses = responses;

  final String content;
  final List<Object>? _responses;
  int readCalls = 0;

  @override
  Future<Map<String, dynamic>> readPkmFile(String filePath) async {
    readCalls++;
    final responses = _responses;
    if (responses != null) {
      final index = readCalls - 1 < responses.length
          ? readCalls - 1
          : responses.length - 1;
      final item = responses[index];
      if (item is Exception) throw item;
      return {'content': item as String};
    }
    return {'content': content};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Future<void> pump(WidgetTester tester, _FakeRouter router) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KnowledgeFilePage(
          filePath: 'Guias/primeiros-passos.md',
          router: router,
        ),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('leitor mostra título, metadados, corpo e ação de compartilhar',
      (tester) async {
    await pump(
      tester,
      _FakeRouter(
        '# Guia de primeiros passos\n\n## Comece pelo que importa\n\n'
        'Registre uma ideia.\n\n- Anote com suas palavras\n- Revise antes de compartilhar\n',
      ),
    );

    expect(find.text('Guia de primeiros passos'), findsOneWidget);
    expect(find.text('Conhecimento · Markdown · 1 min'), findsOneWidget);
    expect(find.text('Comece pelo que importa'), findsOneWidget);
    expect(find.textContaining('Registre uma ideia.'), findsOneWidget);
    expect(find.textContaining('Anote com suas palavras'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('knowledge_file_download_button')),
      findsOneWidget,
    );
    expect(find.text('Compartilhar'), findsOneWidget);
  });

  testWidgets('sem título no texto usa o nome do arquivo', (tester) async {
    await pump(tester, _FakeRouter('Só um parágrafo.'));
    expect(find.text('primeiros-passos'), findsOneWidget);
  });

  testWidgets('mostra o guia legado sem alterar o nome nem o conteúdo salvo',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KnowledgeFilePage(
          filePath: 'Resources/Memex Guide.md',
          router: _FakeRouter('# Memex Guide\n\nTexto original.'),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text(UserStorage.l10n.userGuideTitle), findsOneWidget);
    expect(find.text('Memex Guide'), findsNothing);
    expect(find.textContaining('Texto original.'), findsOneWidget);
  });

  testWidgets(
      'erro ao ler arquivo esconde metadados e compartilhar e recarrega ao tentar novamente',
      (tester) async {
    final router = _FakeRouter.sequence([
      Exception('RAW_FILE_READ_ERROR'),
      '# Notas de projeto\n\nConteúdo recuperado.',
    ]);
    await pump(tester, router);

    expect(find.text(UserStorage.l10n.knowledgeFileLoadFailed), findsOneWidget);
    expect(find.textContaining('RAW_FILE_READ_ERROR'), findsNothing);
    expect(find.textContaining('Conhecimento · Markdown'), findsNothing);
    expect(
      find.byKey(const ValueKey('knowledge_file_download_button')),
      findsNothing,
    );

    final retryButton = find.widgetWithText(TextButton, UserStorage.l10n.retry);
    expect(retryButton, findsOneWidget);
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));
    expect(
      tester.widget<Text>(find.text(UserStorage.l10n.retry)).style?.color,
      AppColors.primary,
    );

    await tester.tap(retryButton);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(router.readCalls, 2);
    expect(find.text('Notas de projeto'), findsOneWidget);
    expect(find.text('Conhecimento · Markdown · 1 min'), findsOneWidget);
    expect(find.textContaining('Conteúdo recuperado.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('knowledge_file_download_button')),
      findsOneWidget,
    );
  });

  testWidgets('puxar para atualizar recupera erro de leitura do arquivo',
      (tester) async {
    final router = _FakeRouter.sequence([
      Exception('RAW_FILE_PULL_ERROR'),
      '# Notas de projeto\n\nRecuperado por gesto.',
    ]);
    await pump(tester, router);

    expect(find.text(UserStorage.l10n.knowledgeFileLoadFailed), findsOneWidget);
    await tester.fling(
      find.text(UserStorage.l10n.knowledgeFileLoadFailed),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(router.readCalls, 2);
    expect(find.textContaining('Recuperado por gesto.'), findsOneWidget);
  });
}
