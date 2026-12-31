import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/view_models/chat_viewmodel.dart';
import 'package:memex/ui/chat/widgets/chat_history_screen.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRouter extends Fake implements MemexRouter {
  final deleted = <String>[];
  bool failDeletion = false;
  bool failLoad = false;
  List<Map<String, dynamic>>? sessionsOverride;

  @override
  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async {
    if (failLoad) return Error(StateError('disk'), StackTrace.empty);
    if (sessionsOverride != null) return Ok(sessionsOverride!);
    return const Ok([
      {
        'session_id': 'a',
        'title': 'Weekly plan',
        'last_message_preview': 'Two things are open',
        'participants': ['gone', 'ana'],
      },
      {
        'session_id': 'b',
        'title': 'Reading list',
        'last_message_preview': 'Short meetings',
        'is_quick_query': true,
      },
    ]);
  }

  @override
  Future<Result<List<CharacterModel>>> fetchCharacters() async => Ok([
        CharacterModel(
          id: 'ana',
          name: 'Ana',
          tags: const [],
          persona: '',
          enabled: true,
          avatar: 'assets/characters/socio_tecnico.png',
        ),
      ]);

  @override
  Future<bool> deleteChatSession(String sessionId) async {
    deleted.add(sessionId);
    return !failDeletion;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeRouter router;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    router = _FakeRouter();
  });

  // The portrait keeps its loading shimmer in tests, so nothing ever settles.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester, {bool reduceMotion = false}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = ChatViewModel(router: router);
    addTearDown(vm.dispose);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: ChatHistoryScreen(viewModel: vm),
    ));
    await settle(tester);
  }

  testWidgets('search filters by title and last message', (tester) async {
    await pump(tester);
    expect(find.text('Weekly plan'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'MEETINGS');
    await settle(tester);
    expect(find.text('Weekly plan'), findsNothing);
    expect(find.text('Reading list'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await settle(tester);
    expect(find.text(UserStorage.l10n.conversationsNoMatch), findsOneWidget);
  });

  testWidgets('search matches Portuguese accents and clears via clear button',
      (tester) async {
    router.sessionsOverride = const [
      {
        'session_id': 'pt1',
        'title': 'Reunião semanal',
        'last_message_preview': 'Definir próximos passos',
      },
      {
        'session_id': 'pt2',
        'title': 'Cafe da manha',
        'last_message_preview': 'Revisar ação do projeto',
      },
    ];
    await pump(tester);
    expect(find.byKey(const ValueKey('editorial_search_clear')), findsNothing);

    await tester.enterText(find.byType(TextField), 'reuniao');
    await settle(tester);
    expect(find.text('Reunião semanal'), findsOneWidget);
    expect(find.text('Cafe da manha'), findsNothing);
    expect(
        find.byKey(const ValueKey('editorial_search_clear')), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'acao');
    await settle(tester);
    expect(find.text('Reunião semanal'), findsNothing);
    expect(find.text('Cafe da manha'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('editorial_search_clear')));
    await settle(tester);
    expect(find.text('Reunião semanal'), findsOneWidget);
    expect(find.text('Cafe da manha'), findsOneWidget);
    expect(find.byKey(const ValueKey('editorial_search_clear')), findsNothing);
  });

  testWidgets('deleting a conversation while filtered keeps the search active',
      (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'plan');
    await settle(tester);
    expect(find.text('Weekly plan'), findsOneWidget);
    expect(find.text('Reading list'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('conversation_actions_a')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('delete_session_a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));

    expect(find.text('Weekly plan'), findsNothing);
    expect(find.text('Reading list'), findsNothing);
    expect(find.text(UserStorage.l10n.conversationsNoMatch), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.undoAction));
    await settle(tester);
    expect(find.text('Weekly plan'), findsOneWidget);
    expect(find.text('Reading list'), findsNothing);
  });

  testWidgets('meets target size and label guidelines with search clear button',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'plan');
    await settle(tester);
    expect(
        find.byKey(const ValueKey('editorial_search_clear')), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('shows who spoke and says read-only in words', (tester) async {
    await pump(tester);

    final avatar = tester.widget<CharacterAvatar>(find.byType(CharacterAvatar));
    expect(avatar.name, 'Ana');
    expect(
      find.textContaining(UserStorage.l10n.conversationsReadOnly),
      findsOneWidget,
    );
  });

  testWidgets('report and delete stay folded until asked for', (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('delete_session_a')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('conversation_actions_a')));
    await settle(tester);
    expect(find.byKey(const ValueKey('delete_session_a')), findsOneWidget);
    expect(find.byKey(const ValueKey('open_session_report_a')), findsOneWidget);
    expect(find.byKey(const ValueKey('delete_session_b')), findsNothing);
  });

  Future<void> delete(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('conversation_actions_a')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('delete_session_a')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750));
    expect(find.text('Weekly plan'), findsNothing);
  }

  testWidgets('undo brings the conversation back and erases nothing',
      (tester) async {
    await pump(tester);
    await delete(tester);
    expect(router.deleted, isEmpty);

    await tester.tap(find.text(UserStorage.l10n.undoAction));
    await settle(tester);
    expect(find.text('Weekly plan'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(router.deleted, isEmpty);
  });

  testWidgets('erases when undo expires', (tester) async {
    await pump(tester);
    await delete(tester);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);

    expect(router.deleted, ['a']);
    expect(find.text('Weekly plan'), findsNothing);
  });

  testWidgets('a failed deletion returns the conversation', (tester) async {
    router.failDeletion = true;
    await pump(tester);
    await delete(tester);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Weekly plan'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a failed load says so and can be retried', (tester) async {
    router.failLoad = true;
    await pump(tester);
    expect(find.text(UserStorage.l10n.noConversations), findsNothing);
    expect(
      find.text(UserStorage.l10n.conversationsLoadFailed),
      findsOneWidget,
    );

    router.failLoad = false;
    await tester.tap(find.text(UserStorage.l10n.retry));
    await settle(tester);
    expect(find.text('Weekly plan'), findsOneWidget);
  });

  testWidgets('meets target size and label guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('conversation_actions_a')));
    await settle(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('large text and reduced motion do not overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, reduceMotion: true);
    await tester.tap(find.byKey(const ValueKey('conversation_actions_a')));
    await tester.pump();
    expect(find.byKey(const ValueKey('delete_session_a')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
