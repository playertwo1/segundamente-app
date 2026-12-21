import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/character_conversation_service.dart';
import 'package:memex/data/services/character_execution_coordinator.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_chat_conversation_storage.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/task_handlers/character_conversation_handler.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/character_conversation.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/task_exceptions.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one conversation decision writes several character bubbles', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(db: db);
    final tempRoot =
        await Directory.systemTemp.createTemp('conversation_handler_');
    final chatService = PersonaChatService.forTesting(
      storage: PersonaChatConversationStorage(
        fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
      ),
      userId: 'user-1',
    );
    final eventBus = EventBusService.instance;
    await eventBus.connect();
    final eventReceived = Completer<PersonaChatMessageAddedMessage>();
    void onEvent(EventBusMessage message) {
      if (message is PersonaChatMessageAddedMessage &&
          !eventReceived.isCompleted) {
        eventReceived.complete(message);
      }
    }

    eventBus.addHandler(EventBusMessageType.personaChatMessageAdded, onEvent);
    addTearDown(() async {
      eventBus.removeHandler(
        EventBusMessageType.personaChatMessageAdded,
        onEvent,
      );
      await eventBus.disconnect();
      await executor.stop();
      await db.close();
      await tempRoot.delete(recursive: true);
    });

    final now = DateTime.parse('2026-07-15T09:30:00+08:00');
    await chatService.addCharacterMessage(
      'yaoyao',
      '今天是不是又玩不够。',
      isRead: true,
      timestamp: now.subtract(const Duration(minutes: 2)),
      origin: PersonaChatMessageOrigin.initiative,
    );
    await chatService.addCharacterMessage(
      'yaoyao',
      '刚才突然又想起你那句话。',
      isRead: true,
      timestamp: now.subtract(const Duration(minutes: 1)),
      origin: PersonaChatMessageOrigin.initiative,
    );
    for (final text in ['你醒了吗', '我刚刚做了个梦', '有点好笑']) {
      await chatService.addUserMessage('yaoyao', text, timestamp: now);
    }
    final character = CharacterModel(
      id: 'yaoyao',
      name: '瑶瑶',
      tags: const [],
      persona: '她说话平常、温柔。',
      enabled: true,
    );
    var decisions = 0;
    final handler = CharacterConversationTaskHandler(
      chatService: chatService,
      workspaceService: CharacterWorkspaceService(
        fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
      ),
      eventBus: eventBus,
      taskExecutor: executor,
      executionCoordinator: CharacterExecutionCoordinator(),
      characterLoader: (_, __) async => character,
      clock: () => now.add(const Duration(seconds: 5)),
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        decisions += 1;
        expect(
          context.incomingMessages.map((message) => message.content),
          ['你醒了吗', '我刚刚做了个梦', '有点好笑'],
        );
        expect(
          context.recentPrivateChat.map((message) => message.content),
          ['今天是不是又玩不够。', '刚才突然又想起你那句话。'],
        );
        expect(
          context.recentPrivateChat.every(
            (message) => message.origin == PersonaChatMessageOrigin.initiative,
          ),
          isTrue,
        );
        return CharacterConversationDecision.speak([
          '醒啦。',
          '🙂🙂',
        ]);
      },
    );

    await handler.call(
      'user-1',
      {'character_id': 'yaoyao'},
      TaskContext(taskId: 'reply-1', taskType: 'character_conversation_task'),
    );

    final characterRows = (await chatService.getMessages('yaoyao'))
        .where((message) =>
            message.isFromCharacter &&
            message.origin == PersonaChatMessageOrigin.conversation)
        .toList()
        .reversed;
    expect(characterRows.map((message) => message.content), [
      '醒啦。',
      '🙂🙂',
    ]);
    expect(characterRows.map((message) => message.messageType), [
      PersonaChatMessageTypes.text,
      PersonaChatMessageTypes.emoji,
    ]);
    expect(
      characterRows.map((message) => message.contactEpisodeId).toSet(),
      {'character_conversation:3-5'},
    );
    expect(await chatService.getReplyCursor('yaoyao'), 5);
    expect(await chatService.getUnreadCount('yaoyao'), 2);
    expect((await eventReceived.future).replyPending, isFalse);

    await handler.call(
      'user-1',
      {'character_id': 'yaoyao'},
      TaskContext(taskId: 'reply-2', taskType: 'character_conversation_task'),
    );
    expect(decisions, 1);
    expect(await chatService.getMessages('yaoyao'), hasLength(7));
  });

  test(
    'retryable failure keeps replyPending and emits no terminal alert until retries are exhausted',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final tempRoot =
          await Directory.systemTemp.createTemp('conversation_handler_retry_');
      final chatService = PersonaChatService.forTesting(
        storage: PersonaChatConversationStorage(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        userId: 'user-1',
      );
      final eventBus = EventBusService.instance;
      await eventBus.connect();
      final replyEvents = <PersonaChatMessageAddedMessage>[];
      final errorEvents = <ErrorNotificationMessage>[];
      void onReplyEvent(EventBusMessage message) {
        if (message is PersonaChatMessageAddedMessage) replyEvents.add(message);
      }

      void onErrorEvent(EventBusMessage message) {
        if (message is ErrorNotificationMessage) errorEvents.add(message);
      }

      eventBus.addHandler(
        EventBusMessageType.personaChatMessageAdded,
        onReplyEvent,
      );
      eventBus.addHandler(
        EventBusMessageType.errorNotification,
        onErrorEvent,
      );
      addTearDown(() async {
        eventBus.removeHandler(
          EventBusMessageType.personaChatMessageAdded,
          onReplyEvent,
        );
        eventBus.removeHandler(
          EventBusMessageType.errorNotification,
          onErrorEvent,
        );
        await eventBus.disconnect();
        await executor.stop();
        await db.close();
        await tempRoot.delete(recursive: true);
      });

      final now = DateTime.parse('2026-07-15T09:30:00+08:00');
      await chatService.addUserMessage('yaoyao', 'hello', timestamp: now);
      final character = CharacterModel(
        id: 'yaoyao',
        name: 'Yaoyao',
        tags: const [],
        persona: 'Kind and calm.',
        enabled: true,
      );
      var attempts = 0;
      final handler = CharacterConversationTaskHandler(
        chatService: chatService,
        workspaceService: CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        eventBus: eventBus,
        taskExecutor: executor,
        executionCoordinator: CharacterExecutionCoordinator(),
        characterLoader: (_, __) async => character,
        clock: () => now.add(const Duration(seconds: 5)),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async {
          attempts += 1;
          throw const SocketException('synthetic-network-detail-should-not-leak');
        },
      );

      executor.registerHandler(
        CharacterConversationService.taskType,
        handler.call,
      );
      executor.registerFailureHandler(
        CharacterConversationService.taskType,
        handleCharacterConversationFailure,
      );

      final taskId = await executor.enqueueTask(
        userId: 'user-1',
        taskType: CharacterConversationService.taskType,
        payload: {'character_id': 'yaoyao'},
        bizId: CharacterConversationService.taskBizId('yaoyao'),
        maxRetries: 1,
      );

      await executor.drainAvailableTasks(
        userId: 'user-1',
        maxDuration: const Duration(seconds: 2),
      );
      final afterFirst = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(attempts, 1);
      expect(afterFirst.status, 'retrying');
      expect(afterFirst.retryCount, 1);
      expect(replyEvents, isEmpty);
      expect(errorEvents, isEmpty);

      // Force scheduled time to now so attempt 2 runs immediately.
      final dueNow = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 1;
      await (db.update(db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(scheduledAt: Value(dueNow)),
      );
      await executor.drainAvailableTasks(
        userId: 'user-1',
        maxDuration: const Duration(seconds: 2),
      );

      final afterSecond = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(attempts, 2);
      expect(afterSecond.status, 'failed');
      expect(replyEvents, hasLength(1));
      expect(replyEvents.single.characterId, 'yaoyao');
      expect(replyEvents.single.replyPending, isFalse);
      expect(errorEvents, hasLength(1));
      expect(errorEvents.single.errorCategory, 'networkError');
      expect(
        errorEvents.single.errorMessage,
        UserStorage.l10n.llmNetworkError,
      );
      expect(
        errorEvents.single.errorMessage,
        isNot(contains('synthetic-network-detail-should-not-leak')),
      );
    },
  );

  test(
    'non-retryable error fails immediately via executor without leaking secrets',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final tempRoot =
          await Directory.systemTemp.createTemp('conversation_handler_auth_');
      final chatService = PersonaChatService.forTesting(
        storage: PersonaChatConversationStorage(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        userId: 'user-1',
      );
      final eventBus = EventBusService.instance;
      await eventBus.connect();
      final replyEvents = <PersonaChatMessageAddedMessage>[];
      final errorEvents = <ErrorNotificationMessage>[];
      void onReplyEvent(EventBusMessage message) {
        if (message is PersonaChatMessageAddedMessage) replyEvents.add(message);
      }

      void onErrorEvent(EventBusMessage message) {
        if (message is ErrorNotificationMessage) errorEvents.add(message);
      }

      eventBus.addHandler(
        EventBusMessageType.personaChatMessageAdded,
        onReplyEvent,
      );
      eventBus.addHandler(
        EventBusMessageType.errorNotification,
        onErrorEvent,
      );
      addTearDown(() async {
        eventBus.removeHandler(
          EventBusMessageType.personaChatMessageAdded,
          onReplyEvent,
        );
        eventBus.removeHandler(
          EventBusMessageType.errorNotification,
          onErrorEvent,
        );
        await eventBus.disconnect();
        await executor.stop();
        await db.close();
        await tempRoot.delete(recursive: true);
      });

      final now = DateTime.parse('2026-07-15T09:30:00+08:00');
      await chatService.addUserMessage('yaoyao', 'hello', timestamp: now);
      final character = CharacterModel(
        id: 'yaoyao',
        name: 'Yaoyao',
        tags: const [],
        persona: 'Kind and calm.',
        enabled: true,
      );
      var attempts = 0;
      final handler = CharacterConversationTaskHandler(
        chatService: chatService,
        workspaceService: CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        eventBus: eventBus,
        taskExecutor: executor,
        executionCoordinator: CharacterExecutionCoordinator(),
        characterLoader: (_, __) async => character,
        clock: () => now.add(const Duration(seconds: 5)),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async {
          attempts += 1;
          throw Exception('401 Unauthorized api_key=sk-synthetic-secret-token');
        },
      );

      executor.registerHandler(
        CharacterConversationService.taskType,
        handler.call,
      );
      executor.registerFailureHandler(
        CharacterConversationService.taskType,
        handleCharacterConversationFailure,
      );

      final taskId = await executor.enqueueTask(
        userId: 'user-1',
        taskType: CharacterConversationService.taskType,
        payload: {'character_id': 'yaoyao'},
        bizId: CharacterConversationService.taskBizId('yaoyao'),
        maxRetries: 3,
      );

      await executor.drainAvailableTasks(
        userId: 'user-1',
        maxDuration: const Duration(seconds: 2),
      );

      final task = await (db.select(db.tasks)
            ..where((t) => t.id.equals(taskId)))
          .getSingle();
      expect(attempts, 1);
      expect(task.status, 'failed');
      expect(task.retryCount, 0);
      expect(replyEvents, hasLength(1));
      expect(replyEvents.single.replyPending, isFalse);
      expect(errorEvents, hasLength(1));
      expect(errorEvents.single.errorCategory, 'authenticationError');
      expect(errorEvents.single.errorMessage, UserStorage.l10n.llmAuthError);
      expect(
        errorEvents.single.errorMessage,
        isNot(contains('sk-synthetic-secret-token')),
      );
    },
  );

  test(
    'disabled persona releases typing indicator without invoking decider',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final tempRoot =
          await Directory.systemTemp.createTemp('conversation_handler_off_');
      final chatService = PersonaChatService.forTesting(
        storage: PersonaChatConversationStorage(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        userId: 'user-1',
      );
      final eventBus = EventBusService.instance;
      await eventBus.connect();
      final replyEvents = <PersonaChatMessageAddedMessage>[];
      void onReplyEvent(EventBusMessage message) {
        if (message is PersonaChatMessageAddedMessage) replyEvents.add(message);
      }

      eventBus.addHandler(
        EventBusMessageType.personaChatMessageAdded,
        onReplyEvent,
      );
      addTearDown(() async {
        eventBus.removeHandler(
          EventBusMessageType.personaChatMessageAdded,
          onReplyEvent,
        );
        await eventBus.disconnect();
        await executor.stop();
        await db.close();
        await tempRoot.delete(recursive: true);
      });

      final now = DateTime.parse('2026-07-15T09:30:00+08:00');
      await chatService.addUserMessage('yaoyao', 'hello', timestamp: now);
      var called = false;
      final handler = CharacterConversationTaskHandler(
        chatService: chatService,
        workspaceService: CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        eventBus: eventBus,
        taskExecutor: executor,
        executionCoordinator: CharacterExecutionCoordinator(),
        characterLoader: (_, __) async => CharacterModel(
          id: 'yaoyao',
          name: 'Yaoyao',
          tags: const [],
          persona: 'Kind and calm.',
          enabled: false,
        ),
        clock: () => now.add(const Duration(seconds: 5)),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async {
          called = true;
          return CharacterConversationDecision.speak(['hi']);
        },
      );

      await handler.call(
        'user-1',
        {'character_id': 'yaoyao'},
        TaskContext(
          taskId: 'reply-off',
          taskType: CharacterConversationService.taskType,
        ),
      );

      expect(called, isFalse);
      expect(await chatService.getReplyCursor('yaoyao'), 0);
      expect(replyEvents, hasLength(1));
      expect(replyEvents.single.characterId, 'yaoyao');
      expect(replyEvents.single.replyPending, isFalse);
    },
  );

  test(
    'stayQuiet advances cursor and invalid thinkLater fails without retry',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final executor = LocalTaskExecutor.forTesting(db: db);
      final tempRoot =
          await Directory.systemTemp.createTemp('conversation_handler_quiet_');
      final chatService = PersonaChatService.forTesting(
        storage: PersonaChatConversationStorage(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        userId: 'user-1',
      );
      final eventBus = EventBusService.instance;
      await eventBus.connect();
      final replyEvents = <PersonaChatMessageAddedMessage>[];
      void onReplyEvent(EventBusMessage message) {
        if (message is PersonaChatMessageAddedMessage) replyEvents.add(message);
      }

      eventBus.addHandler(
        EventBusMessageType.personaChatMessageAdded,
        onReplyEvent,
      );
      addTearDown(() async {
        eventBus.removeHandler(
          EventBusMessageType.personaChatMessageAdded,
          onReplyEvent,
        );
        await eventBus.disconnect();
        await executor.stop();
        await db.close();
        await tempRoot.delete(recursive: true);
      });

      final now = DateTime.parse('2026-07-15T09:30:00+08:00');
      await chatService.addUserMessage('yaoyao', 'ok', timestamp: now);
      final character = CharacterModel(
        id: 'yaoyao',
        name: 'Yaoyao',
        tags: const [],
        persona: 'Kind and calm.',
        enabled: true,
      );
      final quietHandler = CharacterConversationTaskHandler(
        chatService: chatService,
        workspaceService: CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        eventBus: eventBus,
        taskExecutor: executor,
        executionCoordinator: CharacterExecutionCoordinator(),
        characterLoader: (_, __) async => character,
        clock: () => now.add(const Duration(seconds: 5)),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async {
          return const CharacterConversationDecision.stayQuiet(
            reason: 'nothing to add',
          );
        },
      );

      await quietHandler.call(
        'user-1',
        {'character_id': 'yaoyao'},
        TaskContext(
          taskId: 'reply-quiet',
          taskType: CharacterConversationService.taskType,
        ),
      );
      expect(await chatService.getReplyCursor('yaoyao'), 1);
      expect(await chatService.getMessages('yaoyao'), hasLength(1));
      expect(replyEvents.single.replyPending, isFalse);

      // Now add another message and return an invalid thinkLater (past wakeAt).
      await chatService.addUserMessage('yaoyao', 'again', timestamp: now);
      final invalidHandler = CharacterConversationTaskHandler(
        chatService: chatService,
        workspaceService: CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
        ),
        eventBus: eventBus,
        taskExecutor: executor,
        executionCoordinator: CharacterExecutionCoordinator(),
        characterLoader: (_, __) async => character,
        clock: () => now.add(const Duration(seconds: 5)),
        decider: ({
          required userId,
          required character,
          required context,
          CharacterWorkspaceService? workspaceService,
        }) async {
          return CharacterConversationDecision.thinkLater(
            wakeAt: now.subtract(const Duration(minutes: 1)),
            reason: 'invalid past time',
          );
        },
      );

      await expectLater(
        invalidHandler.call(
          'user-1',
          {'character_id': 'yaoyao'},
          TaskContext(
            taskId: 'reply-invalid',
            taskType: CharacterConversationService.taskType,
          ),
        ),
        throwsA(isA<NonRetryableTaskException>()),
      );
      expect(await chatService.getReplyCursor('yaoyao'), 1);
    },
  );
}
