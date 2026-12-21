import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/ui/character/view_models/persona_chat_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const delay = Duration(milliseconds: 1200);
  final eventBus = EventBusService.instance;

  setUpAll(eventBus.connect);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('typing indicator appears after a short delay', (tester) async {
    final viewModel = PersonaChatViewModel(
      router: _FakeMemexRouter(),
      initialCharacterId: 'character-1',
      eventBus: eventBus,
      typingIndicatorDelay: delay,
    );
    addTearDown(viewModel.dispose);

    expect(await viewModel.sendMessage('hello'), isTrue);
    expect(viewModel.isReplying, isFalse);

    await tester.pump(const Duration(milliseconds: 1199));
    expect(viewModel.isReplying, isFalse);

    await tester.pump(const Duration(milliseconds: 1));
    expect(viewModel.isReplying, isTrue);
  });

  testWidgets('quick completion cancels the pending typing indicator',
      (tester) async {
    final viewModel = PersonaChatViewModel(
      router: _FakeMemexRouter(),
      initialCharacterId: 'character-1',
      eventBus: eventBus,
      typingIndicatorDelay: delay,
    );
    addTearDown(viewModel.dispose);

    expect(await viewModel.sendMessage('hello'), isTrue);
    eventBus.emitEvent(
      PersonaChatMessageAddedMessage(
        characterId: 'character-1',
        replyPending: false,
      ),
    );
    await tester.pump();
    await tester.pump(delay);

    expect(viewModel.isReplying, isFalse);
  });

  testWidgets('consecutive sends do not restart the display delay',
      (tester) async {
    final viewModel = PersonaChatViewModel(
      router: _FakeMemexRouter(),
      initialCharacterId: 'character-1',
      eventBus: eventBus,
      typingIndicatorDelay: delay,
    );
    addTearDown(viewModel.dispose);

    expect(await viewModel.sendMessage('one'), isTrue);
    await tester.pump(const Duration(milliseconds: 800));
    expect(await viewModel.sendMessage('two'), isTrue);
    await tester.pump(const Duration(milliseconds: 400));

    expect(viewModel.isReplying, isTrue);
  });

  test('history and live updates use cursors without reloading visible rows',
      () async {
    final router = _PagingMemexRouter();
    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(viewModel.dispose);

    await viewModel.init();
    expect(viewModel.messages.map((message) => message.id), [3, 2]);
    expect(router.historyCalls, 0);

    await viewModel.loadMoreHistory();
    expect(viewModel.messages.map((message) => message.id), [3, 2, 1]);
    expect(viewModel.hasMoreHistory, isFalse);
    expect(router.historyCalls, 1);
    expect(router.lastBeforeCursor, 100);

    await viewModel.refreshLatest();
    expect(viewModel.messages.map((message) => message.id), [4, 3, 2, 1]);
    expect(router.liveCalls, 1);
    expect(router.lastAfterCursor, 200);
    expect(router.historyCalls, 1);
  });

  test(
      'submitRelevanceFeedback sends contactEpisodeId and collapses control on initiative messages only',
      () async {
    final router = _FakeMemexRouter();
    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(viewModel.dispose);

    final contextualInitiative = PersonaChatMessageModel(
      id: 42,
      characterId: 'character-1',
      isFromCharacter: true,
      content: 'Revisit [your note](memex://card/fact_1)?',
      factId: 'fact_1',
      isRead: true,
      timestamp: DateTime(2026, 12, 18, 9, 0),
      messageType: 'chat',
      origin: PersonaChatMessageOrigin.initiative,
      turnId: 'daily_persona:u1:2026-12-18',
    );
    final greetingInitiative = PersonaChatMessageModel(
      id: 43,
      characterId: 'character-1',
      isFromCharacter: true,
      content: 'Good morning!',
      isRead: true,
      timestamp: DateTime(2026, 12, 18, 9, 5),
      messageType: 'chat',
      origin: PersonaChatMessageOrigin.initiative,
      turnId: 'daily_persona:u1:2026-12-17',
    );
    final normalReply = _message(44);

    expect(viewModel.shouldShowRelevanceFeedback(contextualInitiative), isTrue);
    expect(viewModel.shouldShowRelevanceFeedback(greetingInitiative), isTrue);
    expect(viewModel.shouldShowRelevanceFeedback(normalReply), isFalse);

    final saved = await viewModel.submitRelevanceFeedback(
      message: contextualInitiative,
      rightTarget: true,
      clearWhyNow: false,
    );

    expect(saved, isTrue);
    expect(
        viewModel.shouldShowRelevanceFeedback(contextualInitiative), isFalse);
    expect(router.recordedSamples, hasLength(1));
    expect(
      router.recordedSamples.single['messageRefId'],
      'daily_persona:u1:2026-12-18',
    );
    expect(
      router.recordedSamples.single['messageKind'],
      PersonaMessageKind.contextualNudge,
    );
    expect(
      router.recordedSamples.single['targetKind'],
      PersonaContextTargetKind.note,
    );
    expect(router.recordedSamples.single['rightTarget'], isTrue);
    expect(router.recordedSamples.single['clearWhyNow'], isFalse);

    viewModel.dismissRelevanceFeedback(greetingInitiative.id);
    expect(viewModel.shouldShowRelevanceFeedback(greetingInitiative), isFalse);
    expect(
      inferPersonaMessageKind(greetingInitiative),
      PersonaMessageKind.dailyGreeting,
    );
    expect(
      inferPersonaContextTargetKind(greetingInitiative),
      PersonaContextTargetKind.none,
    );
  });

  test(
      'reopening PersonaChatViewModel keeps rated and dismissed feedback bars hidden across sessions',
      () async {
    SharedPreferences.setMockInitialValues({});
    const userId = 'u_persist_1';
    final metricsService = PersonaMetricsService.forTesting(
      clock: () => DateTime(2026, 12, 18, 10, 0),
      userIdResolver: () async => userId,
    );

    final ratedMessage = PersonaChatMessageModel(
      id: 101,
      characterId: 'character-1',
      isFromCharacter: true,
      content: 'Revisit [your note](memex://card/fact_1)?',
      factId: 'fact_1',
      isRead: true,
      timestamp: DateTime(2026, 12, 18, 9, 0),
      messageType: 'chat',
      origin: PersonaChatMessageOrigin.initiative,
      turnId: 'daily_persona:u_persist_1:2026-12-18',
    );
    final dismissedMessage = PersonaChatMessageModel(
      id: 102,
      characterId: 'character-1',
      isFromCharacter: true,
      content: 'Good morning!',
      isRead: true,
      timestamp: DateTime(2026, 12, 18, 8, 30),
      messageType: 'chat',
      origin: PersonaChatMessageOrigin.initiative,
      turnId: 'daily_persona:u_persist_1:2026-12-17',
    );
    final unratedMessage = PersonaChatMessageModel(
      id: 103,
      characterId: 'character-1',
      isFromCharacter: true,
      content: 'Another proactive check-in',
      isRead: true,
      timestamp: DateTime(2026, 12, 18, 8, 0),
      messageType: 'chat',
      origin: PersonaChatMessageOrigin.initiative,
      turnId: 'daily_persona:u_persist_1:2026-12-16',
    );

    final router = _PersistedRelevanceRouter(
      userId: userId,
      messages: [ratedMessage, dismissedMessage, unratedMessage],
      metricsService: metricsService,
    );

    final firstSession = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(firstSession.dispose);

    await firstSession.init();
    expect(firstSession.shouldShowRelevanceFeedback(ratedMessage), isTrue);
    expect(firstSession.shouldShowRelevanceFeedback(dismissedMessage), isTrue);
    expect(firstSession.shouldShowRelevanceFeedback(unratedMessage), isTrue);

    expect(
      await firstSession.submitRelevanceFeedback(
        message: ratedMessage,
        rightTarget: true,
        clearWhyNow: true,
      ),
      isTrue,
    );
    firstSession.dismissRelevanceFeedback(dismissedMessage.id);
    // Allow fire-and-forget SharedPreferences write to complete.
    await Future<void>.delayed(Duration.zero);

    expect(firstSession.shouldShowRelevanceFeedback(ratedMessage), isFalse);
    expect(firstSession.shouldShowRelevanceFeedback(dismissedMessage), isFalse);
    expect(firstSession.shouldShowRelevanceFeedback(unratedMessage), isTrue);

    // Privacy check: raw turnId is never persisted in SharedPreferences.
    final prefs = await SharedPreferences.getInstance();
    final storedDismissed =
        prefs.getStringList('persona_dismissed_relevance_v1_$userId');
    expect(
      storedDismissed,
      equals([opaqueMetricHash('daily_persona:u_persist_1:2026-12-17')]),
    );

    // Reopen chat in a brand-new ViewModel instance.
    final reopenedSession = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(reopenedSession.dispose);

    await reopenedSession.init();
    expect(reopenedSession.shouldShowRelevanceFeedback(ratedMessage), isFalse);
    expect(
      reopenedSession.shouldShowRelevanceFeedback(dismissedMessage),
      isFalse,
    );
    expect(reopenedSession.shouldShowRelevanceFeedback(unratedMessage), isTrue);

    // Dismissed hashes are scoped by userId, so another user still sees it.
    final otherUserRouter = _PersistedRelevanceRouter(
      userId: 'u_other_user',
      messages: [dismissedMessage],
      metricsService: metricsService,
    );
    final otherUserSession = PersonaChatViewModel(
      router: otherUserRouter,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(otherUserSession.dispose);

    await otherUserSession.init();
    expect(
      otherUserSession.shouldShowRelevanceFeedback(dismissedMessage),
      isTrue,
    );
  });

  test(
      'persisted dismissed hashes stay bounded to 200 most recent entries and fall back on storage errors',
      () async {
    SharedPreferences.setMockInitialValues({});
    const userId = 'u_bounded_1';
    final metricsService = PersonaMetricsService.forTesting(
      clock: () => DateTime(2026, 12, 18, 10, 0),
      userIdResolver: () async => userId,
    );
    final messages = [
      for (var i = 0; i < 205; i++)
        PersonaChatMessageModel(
          id: i + 1,
          characterId: 'character-1',
          isFromCharacter: true,
          content: 'Initiative $i',
          isRead: true,
          timestamp: DateTime(2026, 12, 18, 9, 0).add(Duration(minutes: i)),
          messageType: 'chat',
          origin: PersonaChatMessageOrigin.initiative,
          turnId: 'initiative_turn_$i',
        ),
    ];
    final router = _PersistedRelevanceRouter(
      userId: userId,
      messages: messages,
      metricsService: metricsService,
    );

    final viewModel = PersonaChatViewModel(
      router: router,
      initialCharacterId: 'character-1',
      eventBus: eventBus,
    );
    addTearDown(viewModel.dispose);

    await viewModel.init();
    for (final message in messages) {
      viewModel.dismissRelevanceFeedback(message.id);
    }
    await Future<void>.delayed(Duration.zero);

    final prefs = await SharedPreferences.getInstance();
    final stored =
        prefs.getStringList('persona_dismissed_relevance_v1_$userId')!;
    expect(
      stored,
      hasLength(PersonaChatViewModel.maxPersistedDismissedRelevanceHashes),
    );
    expect(stored, isNot(contains(opaqueMetricHash('initiative_turn_0'))));
    expect(stored, contains(opaqueMetricHash('initiative_turn_5')));
    expect(stored, contains(opaqueMetricHash('initiative_turn_204')));

    // Storage failures fall back gracefully to in-memory state.
    final failingViewModel = PersonaChatViewModel(
      router: _FailingHydrationRouter(messages: [messages.first]),
      initialCharacterId: 'character-1',
      eventBus: eventBus,
      sharedPreferencesProvider: () async =>
          throw StateError('Simulated prefs failure'),
    );
    addTearDown(failingViewModel.dispose);

    await failingViewModel.init();
    expect(
        failingViewModel.shouldShowRelevanceFeedback(messages.first), isTrue);
    failingViewModel.dismissRelevanceFeedback(messages.first.id);
    expect(
      failingViewModel.shouldShowRelevanceFeedback(messages.first),
      isFalse,
    );
  });
}

class _FakeMemexRouter implements MemexRouter {
  final List<Map<String, Object?>> recordedSamples = [];

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  int _nextMessageId = 1;

  @override
  Future<Result<int>> sendPersonaChatMessage(
    String characterId,
    String content,
  ) async {
    return Ok(_nextMessageId++);
  }

  @override
  Future<Result<void>> recordPersonaContextRelevanceSample({
    required String messageRefId,
    required PersonaMessageKind messageKind,
    required PersonaContextTargetKind targetKind,
    required bool rightTarget,
    required bool clearWhyNow,
  }) async {
    recordedSamples.add({
      'messageRefId': messageRefId,
      'messageKind': messageKind,
      'targetKind': targetKind,
      'rightTarget': rightTarget,
      'clearWhyNow': clearWhyNow,
    });
    return const Ok.v();
  }

  @override
  Future<Result<PersonaChatMessagePageModel>> fetchNewPersonaChatMessages(
    String characterId, {
    required int afterCursor,
  }) async {
    return Ok(
      PersonaChatMessagePageModel(
        messages: const [],
        olderCursor: null,
        newestCursor: afterCursor,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PagingMemexRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  int historyCalls = 0;
  int liveCalls = 0;
  int? lastBeforeCursor;
  int? lastAfterCursor;

  @override
  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) async {
    return Ok(
      PersonaChatThreadModel(
        character: CharacterModel(
          id: characterId,
          name: '角色',
          tags: const [],
          persona: '测试角色',
          enabled: true,
        ),
        userId: 'user-1',
        messages: [_message(3), _message(2)],
        olderCursor: 100,
        newestCursor: 200,
      ),
    );
  }

  @override
  Future<Result<PersonaChatMessagePageModel>> fetchPersonaChatMessagePage(
    String characterId, {
    required int limit,
    int? beforeCursor,
  }) async {
    historyCalls += 1;
    lastBeforeCursor = beforeCursor;
    return Ok(
      PersonaChatMessagePageModel(
        messages: [_message(1)],
        olderCursor: null,
        newestCursor: 200,
      ),
    );
  }

  @override
  Future<Result<PersonaChatMessagePageModel>> fetchNewPersonaChatMessages(
    String characterId, {
    required int afterCursor,
  }) async {
    liveCalls += 1;
    lastAfterCursor = afterCursor;
    return Ok(
      PersonaChatMessagePageModel(
        messages: [_message(4)],
        olderCursor: null,
        newestCursor: 250,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PersonaChatMessageModel _message(int id) {
  return PersonaChatMessageModel(
    id: id,
    characterId: 'character-1',
    isFromCharacter: id.isEven,
    content: 'message-$id',
    isRead: true,
    timestamp: DateTime.fromMillisecondsSinceEpoch(id * 1000),
    messageType: 'chat',
    origin: 'conversation',
  );
}

class _PersistedRelevanceRouter implements MemexRouter {
  _PersistedRelevanceRouter({
    required this.userId,
    required this.messages,
    required this.metricsService,
  });

  final String userId;
  final List<PersonaChatMessageModel> messages;
  final PersonaMetricsService metricsService;

  @override
  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) async {
    return Ok(
      PersonaChatThreadModel(
        character: CharacterModel(
          id: characterId,
          name: 'Luna',
          tags: const [],
          persona: 'Helpful companion',
          enabled: true,
        ),
        userId: userId,
        messages: messages,
        olderCursor: null,
        newestCursor: messages.isEmpty ? 0 : messages.first.id,
      ),
    );
  }

  @override
  Future<Result<void>> recordPersonaContextRelevanceSample({
    required String messageRefId,
    required PersonaMessageKind messageKind,
    required PersonaContextTargetKind targetKind,
    required bool rightTarget,
    required bool clearWhyNow,
  }) async {
    await metricsService.recordContextRelevanceSample(
      userId: userId,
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
      await metricsService.loadRatedMessageRefHashes(
        userId: userId ?? this.userId,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingHydrationRouter implements MemexRouter {
  _FailingHydrationRouter({required this.messages});

  final List<PersonaChatMessageModel> messages;

  @override
  Future<Result<PersonaChatThreadModel>> loadPersonaChatThread(
    String characterId, {
    int limit = 30,
  }) async {
    return Ok(
      PersonaChatThreadModel(
        character: CharacterModel(
          id: characterId,
          name: 'Luna',
          tags: const [],
          persona: 'Helpful companion',
          enabled: true,
        ),
        userId: 'u_failing_1',
        messages: messages,
        olderCursor: null,
        newestCursor: messages.isEmpty ? 0 : messages.first.id,
      ),
    );
  }

  @override
  Future<Result<Set<String>>> loadRatedPersonaMessageRefHashes({
    String? userId,
  }) async {
    return Error(StateError('Simulated metrics load error'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
