import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/agent_foreground_task_tracker.dart';
import 'package:memex/data/services/character_execution_coordinator.dart';
import 'package:memex/data/services/character_initiative_background_worker.dart';
import 'package:memex/data/services/character_initiative_notification_recovery.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_initiative_wake_scheduler.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_message_notifier.dart';
import 'package:memex/data/services/task_handlers/character_initiative_handler.dart'
    hide CharacterInitiativeWakeScheduler;
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempRoot;

  setUpAll(() async {
    tempRoot = await Directory.systemTemp.createTemp('initiative_worker_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      switch (call.method) {
        case 'getApplicationDocumentsDirectory':
        case 'getTemporaryDirectory':
        case 'getApplicationSupportDirectory':
          return tempRoot.path;
        default:
          return tempRoot.path;
      }
    });
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'language': 'en'});
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('isInitiativeWakeTask matches taskName and uniqueName only', () {
    expect(
      CharacterInitiativeBackgroundWorker.isInitiativeWakeTask(
        WorkmanagerCharacterInitiativeWakeScheduler.taskName,
      ),
      isTrue,
    );
    expect(
      CharacterInitiativeBackgroundWorker.isInitiativeWakeTask(
        WorkmanagerCharacterInitiativeWakeScheduler.uniqueName,
      ),
      isTrue,
    );
    expect(
      CharacterInitiativeBackgroundWorker.isInitiativeWakeTask(
        'agentQueueDrainTask',
      ),
      isFalse,
    );
  });

  test('skips when there is no active user or companion is disabled', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(
      db: db,
      taskTracker: AgentForegroundTaskTracker.forTesting(db: db),
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(db.close);

    var initialized = false;
    final noUserResult = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => null,
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {
        initialized = true;
      },
      executor: executor,
      scheduler: scheduler,
    );
    expect(noUserResult, isTrue);
    expect(initialized, isFalse);

    final disabledResult = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => CharacterModel(
        id: 'auntie',
        name: 'Auntie',
        tags: const [],
        persona: 'Test persona',
        enabled: false,
      ),
      initializeTaskQueue: (_) async {
        initialized = true;
      },
      executor: executor,
      scheduler: scheduler,
    );
    expect(disabledResult, isTrue);
    expect(initialized, isFalse);
  });

  test('drains only character_initiative_task and leaves other tasks untouched',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(
      db: db,
      taskTracker: AgentForegroundTaskTracker.forTesting(db: db),
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(db.close);

    var initiativeRan = 0;
    var otherTaskRan = 0;
    executor.registerHandler(CharacterInitiativeService.taskType,
        (userId, payload, context) async {
      initiativeRan++;
    });
    executor.registerHandler('other_task_type',
        (userId, payload, context) async {
      otherTaskRan++;
    });

    await executor.enqueueOrRescheduleTask(
      userId: 'user-1',
      taskType: CharacterInitiativeService.taskType,
      payload: const {'wake_reason': 'test'},
      bizId: CharacterInitiativeService.taskBizId,
      scheduledAt: 0,
    );
    await executor.enqueueTask(
      userId: 'user-1',
      taskType: 'other_task_type',
      payload: const {'k': 'v'},
    );

    final ok = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {},
      executor: executor,
      scheduler: scheduler,
      maxRunDuration: const Duration(seconds: 5),
    );

    expect(ok, isTrue);
    expect(initiativeRan, 1);
    expect(otherTaskRan, 0);
    expect(scheduler.scheduledWakes, isEmpty);
    final remaining = await db.select(db.tasks).get();
    expect(
      remaining
          .where((t) => t.type == 'other_task_type' && t.status == 'pending'),
      hasLength(1),
    );
  });

  test(
      'executes real CharacterInitiativeTaskHandler without draining other queues',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(
      db: db,
      taskTracker: AgentForegroundTaskTracker.forTesting(db: db),
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(db.close);

    // LocalTaskExecutor compares scheduledAt with the real clock, so a fixed
    // date makes the next wake overdue and the handler loops until the deadline.
    final now = DateTime.now().toUtc();
    final nextWakeAt = now.add(const Duration(hours: 2));
    final workspaceService = CharacterWorkspaceService(
      fileSystem: FileSystemService.detached(dataRoot: tempRoot.path),
    );
    final initiativeService = CharacterInitiativeService.forTesting(
      taskExecutor: executor,
      wakeScheduler: scheduler,
      clock: () => now,
    );
    final sentMessages = <CharacterOutgoingMessage>[];
    final notifiedMessageIds = <int>[];
    var otherTaskRan = 0;

    final handler = CharacterInitiativeTaskHandler(
      workspaceService: workspaceService,
      primaryCompanionLoader: (_) async => _enabledCompanion(),
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async {
        return CharacterInitiativeContext(
          sourceEventId: sourceEventId,
          factId: factId,
          now: now,
        );
      },
      decider: ({
        required userId,
        required character,
        required context,
        workspaceService,
      }) async {
        return CharacterInitiativeDecision.speak(
          const ['Good morning!'],
          wakeAt: nextWakeAt,
          reason: 'Check in later',
        );
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async {
        sentMessages.addAll(messages);
        return 1;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) {
        return initiativeService.scheduleNextWake(
          userId: userId,
          wakeAt: wakeAt,
          reason: reason,
        );
      },
      latestMessageIdLoader: (_) async => 0,
      pendingUserMessagesLoader: (_) async => false,
      conversationReplyScheduler: (
          {required userId, required characterId}) async {},
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async {},
      executionCoordinator: CharacterExecutionCoordinator(),
      activeAssistantService: ActiveAssistantService.forTesting(
        loadSettings: () async => ActiveAssistantSettings.defaults.copyWith(
          quietHoursEnabled: false,
        ),
        saveSettings: (_) async {},
        loadStalledSnoozeMap: () async => const {},
        loadPersonaSuggestionsRaw: () async => null,
      ),
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        notifiedMessageIds.add(messageId);
        return PersonaNotificationOutcome.posted;
      },
      notificationRecovery: CharacterInitiativeNotificationRecovery.forTesting(
        notify: ({
          required characterId,
          required characterName,
          required body,
          int? messageId,
        }) async {
          return PersonaNotificationOutcome.posted;
        },
      ),
      traceRecorder: initiativeService.recordAttemptTrace,
      clock: () => now,
    );

    executor.registerHandler('other_task_type', (_, __, ___) async {
      otherTaskRan++;
    });

    await executor.enqueueTask(
      userId: 'user-1',
      taskType: 'other_task_type',
      payload: const {'k': 'v'},
    );

    final ok = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (userId) async {
        executor.registerHandler(
          CharacterInitiativeService.taskType,
          handler.call,
          concurrencyPolicy: TaskConcurrencyPolicy.byUser(),
        );
        await initiativeService.ensureScheduled(userId: userId);
      },
      executor: executor,
      scheduler: scheduler,
      maxRunDuration: const Duration(seconds: 5),
      clock: () => now,
    );

    expect(ok, isTrue);
    expect(sentMessages, hasLength(1));
    expect(notifiedMessageIds, [1]);
    expect(otherTaskRan, 0);
    expect(initiativeService.recentAttemptTraces, hasLength(1));
    expect(
      initiativeService.recentAttemptTraces.single.outcome,
      CharacterInitiativeAttemptOutcome.speak,
    );
    expect(scheduler.scheduledWakes, contains(nextWakeAt));

    final tasks = await db.select(db.tasks).get();
    expect(
      tasks.where((t) => t.type == 'other_task_type' && t.status == 'pending'),
      hasLength(1),
    );
  });

  test(
      'defers when normal foreground executor owns the queue and reschedules wake',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final foregroundExecutor = LocalTaskExecutor.forTesting(
      db: db,
      queueOwnerId: 'foreground-owner',
    );
    final backgroundExecutor = LocalTaskExecutor.forTesting(
      db: db,
      queueOwnerId: 'background-owner',
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(() async {
      await foregroundExecutor.stop();
      await backgroundExecutor.stop();
      await db.close();
    });

    final foregroundStarted = Completer<void>();
    final releaseForeground = Completer<void>();
    var backgroundInitiativeRan = 0;

    foregroundExecutor.registerHandler('foreground_task', (_, __, ___) async {
      if (!foregroundStarted.isCompleted) {
        foregroundStarted.complete();
      }
      await releaseForeground.future;
    });
    backgroundExecutor.registerHandler(
      CharacterInitiativeService.taskType,
      (_, __, ___) async {
        backgroundInitiativeRan++;
      },
    );

    await foregroundExecutor.enqueueTask(
      userId: 'user-1',
      taskType: 'foreground_task',
      payload: const {'k': 'v'},
    );
    await backgroundExecutor.enqueueOrRescheduleTask(
      userId: 'user-1',
      taskType: CharacterInitiativeService.taskType,
      payload: const {'wake_reason': 'test'},
      bizId: CharacterInitiativeService.taskBizId,
      scheduledAt: 0,
    );

    await foregroundExecutor.start(userId: 'user-1');
    await foregroundStarted.future.timeout(const Duration(seconds: 3));

    final now = DateTime.utc(2026, 12, 20, 9, 0);
    final ok = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {},
      executor: backgroundExecutor,
      scheduler: scheduler,
      maxRunDuration: const Duration(seconds: 2),
      clock: () => now,
    );

    releaseForeground.complete();

    expect(ok, isTrue);
    expect(backgroundInitiativeRan, 0);
    expect(scheduler.scheduledWakes, hasLength(1));
    expect(scheduler.scheduledWakes.single.isAfter(now), isTrue);
  });

  test(
      'reschedules wake for future initiative task ignoring earlier unrelated tasks',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(
      db: db,
      taskTracker: AgentForegroundTaskTracker.forTesting(db: db),
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(db.close);

    final now = DateTime.now();
    final nowEpoch = now.millisecondsSinceEpoch ~/ 1000;
    final initiativeAt = nowEpoch + 600;
    final unrelatedAt = nowEpoch + 60;

    await executor.enqueueOrRescheduleTask(
      userId: 'user-1',
      taskType: CharacterInitiativeService.taskType,
      payload: const {'wake_reason': 'future'},
      bizId: CharacterInitiativeService.taskBizId,
      scheduledAt: initiativeAt,
    );
    await executor.enqueueTask(
      userId: 'user-1',
      taskType: 'other_task_type',
      payload: const {'k': 'v'},
      scheduledAt: unrelatedAt,
    );

    final ok = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {},
      executor: executor,
      scheduler: scheduler,
      maxRunDuration: const Duration(seconds: 2),
      clock: () => now,
    );

    expect(ok, isTrue);
    expect(scheduler.scheduledWakes, hasLength(1));
    final scheduledDelay = scheduler.scheduledWakes.single.difference(now);
    expect(scheduledDelay.inSeconds, greaterThanOrEqualTo(590));
  });

  test(
      'reschedules retry on handler failure and returns false on fatal worker error',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final executor = LocalTaskExecutor.forTesting(
      db: db,
      taskTracker: AgentForegroundTaskTracker.forTesting(db: db),
    );
    final scheduler = _FakeWakeScheduler();
    addTearDown(db.close);

    executor.registerHandler(
      CharacterInitiativeService.taskType,
      (_, __, ___) async {
        throw Exception('transient failure');
      },
    );

    await executor.enqueueOrRescheduleTask(
      userId: 'user-1',
      taskType: CharacterInitiativeService.taskType,
      payload: const {'wake_reason': 'retry-test'},
      bizId: CharacterInitiativeService.taskBizId,
      scheduledAt: 0,
    );

    final now = DateTime.utc(2026, 12, 20, 9, 0);
    final retryOk = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {},
      executor: executor,
      scheduler: scheduler,
      maxRunDuration: const Duration(seconds: 2),
      clock: () => now,
    );

    expect(retryOk, isTrue);
    expect(scheduler.scheduledWakes, hasLength(1));
    expect(
      scheduler.scheduledWakes.single.difference(now).inSeconds,
      greaterThanOrEqualTo(30),
    );

    final fatalOk = await CharacterInitiativeBackgroundWorker.run(
      getUserId: () async => 'user-1',
      getPrimaryCompanion: (_) async => _enabledCompanion(),
      initializeTaskQueue: (_) async {
        throw StateError('fatal init error');
      },
      executor: executor,
      scheduler: scheduler,
      databaseRetryDelay: Duration.zero,
    );

    expect(fatalOk, isFalse);
  });
}

CharacterModel _enabledCompanion() {
  return CharacterModel(
    id: 'auntie',
    name: 'Auntie',
    tags: const [],
    persona: 'Test persona',
    enabled: true,
  );
}

class _FakeWakeScheduler implements CharacterInitiativeWakeScheduler {
  final List<DateTime> scheduledWakes = [];

  @override
  Future<void> schedule({required DateTime wakeAt}) async {
    scheduledWakes.add(wakeAt);
  }

  @override
  Future<void> cancel() async {}
}
