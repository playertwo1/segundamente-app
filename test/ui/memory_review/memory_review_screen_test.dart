import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/memory_review/view_models/memory_review_viewmodel.dart';
import 'package:memex/ui/memory_review/widgets/memory_review_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MemoryReviewViewModel> pump(
  WidgetTester tester, {
  String lang = 'en',
  InMemoryMemoryReviewStore? store,
}) async {
  // Tall surface: the list builds lazily, so every row must fit on screen.
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = MemoryReviewViewModel(
    store: store ?? InMemoryMemoryReviewStore(sampleMemoryReviewItems()),
    scopes: sampleMemoryScopes,
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('pt')],
      home: MemoryReviewScreen(viewModel: vm),
    ),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('shows origin, date and reason of a suggestion', (tester) async {
    await pump(tester);
    final row = find.byKey(const Key('item-s2'));
    expect(row, findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('Suggested')),
        findsOneWidget);
    expect(
        find.descendant(
            of: row, matching: find.textContaining('Source: Sample task list')),
        findsOneWidget);
    expect(
        find.descendant(
            of: row, matching: find.textContaining('Why: Created tasks')),
        findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('05/12')),
        findsOneWidget);
  });

  testWidgets('a contradicting suggestion shows what the person declared',
      (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('conflict-s1')), findsOneWidget);
    expect(find.textContaining('Prefer short answers in the morning.'),
        findsWidgets);
  });

  testWidgets('a suggestion without evidence cannot be accepted',
      (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('accept-s3')), findsNothing);
    expect(find.byKey(const Key('discard-s3')), findsOneWidget);
    expect(find.textContaining('No evidence'), findsOneWidget);
  });

  // Study acceptance: find the origin and correct a fictitious item in up to
  // three interactions.
  testWidgets('correct a declared item in three interactions', (tester) async {
    final vm = await pump(tester);
    var interactions = 0;
    // 1: open edit on the item (its origin is already visible in the row).
    await tester.tap(find.byKey(const Key('edit-d1')));
    interactions++;
    await tester.pumpAndSettle();
    // 2: type the correction.
    await tester.enterText(
        find.byKey(const Key('edit-field')), 'Prefer detailed answers.');
    interactions++;
    // 3: save.
    await tester.tap(find.byKey(const Key('edit-save')));
    interactions++;
    await tester.pumpAndSettle();
    await tester.pump();
    expect(interactions, lessThanOrEqualTo(3));
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 'd1').text,
        'Prefer detailed answers.');
    expect(
      find.descendant(
        of: find.byKey(const Key('item-d1')),
        matching: find.text('Prefer detailed answers.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('discard offers undo and the item returns', (tester) async {
    final vm = await pump(tester);
    await tester.tap(find.byKey(const Key('discard-s2')));
    await tester.pumpAndSettle();
    await tester.pump();
    expect(find.byKey(const Key('item-s2')), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    await tester.pump();
    expect(find.byKey(const Key('item-s2')), findsOneWidget);
    expect(vm.canUndo, isFalse);
  });

  testWidgets('the undo notice leaves by itself', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('discard-s2')));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('no duplicates after reopening the screen', (tester) async {
    final store = InMemoryMemoryReviewStore(sampleMemoryReviewItems());
    await pump(tester, store: store);
    await tester.tap(find.byKey(const Key('accept-s2')));
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await pump(tester, store: store);
    expect(find.byKey(const Key('item-s2')), findsOneWidget);
    expect(find.textContaining('Declared by you'), findsWidgets);
  });

  testWidgets('scopes show only their own items', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Aria'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-d2')), findsOneWidget);
    expect(find.byKey(const Key('item-s4')), findsNothing);
    await tester.tap(find.text('Theo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('item-s4')), findsOneWidget);
    expect(find.byKey(const Key('item-d2')), findsNothing);
  });

  testWidgets('Portuguese labels', (tester) async {
    await pump(tester, lang: 'pt');
    expect(find.text('Revisar memória'), findsOneWidget);
    expect(find.textContaining('Declarada por você'), findsWidgets);
    expect(find.textContaining('Origem:'), findsWidgets);
  });

  testWidgets(
      'edit dialog shows title and label, supports cancel, and scrolls without overflow on small viewport with 1.5x text',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final vm = await pump(tester);
    final originalText = vm.itemsFor(null).firstWhere((i) => i.id == 'd1').text;
    await tester.tap(find.byKey(const Key('edit-d1')));
    await tester.pumpAndSettle();

    // Constrain available dialog height (simulating small screen + keyboard).
    tester.view.physicalSize = const Size(420, 720);
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.scrollable, isTrue);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Edit'),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('edit-field')))
          .decoration
          ?.labelText,
      'Memory text',
    );

    await tester.enterText(
      find.byKey(const Key('edit-field')),
      'Should not be saved',
    );
    final cancelButton = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Cancel'),
    );
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(
      vm.itemsFor(null).firstWhere((i) => i.id == 'd1').text,
      originalText,
    );
  });

  testWidgets('conflict renders BeforeAfterSplit and keeps 48dp action targets',
      (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('before-after-s1')), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('keep-s1'))).height,
        greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byKey(const Key('use-s1'))).height,
        greaterThanOrEqualTo(48));
  });
}
