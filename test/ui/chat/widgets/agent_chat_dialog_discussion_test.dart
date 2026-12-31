import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/model/chat_artifact.dart';
import 'package:memex/data/model/chat_events.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/widgets/agent_chat_dialog.dart';
import 'package:memex/ui/chat/widgets/chat_message_entrance.dart';
import 'package:memex/ui/chat/widgets/discussion_reply_view.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/todo/view_models/todo_proposal_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DiscussionSend {
  final String message;
  final String? sessionId;
  final String? turnId;
  final bool isQuickQuery;

  _DiscussionSend({
    required this.message,
    required this.sessionId,
    required this.turnId,
    required this.isQuickQuery,
  });
}

class _DiscussionStubRouter implements MemexRouter {
  final List<_DiscussionSend> sends = [];
  final List<String> stoppedSessions = [];
  final List<StreamController<ChatEvent>> controllers = [];
  Future<Map<String, dynamic>> Function(String sessionId)?
      onFetchChatSessionDetail;

  @override
  Future<Map<String, dynamic>> fetchChatSessionDetail(
    String sessionId, {
    int? messageLimit,
    String? messageBeforeCursor,
  }) {
    if (onFetchChatSessionDetail != null) {
      return onFetchChatSessionDetail!(sessionId);
    }
    return Future.value({'session_id': sessionId, 'messages': const []});
  }

  @override
  Stream<ChatEvent> sendMessage(
    String message, {
    String? sessionId,
    String? turnId,
    String? agentName = 'memex_agent',
    String? scene = 'assistant',
    String? sceneId,
    List<Map<String, String>>? refs,
    List<XFile> images = const [],
    Map<String, String>? imageOriginalFilenames,
    List<Map<String, String>> files = const [],
    bool isQuickQuery = false,
    String runMode = 'auto',
  }) {
    sends.add(
      _DiscussionSend(
        message: message,
        sessionId: sessionId,
        turnId: turnId,
        isQuickQuery: isQuickQuery,
      ),
    );
    final controller = StreamController<ChatEvent>();
    controllers.add(controller);
    return controller.stream;
  }

  @override
  void stopDiscussion(String sessionId) {
    stoppedSessions.add(sessionId);
  }

  @override
  Future<void> recordProcessedHashes(List<String> hashes) async {}

  @override
  Future<bool> hasActiveChatRun(String? sessionId) async => false;

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<List<TodoItem>>> loadTodos(
          {bool includeDeleted = false}) async =>
      const Ok(<TodoItem>[]);

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(TodoShortcutSettings.defaults);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  final lia = CharacterModel(
    id: 'lia',
    name: 'Lia',
    tags: const [],
    persona: '',
    enabled: true,
    avatar: 'asset://characters/lia.png',
  );
  final rui = CharacterModel(
    id: 'rui',
    name: 'Rui',
    tags: const [],
    persona: '',
    enabled: true,
    avatar: 'asset://characters/rui.png',
  );
  final clara = CharacterModel(
    id: 'clara',
    name: 'Clara',
    tags: const [],
    persona: '',
    enabled: true,
    avatar: 'asset://characters/clara.png',
  );

  setUpAll(() async {
    await initializeDateFormatting('pt');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('test-discussion-user');
    tempDir = await Directory.systemTemp.createTemp('memex_chat_discussion_');
    await FileSystemService.init(tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpDialog(
    WidgetTester tester, {
    required _DiscussionStubRouter router,
    String? sessionId,
    List<CharacterModel>? personas,
    List<ChatDisplayItem> initialItems = const [],
    Stream<ChatEvent>? chatEvents,
    bool isQuickQuery = false,
    Locale locale = const Locale('pt'),
    MediaQueryData? mediaQueryOverride,
    Size viewportSize = const Size(390, 844),
  }) async {
    SharedPreferences.setMockInitialValues({'language': locale.languageCode});
    await UserStorage.initL10n();

    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final todoVm = TodoProposalViewModel(router: router);
    addTearDown(todoVm.dispose);

    final dialog = AgentChatDialog(
      initialSessionId: sessionId,
      routerForTesting: router,
      todoProposalViewModelForTesting: todoVm,
      personasForTesting: personas ?? [lia, rui, clara],
      initialItems: initialItems,
      chatEventsForTesting: chatEvents,
      isQuickQuery: isQuickQuery,
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: Scaffold(
          body: mediaQueryOverride == null
              ? dialog
              : MediaQuery(data: mediaQueryOverride, child: dialog),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets(
      'renders central -> A -> B -> central -> A in chronological order with artifacts after first central block',
      (tester) async {
    final router = _DiscussionStubRouter();
    await pumpDialog(
      tester,
      router: router,
      viewportSize: const Size(390, 1200),
      initialItems: [
        AIMessageItem(
          'Bloco central um.\n\n'
          '**Lia:** Fala A1.\n\n'
          '**Rui:** Fala B1.\n\n'
          'Bloco central dois.\n\n'
          '**Lia → Rui:** Fala A2.',
          artifacts: [
            ArtifactItem(
              ChatArtifact.schedule(
                title: 'Agenda atualizada',
                summary: '1 compromisso',
                updated: true,
              ),
            ),
          ],
        ),
      ],
    );

    final c1 = tester
        .getTopLeft(find.text('Bloco central um.', findRichText: true))
        .dy;
    final art = tester.getTopLeft(find.text('Agenda atualizada')).dy;
    final a1 = tester.getTopLeft(find.text('Fala A1.', findRichText: true)).dy;
    final b1 = tester.getTopLeft(find.text('Fala B1.', findRichText: true)).dy;
    final c2 = tester
        .getTopLeft(find.text('Bloco central dois.', findRichText: true))
        .dy;
    final a2 = tester.getTopLeft(find.text('Fala A2.', findRichText: true)).dy;

    expect(c1, lessThan(art));
    expect(art, lessThan(a1));
    expect(a1, lessThan(b1));
    expect(b1, lessThan(c2));
    expect(c2, lessThan(a2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('places artifacts at the top when reply has no central block',
      (tester) async {
    final router = _DiscussionStubRouter();
    await pumpDialog(
      tester,
      router: router,
      initialItems: [
        AIMessageItem(
          '**Lia:** Apenas uma fala de persona.',
          artifacts: [
            ArtifactItem(
              ChatArtifact.schedule(
                title: 'Lembrete criado',
                summary: 'Amanhã 09:00',
                updated: false,
              ),
            ),
          ],
        ),
      ],
    );

    final art = tester.getTopLeft(find.text('Lembrete criado')).dy;
    final a1 = tester
        .getTopLeft(
            find.text('Apenas uma fala de persona.', findRichText: true))
        .dy;
    expect(art, lessThan(a1));
  });

  testWidgets(
      'reloads persona_segments_v1 resolving by authorId for renamed persona and saved authorName + initials avatar for deleted persona without duplicating text',
      (tester) async {
    final router = _DiscussionStubRouter()
      ..onFetchChatSessionDetail = (sessionId) async => {
            'session_id': sessionId,
            'messages': [
              {
                'role': 'user',
                'turn_id': 't1',
                'content': [
                  {'type': 'text', 'text': 'Como organizar a semana?'},
                ],
              },
              {
                'role': 'ai',
                'turn_id': 't1',
                'content': [
                  {
                    'type': 'text',
                    'text': 'Texto legado que não deve duplicar'
                  },
                ],
                DiscussionSegment.storageKey: [
                  {
                    'id': 's0',
                    'text': 'Resposta central estruturada.',
                  },
                  {
                    'id': 's1',
                    'author_id': 'lia',
                    'author_name': 'Lia Antiga',
                    'text': 'Fala da persona renomeada.',
                  },
                  {
                    'id': 's2',
                    'author_id': 'deleted_caio',
                    'author_name': 'Caio Silva',
                    'text': 'Fala da persona excluída.',
                  },
                ],
              },
            ],
          };

    final renamedLia = CharacterModel(
      id: 'lia',
      name: 'Lia Nova',
      tags: const [],
      persona: '',
      enabled: true,
      avatar: 'asset://characters/lia.png',
    );

    await pumpDialog(
      tester,
      router: router,
      sessionId: 'session-seg',
      personas: [renamedLia, rui],
    );

    expect(find.text('Resposta central estruturada.', findRichText: true),
        findsOneWidget);
    expect(find.text('Lia Nova'), findsOneWidget);
    expect(find.text('Fala da persona renomeada.', findRichText: true),
        findsOneWidget);
    expect(find.byType(CharacterAvatar), findsOneWidget);

    expect(find.text('Caio Silva'), findsOneWidget);
    expect(find.text('Fala da persona excluída.', findRichText: true),
        findsOneWidget);
    expect(find.byType(DiscussionInitialsAvatar), findsOneWidget);
    expect(find.text('CS'), findsOneWidget);

    // Deleted persona must NOT turn into Segunda Mente (only central s0 is Segunda Mente).
    expect(find.text('Segunda Mente'), findsNWidgets(2)); // header + s0
    expect(find.text('Texto legado que não deve duplicar', findRichText: true),
        findsNothing);
  });

  testWidgets(
      'old history without persona_segments_v1 (and malformed key) falls back to text',
      (tester) async {
    final router = _DiscussionStubRouter()
      ..onFetchChatSessionDetail = (sessionId) async => {
            'session_id': sessionId,
            'messages': [
              {
                'role': 'ai',
                'turn_id': 't1',
                'content': [
                  {
                    'type': 'text',
                    'text': 'Oi.\n\n**Lia:** Mensagem antiga sem chave.',
                  },
                ],
              },
              {
                'role': 'ai',
                'turn_id': 't2',
                'content': [
                  {
                    'type': 'text',
                    'text': 'Fallback por chave inválida.',
                  },
                ],
                DiscussionSegment.storageKey: [
                  {'id': 's0'}, // missing text -> malformed => null
                ],
              },
            ],
          };

    await pumpDialog(
      tester,
      router: router,
      sessionId: 'session-legacy',
    );

    expect(find.text('Oi.', findRichText: true), findsOneWidget);
    expect(find.text('Lia'), findsOneWidget);
    expect(find.text('Mensagem antiga sem chave.', findRichText: true),
        findsOneWidget);
    expect(find.text('Fallback por chave inválida.', findRichText: true),
        findsOneWidget);
  });

  testWidgets(
      'ChatReplySegmentsEvent switches from streamed text to final segments without duplicating and copies full text',
      (tester) async {
    String? copiedText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ));

    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
    );

    events.add(ChatResponseChunkEvent('t-seg', 'Texto streaming inicial',
        isDone: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Texto streaming inicial', findRichText: true),
        findsOneWidget);

    events.add(
      ChatReplySegmentsEvent(
        't-seg',
        const [
          DiscussionSegment(id: 's0', text: 'Centro final.'),
          DiscussionSegment(
            id: 's1',
            authorId: 'lia',
            authorName: 'Lia',
            text: 'Lia final.',
          ),
        ],
      ),
    );
    events.add(ChatResponseChunkEvent('t-seg', '', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
        find.text('Texto streaming inicial', findRichText: true), findsNothing);
    expect(find.text('Centro final.', findRichText: true), findsOneWidget);
    expect(find.text('Lia final.', findRichText: true), findsOneWidget);

    await tester.tap(find.byIcon(Icons.copy_outlined));
    await tester.pump();
    expect(copiedText, 'Texto streaming inicial');
    // Let the "copied" state of the button expire.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('hides incomplete trailing persona label during streaming',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
    );

    events.add(
      ChatResponseChunkEvent('t-stream', 'Resumo.\n\n**Lia → Ru',
          isDone: false),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Resumo.', findRichText: true), findsOneWidget);
    expect(find.textContaining('Lia → Ru', findRichText: true), findsNothing);

    events.add(
      ChatResponseChunkEvent('t-stream', 'i:** Vale conferir.', isDone: true),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Lia speaks; Rui is only the target and has not spoken before.
    expect(find.text('Lia'), findsOneWidget);
    expect(find.text('Vale conferir.', findRichText: true), findsOneWidget);
  });

  testWidgets(
      'replyTo origin indicator shows only when non-adjacent or author speaks more than once, meets >=48dp and semantics, and scrolls to origin',
      (tester) async {
    final router = _DiscussionStubRouter();
    final longBody =
        List.filled(28, 'Linha de contexto da Lia para rolar.').join('\n\n');

    await pumpDialog(
      tester,
      router: router,
      locale: const Locale('pt'),
      viewportSize: const Size(390, 844),
      initialItems: [
        AIMessageItem(
          'Intro.',
          segments: [
            DiscussionSegment(
              id: 's0',
              authorId: 'lia',
              authorName: 'Lia',
              text: longBody,
            ),
            const DiscussionSegment(
              id: 's1',
              authorId: 'rui',
              authorName: 'Rui',
              replyTo: 's0',
              text: 'Resposta direta do Rui.',
            ),
            const DiscussionSegment(
              id: 's2',
              authorId: 'clara',
              authorName: 'Clara',
              replyTo: 's0',
              text: 'Clara retomando a Lia.',
            ),
            const DiscussionSegment(
              id: 's3',
              authorId: 'lia',
              authorName: 'Lia',
              replyTo: 's1',
              text: 'Lia voltando para responder ao Rui.',
            ),
          ],
        ),
      ],
    );

    // s1 responds to immediately preceding s0 and Rui speaks once -> hidden.
    // s2 responds to non-adjacent s0 -> shows "Em resposta a Lia".
    // s3 is Lia's 2nd speech -> shows "Em resposta a Rui".
    expect(find.text('Em resposta a Lia'), findsOneWidget);
    expect(find.text('Em resposta a Rui'), findsOneWidget);

    final semantics = tester.ensureSemantics();
    final toLiaFinder = find.text('Em resposta a Lia');
    final toRuiFinder = find.text('Em resposta a Rui');
    final toLiaButton =
        find.ancestor(of: toLiaFinder, matching: find.byType(InkWell)).first;
    final toRuiButton =
        find.ancestor(of: toRuiFinder, matching: find.byType(InkWell)).first;

    expect(tester.getSize(toLiaButton).height, greaterThanOrEqualTo(48.0));
    expect(tester.getSize(toRuiButton).height, greaterThanOrEqualTo(48.0));
    expect(
      tester.getSemantics(toLiaButton).label,
      'Clara em resposta a Lia',
    );
    expect(
      tester.getSemantics(toRuiButton).label,
      'Lia em resposta a Rui',
    );
    semantics.dispose();

    // Tap "Em resposta a Lia" to jump back to s0.
    // The dialog has a looping animation, so pumpAndSettle never returns.
    await tester.ensureVisible(toLiaButton);
    await tester.pump(const Duration(milliseconds: 400));
    final list = tester
        .state<ScrollableState>(find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first)
        .position;
    final before = list.pixels;
    await tester.tap(toLiaButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));

    // The list is reversed: going back to the origin increases the offset.
    expect(list.pixels, greaterThan(before));
  });

  testWidgets('replyTo indicator uses "Replying to <name>" in EN',
      (tester) async {
    final router = _DiscussionStubRouter();
    await pumpDialog(
      tester,
      router: router,
      locale: const Locale('en'),
      initialItems: [
        AIMessageItem(
          'msg',
          segments: const [
            DiscussionSegment(
              id: 's0',
              authorId: 'lia',
              authorName: 'Lia',
              text: 'First.',
            ),
            DiscussionSegment(
              id: 's1',
              authorId: 'rui',
              authorName: 'Rui',
              replyTo: 's0',
              text: 'Second.',
            ),
            DiscussionSegment(
              id: 's2',
              authorId: 'lia',
              authorName: 'Lia',
              replyTo: 's1',
              text: 'Third.',
            ),
          ],
        ),
      ],
    );

    expect(find.text('Replying to Rui'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    final button = find
        .ancestor(
          of: find.text('Replying to Rui'),
          matching: find.byType(InkWell),
        )
        .first;
    expect(tester.getSemantics(button).label, 'Lia replying to Rui');
    semantics.dispose();
  });

  testWidgets(
      'Parar button appears during ChatDiscussionStatusEvent.active, calls stopDiscussion immediately on tap, and clears on done/error',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      sessionId: 'sess-stop',
      chatEvents: events.stream,
    );

    expect(find.byKey(const ValueKey('chat_stop_discussion_button')),
        findsNothing);

    events.add(ChatDiscussionStatusEvent('t1', active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final stopBtn = find.byKey(const ValueKey('chat_stop_discussion_button'));
    expect(stopBtn, findsOneWidget);
    expect(find.text('Parar'), findsOneWidget);
    expect(tester.getSize(stopBtn).height, greaterThanOrEqualTo(48.0));

    await tester.tap(stopBtn);
    await tester.pump();

    expect(router.stoppedSessions, ['sess-stop']);
    expect(stopBtn, findsNothing);

    // Re-activate and verify ChatErrorEvent clears it.
    events.add(ChatDiscussionStatusEvent('t2', active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(stopBtn, findsOneWidget);

    events.add(ChatErrorEvent('t2', 'Erro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(stopBtn, findsNothing);
  });

  testWidgets(
      'Ouvir outro ponto de vista appears only under the last persona reply, sends once, and stays hidden in quick query',
      (tester) async {
    final router = _DiscussionStubRouter();
    await pumpDialog(
      tester,
      router: router,
      initialItems: [
        UserMessageItem('Primeira'),
        AIMessageItem('**Lia:** Resposta antiga.'),
        UserMessageItem('Segunda'),
        AIMessageItem('Apenas centro.\n\n**Lia:** Resposta final.'),
      ],
    );

    final btn = find.byKey(const ValueKey('chat_hear_another_view_button'));
    expect(btn, findsOneWidget);
    expect(find.text('Ouvir outro ponto de vista'), findsOneWidget);
    expect(tester.getSize(btn).height, greaterThanOrEqualTo(48.0));

    await tester.tap(btn);
    await tester.pump();

    expect(router.sends, hasLength(1));
    expect(router.sends.single.message, 'Ouvir outro ponto de vista');
    expect(router.sends.single.isQuickQuery, isFalse);
    // Button disappears immediately after sending so it cannot send twice.
    expect(btn, findsNothing);
    expect(
        find.text('Ouvir outro ponto de vista'), findsOneWidget); // user bubble

    // Quick Query hides the button completely.
    await pumpDialog(
      tester,
      router: router,
      isQuickQuery: true,
      initialItems: [
        AIMessageItem('**Lia:** Resposta rápida.'),
      ],
    );
    expect(btn, findsNothing);
  });

  testWidgets('does not overflow with enlarged font scale', (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      viewportSize: const Size(360, 800),
      mediaQueryOverride: const MediaQueryData(
        size: Size(360, 800),
        textScaler: TextScaler.linear(2.0),
      ),
      initialItems: [
        AIMessageItem(
          'msg',
          segments: const [
            DiscussionSegment(
              id: 's0',
              authorId: 'deleted_1',
              authorName: 'Guardião de Energia',
              text: 'Descanse.',
            ),
            DiscussionSegment(
              id: 's1',
              authorId: 'rui',
              authorName: 'Rui',
              replyTo: 's0',
              text: 'Concordo.',
            ),
            DiscussionSegment(
              id: 's2',
              authorId: 'deleted_1',
              authorName: 'Guardião de Energia',
              replyTo: 's1',
              text: 'Obrigado.',
            ),
          ],
        ),
      ],
    );

    events.add(ChatDiscussionStatusEvent('t1', active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);
    expect(find.text('Descanse.', findRichText: true), findsOneWidget);
    expect(
      find.byKey(const ValueKey('chat_stop_discussion_button')),
      findsOneWidget,
    );
  });

  testWidgets(
      'reopening mid-turn replays ChatAgentStartedEvent and ChatResponseChunkEvent without duplicating text and preserves previous turn',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      viewportSize: const Size(390, 1200),
      initialItems: [
        AIMessageItem('Turno anterior.', turnId: 't0'),
        AIMessageItem('Resposta salva.', turnId: 't1'),
      ],
    );

    events.add(ChatAgentStartedEvent('t1'));
    events.add(ChatResponseChunkEvent('t1', 'Resposta salva.', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Resposta salva.', findRichText: true), findsOneWidget);
    expect(find.text('Turno anterior.', findRichText: true), findsOneWidget);
  });

  testWidgets(
      'reopening mid-turn with artifact keeps artifact visible, does not duplicate text, and preserves previous turn',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      viewportSize: const Size(390, 1200),
      initialItems: [
        AIMessageItem('Turno anterior.', turnId: 't0'),
        AIMessageItem(
          'Resposta salva.',
          turnId: 't1',
          artifacts: [
            ArtifactItem(
              ChatArtifact.schedule(
                title: 'Agenda salva',
                summary: '1 compromisso',
                updated: true,
              ),
            ),
          ],
        ),
      ],
    );

    events.add(ChatAgentStartedEvent('t1'));
    events.add(ChatResponseChunkEvent('t1', 'Resposta salva.', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Agenda salva'), findsOneWidget);
    expect(find.text('Resposta salva.', findRichText: true), findsOneWidget);
    expect(find.text('Turno anterior.', findRichText: true), findsOneWidget);
  });

  testWidgets(
      'reopening with a newer message keeps the replayed reply above it, with its artifact in the same bubble',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);
    final items = <ChatDisplayItem>[
      UserMessageItem('Primeira pergunta.'),
      AIMessageItem(
        'Resposta salva.',
        turnId: 't1',
        artifacts: [
          ArtifactItem(
            ChatArtifact.schedule(
              title: 'Agenda salva',
              summary: '1 compromisso',
              updated: true,
            ),
          ),
        ],
      ),
      UserMessageItem('Segunda pergunta.'),
    ];

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      viewportSize: const Size(390, 1200),
      initialItems: items,
    );

    double top(String text) =>
        tester.getTopLeft(find.text(text, findRichText: true)).dy;

    events.add(ChatAgentStartedEvent('t1'));
    events.add(ChatResponseChunkEvent('t1', 'Resposta '));
    events.add(ChatResponseChunkEvent('t1', 'salva.', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Resposta salva.', findRichText: true), findsOneWidget);
    expect(find.text('Agenda salva'), findsOneWidget);
    expect(top('Primeira pergunta.'), lessThan(top('Resposta salva.')));
    expect(top('Resposta salva.'), lessThan(top('Segunda pergunta.')));
    expect(top('Agenda salva'), lessThan(top('Segunda pergunta.')));

    events.add(ChatAgentStartedEvent('t2'));
    events.add(ChatResponseChunkEvent('t2', 'Outra resposta.', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(top('Segunda pergunta.'), lessThan(top('Outra resposta.')));
  });

  testWidgets('a message sent mid-reply stays below the running reply',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);
    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      viewportSize: const Size(390, 1200),
      initialItems: [UserMessageItem('Primeira pergunta.', turnId: 't1')],
    );
    Future<void> emit(List<ChatEvent> batch) async {
      batch.forEach(events.add);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    double top(String text) =>
        tester.getTopLeft(find.text(text, findRichText: true)).dy;

    await emit([
      ChatSessionCreatedEvent('s1'),
      ChatAgentStartedEvent('t1'),
      ChatResponseChunkEvent('t1', 'Começo '),
    ]);
    await tester.enterText(find.byType(TextField).last, 'Segunda pergunta.');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    expect(router.sends.single.message, 'Segunda pergunta.');

    // The queued message fails while the first reply is still being written.
    final queuedTurn = router.sends.single.turnId!;
    await emit([
      ChatErrorEvent(queuedTurn, 'Erro'),
      ChatResponseChunkEvent('t1', 'e fim.', isDone: true),
    ]);
    expect(find.text('Começo e fim.', findRichText: true), findsOneWidget);
    expect(top('Começo e fim.'), lessThan(top('Segunda pergunta.')));
    expect(
      top('Segunda pergunta.'),
      lessThan(
        tester
            .getTopLeft(find.byKey(ValueKey('chat_error_retry_$queuedTurn')))
            .dy,
      ),
    );

    await emit([
      ChatAgentStartedEvent('t2'),
      ChatResponseChunkEvent('t2', 'Outra resposta.', isDone: true),
    ]);
    expect(top('Segunda pergunta.'), lessThan(top('Outra resposta.')));
  });

  testWidgets(
      'reopening before the first save puts the reply under its question',
      (tester) async {
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);
    await pumpDialog(
      tester,
      router: _DiscussionStubRouter(),
      chatEvents: events.stream,
      viewportSize: const Size(390, 1200),
      initialItems: [
        UserMessageItem('Primeira pergunta.', turnId: 't1'),
        UserMessageItem('Segunda pergunta.', turnId: 't2'),
      ],
    );
    events.add(ChatAgentStartedEvent('t1'));
    events.add(ChatResponseChunkEvent('t1', 'Resposta.', isDone: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    double top(String text) =>
        tester.getTopLeft(find.text(text, findRichText: true)).dy;
    expect(top('Primeira pergunta.'), lessThan(top('Resposta.')));
    expect(top('Resposta.'), lessThan(top('Segunda pergunta.')));
  });

  testWidgets(
      'loading persona authorId during streaming keeps the same ChatMessageEntrance State',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: Scaffold(
          body: DiscussionReplySegmentsView(
            segments: const [
              DiscussionSegment(
                id: 's0',
                authorName: 'Lia',
                text: 'Vale conferir.',
              ),
            ],
            personas: const [],
            isStreaming: true,
            animateEntrance: true,
            markdownStyleSheet: MarkdownStyleSheet(),
          ),
        ),
      ),
    );
    await tester.pump();

    final entranceFinder = find.byType(ChatMessageEntrance);
    expect(entranceFinder, findsOneWidget);
    final stateBefore = tester.state(entranceFinder);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
        home: Scaffold(
          body: DiscussionReplySegmentsView(
            segments: const [
              DiscussionSegment(
                id: 's0',
                authorId: 'lia',
                authorName: 'Lia',
                text: 'Vale conferir.',
              ),
            ],
            personas: [lia],
            isStreaming: true,
            animateEntrance: true,
            markdownStyleSheet: MarkdownStyleSheet(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(entranceFinder, findsOneWidget);
    final stateAfter = tester.state(entranceFinder);
    expect(identical(stateAfter, stateBefore), isTrue);
    await tester.pump(const Duration(milliseconds: 250));
  });

  testWidgets(
      'TalkBack semantics expose single tap-enabled nodes for Parar and Ouvir outro ponto de vista',
      (tester) async {
    final router = _DiscussionStubRouter();
    final events = StreamController<ChatEvent>();
    addTearDown(events.close);

    final semantics = tester.ensureSemantics();

    await pumpDialog(
      tester,
      router: router,
      chatEvents: events.stream,
      initialItems: [
        AIMessageItem('**Lia:** Vale considerar outro ângulo.'),
      ],
    );

    final hearAnotherBtn =
        find.byKey(const ValueKey('chat_hear_another_view_button'));
    expect(hearAnotherBtn, findsOneWidget);
    final hearAnotherLabel = UserStorage.l10n.discussionHearAnotherView;
    final hearAnotherSemanticFinder = find.bySemanticsLabel(hearAnotherLabel);
    expect(hearAnotherSemanticFinder, findsOneWidget);
    final hearAnotherNode = tester.getSemantics(hearAnotherSemanticFinder);
    expect(
      hearAnotherNode.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );

    events.add(ChatSessionCreatedEvent('sess-talkback'));
    events.add(ChatDiscussionStatusEvent('t1', active: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final stopBtn = find.byKey(const ValueKey('chat_stop_discussion_button'));
    expect(stopBtn, findsOneWidget);
    final stopLabel = UserStorage.l10n.discussionStopSemantics;
    final stopSemanticFinder = find.bySemanticsLabel(stopLabel);
    expect(stopSemanticFinder, findsOneWidget);
    final stopNode = tester.getSemantics(stopSemanticFinder);
    expect(
      stopNode.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );

    tester.semantics.tap(find.semantics.byLabel(stopLabel));
    await tester.pump();

    expect(router.stoppedSessions, ['sess-talkback']);
    semantics.dispose();
  });

  group('inline @mention persona autocomplete', () {
    final memoria = CharacterModel(
      id: 'memoria_projeto',
      name: 'Memória do projeto',
      tags: const [],
      persona: '',
      enabled: true,
      avatar: 'asset://characters/lia.png',
    );
    final disabledPersona = CharacterModel(
      id: 'inativa',
      name: 'Inativa',
      tags: const [],
      persona: '',
      enabled: false,
      avatar: 'asset://characters/rui.png',
    );

    testWidgets(
        'shows enabled personas on @, filters accent-insensitively, and inserts @name on tap',
        (tester) async {
      final router = _DiscussionStubRouter();
      await pumpDialog(
        tester,
        router: router,
        personas: [lia, rui, memoria, disabledPersona],
      );

      final textFieldFinder = find.byType(TextField);
      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);

      await tester.enterText(textFieldFinder, '@');
      await tester.pump();

      expect(find.byKey(const ValueKey('chat_mention_suggestions')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('chat_mention_suggestion_lia')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('chat_mention_suggestion_rui')),
          findsOneWidget);
      expect(
          find.byKey(const ValueKey('chat_mention_suggestion_memoria_projeto')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('chat_mention_suggestion_inativa')),
          findsNothing);

      // Filter accent-insensitively using Portuguese query without accent.
      await tester.enterText(textFieldFinder, 'Oi @memoria');
      await tester.pump();

      expect(
          find.byKey(const ValueKey('chat_mention_suggestion_memoria_projeto')),
          findsOneWidget);
      expect(find.byKey(const ValueKey('chat_mention_suggestion_lia')),
          findsNothing);

      await tester.tap(find
          .byKey(const ValueKey('chat_mention_suggestion_memoria_projeto')));
      await tester.pump();

      final controller = tester.widget<TextField>(textFieldFinder).controller!;
      expect(controller.text, 'Oi @Memória do projeto ');
      expect(
        controller.selection,
        const TextSelection.collapsed(offset: 'Oi @Memória do projeto '.length),
      );
      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);
    });

    testWidgets('ignores @ inside email addresses', (tester) async {
      final router = _DiscussionStubRouter();
      await pumpDialog(
        tester,
        router: router,
        personas: [lia, rui, clara],
      );

      final textFieldFinder = find.byType(TextField);
      await tester.enterText(textFieldFinder, 'user@domain.com');
      await tester.pump();

      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);

      await tester.enterText(textFieldFinder, 'user@li');
      await tester.pump();

      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);
    });

    testWidgets('preserves surrounding text when inserting mid-draft',
        (tester) async {
      final router = _DiscussionStubRouter();
      await pumpDialog(
        tester,
        router: router,
        personas: [lia, rui, clara],
      );

      final textFieldFinder = find.byType(TextField);
      final controller = tester.widget<TextField>(textFieldFinder).controller!;

      controller.value = const TextEditingValue(
        text: 'Pergunta @li sobre o plano',
        selection: TextSelection.collapsed(offset: 12),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('chat_mention_suggestion_lia')),
          findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey('chat_mention_suggestion_lia')));
      await tester.pump();

      expect(controller.text, 'Pergunta @Lia sobre o plano');
      expect(controller.selection, const TextSelection.collapsed(offset: 14));
      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);
    });

    testWidgets('dismisses suggestions when clearing @ or submitting message',
        (tester) async {
      final router = _DiscussionStubRouter();
      await pumpDialog(
        tester,
        router: router,
        personas: [lia, rui],
      );

      final textFieldFinder = find.byType(TextField);
      await tester.enterText(textFieldFinder, '@li');
      await tester.pump();
      expect(find.byKey(const ValueKey('chat_mention_suggestions')),
          findsOneWidget);

      // Clearing @ dismisses suggestions.
      await tester.enterText(textFieldFinder, '');
      await tester.pump();
      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);

      // Re-trigger and submit directly: composer clears and suggestions dismiss.
      await tester.enterText(textFieldFinder, '@li');
      await tester.pump();
      expect(find.byKey(const ValueKey('chat_mention_suggestions')),
          findsOneWidget);

      await tester
          .tap(find.byKey(const ValueKey('super_agent_publish_button')));
      await tester.pump();

      expect(router.sends, hasLength(1));
      expect(router.sends.single.message, '@li');
      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);
    });

    testWidgets('shows no suggestions when personas list is empty',
        (tester) async {
      final router = _DiscussionStubRouter();
      await pumpDialog(
        tester,
        router: router,
        personas: const [],
      );

      await tester.enterText(find.byType(TextField), '@');
      await tester.pump();

      expect(
          find.byKey(const ValueKey('chat_mention_suggestions')), findsNothing);
    });
  });
}
