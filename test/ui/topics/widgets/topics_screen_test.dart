import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/topic.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/topics/view_models/topics_viewmodel.dart';
import 'package:memex/ui/topics/widgets/topics_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Future<_FakeRouter> pump(
    WidgetTester tester, {
    List<Topic> topics = const [],
  }) async {
    final router = _FakeRouter(topics);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: TopicsScreen(viewModel: TopicsViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('no topic shows an explanation', (tester) async {
    await pump(tester);
    expect(find.text(UserStorage.l10n.topicsEmpty), findsOneWidget);
  });

  testWidgets('creates a project, shows its kind, refuses a repeated name',
      (tester) async {
    final router = await pump(tester);

    Future<void> create(String name, {bool project = false}) async {
      await tester.tap(find.byKey(const ValueKey('topic_new')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('topic_name_field')), name);
      if (project) {
        await tester.tap(find.byKey(const ValueKey('topic_is_project')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('topic_name_save')));
      await tester.pumpAndSettle();
    }

    await create('Obra', project: true);
    expect(router.topics.single.isProject, isTrue);
    expect(find.text('Projeto · nenhuma sessão'), findsOneWidget);

    await create('obra');
    expect(router.topics, hasLength(1));
    expect(find.text(UserStorage.l10n.topicNameInvalid), findsOneWidget);
  });

  testWidgets('marking a session links it, unmarking removes it',
      (tester) async {
    final router = await pump(
      tester,
      topics: addTopic(const [], id: 't1', name: 'Casa'),
    );
    await tester.tap(find.byKey(const ValueKey('topic_row_t1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('topic_session_s1')));
    await tester.pumpAndSettle();
    expect(router.topics.single.sessionIds, ['s1']);

    await tester.tap(find.byKey(const ValueKey('topic_session_s1')));
    await tester.pumpAndSettle();
    expect(router.topics.single.sessionIds, isEmpty);
  });

  testWidgets('rename and delete work from the detail', (tester) async {
    final router = await pump(
      tester,
      topics: addTopic(const [], id: 't1', name: 'Casa'),
    );
    await tester.tap(find.byKey(const ValueKey('topic_row_t1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('topic_rename')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('topic_name_field')), 'Apartamento');
    await tester.tap(find.byKey(const ValueKey('topic_name_save')));
    await tester.pumpAndSettle();
    expect(router.topics.single.name, 'Apartamento');

    await tester.tap(find.byKey(const ValueKey('topic_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('topic_delete_confirm')));
    await tester.pumpAndSettle();
    expect(router.topics, isEmpty);
    expect(find.text(UserStorage.l10n.topicsEmpty), findsOneWidget);
  });

  testWidgets(
      'topic name dialog shows label, supports cancel, and scrolls without overflow on small viewport with 1.5x text',
      (tester) async {
    tester.view.physicalSize = const Size(360, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final router = await pump(tester);
    final newButton = find.byKey(const ValueKey('topic_new'));
    await tester.ensureVisible(newButton);
    await tester.tap(newButton);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.scrollable, isTrue);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('topic_name_field')))
          .decoration
          ?.labelText,
      UserStorage.l10n.topicNameLabel,
    );

    await tester.enterText(
      find.byKey(const ValueKey('topic_name_field')),
      'Descartado',
    );
    final cancelButton = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(UserStorage.l10n.cancel),
    );
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(router.topics, isEmpty);
  });

  testWidgets('load failure hides raw exception and recovers on retry tap',
      (tester) async {
    final router = _FakeRouter(
      addTopic(const [], id: 't1', name: 'Casa'),
      failLoadsRemaining: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: TopicsScreen(viewModel: TopicsViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.topicsLoadFailed), findsOneWidget);
    expect(find.textContaining('RAW_TOPICS_ERROR'), findsNothing);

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
    expect(find.text('Casa'), findsOneWidget);
  });

  testWidgets('load failure recovers on pull-to-refresh', (tester) async {
    final router = _FakeRouter(
      addTopic(const [], id: 't1', name: 'Projeto'),
      failLoadsRemaining: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: TopicsScreen(viewModel: TopicsViewModel(router: router)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.fling(
      find.text(UserStorage.l10n.topicsLoadFailed),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(router.loadCalls, 2);
    expect(find.text('Projeto'), findsOneWidget);
  });
}

class _FakeRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeRouter(this.topics, {this.failLoadsRemaining = 0});

  List<Topic> topics;
  int failLoadsRemaining;
  int loadCalls = 0;

  @override
  Future<Result<List<Topic>>> loadTopics() async {
    loadCalls++;
    if (failLoadsRemaining > 0) {
      failLoadsRemaining--;
      return Error(Exception('RAW_TOPICS_ERROR'));
    }
    return Ok(topics);
  }

  @override
  Future<Result<List<Topic>>> updateTopics(
    List<Topic> Function(List<Topic>) change,
  ) async {
    topics = change(topics);
    return Ok(topics);
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async =>
      const Ok([
        {'session_id': 's1', 'title': 'Reunião da obra'},
      ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
