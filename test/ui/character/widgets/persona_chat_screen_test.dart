import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/character_emoji.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/character/view_models/persona_chat_viewmodel.dart';
import 'package:memex/ui/character/widgets/persona_chat_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('pt');
    await initializeDateFormatting('en');
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  test('loading older chat does not request an automatic bottom scroll', () {
    expect(
      shouldAutoScrollPersonaChat(
        previousCharacterId: 'yaoyao',
        currentCharacterId: 'yaoyao',
        previousNewestMessageId: 9,
        currentNewestMessageId: 9,
      ),
      isFalse,
    );
    expect(
      shouldAutoScrollPersonaChat(
        previousCharacterId: 'yaoyao',
        currentCharacterId: 'yaoyao',
        previousNewestMessageId: 9,
        currentNewestMessageId: 10,
      ),
      isTrue,
    );
  });

  Widget buildSubject({
    required TextEditingController controller,
    required FocusNode focusNode,
    required VoidCallback onSend,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: PersonaChatInputBar(
          controller: controller,
          focusNode: focusNode,
          onSend: onSend,
          hintText: 'Message...',
        ),
      ),
    );
  }

  testWidgets('send button is disabled until the user enters text',
      (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    var sends = 0;
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(buildSubject(
      controller: controller,
      focusNode: focusNode,
      onSend: () => sends++,
    ));

    await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
    await tester.pump();
    expect(sends, 0);

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();

    await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
    await tester.pump();
    expect(sends, 1);
  });

  testWidgets('input remains enabled for consecutive sends', (tester) async {
    final controller = TextEditingController(text: 'hello');
    final focusNode = FocusNode();
    var sends = 0;
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(buildSubject(
      controller: controller,
      focusNode: focusNode,
      onSend: () => sends++,
    ));

    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.enabled, isNot(false));

    await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
    await tester.pump();
    expect(sends, 1);

    await tester.enterText(find.byType(TextField), 'another message');
    await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
    await tester.pump();
    expect(sends, 2);
  });

  testWidgets('sending keeps the input focused for the next message',
      (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    var sends = 0;
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(buildSubject(
      controller: controller,
      focusNode: focusNode,
      onSend: () {
        sends++;
        controller.clear();
      },
    ));

    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
    await tester.pump();

    expect(sends, 1);
    expect(controller.text, isEmpty);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('tapping the message area dismisses the input focus',
      (tester) async {
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(
                controller: controller,
                focusNode: focusNode,
              ),
              Expanded(
                child: PersonaChatKeyboardDismissRegion(
                  focusNode: focusNode,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.byType(PersonaChatKeyboardDismissRegion));
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);
  });

  testWidgets('supported emoji uses the Fluent 3D asset', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PersonaChatEmojiGlyph(emoji: '😊'),
        ),
      ),
    );

    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(PersonaChatEmojiGlyph),
        matching: find.byType(Image),
      ),
    );
    expect(
      (image.image as AssetImage).assetName,
      'assets/fluent_emoji/smiling_face_with_smiling_eyes_3d.png',
    );
    expect(image.width, 36);
    expect(image.height, 36);
    final semantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label == 'Emoji message: 😊',
      ),
    );
    expect(semantics.properties.label, 'Emoji message: 😊');
    expect(semantics.properties.image, isTrue);
  });

  testWidgets('unsupported emoji falls back to a smaller system glyph',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PersonaChatEmojiGlyph(emoji: '🙂🙂'),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('🙂🙂'));
    expect(text.style?.fontSize, 32);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('every protocol emoji has a bundled Fluent asset',
      (tester) async {
    for (final emoji in CharacterEmoji.values) {
      final data = await rootBundle.load(
        'assets/fluent_emoji/${emoji.assetFileName}',
      );
      expect(data.lengthInBytes, greaterThan(0), reason: emoji.agentId);
    }
  });

  test('reversed chat list reserves index zero for the typing indicator', () {
    expect(
      personaChatMessageIndexForReversedList(
        listIndex: 1,
        extraItems: 1,
      ),
      0,
    );
    expect(
      personaChatMessageIndexForReversedList(
        listIndex: 0,
        extraItems: 0,
      ),
      0,
    );
  });

  test('marks chat read after open even without a scroll client', () async {
    final events = <String>[];

    await markPersonaChatReadAfterOpen(
      hasScrollClients: false,
      scrollToLatest: () async => events.add('scroll'),
      markRead: () async => events.add('read'),
    );

    expect(events, ['read']);
  });

  test('scrolls to latest then marks chat read when a client is attached',
      () async {
    final events = <String>[];

    await markPersonaChatReadAfterOpen(
      hasScrollClients: true,
      scrollToLatest: () async => events.add('scroll'),
      markRead: () async => events.add('read'),
    );

    expect(events, ['scroll', 'read']);
  });

  testWidgets('the empty chat style uses each profile greeting and portrait',
      (tester) async {
    CharacterModel profile({
      required String id,
      required String name,
      required String avatar,
      required String greeting,
    }) =>
        CharacterModel(
          id: id,
          name: name,
          tags: const ['foco', 'próximo passo'],
          persona: 'perfil de teste',
          enabled: true,
          avatar: avatar,
          firstMessage: greeting,
        );

    final firstProfile = profile(
      id: 'parceiro_foco',
      name: 'Parceiro de foco',
      avatar: 'asset://characters/parceiro_foco.png',
      greeting: 'Qual é a próxima coisa que precisa andar?',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PersonaChatEmptyState(character: firstProfile)),
      ),
    );

    expect(find.text(UserStorage.l10n.personaChatWelcomeTitle), findsOneWidget);
    expect(find.text(firstProfile.firstMessage!), findsOneWidget);
    expect(find.text('foco · próximo passo'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/characters/parceiro_foco.png',
      ),
      findsOneWidget,
    );

    final secondProfile = profile(
      id: 'calmo_crise',
      name: 'Calmo na crise',
      avatar: 'asset://characters/calmo_crise.png',
      greeting: 'Primeiro, o que ainda está salvo?',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PersonaChatEmptyState(character: secondProfile)),
      ),
    );

    expect(find.text(UserStorage.l10n.personaChatWelcomeTitle), findsOneWidget);
    expect(find.text(secondProfile.firstMessage!), findsOneWidget);
    expect(find.text(firstProfile.firstMessage!), findsNothing);
  });

  testWidgets('messages use the same amber and graphite chat bubbles',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PersonaChatMessageBubble(
                text: 'Minha mensagem',
                isCharacter: false,
                time: '10:32',
                characterAvatar: null,
                characterName: '',
                showCharacterAvatar: false,
              ),
              PersonaChatMessageBubble(
                text: 'Resposta do perfil',
                isCharacter: true,
                time: '10:33',
                characterAvatar: 'asset://characters/curador.png',
                characterName: 'Curador',
                showCharacterAvatar: true,
              ),
            ],
          ),
        ),
      ),
    );

    bool hasBubbleColor(Widget widget, Color color) =>
        widget is Container &&
        widget.decoration is BoxDecoration &&
        (widget.decoration! as BoxDecoration).color == color;

    expect(
      find.byWidgetPredicate(
        (widget) => hasBubbleColor(widget, AppColors.chatOwnBubble),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => hasBubbleColor(widget, AppColors.chatBubblePersona),
      ),
      findsOneWidget,
    );
    expect(find.text('10:32'), findsOneWidget);
    expect(find.text('10:33'), findsOneWidget);
  });

  testWidgets(
      'initiative message shows inline relevance feedback, records sample in PersonaMetricsService, and collapses',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'user_id': 'u_chat_rel',
    });
    await UserStorage.initL10n();
    final metricsService = PersonaMetricsService(
      store: PersonaMetricsService.createSharedPrefsStore(),
      clock: () => DateTime(2026, 12, 18, 10, 0),
      userIdResolver: () async => 'u_chat_rel',
    );
    final router = _RelevanceTestRouter(metricsService: metricsService);
    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'luna',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaChatScreen(viewModel: viewModel),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Only the initiative message renders the relevance bar (conversation reply does not).
    expect(find.byType(PersonaRelevanceFeedbackBar), findsOneWidget);
    expect(
      find.byKey(const ValueKey('persona_relevance_relevant')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('persona_relevance_off_target')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('persona_relevance_clear_why_now')),
      findsOneWidget,
    );

    // Toggle "Clear why-now" off, then tap "Relevant".
    await tester
        .tap(find.byKey(const ValueKey('persona_relevance_clear_why_now')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('persona_relevance_relevant')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Feedback bar collapses after rating.
    expect(find.byType(PersonaRelevanceFeedbackBar), findsNothing);
    expect(
      find.text(UserStorage.l10n.personaRelevanceSavedSnackbar),
      findsOneWidget,
    );

    // Immediately reflected in PersonaMetricsService weekly report.
    final report = await metricsService.buildWeeklyReport(
      userId: 'u_chat_rel',
      now: DateTime(2026, 12, 18, 10, 5),
    );
    expect(report.baseline.relevanceSamples, 1);
    expect(report.contextualNudges.relevanceSampleCount, 1);
    expect(report.contextualNudges.rightTargetCount, 1);
    expect(report.contextualNudges.clearWhyNowCount, 0);
    expect(report.contextualNudges.contextRelevantCount, 0);
  });

  testWidgets('relevance feedback bar can be dismissed without recording',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'user_id': 'u_chat_dismiss',
    });
    await UserStorage.initL10n();
    final metricsService = PersonaMetricsService(
      store: PersonaMetricsService.createSharedPrefsStore(),
      clock: () => DateTime(2026, 12, 18, 10, 0),
      userIdResolver: () async => 'u_chat_dismiss',
    );
    final router = _RelevanceTestRouter(metricsService: metricsService);
    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'luna',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaChatScreen(viewModel: viewModel),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PersonaRelevanceFeedbackBar), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('persona_relevance_dismiss')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PersonaRelevanceFeedbackBar), findsNothing);
    final report = await metricsService.buildWeeklyReport(
      userId: 'u_chat_dismiss',
      now: DateTime(2026, 12, 18, 10, 5),
    );
    expect(report.baseline.relevanceSamples, 0);
  });

  testWidgets(
      'relevance feedback failure shows localized error SnackBar and keeps bar visible for retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'user_id': 'u_chat_rel_err',
    });
    await UserStorage.initL10n();
    final metricsService = PersonaMetricsService(
      store: PersonaMetricsService.createSharedPrefsStore(),
      clock: () => DateTime(2026, 12, 18, 10, 0),
      userIdResolver: () async => 'u_chat_rel_err',
    );
    final router = _RelevanceTestRouter(
      metricsService: metricsService,
      failRelevanceSubmission: true,
    );
    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'luna',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaChatScreen(viewModel: viewModel),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PersonaRelevanceFeedbackBar), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('persona_relevance_relevant')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Error SnackBar is shown, raw exception text is not shown, and bar stays visible.
    expect(
      find.text(UserStorage.l10n.personaRelevanceSaveErrorSnackbar),
      findsOneWidget,
    );
    expect(find.textContaining('storage failed'), findsNothing);
    expect(find.byType(PersonaRelevanceFeedbackBar), findsOneWidget);

    // Retry after recovery succeeds and collapses the bar.
    router.failRelevanceSubmission = false;
    ScaffoldMessenger.of(tester.element(find.byType(PersonaChatScreen)))
        .clearSnackBars();
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('persona_relevance_relevant')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(PersonaRelevanceFeedbackBar), findsNothing);
    expect(
      find.text(UserStorage.l10n.personaRelevanceSavedSnackbar),
      findsOneWidget,
    );
  });

  group('reply bubble pacing (F19-08)', () {
    const gap = Duration(seconds: 2);
    // What `settle` advances the clock by.
    const settleTime = Duration(milliseconds: 320);

    setUp(() async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();
    });

    // Lets the scroll to the bottom and the mark-as-read of a bubble finish.
    Future<void> settle(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 300));
    }

    Future<void> nextBubble(WidgetTester tester) async {
      await tester.pump(gap - settleTime);
      await settle(tester);
    }

    PersonaChatViewModel build(_PacedScreenRouter router) =>
        PersonaChatViewModel(
          router: router,
          initialCharacterId: 'luna',
          bubbleRevealDelayFor: (_) => gap,
        );

    Future<PersonaChatViewModel> open(
      WidgetTester tester,
      _PacedScreenRouter router, {
      MediaQueryData Function(MediaQueryData)? media,
    }) async {
      final viewModel = build(router);
      await tester.pumpWidget(
        MaterialApp(
          builder: media == null
              ? null
              : (context, child) => MediaQuery(
                    data: media(MediaQuery.of(context)),
                    child: child!,
                  ),
          home: PersonaChatScreen(viewModel: viewModel),
        ),
      );
      await settle(tester);
      return viewModel;
    }

    Future<void> receive(
      WidgetTester tester,
      _PacedScreenRouter router,
      PersonaChatViewModel viewModel, [
      String first = 'first bubble',
    ]) async {
      router.pages.add([
        _line(2, first),
        _line(3, 'second bubble'),
        _line(4, 'third bubble'),
      ]);
      await viewModel.refreshLatest();
      await settle(tester);
    }

    Finder typing() => find.text(UserStorage.l10n.personaChatThinking);

    void expectWholeReply() {
      expect(find.text('second bubble'), findsOneWidget);
      expect(find.text('third bubble'), findsOneWidget);
      expect(typing(), findsNothing);
    }

    testWidgets('bubbles show one at a time, typing between them, each read',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      var reads = router.reads;

      await receive(tester, router, viewModel);
      expect(find.text('first bubble'), findsOneWidget);
      expect(find.text('second bubble'), findsNothing);
      expect(typing(), findsOneWidget);
      expect(router.reads, ++reads);

      await nextBubble(tester);
      expect(find.text('second bubble'), findsOneWidget);
      expect(find.text('third bubble'), findsNothing);
      expect(typing(), findsOneWidget);
      expect(router.reads, ++reads);

      await nextBubble(tester);
      expectWholeReply();
      expect(router.reads, ++reads);
      expect(
        tester.getTopLeft(find.text('second bubble')).dy,
        lessThan(tester.getTopLeft(find.text('third bubble')).dy),
      );
    });

    testWidgets('a tap on the conversation shows the rest, a drag does not',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      await receive(tester, router, viewModel);

      await tester.drag(find.byType(ListView), const Offset(0, 80));
      await settle(tester);
      expect(find.text('second bubble'), findsNothing);

      await tester.tapAt(
          tester.getTopLeft(find.byType(ListView)) + const Offset(200, 20));
      await settle(tester);
      expectWholeReply();
    });

    testWidgets('a card link still opens while bubbles wait', (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = build(router);
      final goRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => PersonaChatScreen(viewModel: viewModel),
          ),
          GoRoute(
            path: '${AppRoutes.timelineCardDetail}/:id',
            builder: (_, state) =>
                Scaffold(body: Text('card ${state.pathParameters['id']}')),
          ),
        ],
      );
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));
      await settle(tester);
      await receive(tester, router, viewModel,
          '[open note](memex://card/2026/12/24.md#ts_1)');
      expect(viewModel.isTypingIndicatorVisible, isTrue);

      await tester.tap(find.text('open note'));
      await settle(tester);

      expect(find.text('card 2026/12/24.md#ts_1'), findsOneWidget);
      expect(viewModel.isTypingIndicatorVisible, isFalse);
    });

    testWidgets('a long press selection survives the next bubble',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      await receive(tester, router, viewModel);

      final press = await tester
          .startGesture(tester.getCenter(find.text('first bubble')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await tester.pump(gap);
      await settle(tester);
      expect(find.text('second bubble'), findsOneWidget);
      await press.up();
      await settle(tester);

      final selected = tester.widget<EditableText>(
        find.text('first bubble'),
      );
      expect(selected.controller.selection.isCollapsed, isFalse);
    });

    testWidgets('a message sent mid-reply comes after the whole reply',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      await receive(tester, router, viewModel);
      router.pages.add([_line(5, 'my answer', fromCharacter: false)]);

      await tester.enterText(find.byType(TextField), 'my answer');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(UserStorage.l10n.sendLabel));
      await settle(tester);

      expect(find.text('second bubble'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('third bubble')).dy,
        lessThan(tester.getTopLeft(find.text('my answer')).dy),
      );
    });

    testWidgets('with reduced motion the whole reply shows at once',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(
        tester,
        router,
        media: (data) => data.copyWith(disableAnimations: true),
      );

      await receive(tester, router, viewModel);

      expect(find.text('first bubble'), findsOneWidget);
      expectWholeReply();
    });

    // Seen on the S25: a service reading the screen set this flag and every
    // bubble arrived at once.
    testWidgets('a service reading the screen does not stop the pacing',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(
        tester,
        router,
        media: (data) => data.copyWith(accessibleNavigation: true),
      );

      await receive(tester, router, viewModel);

      expect(find.text('first bubble'), findsOneWidget);
      expect(find.text('third bubble'), findsNothing);
      await nextBubble(tester);
      await nextBubble(tester);
      expectWholeReply();
    });

    testWidgets('hiding the app shows the whole reply', (tester) async {
      final binding = tester.binding;
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      await receive(tester, router, viewModel);

      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      expect(viewModel.visibleMessages, hasLength(4));

      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expectWholeReply();
    });

    // testWidgets fails on a timer left pending, so this proves it is gone.
    testWidgets('closing the screen with a bubble waiting leaves no timer',
        (tester) async {
      final router = _PacedScreenRouter();
      final viewModel = await open(tester, router);
      await receive(tester, router, viewModel);
      expect(viewModel.isTypingIndicatorVisible, isTrue);

      await tester.pumpWidget(const SizedBox());

      expect(tester.takeException(), isNull);
    });
  });
}

class _RelevanceTestRouter implements MemexRouter {
  _RelevanceTestRouter({
    required this.metricsService,
    this.failRelevanceSubmission = false,
  });

  final PersonaMetricsService metricsService;
  bool failRelevanceSubmission;

  @override
  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) async {
    return Ok(
      PersonaChatThreadModel(
        character: CharacterModel(
          id: 'luna',
          name: 'Luna',
          tags: const ['Companion'],
          persona: 'Helpful companion',
          enabled: true,
        ),
        userId: 'u_chat_rel',
        messages: [
          PersonaChatMessageModel(
            id: 2,
            characterId: 'luna',
            isFromCharacter: true,
            content: 'Regular conversation reply',
            isRead: true,
            timestamp: DateTime(2026, 12, 18, 9, 30),
            messageType: 'chat',
            origin: PersonaChatMessageOrigin.conversation,
          ),
          PersonaChatMessageModel(
            id: 1,
            characterId: 'luna',
            isFromCharacter: true,
            content: 'Want to revisit [your note](memex://card/fact_9)?',
            factId: 'fact_9',
            isRead: true,
            timestamp: DateTime(2026, 12, 18, 9, 0),
            messageType: 'chat',
            origin: PersonaChatMessageOrigin.initiative,
            turnId: 'daily_persona:u_chat_rel:2026-12-18',
          ),
        ],
        olderCursor: null,
        newestCursor: 2,
      ),
    );
  }

  @override
  Future<Result<int>> markPersonaChatRead(String characterId) async =>
      const Ok(0);

  @override
  Future<Result<void>> recordPersonaContextRelevanceSample({
    required String messageRefId,
    required PersonaMessageKind messageKind,
    required PersonaContextTargetKind targetKind,
    required bool rightTarget,
    required bool clearWhyNow,
  }) async {
    if (failRelevanceSubmission) {
      return Error(StateError('storage failed'));
    }
    await metricsService.recordContextRelevanceSample(
      messageRefId: messageRefId,
      messageKind: messageKind,
      targetKind: targetKind,
      rightTarget: rightTarget,
      clearWhyNow: clearWhyNow,
    );
    return const Ok.v();
  }

  @override
  Future<Result<Set<String>>> loadRatedPersonaMessageRefHashes({
    String? userId,
  }) async {
    return Ok(
      await metricsService.loadRatedMessageRefHashes(userId: userId),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PersonaChatMessageModel _line(
  int id,
  String content, {
  bool fromCharacter = true,
  String? turnId = 'turn-1',
}) {
  return PersonaChatMessageModel(
    id: id,
    characterId: 'luna',
    isFromCharacter: fromCharacter,
    content: content,
    isRead: true,
    timestamp: DateTime(2026, 12, 18, 9, id),
    messageType: 'chat',
    origin: PersonaChatMessageOrigin.conversation,
    turnId: turnId,
  );
}

class _PacedScreenRouter implements MemexRouter {
  final List<List<PersonaChatMessageModel>> pages = [];
  int reads = 0;

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) async =>
      Ok(
        PersonaChatThreadModel(
          character: CharacterModel(
            id: 'luna',
            name: 'Luna',
            tags: const [],
            persona: 'Helpful companion',
            enabled: true,
          ),
          userId: 'u_pacing',
          messages: [_line(1, 'earlier message', turnId: null)],
          olderCursor: null,
          newestCursor: 1,
        ),
      );

  @override
  Future<Result<PersonaChatMessagePageModel>> fetchNewPersonaChatMessages(
    String characterId, {
    required int afterCursor,
  }) async =>
      Ok(
        PersonaChatMessagePageModel(
          messages: pages.isEmpty ? const [] : pages.removeAt(0),
          olderCursor: null,
          newestCursor: afterCursor,
        ),
      );

  @override
  Future<Result<int>> markPersonaChatRead(String characterId) async {
    reads++;
    return const Ok(0);
  }

  @override
  Future<Result<int>> sendPersonaChatMessage(
    String characterId,
    String content,
  ) async =>
      const Ok(5);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
