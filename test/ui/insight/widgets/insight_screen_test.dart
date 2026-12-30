import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/domain/models/knowledge_insight_card.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/insight/widgets/insight_cards/highlight_card.dart';
import 'package:memex/ui/insight/widgets/insight_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    EventBusService.instance.clearHandlers();
    SharedPreferences.setMockInitialValues({});
    await UserStorage.saveUser('insight_screen_test_user');
    await UserStorage.setLocale(const Locale('en'));
  });

  tearDown(() {
    EventBusService.instance.clearHandlers();
  });

  testWidgets('shows all insights without activity statistics navigation', (
    tester,
  ) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [
        _insight(id: 'first', quote: 'First insight'),
        _insight(id: 'second', quote: 'Second insight'),
      ];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(
            viewModel: viewModel,
            isEmbedded: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('First insight'), findsOneWidget);
    expect(find.text('Second insight'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('user_stats_overview_card')),
      findsNothing,
    );
    expect(find.text('Activity stats'), findsNothing);
  });

  testWidgets('empty insight state contains no sample records', (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [];
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(viewModel: viewModel, isEmbedded: true),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(UserStorage.l10n.insightEmptyTitle), findsOneWidget);
    expect(find.text(UserStorage.l10n.insightEmptyBody), findsOneWidget);
    // Insights come on their own, and the user can ask for one now.
    expect(find.byKey(const ValueKey('insight_analyze_now')), findsOneWidget);
    expect(find.byKey(const ValueKey('insight_last_run')), findsNothing);
  });

  testWidgets('the empty state says why the last analysis found nothing',
      (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = []
      ..lastRun = InsightRunStatus(
        outcome: InsightOutcome.noPattern,
        detail: 'Only one record about Atlas.',
        at: DateTime(2026, 11, 8, 17, 5),
      );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(viewModel: viewModel, isEmbedded: true),
        ),
      ),
    );
    await tester.pump();

    final message = tester
        .widget<Text>(find.byKey(const ValueKey('insight_last_run')))
        .data!;
    expect(message, contains('08/11 17:05'));
    expect(message, contains('Only one record about Atlas.'));
  });

  testWidgets('with insights the analyze button stays pinned while scrolling',
      (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = List.generate(
        20,
        (index) => _insight(id: 'insight-$index', quote: 'Insight $index'),
      )
      ..lastRun = const InsightRunStatus(outcome: InsightOutcome.saved);
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(viewModel: viewModel, isEmbedded: true),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Insight 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('insight_analyze_now')), findsOneWidget);
  });

  testWidgets('while analyzing the button gives way to a progress note',
      (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = []
      ..analyzing = true;
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(viewModel: viewModel, isEmbedded: true),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('insight_analyze_now')), findsNothing);
    expect(find.text(UserStorage.l10n.insightAnalyzing), findsOneWidget);
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    InsightViewModel viewModel, {
    bool isEmbedded = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: InsightScreen(viewModel: viewModel, isEmbedded: isEmbedded),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a tap on More actions opens them, and deleting asks first',
      (tester) async {
    final l10n = UserStorage.l10n;
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [
        _insight(id: 'first', quote: 'First insight'),
        _insight(id: 'second', quote: 'Second insight'),
      ];
    addTearDown(viewModel.dispose);
    await pumpScreen(tester, viewModel);
    expect(find.text(l10n.reorderInsights), findsNothing);

    await tester.tap(find.byKey(const ValueKey('insight_more_second')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.insightPin), findsOneWidget);
    expect(find.text(l10n.reorderInsights), findsOneWidget);

    // Deleting asks first, and backing out keeps the insight.
    await tester.tap(find.text(l10n.delete));
    await tester.pumpAndSettle();
    expect(find.text(l10n.confirmDeleteCardMessage), findsOneWidget);
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      AppColors.surface,
    );
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(viewModel.insights, hasLength(2));

    await tester.tap(find.byKey(const ValueKey('insight_more_second')));
    await tester.pumpAndSettle();
    expect(viewModel.activeCardId, isNull);
    expect(find.text(l10n.reorderInsights), findsNothing);
  });

  testWidgets('a long press is a shortcut to the same actions', (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [_insight(id: 'first', quote: 'First insight')];
    addTearDown(viewModel.dispose);
    await pumpScreen(tester, viewModel);

    await tester
        .longPress(find.byKey(const ValueKey('insight_card_actions_first')));
    await tester.pumpAndSettle();
    expect(viewModel.activeCardId, 'first');
    expect(find.text(UserStorage.l10n.delete), findsOneWidget);
  });

  testWidgets('the first insight comes whole and the others as lines',
      (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [
        _insight(id: 'first', quote: 'First insight'),
        _insight(id: 'second', quote: 'Second insight')
            .copyWith(relatedFactIds: ['a', 'b', 'c']),
      ];
    addTearDown(viewModel.dispose);
    await pumpScreen(tester, viewModel);

    expect(find.byType(HighlightCard), findsOneWidget);
    expect(find.text('Second insight'), findsOneWidget);
    // The sample is written when known and never shown as zero.
    expect(find.text(UserStorage.l10n.insightBasedOn(3)), findsOneWidget);
    expect(find.text(UserStorage.l10n.insightBasedOn(0)), findsNothing);
  });

  testWidgets('as a screen of its own it has a title and a way back',
      (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [_insight(id: 'first', quote: 'First insight')];
    addTearDown(viewModel.dispose);
    await pumpScreen(tester, viewModel, isEmbedded: false);

    expect(find.text(UserStorage.l10n.insightsTitle), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
  });

  testWidgets('rows expose labels and touch targets', (tester) async {
    final viewModel = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [
        _insight(id: 'first', quote: 'First insight'),
        _insight(id: 'second', quote: 'Second insight'),
      ];
    addTearDown(viewModel.dispose);
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, viewModel);

    for (final id in ['first', 'second']) {
      expect(
        tester
            .getSemantics(find.byKey(ValueKey('insight_card_tap_$id')))
            .label
            .toLowerCase(),
        contains(id),
      );
    }
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}

KnowledgeInsightCard _insight({
  required String id,
  required String quote,
}) {
  return KnowledgeInsightCard(
    id: id,
    title: quote,
    html: '',
    createdAt: 0,
    isPinned: false,
    sortOrder: 0,
    tags: const [],
    widgetType: 'native',
    widgetTemplate: 'highlight_card_v1',
    widgetData: {'quote_content': quote},
  );
}
