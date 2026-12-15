import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/glossary/view_models/glossary_viewmodel.dart';
import 'package:memex/ui/glossary/widgets/glossary_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Future<_FakeRouter> pump(WidgetTester tester, {List<String>? terms}) async {
    final router = _FakeRouter(terms ?? []);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: GlossaryScreen(viewModel: GlossaryViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Finder preview() => find.byKey(const ValueKey('glossary_preview'));

  testWidgets('no term: explanation and an empty preview', (tester) async {
    await pump(tester);
    expect(find.text(UserStorage.l10n.glossaryEmpty), findsOneWidget);
    expect(
      tester.widget<Text>(preview()).data,
      UserStorage.l10n.glossaryPreviewNone,
    );
  });

  testWidgets('an added term shows in the list, the count and the preview',
      (tester) async {
    final router = await pump(tester);
    await tester.enterText(
        find.byKey(const ValueKey('glossary_field')), 'Alvarenga');
    await tester.tap(find.byKey(const ValueKey('glossary_add')));
    await tester.pumpAndSettle();

    expect(router.terms, ['Alvarenga']);
    expect(find.text('1 de 50 termos'), findsOneWidget);
    final shown = tester.widget<Text>(preview()).data!;
    expect(shown, contains('Alvarenga'));
    expect(shown, startsWith('The user keeps these names'));
  });

  testWidgets('a repeated term is refused with a message', (tester) async {
    final router = await pump(tester, terms: ['Alvarenga']);
    await tester.enterText(
        find.byKey(const ValueKey('glossary_field')), 'alvarenga');
    await tester.tap(find.byKey(const ValueKey('glossary_add')));
    await tester.pumpAndSettle();
    expect(router.terms, ['Alvarenga']);
    expect(find.text(UserStorage.l10n.glossaryRejected), findsOneWidget);
  });

  testWidgets('removing a term updates the list', (tester) async {
    final router = await pump(tester, terms: ['A', 'B']);
    await tester.tap(find.byKey(const ValueKey('glossary_remove_A')));
    await tester.pumpAndSettle();
    expect(router.terms, ['B']);
  });

  testWidgets(
      'load failure hides raw exception and input field, recovers on retry tap',
      (tester) async {
    final router = _FakeRouter(['Alvarenga'], failLoadsRemaining: 1);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: GlossaryScreen(viewModel: GlossaryViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.glossaryLoadFailed), findsOneWidget);
    expect(find.textContaining('RAW_GLOSSARY_ERROR'), findsNothing);
    expect(find.byKey(const ValueKey('glossary_field')), findsNothing);

    final retryButton =
        find.widgetWithText(TextButton, UserStorage.l10n.retry);
    expect(retryButton, findsOneWidget);
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));
    expect(
      tester.widget<Text>(find.text(UserStorage.l10n.retry)).style?.color,
      AppColors.primary,
    );

    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(router.loadCalls, 2);
    expect(find.byKey(const ValueKey('glossary_field')), findsOneWidget);
    expect(find.text('Alvarenga'), findsOneWidget);
  });

  testWidgets('load failure recovers on pull-to-refresh', (tester) async {
    final router = _FakeRouter(['Lumen'], failLoadsRemaining: 1);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: GlossaryScreen(viewModel: GlossaryViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.fling(
      find.text(UserStorage.l10n.glossaryLoadFailed),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(router.loadCalls, 2);
    expect(find.text('Lumen'), findsOneWidget);
  });
}

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.terms, {this.failLoadsRemaining = 0});

  List<String> terms;
  int failLoadsRemaining;
  int loadCalls = 0;

  @override
  Future<Result<List<String>>> loadGlossary() async {
    loadCalls++;
    if (failLoadsRemaining > 0) {
      failLoadsRemaining--;
      return Error(Exception('RAW_GLOSSARY_ERROR'));
    }
    return Ok(terms);
  }

  @override
  Future<Result<List<String>>> updateGlossary(
    List<String> Function(List<String>) change,
  ) async {
    terms = change(terms);
    return Ok(terms);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
