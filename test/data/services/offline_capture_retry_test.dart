import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/task_exceptions.dart';

Future<Task?> _getTask(AppDatabase db, String taskId) {
  return (db.select(
    db.tasks,
  )..where((t) => t.id.equals(taskId)))
      .getSingleOrNull();
}

Future<Task> _waitForStatus(
  AppDatabase db,
  String taskId,
  String expectedStatus, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    final task = await _getTask(db, taskId);
    if (task != null && task.status == expectedStatus) {
      return task;
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  final last = await _getTask(db, taskId);
  throw TestFailure(
    'Timed out waiting for task $taskId to reach $expectedStatus '
    '(last status: ${last?.status}, error: ${last?.error})',
  );
}

void main() {
  late AppDatabase db;
  late LocalTaskExecutor executor;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
    executor = LocalTaskExecutor.forTesting(db: db);
  });

  tearDown(() async {
    await executor.stop();
    await db.close();
  });

  group('Offline capture retry queue', () {
    test(
        'network error pauses capture in waiting_for_network preserving payload and attachment without burning retries',
        () async {
      var failHandlerCalled = false;
      String? waitingBizId;
      Object? waitingError;

      final payload = <String, dynamic>{
        'turn_id': 'turn-offline-1',
        'card_id': '2026/12/28.md#ts_1',
        'message': 'Nota capturada sem internet',
        'images': [
          {
            'fs_filename': 'foto_offline.jpg',
            'relative_path': 'Facts/assets/foto_offline.jpg',
            'mime_type': 'image/jpeg',
          },
        ],
      };

      executor.registerHandler('super_agent_chat_turn_task', (
        userId,
        taskPayload,
        context,
      ) async {
        throw const SocketException('Failed host lookup: api.example.com');
      });
      executor.registerFailureHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
        ____,
        _____,
      ) async {
        failHandlerCalled = true;
      });
      executor.registerWaitingForNetworkHandler('super_agent_chat_turn_task', (
        _,
        __,
        context,
        error,
        ___,
      ) async {
        waitingBizId = context.bizId;
        waitingError = error;
      });

      final taskId = await executor.enqueueTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: '2026/12/28.md#ts_1',
        payload: payload,
        maxRetries: 1,
      );

      await executor.start(userId: 'user-a');
      final paused = await _waitForStatus(
        db,
        taskId,
        LocalTaskExecutor.statusWaitingForNetwork,
      );

      expect(paused.retryCount, 0);
      expect(paused.scheduledAt, isNull);
      expect(failHandlerCalled, isFalse);
      expect(waitingBizId, '2026/12/28.md#ts_1');
      expect(waitingError, isA<SocketException>());

      final storedPayload = jsonDecode(paused.payload!) as Map<String, dynamic>;
      expect(storedPayload['message'], 'Nota capturada sem internet');
      final images = storedPayload['images'] as List<dynamic>;
      expect(images, hasLength(1));
      expect(
        (images.first as Map<String, dynamic>)['fs_filename'],
        'foto_offline.jpg',
      );

      final snapshot = await executor.getTaskActivitySnapshot();
      expect(snapshot.waitingForNetwork, 1);
      expect(snapshot.hasWaitingForNetwork, isTrue);
      expect(snapshot.hasActiveTasks, isFalse);
    });

    test(
        'resuming after network returns (and after reopen) processes the same capture exactly once',
        () async {
      var online = false;
      var executions = 0;
      final receivedPayloads = <Map<String, dynamic>>[];

      Future<void> handler(
        String userId,
        Map<String, dynamic> payload,
        TaskContext context,
      ) async {
        if (!online) {
          throw TimeoutException('Request timed out while offline');
        }
        executions += 1;
        receivedPayloads.add(payload);
      }

      executor.registerHandler(
        'super_agent_chat_turn_task',
        handler,
        pauseOnNetworkError: true,
      );
      final taskId = await executor.enqueueTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: '2026/12/28.md#ts_2',
        payload: {
          'card_id': '2026/12/28.md#ts_2',
          'message': 'Texto com foto offline',
          'images': [
            {'fs_filename': 'anexo.png'},
          ],
        },
      );

      await executor.start(userId: 'user-a');
      await _waitForStatus(
        db,
        taskId,
        LocalTaskExecutor.statusWaitingForNetwork,
      );
      expect(executions, 0);

      // Simulate app close and reopen with a fresh executor instance on the same DB.
      await executor.stop();
      final reopenedExecutor = LocalTaskExecutor.forTesting(db: db);
      addTearDown(reopenedExecutor.stop);
      reopenedExecutor.registerHandler(
        'super_agent_chat_turn_task',
        handler,
        pauseOnNetworkError: true,
      );
      await reopenedExecutor.start(userId: 'user-a');

      // Still offline: task stays waiting and is not re-executed.
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        (await _getTask(db, taskId))?.status,
        LocalTaskExecutor.statusWaitingForNetwork,
      );
      expect(executions, 0);

      // Network returns; repeated resume calls must still process only once.
      online = true;
      final firstResumed = await reopenedExecutor.resumeWaitingForNetworkTasks(
        userId: 'user-a',
      );
      final secondResumed = await reopenedExecutor.resumeWaitingForNetworkTasks(
        userId: 'user-a',
      );

      expect(firstResumed, 1);
      expect(secondResumed, 0);

      final completed = await _waitForStatus(db, taskId, 'completed');
      expect(completed.status, 'completed');
      expect(executions, 1);
      expect(receivedPayloads.single['card_id'], '2026/12/28.md#ts_2');
      expect(
        (receivedPayloads.single['images'] as List).single['fs_filename'],
        'anexo.png',
      );
    });

    test(
        'permanent non-network error fails visibly instead of waiting_for_network',
        () async {
      var failureHandlerCalled = false;
      var waitingHandlerCalled = false;

      executor.registerHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
      ) async {
        throw NonRetryableLlmException('Invalid API key', statusCode: 401);
      });
      executor.registerFailureHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
        ____,
        _____,
      ) async {
        failureHandlerCalled = true;
      });
      executor.registerWaitingForNetworkHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
        ____,
        _____,
      ) async {
        waitingHandlerCalled = true;
      });

      final taskId = await executor.enqueueTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: '2026/12/28.md#ts_3',
        payload: {'message': 'Erro definitivo'},
        maxRetries: 3,
      );

      await executor.start(userId: 'user-a');
      final failed = await _waitForStatus(db, taskId, 'failed');

      expect(failed.error, contains('Invalid API key'));
      expect(failureHandlerCalled, isTrue);
      expect(waitingHandlerCalled, isFalse);
    });

    test(
        'deleting a pending or waiting capture cancels it before connectivity returns',
        () async {
      var executed = false;
      executor.registerHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
      ) async {
        executed = true;
        throw const SocketException('Network is unreachable');
      }, pauseOnNetworkError: true);

      final taskId = await executor.enqueueTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: '2026/12/28.md#ts_deleted',
        payload: {'message': 'Vai ser apagado'},
      );

      await executor.start(userId: 'user-a');
      await _waitForStatus(
        db,
        taskId,
        LocalTaskExecutor.statusWaitingForNetwork,
      );

      final cancelled = await executor.cancelPendingTasksForBizId(
        '2026/12/28.md#ts_deleted',
        userId: 'user-a',
      );
      expect(cancelled, 1);
      expect(await _getTask(db, taskId), isNull);

      executed = false;
      final resumed = await executor.resumeWaitingForNetworkTasks(
        userId: 'user-a',
      );
      expect(resumed, 0);
      expect(executed, isFalse);
    });

    test(
      'account isolation prevents resuming or cancelling another user queue',
      () async {
        final dbB = AppDatabase.forTesting(NativeDatabase.memory());
        final executorB = LocalTaskExecutor.forTesting(db: dbB);
        addTearDown(() async {
          await executorB.stop();
          await dbB.close();
        });

        executor.registerHandler('super_agent_chat_turn_task', (
          _,
          __,
          ___,
        ) async {
          throw const SocketException('Network is unreachable');
        }, pauseOnNetworkError: true);

        final taskA = await executor.enqueueTask(
          userId: 'user-a',
          taskType: 'super_agent_chat_turn_task',
          bizId: 'shared-card-id',
          payload: {'message': 'Conta A'},
        );
        await executor.start(userId: 'user-a');
        await _waitForStatus(
          db,
          taskA,
          LocalTaskExecutor.statusWaitingForNetwork,
        );

        // Requests scoped to user-b must not affect user-a's executor or DB.
        expect(
          await executor.resumeWaitingForNetworkTasks(userId: 'user-b'),
          0,
        );
        expect(
          await executor.cancelPendingTasksForBizId(
            'shared-card-id',
            userId: 'user-b',
          ),
          0,
        );
        expect(
          (await _getTask(db, taskA))?.status,
          LocalTaskExecutor.statusWaitingForNetwork,
        );

        // user-b has its own isolated queue.
        final taskB = await executorB.enqueueTask(
          userId: 'user-b',
          taskType: 'super_agent_chat_turn_task',
          bizId: 'shared-card-id',
          payload: {'message': 'Conta B'},
        );
        expect(await _getTask(dbB, taskB), isNotNull);
        expect(await _getTask(db, taskB), isNull);
      },
    );

    test(
        'enqueueOrRescheduleTask reuses existing waiting_for_network task instead of duplicating',
        () async {
      executor.registerHandler('super_agent_chat_turn_task', (
        _,
        __,
        ___,
      ) async {
        throw const SocketException('Connection refused');
      }, pauseOnNetworkError: true);

      final firstId = await executor.enqueueOrRescheduleTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: 'card-dedup-1',
        payload: {'message': 'v1'},
      );
      await executor.start(userId: 'user-a');
      await _waitForStatus(
        db,
        firstId,
        LocalTaskExecutor.statusWaitingForNetwork,
      );

      final secondId = await executor.enqueueOrRescheduleTask(
        userId: 'user-a',
        taskType: 'super_agent_chat_turn_task',
        bizId: 'card-dedup-1',
        payload: {'message': 'v2'},
      );

      expect(secondId, firstId);
      final all = await executor.getTasks(limit: 10);
      expect(all, hasLength(1));
    });

    test('poll loop retries only captures whose network wait is due', () async {
      final handled = <String>[];
      executor.registerHandler('super_agent_chat_turn_task', (
        userId,
        payload,
        context,
      ) async {
        handled.add(context.bizId!);
      });

      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final due = now - LocalTaskExecutor.networkRetryInterval.inSeconds - 1;
      for (final (id, updatedAt) in [('due', due), ('recent', now)]) {
        await db.into(db.tasks).insert(
              TasksCompanion.insert(
                id: id,
                type: 'super_agent_chat_turn_task',
                status: LocalTaskExecutor.statusWaitingForNetwork,
                createdAt: Value(updatedAt),
                updatedAt: Value(updatedAt),
                bizId: Value(id),
              ),
            );
      }

      await executor.start(userId: 'user-a');
      await _waitForStatus(db, 'due', 'completed');

      expect(handled, ['due']);
      expect(
        (await _getTask(db, 'recent'))!.status,
        LocalTaskExecutor.statusWaitingForNetwork,
      );
    });

    test(
        'EventBusService tracks network state separately from bus connection state',
        () async {
      final bus = EventBusService.instance;
      final events = <bool>[];
      final sub = bus.networkState.listen(events.add);
      addTearDown(sub.cancel);

      bus.notifyNetworkStateChanged(false);
      bus.notifyNetworkStateChanged(false);
      bus.notifyNetworkStateChanged(true);
      await Future<void>.delayed(Duration.zero);

      expect(events, [false, true]);
      expect(bus.isNetworkOnline, isTrue);
    });

    test(
      'isNetworkConnectivityError distinguishes network vs non-network errors',
      () {
        expect(
          isNetworkConnectivityError(const SocketException('offline')),
          isTrue,
        );
        expect(
          isNetworkConnectivityError(TimeoutException('timed out')),
          isTrue,
        );
        expect(
          isNetworkConnectivityError(
            Exception('Failed host lookup: example.com'),
          ),
          isTrue,
        );
        expect(
          isNetworkConnectivityError(
            NonRetryableLlmException(
              'Unauthorized',
              statusCode: 401,
              originalError: const SocketException('should stay non-retryable'),
            ),
          ),
          isFalse,
        );
        expect(
          isNetworkConnectivityError(Exception('JSON format error')),
          isFalse,
        );
      },
    );
  });
}
