import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/chat_service.dart';
import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/input_draft_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/chat/widgets/agent_chat_dialog.dart';
import 'package:memex/ui/todo/view_models/todo_proposal_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordedSend {
  final String message;
  final String? sessionId;
  final String? turnId;
  final List<Map<String, String>>? refs;
  final List<XFile> images;
  final Map<String, String>? imageOriginalFilenames;
  final List<Map<String, String>> files;

  _RecordedSend({
    required this.message,
    required this.sessionId,
    required this.turnId,
    required this.refs,
    required this.images,
    required this.imageOriginalFilenames,
    required this.files,
  });
}

class _StubChatRouter implements MemexRouter {
  final List<_RecordedSend> sends = [];
  final List<StreamController<ChatEvent>> controllers = [];
  Stream<ChatEvent> Function(_RecordedSend send)? onSend;
  Future<Map<String, dynamic>> Function(
    String sessionId, {
    int? messageLimit,
    String? messageBeforeCursor,
  })? onFetchChatSessionDetail;

  @override
  Future<Map<String, dynamic>> fetchChatSessionDetail(
    String sessionId, {
    int? messageLimit,
    String? messageBeforeCursor,
  }) {
    if (onFetchChatSessionDetail != null) {
      return onFetchChatSessionDetail!(
        sessionId,
        messageLimit: messageLimit,
        messageBeforeCursor: messageBeforeCursor,
      );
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
    final recorded = _RecordedSend(
      message: message,
      sessionId: sessionId,
      turnId: turnId,
      refs: refs,
      images: List<XFile>.from(images),
      imageOriginalFilenames: imageOriginalFilenames == null
          ? null
          : Map<String, String>.from(imageOriginalFilenames),
      files: [for (final f in files) Map<String, String>.from(f)],
    );
    sends.add(recorded);
    if (onSend != null) {
      return onSend!(recorded);
    }
    final controller = StreamController<ChatEvent>();
    controllers.add(controller);
    return controller.stream;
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

  setUpAll(() async {
    await initializeDateFormatting('pt');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('test-recovery-user');
    tempDir = await Directory.systemTemp.createTemp('memex_error_recovery_');
    await FileSystemService.init(tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> pumpDialog(
    WidgetTester tester, {
    required _StubChatRouter router,
    String? sessionId,
    List<XFile> initialImages = const [],
    Map<String, String> initialImageOriginalFilenames = const {},
    List<Map<String, String>> initialFiles = const [],
    List<Map<String, String>>? initialRefs,
    String? initialDraftText,
    bool withGoRouter = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final todoVm = TodoProposalViewModel(router: router);
    addTearDown(todoVm.dispose);

    final dialog = AgentChatDialog(
      initialSessionId: sessionId,
      routerForTesting: router,
      todoProposalViewModelForTesting: todoVm,
      initialDraftText: initialDraftText,
      initialImages: initialImages,
      initialImageOriginalFilenames: initialImageOriginalFilenames,
      initialFiles: initialFiles,
      initialRefs: initialRefs,
    );

    if (withGoRouter) {
      final goRouter = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(body: dialog),
          ),
          GoRoute(
            path: AppRoutes.personalCenter,
            builder: (_, __) => const Scaffold(
              body: Center(child: Text('SETTINGS_PAGE_MARKER')),
            ),
          ),
        ],
      );
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: goRouter,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('pt'),
        ),
      );
    } else {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('pt'),
          home: Scaffold(body: dialog),
        ),
      );
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  testWidgets(
      'network error renders outline icon, localized Portuguese sentence, accessible >=48dp actions, and no raw exception',
      (tester) async {
    final semantics = tester.ensureSemantics();

    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Anotar consulta do dentista',
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();

    expect(router.sends, hasLength(1));
    final turnId = router.sends.single.turnId!;
    router.controllers.single.add(
      buildChatErrorEvent(
        turnId,
        const SocketException('Connection reset by peer'),
      ),
    );
    await router.controllers.single.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final l10n = UserStorage.l10n;
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text(l10n.llmNetworkError), findsOneWidget);
    expect(find.textContaining('SocketException'), findsNothing);

    final retryFinder = find.byKey(ValueKey('chat_error_retry_$turnId'));
    final restoreFinder =
        find.byKey(ValueKey('chat_error_restore_draft_$turnId'));
    final settingsFinder =
        find.byKey(ValueKey('chat_error_open_settings_$turnId'));

    expect(retryFinder, findsOneWidget);
    expect(restoreFinder, findsOneWidget);
    expect(settingsFinder, findsNothing);

    expect(find.text(l10n.agentChat.retry), findsOneWidget);
    expect(find.text(l10n.agentChat.restoreDraft), findsOneWidget);

    expect(tester.getSize(retryFinder).height, greaterThanOrEqualTo(48.0));
    expect(tester.getSize(restoreFinder).height, greaterThanOrEqualTo(48.0));

    expect(
      tester.getSemantics(retryFinder).label,
      contains('Tentar novamente'),
    );
    expect(
      tester.getSemantics(restoreFinder).label,
      contains('Restaurar rascunho'),
    );
    semantics.dispose();
  });

  testWidgets('a turn that reports its error twice shows a single error',
      (tester) async {
    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Mensagem de teste',
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();

    final turnId = router.sends.single.turnId!;
    for (var i = 0; i < 2; i++) {
      router.controllers.single.add(
        buildChatErrorEvent(turnId, const SocketException('offline')),
      );
    }
    await router.controllers.single.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(ValueKey('chat_error_retry_$turnId')), findsOneWidget);
    expect(find.text(UserStorage.l10n.llmNetworkError), findsOneWidget);
  });

  testWidgets(
      'HTTP 401 authentication error shows Abrir configurações and opens AppRoutes.personalCenter',
      (tester) async {
    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Testar credenciais',
      withGoRouter: true,
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();

    final turnId = router.sends.single.turnId!;
    router.controllers.single.add(
      buildChatErrorEvent(
        turnId,
        Exception(
          'OpenAI error: 401 Unauthorized {error: {message: bad_token}}',
        ),
      ),
    );
    await router.controllers.single.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final l10n = UserStorage.l10n;
    expect(find.text(l10n.llmAuthError), findsOneWidget);
    expect(find.textContaining('bad_token'), findsNothing);

    final settingsFinder =
        find.byKey(ValueKey('chat_error_open_settings_$turnId'));
    final retryFinder = find.byKey(ValueKey('chat_error_retry_$turnId'));
    final restoreFinder =
        find.byKey(ValueKey('chat_error_restore_draft_$turnId'));

    expect(settingsFinder, findsOneWidget);
    expect(restoreFinder, findsOneWidget);
    expect(retryFinder, findsNothing);
    expect(tester.getSize(settingsFinder).height, greaterThanOrEqualTo(48.0));

    await tester.tap(settingsFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('SETTINGS_PAGE_MARKER'), findsOneWidget);
  });

  testWidgets(
      'Tentar novamente resends snapshotted text, attachments, and refs without duplicating the user bubble',
      (tester) async {
    final router = _StubChatRouter();
    final image = XFile('/tmp/fake_photo.jpg');
    final attachedFile = {
      'path': '/tmp/report.pdf',
      'name': 'report.pdf',
      'mime': 'application/pdf',
    };
    final refs = [
      {'title': 'Nota', 'type': 'card', 'content': 'Resumo'}
    ];

    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Salvar nota com foto e PDF',
      initialImages: [image],
      initialImageOriginalFilenames: {'/tmp/fake_photo.jpg': 'IMG_001.JPG'},
      initialFiles: [attachedFile],
      initialRefs: refs,
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();

    expect(router.sends, hasLength(1));
    final firstTurnId = router.sends.first.turnId!;
    router.controllers.first.add(
      buildChatErrorEvent(
        firstTurnId,
        Exception('HTTP 500 Internal Server Error'),
      ),
    );
    await router.controllers.first.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Salvar nota com foto e PDF'), findsOneWidget);
    final retryFinder = find.byKey(ValueKey('chat_error_retry_$firstTurnId'));
    expect(retryFinder, findsOneWidget);

    await tester.tap(retryFinder);
    await tester.pump();

    expect(router.sends, hasLength(2));
    expect(find.byKey(ValueKey('chat_error_item_$firstTurnId')), findsNothing);
    // User bubble must NOT be duplicated.
    expect(find.text('Salvar nota com foto e PDF'), findsOneWidget);

    final retrySend = router.sends.last;
    expect(retrySend.turnId, firstTurnId);
    expect(retrySend.message, 'Salvar nota com foto e PDF');
    expect(
        retrySend.images.map((e) => e.path).toList(), ['/tmp/fake_photo.jpg']);
    expect(retrySend.imageOriginalFilenames?['/tmp/fake_photo.jpg'],
        'IMG_001.JPG');
    expect(retrySend.files, [attachedFile]);
    expect(retrySend.refs, refs);

    router.controllers.last
      ..add(ChatResponseChunkEvent(retrySend.turnId!, 'Nota salva! Sobra'))
      ..add(
        ChatReplyCorrectedEvent(
          retrySend.turnId!,
          'Nota salva! Sobra',
          'Nota salva!',
        ),
      )
      ..add(ChatResponseChunkEvent(retrySend.turnId!, '', isDone: true));
    await router.controllers.last.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Nota salva!'), findsOneWidget);
  });

  testWidgets(
      'defers draft clear until accepted send and Restaurar rascunho restores composer, attachments, and InputDraftService',
      (tester) async {
    await tester.runAsync(
      () => InputDraftService.instance.saveTextDraft('Rascunho importante'),
    );

    final router = _StubChatRouter();
    final image = XFile('/tmp/draft_photo.jpg');
    final attachedFile = {
      'path': '/tmp/audio.m4a',
      'name': 'audio.m4a',
      'mime': 'audio/mp4',
    };

    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Rascunho importante',
      initialImages: [image],
      initialImageOriginalFilenames: {'/tmp/draft_photo.jpg': 'FOTO.JPG'},
      initialFiles: [attachedFile],
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Draft clear must be deferred before stream confirms session or non-error event.
    final draftBeforeFailure = await tester.runAsync(
      () => InputDraftService.instance.loadActiveDraft(),
    );
    expect(draftBeforeFailure?.text, 'Rascunho importante');

    // Emit network failure before any non-error event.
    final turnId = router.sends.single.turnId!;
    router.controllers.single.add(
      buildChatErrorEvent(turnId, const SocketException('offline')),
    );
    await router.controllers.single.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Draft in InputDraftService must still contain the failed message.
    final draftAfterFailure = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterFailure?.text, 'Rascunho importante');

    // Tap Restaurar rascunho -> restores text, image, and file to composer.
    await tester.tap(find.byKey(ValueKey('chat_error_restore_draft_$turnId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final editable =
        tester.widget<EditableText>(find.byType(EditableText).last);
    expect(editable.controller.text, 'Rascunho importante');
    expect(find.text('audio.m4a'), findsOneWidget);

    final draftAfterRestore = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterRestore?.text, 'Rascunho importante');

    // Now send again and confirm with ChatSessionCreatedEvent -> clears draft.
    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    expect(router.sends, hasLength(2));
    router.controllers.last.add(ChatSessionCreatedEvent('session-1'));
    await tester.pump();
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    final draftAfterConfirm = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterConfirm, isNull);
  });

  testWidgets(
      'queued follow-up failure links recovery actions to the exact failed follow-up turn',
      (tester) async {
    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Primeira mensagem',
    );

    // Send first message and keep its stream active with a session id.
    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    final firstTurnId = router.sends.first.turnId!;
    router.controllers.first.add(ChatSessionCreatedEvent('session-queued'));
    router.controllers.first.add(ChatAgentStartedEvent(firstTurnId));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Send a queued follow-up message while first run is active.
    await tester.enterText(
      find.byType(EditableText).last,
      'Segunda mensagem na fila',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();

    expect(router.sends, hasLength(2));
    final secondTurnId = router.sends.last.turnId!;
    expect(secondTurnId, isNot(firstTurnId));

    // Fail only the queued follow-up turn.
    router.controllers.last.add(
      buildChatErrorEvent(secondTurnId, const SocketException('timeout')),
    );
    await router.controllers.last.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final restoreSecond =
        find.byKey(ValueKey('chat_error_restore_draft_$secondTurnId'));
    expect(restoreSecond, findsOneWidget);

    await tester.tap(restoreSecond);
    await tester.pump();

    final editable =
        tester.widget<EditableText>(find.byType(EditableText).last);
    expect(editable.controller.text, 'Segunda mensagem na fila');

    // First turn can still finish normally without being disrupted.
    router.controllers.first.add(
      ChatResponseChunkEvent(firstTurnId, 'Resposta da primeira', isDone: true),
    );
    await router.controllers.first.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // It stays with its own question, above the queued message.
    final firstReply = find.text('Resposta da primeira');
    await tester.scrollUntilVisible(
      firstReply,
      60,
      scrollable: find
          .ancestor(
            of: find.byKey(ValueKey('chat_error_item_$secondTurnId')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(firstReply, findsOneWidget);
    expect(
      tester.getTopLeft(firstReply).dy,
      lessThan(
          tester.getTopLeft(find.text('Segunda mensagem na fila').first).dy),
    );
  });

  testWidgets(
      'accepted inline retry clears preserved failed draft so dialog dispose and reopen leave composer empty',
      (tester) async {
    await tester.runAsync(
      () => InputDraftService.instance
          .saveTextDraft('Mensagem com falha temporaria'),
    );

    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Mensagem com falha temporaria',
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    final firstTurnId = router.sends.single.turnId!;

    router.controllers.single.add(
      buildChatErrorEvent(firstTurnId, const SocketException('offline')),
    );
    await router.controllers.single.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final draftAfterFailure = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterFailure?.text, 'Mensagem com falha temporaria');

    // Tap inline retry while composer is empty.
    await tester.tap(find.byKey(ValueKey('chat_error_retry_$firstTurnId')));
    await tester.pump();

    expect(router.sends, hasLength(2));
    expect(router.sends.last.turnId, firstTurnId);

    // Emit accepted event and reply.
    router.controllers.last.add(ChatSessionCreatedEvent('session-retry-clear'));
    router.controllers.last.add(
      ChatResponseChunkEvent(firstTurnId, 'Tudo certo agora!', isDone: true),
    );
    await router.controllers.last.close();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    // Dispose dialog so _flushDraftOnDispose runs.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final draftAfterDispose = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterDispose, isNull);
  });

  testWidgets(
      'inline retry failing a second time before acceptance preserves failed draft in InputDraftService',
      (tester) async {
    await tester.runAsync(
      () => InputDraftService.instance.saveTextDraft('Tentar duas vezes'),
    );

    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Tentar duas vezes',
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    final firstTurnId = router.sends.single.turnId!;

    // First failure before acceptance.
    router.controllers.first.add(
      buildChatErrorEvent(firstTurnId, const SocketException('offline-1')),
    );
    await router.controllers.first.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Retry and fail a second time before any accepted event.
    await tester.tap(find.byKey(ValueKey('chat_error_retry_$firstTurnId')));
    await tester.pump();
    expect(router.sends, hasLength(2));
    expect(router.sends.last.turnId, firstTurnId);

    router.controllers.last.add(
      buildChatErrorEvent(firstTurnId, const SocketException('offline-2')),
    );
    await router.controllers.last.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Dispose dialog so _flushDraftOnDispose runs.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final draftAfterSecondFailure = await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return InputDraftService.instance.loadActiveDraft();
    });
    expect(draftAfterSecondFailure?.text, 'Tentar duas vezes');
  });

  testWidgets(
      'typing a new draft before tapping retry preserves the new draft in composer and InputDraftService',
      (tester) async {
    final router = _StubChatRouter();
    await pumpDialog(
      tester,
      router: router,
      initialDraftText: 'Mensagem antiga com erro',
    );

    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    final firstTurnId = router.sends.single.turnId!;

    router.controllers.first.add(
      buildChatErrorEvent(firstTurnId, const SocketException('offline')),
    );
    await router.controllers.first.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    // User types a new draft before tapping retry.
    await tester.enterText(
      find.byType(EditableText).last,
      'Novo rascunho em andamento',
    );
    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    // Tap retry on the earlier failed turn.
    await tester.tap(find.byKey(ValueKey('chat_error_retry_$firstTurnId')));
    await tester.pump();
    expect(router.sends, hasLength(2));
    expect(router.sends.last.turnId, firstTurnId);

    // Retry succeeds.
    router.controllers.last.add(ChatSessionCreatedEvent('session-keep-draft'));
    router.controllers.last.add(
      ChatResponseChunkEvent(firstTurnId, 'Resposta da antiga', isDone: true),
    );
    await router.controllers.last.close();
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }

    final editable =
        tester.widget<EditableText>(find.byType(EditableText).last);
    expect(editable.controller.text, 'Novo rascunho em andamento');

    // Dispose dialog and confirm InputDraftService kept the new draft.
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    final draftAfterDispose = await tester.runAsync(
      () => InputDraftService.instance.loadActiveDraft(),
    );
    expect(draftAfterDispose?.text, 'Novo rascunho em andamento');
  });

  testWidgets(
      'reopening session after accepted retry shows one user bubble paired with assistant reply and empty composer',
      (tester) async {
    const userId = 'test-recovery-user';
    const sessionId = 'memex_agent_reopen_retry_session';
    final storage = ChatSessionStorage.instance;
    await tester.runAsync(
      () => storage.createSession(
        userId: userId,
        sessionId: sessionId,
        metadata: {
          'session_id': sessionId,
          'agent_name': 'memex_agent',
          'scene': 'super_agent_home',
          'title': 'Reopen retry test',
          'created_at': '2026-06-22T12:00:00.000',
          'updated_at': '2026-06-22T12:00:00.000',
        },
      ),
    );

    final router = _StubChatRouter();
    Map<String, dynamic> persistedSessionSnapshot = {
      'session_id': sessionId,
      'messages': const <dynamic>[],
    };
    router.onFetchChatSessionDetail = (
      id, {
      int? messageLimit,
      String? messageBeforeCursor,
    }) async =>
        persistedSessionSnapshot;

    await pumpDialog(
      tester,
      router: router,
      sessionId: sessionId,
      initialDraftText: 'Pergunta unica',
    );

    // First send persists the user row and then fails.
    await tester.tap(find.byKey(const ValueKey('super_agent_publish_button')));
    await tester.pump();
    final firstTurnId = router.sends.single.turnId!;
    await tester.runAsync(
      () => storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': firstTurnId,
          'timestamp': '2026-06-22T12:00:01.000',
          'content': [
            {'type': 'text', 'text': 'Pergunta unica'},
          ],
        },
        skipIfTurnRoleExists: true,
      ),
    );
    router.controllers.first.add(
      buildChatErrorEvent(firstTurnId, const SocketException('transient')),
    );
    await router.controllers.first.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Inline retry reuses firstTurnId -> idempotent persistence skips duplicate user row.
    await tester.tap(find.byKey(ValueKey('chat_error_retry_$firstTurnId')));
    await tester.pump();
    expect(router.sends.last.turnId, firstTurnId);
    await tester.runAsync(() async {
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'user',
          'turn_id': router.sends.last.turnId!,
          'timestamp': '2026-06-22T12:00:02.000',
          'content': [
            {'type': 'text', 'text': 'Pergunta unica'},
          ],
        },
        skipIfTurnRoleExists: true,
      );
      await storage.appendMessage(
        userId: userId,
        sessionId: sessionId,
        message: {
          'role': 'ai',
          'turn_id': router.sends.last.turnId!,
          'timestamp': '2026-06-22T12:00:03.000',
          'content': [
            {'type': 'text', 'text': 'Resposta unica'},
          ],
        },
      );
    });
    router.controllers.last.add(ChatSessionCreatedEvent(sessionId));
    router.controllers.last.add(
      ChatResponseChunkEvent(firstTurnId, 'Resposta unica', isDone: true),
    );
    await router.controllers.last.close();
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    // Close and reload real persisted session from ChatSessionStorage before reopening.
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    persistedSessionSnapshot = (await tester.runAsync(
      () => storage.loadSessionData(userId, sessionId),
    ))!;

    await pumpDialog(
      tester,
      router: router,
      sessionId: sessionId,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Pergunta unica'), findsOneWidget);
    expect(find.text('Resposta unica'), findsOneWidget);
    final editable =
        tester.widget<EditableText>(find.byType(EditableText).last);
    expect(editable.controller.text, isEmpty);
  });
}
