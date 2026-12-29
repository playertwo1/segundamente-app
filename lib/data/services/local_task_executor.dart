import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math' show min;

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/agent_foreground_task_tracker.dart';
import 'package:memex/data/services/sqlite_busy_retry.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/task_exceptions.dart';
import 'package:memex/utils/logger.dart';

/// Context for task execution
class TaskContext {
  final String taskId;
  final String taskType;
  final String? bizId;

  TaskContext({required this.taskId, required this.taskType, this.bizId});
}

/// Thrown when [LocalTaskExecutor.stopAndWaitForActiveTasks] times out while
/// background tasks are still executing.
class ActiveTasksTimeoutException implements Exception {
  const ActiveTasksTimeoutException({
    this.timeout = Duration.zero,
    this.activeTaskCount = 0,
    this.message =
        'Background tasks are still running. Try again after they finish.',
  });

  final Duration timeout;
  final int activeTaskCount;
  final String message;

  @override
  String toString() =>
      'ActiveTasksTimeoutException(timeout: $timeout, activeTaskCount: $activeTaskCount)';
}

/// Returns true when [error] looks like a transient network or connectivity
/// failure that should pause the task in [LocalTaskExecutor.statusWaitingForNetwork]
/// until connectivity returns instead of burning retries or failing permanently.
bool isNetworkConnectivityError(Object error) {
  if (error is NonRetryableTaskException) return false;
  if (error is SocketException || error is TimeoutException) return true;
  final message = error.toString().toLowerCase();
  return message.contains('socketexception') ||
      message.contains('timeoutexception') ||
      message.contains('failed host lookup') ||
      message.contains('network is unreachable') ||
      message.contains('connection refused') ||
      message.contains('connection reset') ||
      message.contains('connection closed') ||
      message.contains('software caused connection abort') ||
      message.contains('no address associated with hostname') ||
      message.contains('handshakeexception');
}

/// Lightweight snapshot of active background task pressure.
class TaskActivitySnapshot {
  final int pending;
  final int processing;
  final int retrying;
  final int waitingForNetwork;
  final Set<String> activeTaskIds;

  const TaskActivitySnapshot({
    required this.pending,
    required this.processing,
    required this.retrying,
    this.waitingForNetwork = 0,
    this.activeTaskIds = const <String>{},
  });

  const TaskActivitySnapshot.empty()
      : pending = 0,
        processing = 0,
        retrying = 0,
        waitingForNetwork = 0,
        activeTaskIds = const <String>{};

  int get total => pending + processing + retrying + waitingForNetwork;

  bool get hasActiveTasks => (pending + processing + retrying) > 0;

  bool get hasWaitingForNetwork => waitingForNetwork > 0;

  @override
  bool operator ==(Object other) {
    return other is TaskActivitySnapshot &&
        other.pending == pending &&
        other.processing == processing &&
        other.retrying == retrying &&
        other.waitingForNetwork == waitingForNetwork &&
        setEquals(other.activeTaskIds, activeTaskIds);
  }

  @override
  int get hashCode => Object.hash(
        pending,
        processing,
        retrying,
        waitingForNetwork,
        Object.hashAllUnordered(activeTaskIds),
      );
}

class TaskQueueDrainResult {
  const TaskQueueDrainResult({
    required this.snapshot,
    required this.timedOut,
    this.nextRunnableDelay,
    this.deferredToAnotherOwner = false,
  });

  final TaskActivitySnapshot snapshot;
  final bool timedOut;
  final Duration? nextRunnableDelay;
  final bool deferredToAnotherOwner;
}

enum TaskQueueOwnerKind { foreground, background }

/// Defines what a downstream task needs from one upstream task.
///
/// [requiresSuccess] is a hard dependency: the downstream task may run only
/// after the upstream task completed successfully. [waitForCompletion] is an
/// ordering barrier: the downstream task waits for the upstream task to reach
/// a terminal state, then runs whether that state is completed or failed.
enum TaskDependencyCondition {
  requiresSuccess('requires_success'),
  waitForCompletion('wait_for_completion');

  const TaskDependencyCondition(this.wireName);

  final String wireName;

  static TaskDependencyCondition fromWireName(String value) {
    return TaskDependencyCondition.values.firstWhere(
      (condition) => condition.wireName == value,
      orElse: () =>
          throw FormatException('Unknown task dependency condition: $value'),
    );
  }
}

class TaskDependency {
  const TaskDependency.requiresSuccess(this.taskId)
      : condition = TaskDependencyCondition.requiresSuccess;

  const TaskDependency.waitForCompletion(this.taskId)
      : condition = TaskDependencyCondition.waitForCompletion;

  const TaskDependency({required this.taskId, required this.condition});

  final String taskId;
  final TaskDependencyCondition condition;

  Map<String, dynamic> toJson() => {
        'task_id': taskId,
        'condition': condition.wireName,
      };

  /// Legacy dependency arrays stored task IDs as strings without recording
  /// their condition. Callers supply the task type's historical behavior.
  factory TaskDependency.fromJson(
    dynamic value, {
    required TaskDependencyCondition legacyCondition,
  }) {
    if (value is String && value.isNotEmpty) {
      return TaskDependency(taskId: value, condition: legacyCondition);
    }
    if (value is! Map) {
      throw const FormatException('Task dependency must be a string or object');
    }

    final taskId = value['task_id'];
    final condition = value['condition'];
    if (taskId is! String || taskId.isEmpty || condition is! String) {
      throw const FormatException(
        'Task dependency requires task_id and condition',
      );
    }
    return TaskDependency(
      taskId: taskId,
      condition: TaskDependencyCondition.fromWireName(condition),
    );
  }
}

/// Handler function type
typedef TaskHandler = Future<void> Function(
  String userId,
  Map<String, dynamic> payload,
  TaskContext context,
);

typedef TaskConcurrencyKeyBuilder = String Function(
  String userId,
  Map<String, dynamic> payload,
  TaskContext context,
);

/// Per-task-type concurrency policy. The executor prefixes the returned key
/// with the task type, so [byUser] means "one task of this type per user".
class TaskConcurrencyPolicy {
  TaskConcurrencyPolicy._(
    this._keyBuilder, {
    required this.guardsProcessingTasksOfSameType,
  });

  final TaskConcurrencyKeyBuilder _keyBuilder;
  final bool guardsProcessingTasksOfSameType;

  factory TaskConcurrencyPolicy.byUser() {
    return TaskConcurrencyPolicy._(
      (userId, payload, context) => userId,
      guardsProcessingTasksOfSameType: true,
    );
  }

  String keyFor(
    String userId,
    Map<String, dynamic> payload,
    TaskContext context,
  ) {
    return _keyBuilder(userId, payload, context);
  }
}

/// Failure handler function type - called when all retries are exhausted
typedef TaskFailureHandler = Future<void> Function(
  String userId,
  Map<String, dynamic> payload,
  TaskContext context,
  Object error,
  StackTrace? stackTrace,
);

int _lastTaskIdMicros = 0;

/// A task id from the clock in microseconds. Two tasks created in the same
/// microsecond (or with a coarse clock) get consecutive ids instead of
/// colliding on the primary key.
String nextTaskId() {
  final now = DateTime.now().microsecondsSinceEpoch;
  _lastTaskIdMicros = now > _lastTaskIdMicros ? now : _lastTaskIdMicros + 1;
  return _lastTaskIdMicros.toString();
}

class LocalTaskExecutor {
  static LocalTaskExecutor? _instance;
  static LocalTaskExecutor get instance {
    _instance ??= LocalTaskExecutor._();
    return _instance!;
  }

  LocalTaskExecutor._()
      : _testDb = null,
        _queueOwnerId = _newQueueOwnerId('foreground'),
        _taskTracker = null;

  @visibleForTesting
  LocalTaskExecutor.forTesting({
    AppDatabase? db,
    String? queueOwnerId,
    AgentForegroundTaskTracker? taskTracker,
  })  : _testDb = db,
        _queueOwnerId = queueOwnerId ?? _newQueueOwnerId('test'),
        _taskTracker = taskTracker;

  final Logger _logger = getLogger('LocalTaskExecutor');
  final AppDatabase? _testDb;
  final String _queueOwnerId;
  final AgentForegroundTaskTracker? _taskTracker;
  // Dynamic getter to ensure we always use the current active DB instance (handling user switches)
  AppDatabase get _db => _testDb ?? AppDatabase.instance;
  AgentForegroundTaskTracker? get _tracker {
    if (_taskTracker != null) return _taskTracker;
    if (_testDb != null && !AppDatabase.isInitialized) return null;
    return AgentForegroundTaskTracker.instance;
  }

  String? _currentUserId; // Track current user ID for worker context
  String? get currentUserId => _currentUserId;
  bool get isRunning => _isRunning;

  // Handlers registry
  final Map<String, TaskHandler> _handlers = {};
  final Map<String, TaskConcurrencyPolicy> _concurrencyPolicies = {};
  final Set<String> _legacyHardDependencyTaskTypes = <String>{};
  final Set<String> _activeConcurrencyKeys = <String>{};
  final Set<Future<void>> _activeExecutions = <Future<void>>{};
  final Map<String, Timer> _taskHeartbeatTimers = {};

  // Failure handlers registry
  final Map<String, TaskFailureHandler> _failureHandlers = {};

  // Waiting-for-network handlers registry
  final Map<String, TaskFailureHandler> _waitingForNetworkHandlers = {};
  final Set<String> _waitingForNetworkTaskTypes = <String>{};

  /// Status for tasks paused because the device has no network connectivity.
  static const String statusWaitingForNetwork = 'waiting_for_network';

  /// How long a task stays in [statusWaitingForNetwork] before the poll loop
  /// tries it again. A failed attempt restarts the wait without using retries.
  static const Duration networkRetryInterval = Duration(minutes: 2);

  // Worker state
  bool _isRunning = false;
  Timer? _pollTimer;
  bool _isProcessing = false;
  bool _autoPollEnabled = true;
  bool _ownsQueue = false;
  bool _recoverStaleTasksWhenOwnerAcquired = true;
  Duration? _minimumStaleTaskAgeWhenOwnerAcquired;
  TaskQueueOwnerKind _queueOwnerKind = TaskQueueOwnerKind.foreground;
  Timer? _queueLeaseHeartbeatTimer;

  // Polling interval
  static const Duration _pollInterval = Duration(seconds: 1);

  /// With an empty queue the wait grows up to this. Enqueueing or finishing a
  /// task polls at once, so only work left by another isolate waits for it.
  static const Duration _maxIdlePollInterval = Duration(seconds: 5);
  Duration _nextPollInterval = _pollInterval;

  /// 30 s, 1 min, 2 min... up to 10 min between attempts.
  @visibleForTesting
  static int retryBackoffSeconds(int retryCount) =>
      min(600, 30 * (1 << min(retryCount, 5)));
  static const String _queueLeaseBucket = 'agent_queue_lease';
  static const String _queueLeaseKeyPrefix = 'agent_queue_lease:';
  static const String _foregroundQueueLeasePattern = '%:foreground';
  static const Duration _queueLeaseTtl = Duration(seconds: 45);
  static const Duration _queueLeaseHeartbeatInterval = Duration(seconds: 10);
  static const Duration _queueOwnershipRetryDelay = Duration(seconds: 30);
  static const String _crashGuardBucket = 'local_task_executor_crash_guard';
  static const String _activeTaskMarkerKeyPrefix = 'active_task_marker:';
  static const String _gracefulExitMarkerKey = 'graceful_exit_marker';
  static const int crashLoopFailureThreshold = 2;
  static const Duration crashLikeExitWindow = Duration(minutes: 10);
  static const Duration _taskHeartbeatInterval = Duration(seconds: 10);
  static const Duration _backgroundStaleTaskAge = Duration(seconds: 30);
  static const int _crashGuardDatabaseMaxAttempts = 5;
  static const Duration _crashGuardDatabaseRetryDelay = Duration(
    milliseconds: 120,
  );

  static String _newQueueOwnerId(String prefix) {
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}';
  }

  /// Stream that emits true if there are any active (pending, processing, retrying, waiting_for_network) tasks in the DB.
  /// Useful for global UI loading indicators.
  Stream<TaskActivitySnapshot> get taskActivitySnapshotStream {
    final query = _db.select(_db.tasks)
      ..where(
        (t) => t.status.isIn([
          'pending',
          'processing',
          'retrying',
          statusWaitingForNetwork,
        ]),
      );
    return query.watch().map(_snapshotFromTasks).distinct();
  }

  /// Tasks that are running or can run now. Future scheduled work remains in
  /// the durable queue but should not keep foreground activity surfaces busy.
  Stream<TaskActivitySnapshot> get runnableTaskActivitySnapshotStream {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final query = _db.select(_db.tasks)
      ..where(
        (t) =>
            t.status.equals('processing') |
            (t.status.isIn(['pending', 'retrying']) &
                (t.scheduledAt.isNull() |
                    t.scheduledAt.isSmallerOrEqualValue(now))),
      );
    return query.watch().map(_snapshotFromTasks).distinct();
  }

  /// Stream that emits true if there are any active (pending, processing, retrying) tasks in the DB.
  /// Useful for global UI loading indicators.
  Stream<bool> get hasActiveTasksStream {
    return taskActivitySnapshotStream
        .map((snapshot) => snapshot.hasActiveTasks)
        .distinct();
  }

  Future<TaskActivitySnapshot> getTaskActivitySnapshot({
    Set<String>? taskTypes,
  }) async {
    if (taskTypes != null && taskTypes.isEmpty) {
      return const TaskActivitySnapshot.empty();
    }
    final query = _db.select(_db.tasks)
      ..where(
        (t) => t.status.isIn([
          'pending',
          'processing',
          'retrying',
          statusWaitingForNetwork,
        ]),
      );
    if (taskTypes != null && taskTypes.isNotEmpty) {
      query.where((t) => t.type.isIn(taskTypes));
    }
    return _snapshotFromTasks(await query.get());
  }

  Future<TaskActivitySnapshot> getRunnableTaskActivitySnapshot() async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final query = _db.select(_db.tasks)
      ..where(
        (t) =>
            t.status.equals('processing') |
            (t.status.isIn(['pending', 'retrying']) &
                (t.scheduledAt.isNull() |
                    t.scheduledAt.isSmallerOrEqualValue(now))),
      );
    return _snapshotFromTasks(await query.get());
  }

  Future<bool> hasActiveTaskForFactId(
    String factId, {
    Set<String>? taskTypes,
  }) async {
    final query = _db.select(_db.tasks)
      ..where((t) => t.status.isIn(['pending', 'processing', 'retrying']));
    final tasks = await query.get();
    for (final task in tasks) {
      if (taskTypes != null && !taskTypes.contains(task.type)) {
        continue;
      }
      if (task.runId == factId) return true;
      try {
        final payload = _decodePayload(task);
        if (payload['run_id'] == factId || payload['fact_id'] == factId) {
          return true;
        }
      } catch (_) {
        // Ignore malformed payloads here. The executor's dependency and
        // execution paths own validation/failure handling.
      }
    }
    return false;
  }

  /// True when a task of [taskType], in any state (waiting, running, done or
  /// failed), carries [factId] in the `fact_ids` of its payload.
  Future<bool> hasTaskForFact({
    required String taskType,
    required String factId,
  }) async {
    final tasks = await (_db.select(
      _db.tasks,
    )..where((t) => t.type.equals(taskType)))
        .get();
    for (final task in tasks) {
      try {
        final ids = _decodePayload(task)['fact_ids'];
        if (ids is List && ids.contains(factId)) return true;
      } catch (_) {
        // A malformed payload is the executor's to fail; it holds no fact here.
      }
    }
    return false;
  }

  /// The most recent matching task, or null when none exists.
  Future<Task?> latestTask(
    String taskType, {
    required Iterable<String> bizIds,
  }) {
    return (_db.select(_db.tasks)
          ..where((t) => t.type.equals(taskType) & t.bizId.isIn(bizIds))
          ..orderBy([
            (t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<bool> hasActiveTask({
    required String taskType,
    required String bizId,
  }) async {
    final query = _db.selectOnly(_db.tasks)
      ..addColumns([_db.tasks.id.count()])
      ..where(_db.tasks.type.equals(taskType))
      ..where(_db.tasks.bizId.equals(bizId))
      ..where(_db.tasks.status.isIn(['pending', 'processing', 'retrying']));
    final row = await query.getSingle();
    return (row.read(_db.tasks.id.count()) ?? 0) > 0;
  }

  Future<TaskQueueDrainResult> drainAvailableTasks({
    required String userId,
    Duration maxDuration = const Duration(seconds: 25),
    Duration pollInterval = const Duration(milliseconds: 200),
    bool stopWhenDone = false,
    Duration minimumStaleTaskAge = _backgroundStaleTaskAge,
    TaskQueueOwnerKind ownerKind = TaskQueueOwnerKind.background,
    Set<String>? taskTypes,
  }) async {
    final wasRunning = _isRunning;
    if (!wasRunning) {
      await start(
        userId: userId,
        recoverStaleTasks: true,
        autoPoll: false,
        minimumStaleTaskAge: minimumStaleTaskAge,
        ownerKind: ownerKind,
      );
    } else {
      _currentUserId ??= userId;
    }

    final deadline = DateTime.now().add(maxDuration);
    var timedOut = false;
    try {
      if (!await _ensureQueueOwnership()) {
        _logger.info(
          'Deferring agent queue drain for user $userId because another executor owns the queue.',
        );
        // Retry soon only while work is due; otherwise an open app would
        // wake a background drain every few seconds just to defer again.
        final workIsDue = await _hasProcessingTasks(taskTypes: taskTypes) ||
            await _hasRunnableTasks(taskTypes: taskTypes);
        return TaskQueueDrainResult(
          snapshot: await getTaskActivitySnapshot(taskTypes: taskTypes),
          timedOut: false,
          nextRunnableDelay: workIsDue
              ? _queueOwnershipRetryDelay
              : await _nextRunnableDelay(taskTypes: taskTypes) ??
                  _queueOwnershipRetryDelay,
          deferredToAnotherOwner: true,
        );
      }
      await _recoverStaleTasksAfterOwnershipIfNeeded();

      while (true) {
        await _workerLoop(
          scheduleNextPoll: false,
          rethrowErrors: true,
          awaitClaimedTasks: true,
          taskTypes: taskTypes,
        );
        final hasProcessing = await _hasProcessingTasks(taskTypes: taskTypes);
        final hasRunnable = await _hasRunnableTasks(taskTypes: taskTypes);
        if (!hasProcessing && !hasRunnable) {
          break;
        }
        if (DateTime.now().isAfter(deadline)) {
          timedOut = true;
          break;
        }
        _scheduleNextPoll(immediate: true);
        await Future<void>.delayed(pollInterval);
      }

      return TaskQueueDrainResult(
        snapshot: await getTaskActivitySnapshot(taskTypes: taskTypes),
        timedOut: timedOut,
        nextRunnableDelay: await _nextRunnableDelay(taskTypes: taskTypes),
      );
    } finally {
      if (stopWhenDone || !wasRunning) {
        await stop();
      }
    }
  }

  TaskActivitySnapshot _snapshotFromTasks(List<Task> tasks) {
    var pending = 0;
    var processing = 0;
    var retrying = 0;
    var waitingForNetwork = 0;
    for (final task in tasks) {
      switch (task.status) {
        case 'pending':
          pending++;
          break;
        case 'processing':
          processing++;
          break;
        case 'retrying':
          retrying++;
          break;
        case statusWaitingForNetwork:
          waitingForNetwork++;
          break;
      }
    }
    return TaskActivitySnapshot(
      pending: pending,
      processing: processing,
      retrying: retrying,
      waitingForNetwork: waitingForNetwork,
      activeTaskIds: tasks.map((task) => task.id).toSet(),
    );
  }

  void registerHandler(
    String taskType,
    TaskHandler handler, {
    TaskConcurrencyPolicy? concurrencyPolicy,
    bool legacyDependenciesRequireSuccess = false,
    bool pauseOnNetworkError = false,
  }) {
    _handlers[taskType] = handler;
    if (concurrencyPolicy == null) {
      _concurrencyPolicies.remove(taskType);
    } else {
      _concurrencyPolicies[taskType] = concurrencyPolicy;
    }
    if (legacyDependenciesRequireSuccess) {
      _legacyHardDependencyTaskTypes.add(taskType);
    } else {
      _legacyHardDependencyTaskTypes.remove(taskType);
    }
    if (pauseOnNetworkError) {
      _waitingForNetworkTaskTypes.add(taskType);
    } else {
      _waitingForNetworkTaskTypes.remove(taskType);
    }
  }

  /// Register a failure handler for a task type
  /// This handler will be called when all retries are exhausted and the task is permanently failed
  void registerFailureHandler(String taskType, TaskFailureHandler handler) {
    _failureHandlers[taskType] = handler;
  }

  bool _supportsWaitingForNetwork(String taskType) =>
      _waitingForNetworkTaskTypes.contains(taskType) ||
      _waitingForNetworkHandlers.containsKey(taskType);

  /// Register a callback invoked when a task is paused in
  /// [statusWaitingForNetwork] due to a connectivity error.
  void registerWaitingForNetworkHandler(
    String taskType,
    TaskFailureHandler handler,
  ) {
    _waitingForNetworkHandlers[taskType] = handler;
  }

  /// Moves tasks paused in [statusWaitingForNetwork] back to `pending` so they
  /// are processed once connectivity is restored.
  ///
  /// Account isolation: when [userId] is provided and does not match the
  /// executor's active user, returns 0 without touching the queue.
  Future<int> resumeWaitingForNetworkTasks({
    String? userId,
    Set<String>? taskTypes,
  }) async {
    if (userId != null && _currentUserId != null && userId != _currentUserId) {
      return 0;
    }
    if (taskTypes != null && taskTypes.isEmpty) {
      return 0;
    }
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final query = _db.update(_db.tasks)
      ..where((t) => t.status.equals(statusWaitingForNetwork));
    if (taskTypes != null && taskTypes.isNotEmpty) {
      query.where((t) => t.type.isIn(taskTypes));
    }
    final resumed = await query.write(
      TasksCompanion(
        status: const Value('pending'),
        scheduledAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
    if (resumed > 0) {
      _logger.info(
        'Resumed $resumed task(s) from $statusWaitingForNetwork to pending',
      );
      if (_isRunning) {
        _scheduleNextPoll(immediate: true);
      }
    }
    return resumed;
  }

  Future<void> _retryDueWaitingForNetworkTasks(int now) async {
    final cutoff = now - networkRetryInterval.inSeconds;
    final resumed = await (_db.update(_db.tasks)
          ..where((t) => t.status.equals(statusWaitingForNetwork))
          ..where(
            (t) =>
                t.updatedAt.isNull() |
                t.updatedAt.isSmallerOrEqualValue(cutoff),
          ))
        .write(
      TasksCompanion(
        status: const Value('pending'),
        scheduledAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
    if (resumed > 0) {
      _logger.info('Retrying $resumed task(s) from $statusWaitingForNetwork');
    }
  }

  /// Deletes waiting (`pending`, `retrying`, or `waiting_for_network`) tasks
  /// matching [bizId] so a deleted capture is never processed later.
  ///
  /// Account isolation: when [userId] is provided and does not match the
  /// executor's active user, returns 0 without touching the queue.
  Future<int> cancelPendingTasksForBizId(
    String bizId, {
    String? userId,
    String? taskType,
  }) async {
    if (bizId.isEmpty) return 0;
    if (userId != null && _currentUserId != null && userId != _currentUserId) {
      return 0;
    }
    final query = _db.delete(_db.tasks)
      ..where((t) => t.bizId.equals(bizId))
      ..where(
        (t) => t.status.isIn(['pending', 'retrying', statusWaitingForNetwork]),
      );
    if (taskType != null && taskType.isNotEmpty) {
      query.where((t) => t.type.equals(taskType));
    }
    final deleted = await query.go();
    if (deleted > 0) {
      _logger.info('Cancelled $deleted pending task(s) for bizId=$bizId');
    }
    return deleted;
  }

  /// Start the worker loop
  Future<void> start({
    String? userId,
    bool recoverStaleTasks = true,
    bool autoPoll = true,
    Duration? minimumStaleTaskAge,
    TaskQueueOwnerKind ownerKind = TaskQueueOwnerKind.foreground,
  }) async {
    if (_isRunning) return;
    _currentUserId = userId; // Store for use in worker loop
    _autoPollEnabled = autoPoll;
    _queueOwnerKind = ownerKind;
    _recoverStaleTasksWhenOwnerAcquired = recoverStaleTasks;
    _minimumStaleTaskAgeWhenOwnerAcquired = minimumStaleTaskAge;

    if (await _ensureQueueOwnership()) {
      await _recoverStaleTasksAfterOwnershipIfNeeded();
    } else {
      _logger.info(
        'LocalTaskExecutor waiting for queue ownership for user $_currentUserId',
      );
    }

    _isRunning = true;
    _logger.info('LocalTaskExecutor started for user $_currentUserId');
    if (_autoPollEnabled) {
      _scheduleNextPoll();
    }
  }

  /// Reset tasks that are stuck in 'processing' state to 'pending'
  Future<void> _resetStaleTasks({Duration? minimumStaleTaskAge}) async {
    try {
      final now = DateTime.now();
      final update = _db.update(_db.tasks)
        ..where((t) => t.status.equals('processing'));

      if (minimumStaleTaskAge != null) {
        final cutoff =
            now.subtract(minimumStaleTaskAge).millisecondsSinceEpoch ~/ 1000;
        final freshMarkerTaskIds = (await _loadTaskExecutionMarkers())
            .where((marker) => !marker.isStale(now, minimumStaleTaskAge))
            .map((marker) => marker.taskId)
            .toList();

        update.where(
          (t) =>
              t.updatedAt.isNull() | t.updatedAt.isSmallerOrEqualValue(cutoff),
        );
        if (freshMarkerTaskIds.isNotEmpty) {
          update.where((t) => t.id.isNotIn(freshMarkerTaskIds));
        }
      }

      final count = await update.write(
        TasksCompanion(
          status: const Value('pending'),
          updatedAt: Value(now.millisecondsSinceEpoch ~/ 1000),
        ),
      );

      if (count > 0) {
        _logger.info('Reset $count stale processing tasks to pending');
      }
    } catch (e) {
      _logger.severe('Failed to reset stale tasks: $e');
    }
  }

  Future<void> _recoverStaleTasksAfterOwnershipIfNeeded() async {
    if (!_ownsQueue || !_recoverStaleTasksWhenOwnerAcquired) return;
    _recoverStaleTasksWhenOwnerAcquired = false;

    // Detect whether the previous process exited while a task was running.
    // This must happen before resetting stale tasks, otherwise we lose the only
    // durable signal that a crash-like exit happened during task execution.
    await _handlePreviousExecutionMarkers(
      minimumStaleTaskAge: _minimumStaleTaskAgeWhenOwnerAcquired,
    );

    await _resetStaleTasks(
      minimumStaleTaskAge: _minimumStaleTaskAgeWhenOwnerAcquired,
    );
  }

  Future<bool> _ensureQueueOwnership() async {
    final userId = _currentUserId;
    if (userId == null || userId.isEmpty) return true;
    if (_ownsQueue) {
      return _refreshQueueOwnership(userId);
    }

    final acquired = await _tryAcquireQueueOwnership(userId);
    if (acquired) {
      _ownsQueue = true;
      _startQueueLeaseHeartbeat();
      _logger.info(
        'LocalTaskExecutor acquired queue ownership '
        '(${_queueOwnerKind.name}) for user $userId',
      );
    }
    return acquired;
  }

  Future<bool> _tryAcquireQueueOwnership(String userId) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final staleBefore = now - _queueLeaseTtl.inSeconds;
    final leaseKey = _queueLeaseKey(userId);
    final leaseValue = _queueLeaseValue;
    // A killed foreground process can leave a fresh lease behind. A new
    // foreground owner may take it over; background workers still must not.
    final canTakeOverForegroundLease =
        _queueOwnerKind == TaskQueueOwnerKind.foreground;

    final updated = await SqliteBusyRetry.run<int>(
      operation: 'acquire agent queue ownership',
      logger: _logger,
      action: () {
        return _db.customUpdate(
          'INSERT INTO kv_store (key, value, bucket, updated_at) '
          'VALUES (?, ?, ?, ?) '
          'ON CONFLICT(key) DO UPDATE SET '
          'value = excluded.value, '
          'bucket = excluded.bucket, '
          'updated_at = excluded.updated_at '
          'WHERE kv_store.value = ? '
          'OR kv_store.value IS NULL '
          'OR kv_store.updated_at IS NULL '
          'OR kv_store.updated_at <= ? '
          'OR (? = 1 AND kv_store.value LIKE ?)',
          variables: [
            Variable<String>(leaseKey),
            Variable<String>(leaseValue),
            const Variable<String>(_queueLeaseBucket),
            Variable<int>(now),
            Variable<String>(leaseValue),
            Variable<int>(staleBefore),
            Variable<int>(canTakeOverForegroundLease ? 1 : 0),
            const Variable<String>(_foregroundQueueLeasePattern),
          ],
          updates: {_db.kvStore},
        );
      },
    );
    return updated > 0;
  }

  Future<bool> _refreshQueueOwnership(String userId) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final updated = await SqliteBusyRetry.run<int>(
      operation: 'refresh agent queue ownership',
      logger: _logger,
      action: () {
        return _db.customUpdate(
          'UPDATE kv_store SET updated_at = ? '
          'WHERE key = ? AND value = ?',
          variables: [
            Variable<int>(now),
            Variable<String>(_queueLeaseKey(userId)),
            Variable<String>(_queueLeaseValue),
          ],
          updates: {_db.kvStore},
        );
      },
    );

    if (updated > 0) return true;
    _ownsQueue = false;
    _queueLeaseHeartbeatTimer?.cancel();
    _queueLeaseHeartbeatTimer = null;
    _logger.warning('LocalTaskExecutor lost queue ownership for user $userId');
    return false;
  }

  void _startQueueLeaseHeartbeat() {
    _queueLeaseHeartbeatTimer?.cancel();
    _queueLeaseHeartbeatTimer = Timer.periodic(_queueLeaseHeartbeatInterval, (
      _,
    ) {
      final userId = _currentUserId;
      if (userId == null || !_ownsQueue) return;
      unawaited(
        _refreshQueueOwnership(userId)
            .catchError((Object error, StackTrace stackTrace) {
          _logger.warning(
            'Failed to refresh agent queue ownership heartbeat',
            error,
            stackTrace,
          );
          return false;
        }),
      );
    });
  }

  Future<void> _releaseQueueOwnership() async {
    final userId = _currentUserId;
    if (!_ownsQueue || userId == null || userId.isEmpty) return;

    try {
      await SqliteBusyRetry.run<void>(
        operation: 'release agent queue ownership',
        logger: _logger,
        action: () async {
          await _db.customUpdate(
            'DELETE FROM kv_store WHERE key = ? AND value = ?',
            variables: [
              Variable<String>(_queueLeaseKey(userId)),
              Variable<String>(_queueLeaseValue),
            ],
            updates: {_db.kvStore},
          );
        },
      );
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to release agent queue ownership for user $userId',
        error,
        stackTrace,
      );
    } finally {
      _ownsQueue = false;
    }
  }

  String _queueLeaseKey(String userId) => '$_queueLeaseKeyPrefix$userId';

  String get _queueLeaseValue => '$_queueOwnerId:${_queueOwnerKind.name}';

  /// Stop the worker loop
  Future<void> stop() async {
    await _beginStop();
    if (_activeExecutions.isNotEmpty) {
      await Future.any<void>([
        Future.wait(_activeExecutions.toList()),
        Future<void>.delayed(const Duration(milliseconds: 250)),
      ]);
    }
    await _finishStop();
  }

  /// Stop polling and wait until every claimed task has finished writing.
  ///
  /// Unlike [stop], this is a data-replacement barrier: it never reports
  /// success while an active handler can still touch the workspace or SQLite.
  /// If the barrier times out, normal polling is restored and the caller must
  /// not replace application data.
  Future<void> stopAndWaitForActiveTasks({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final wasRunning = _isRunning;
    final wasAutoPollEnabled = _autoPollEnabled;
    await _beginStop();
    final active = _activeExecutions.toList();
    try {
      if (active.isNotEmpty) {
        await Future.wait(active).timeout(timeout);
      }
      await _finishStop();
    } on TimeoutException {
      final remainingCount = _activeExecutions.isNotEmpty
          ? _activeExecutions.length
          : active.length;
      if (wasRunning) {
        _isRunning = true;
        _autoPollEnabled = wasAutoPollEnabled;
        if (_ownsQueue) {
          _startQueueLeaseHeartbeat();
        }
        if (_autoPollEnabled) {
          _scheduleNextPoll();
        }
      }
      throw ActiveTasksTimeoutException(
        timeout: timeout,
        activeTaskCount: remainingCount,
      );
    }
  }

  Future<void> _beginStop() async {
    _isRunning = false;
    _autoPollEnabled = true;
    _pollTimer?.cancel();
    _queueLeaseHeartbeatTimer?.cancel();
    _queueLeaseHeartbeatTimer = null;
    while (_isProcessing) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  Future<void> _finishStop() async {
    for (final timer in _taskHeartbeatTimers.values) {
      timer.cancel();
    }
    _taskHeartbeatTimers.clear();
    await _releaseQueueOwnership();
    _logger.info('LocalTaskExecutor stopped');
  }

  Future<void> recordGracefulShutdown({String reason = 'unknown'}) async {
    if (!AppDatabase.isInitialized) return;

    final marker = _GracefulExitMarker(
      markedAt: DateTime.now(),
      reason: reason,
    );
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await _db.into(_db.kvStore).insertOnConflictUpdate(
          KvStoreCompanion.insert(
            key: _gracefulExitMarkerKey,
            value: Value(jsonEncode(marker.toJson())),
            bucket: const Value(_crashGuardBucket),
            updatedAt: Value(now),
          ),
        );
  }

  Future<void> clearGracefulShutdownMarker() async {
    if (!AppDatabase.isInitialized) return;

    await (_db.delete(
      _db.kvStore,
    )..where((kv) => kv.key.equals(_gracefulExitMarkerKey)))
        .go();
  }

  // Max concurrent tasks
  static const int _maxConcurrency = 5;
  static const int _candidatePageSize = 50;
  static const int _maxCandidateScan = 500;

  /// Enqueue a new task
  Future<String> enqueueTask({
    required String userId,
    required String taskType,
    required Map<String, dynamic> payload,
    int priority = 0,
    int? scheduledAt,
    int maxRetries = 5,
    String? bizId,

    /// Hard dependencies that must complete successfully before this task.
    List<String>? dependencies,

    /// Ordering barriers that only need to reach a terminal state. A failed
    /// predecessor does not fail this task.
    List<String>? waitFor,
    String? runId,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final taskDependencies = <TaskDependency>[
      for (final taskId in dependencies ?? const <String>[])
        TaskDependency.requiresSuccess(taskId),
      for (final taskId in waitFor ?? const <String>[])
        TaskDependency.waitForCompletion(taskId),
    ];

    // We use a manual UUID or let Drift handle it?
    // Our schema defined ID as Text. Drift doesn't auto-generate Text IDs usually.
    // So we generate one.
    final taskId = nextTaskId();

    await _db.into(_db.tasks).insert(
          TasksCompanion.insert(
            id: taskId,
            type: taskType,
            payload: Value(jsonEncode(payload)),
            runId: Value(runId ?? payload['run_id'] as String?),
            status: 'pending',
            priority: Value(priority),
            createdAt: Value(now),
            scheduledAt: Value(scheduledAt),
            maxRetries: Value(maxRetries),
            bizId: Value(bizId),
            dependencies: Value(
              taskDependencies.isNotEmpty
                  ? jsonEncode(
                      taskDependencies
                          .map((dependency) => dependency.toJson())
                          .toList(),
                    )
                  : null,
            ),
          ),
        );

    _logger.info('Enqueued task $taskId ($taskType)');

    // Trigger immediate poll if running
    if (_isRunning) {
      _scheduleNextPoll(immediate: true);
    }

    return taskId;
  }

  /// Keeps at most one waiting task for a business key. If a matching task is
  /// already pending or retrying, its payload and schedule are refreshed. A
  /// task that is currently processing is never mutated; a new pending task is
  /// created so work arriving during execution is not lost.
  Future<String> enqueueOrRescheduleTask({
    required String userId,
    required String taskType,
    required Map<String, dynamic> payload,
    required String bizId,
    int priority = 0,
    int? scheduledAt,
    int maxRetries = 5,

    /// Builds the payload to store from the waiting task's payload (null when
    /// there is none), inside the same transaction, so concurrent callers do
    /// not overwrite each other. Defaults to replacing it with [payload].
    Map<String, dynamic> Function(Map<String, dynamic>? waiting)? mergePayload,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final result = await _db.transaction(() async {
      final existing = await (_db.select(_db.tasks)
            ..where(
              (t) =>
                  t.type.equals(taskType) &
                  t.bizId.equals(bizId) &
                  t.status.isIn(const [
                    'pending',
                    'retrying',
                    statusWaitingForNetwork,
                  ]),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
            ..limit(1))
          .getSingleOrNull();
      final payloadJson = jsonEncode(
        mergePayload == null
            ? payload
            : mergePayload(existing == null ? null : _decodePayload(existing)),
      );
      if (existing != null) {
        await (_db.update(
          _db.tasks,
        )..where((t) => t.id.equals(existing.id)))
            .write(
          TasksCompanion(
            payload: Value(payloadJson),
            status: const Value('pending'),
            priority: Value(priority),
            scheduledAt: Value(scheduledAt),
            updatedAt: Value(now),
            retryCount: const Value(0),
            maxRetries: Value(maxRetries),
            error: const Value(null),
          ),
        );
        return (id: existing.id, rescheduled: true);
      }

      final taskId = nextTaskId();
      await _db.into(_db.tasks).insert(
            TasksCompanion.insert(
              id: taskId,
              type: taskType,
              payload: Value(payloadJson),
              status: 'pending',
              priority: Value(priority),
              createdAt: Value(now),
              scheduledAt: Value(scheduledAt),
              maxRetries: Value(maxRetries),
              bizId: Value(bizId),
            ),
          );
      return (id: taskId, rescheduled: false);
    });

    _logger.info(
      '${result.rescheduled ? 'Rescheduled' : 'Enqueued'} task '
      '${result.id} ($taskType)',
    );
    if (_isRunning) {
      _scheduleNextPoll(immediate: true);
    }
    return result.id;
  }

  void _scheduleNextPoll({bool immediate = false}) {
    _pollTimer?.cancel();
    if (!_isRunning || !_autoPollEnabled) return;

    if (immediate) {
      _nextPollInterval = _pollInterval;
      _pollTimer = Timer(Duration.zero, _workerLoop);
    } else {
      _pollTimer = Timer(_nextPollInterval, _workerLoop);
    }
  }

  Future<void> _workerLoop({
    bool scheduleNextPoll = true,
    bool rethrowErrors = false,
    bool awaitClaimedTasks = false,
    Set<String>? taskTypes,
  }) async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      if (!await _ensureQueueOwnership()) {
        _isProcessing = false;
        if (scheduleNextPoll) {
          _scheduleNextPoll();
        }
        return;
      }
      await _recoverStaleTasksAfterOwnershipIfNeeded();

      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await _retryDueWaitingForNetworkTasks(now);

      // 1. Check current active tasks count
      final activeCountQuery = _db.select(_db.tasks)
        ..where((t) => t.status.isIn(['processing']));
      final activeTasks = await activeCountQuery.get();

      if (activeTasks.length >= _maxConcurrency) {
        _isProcessing = false;
        if (scheduleNextPoll) {
          _scheduleNextPoll(); // Wait for next slot
        }
        return;
      }

      final slotsAvailable = _maxConcurrency - activeTasks.length;

      // 2. Fetch runnable tasks. Dependency-blocked tasks at the front of the
      // queue should not starve later tasks that can safely run now.
      final tasksToRun = await _findRunnableTasks(
        slotsAvailable: slotsAvailable,
        now: now,
        taskTypes: taskTypes,
      );

      if (tasksToRun.isEmpty) {
        // No runnable tasks found in top candidates
        _isProcessing = false;
        if (_nextPollInterval < _maxIdlePollInterval) {
          _nextPollInterval += _pollInterval;
        }
        if (scheduleNextPoll) {
          _scheduleNextPoll();
        }
        return;
      }

      // 3. Claim tasks before starting handlers so immediate polling cannot
      // pick the same pending row again while execution starts asynchronously.
      final claimedTasks = <Task>[];
      final claimedConcurrencyKeys = <String, String?>{};
      for (final task in tasksToRun) {
        final concurrencyKey = _concurrencyKeyForTask(task);
        final acquiredConcurrencyKey = concurrencyKey == null
            ? false
            : _activeConcurrencyKeys.add(concurrencyKey);
        if (concurrencyKey != null && !acquiredConcurrencyKey) {
          _logger.info(
            'Deferring task ${task.id} (${task.type}) because $concurrencyKey is already running',
          );
          continue;
        }

        try {
          if (await _claimTaskForExecution(
            task,
            now,
            concurrencyKey: concurrencyKey,
          )) {
            claimedTasks.add(task);
            claimedConcurrencyKeys[task.id] = concurrencyKey;
          } else if (acquiredConcurrencyKey) {
            _activeConcurrencyKeys.remove(concurrencyKey);
          }
        } catch (_) {
          if (acquiredConcurrencyKey) {
            _activeConcurrencyKeys.remove(concurrencyKey);
          }
          rethrow;
        }
      }

      final executionFutures = <Future<void>>[];
      for (final task in claimedTasks) {
        late final Future<void> executionFuture;
        executionFuture = _executeTask(
          task,
          concurrencyKey: claimedConcurrencyKeys[task.id],
        ).whenComplete(() => _activeExecutions.remove(executionFuture));
        _activeExecutions.add(executionFuture);
        if (awaitClaimedTasks) {
          executionFutures.add(executionFuture);
        } else {
          unawaited(executionFuture);
        }
      }

      if (executionFutures.isNotEmpty) {
        await Future.wait(executionFutures);
      }

      // Loop immediately to check for more tasks or completion
      _isProcessing = false;

      // If we filled all slots, wait. If we didn't, maybe check again soon.
      // Easiest is to just schedule next poll.
      if (scheduleNextPoll) {
        _scheduleNextPoll(immediate: true);
      }
    } catch (e, stackTrace) {
      _isProcessing = false;
      if (rethrowErrors) {
        Error.throwWithStackTrace(e, stackTrace);
      }
      if (_isDatabaseLockedError(e)) {
        _logger.warning(
          'Database locked in worker loop; retrying on next poll.',
        );
        if (scheduleNextPoll) {
          _scheduleNextPoll();
        }
        return;
      }
      _logger.severe('Error in worker loop, $e', e, stackTrace);
      if (scheduleNextPoll) {
        _scheduleNextPoll();
      }
    }
  }

  bool _isDatabaseLockedError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('database is locked') ||
        message.contains('sqliteexception(5)') ||
        message.contains('code 5');
  }

  Future<List<Task>> _findRunnableTasks({
    required int slotsAvailable,
    required int now,
    Set<String>? taskTypes,
  }) async {
    if (taskTypes != null && taskTypes.isEmpty) {
      return const [];
    }
    final tasksToRun = <Task>[];
    final reservedConcurrencyKeys = <String>{};
    var offset = 0;
    var scanned = 0;

    while (tasksToRun.length < slotsAvailable && scanned < _maxCandidateScan) {
      final remainingScan = _maxCandidateScan - scanned;
      final pageSize = remainingScan < _candidatePageSize
          ? remainingScan
          : _candidatePageSize;

      final query = _db.select(_db.tasks)
        ..where((t) => t.status.isIn(['pending', 'retrying']))
        ..where(
          (t) =>
              t.scheduledAt.isNull() | t.scheduledAt.isSmallerOrEqualValue(now),
        );
      if (taskTypes != null && taskTypes.isNotEmpty) {
        query.where((t) => t.type.isIn(taskTypes));
      }
      query
        ..orderBy([
          (t) => OrderingTerm(expression: t.priority, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.rowId, mode: OrderingMode.asc),
        ])
        ..limit(pageSize, offset: offset);

      final candidates = await query.get();
      if (candidates.isEmpty) break;

      scanned += candidates.length;
      offset += candidates.length;

      for (final task in candidates) {
        if (tasksToRun.length >= slotsAvailable) break;
        if (await _dependenciesMet(task)) {
          final concurrencyKey = _concurrencyKeyForTask(task);
          if (concurrencyKey != null) {
            if (_activeConcurrencyKeys.contains(concurrencyKey) ||
                reservedConcurrencyKeys.contains(concurrencyKey) ||
                await _hasProcessingConcurrencyConflict(task, concurrencyKey)) {
              continue;
            }
            reservedConcurrencyKeys.add(concurrencyKey);
          }
          tasksToRun.add(task);
        }
      }
    }

    if (tasksToRun.isEmpty && scanned >= _maxCandidateScan) {
      _logger.warning(
        'No runnable tasks found after scanning $_maxCandidateScan candidates',
      );
    }

    return tasksToRun;
  }

  Future<bool> _hasProcessingTasks({Set<String>? taskTypes}) async {
    if (taskTypes != null && taskTypes.isEmpty) {
      return false;
    }
    final query = _db.selectOnly(_db.tasks)
      ..addColumns([_db.tasks.id.count()])
      ..where(_db.tasks.status.equals('processing'));
    if (taskTypes != null && taskTypes.isNotEmpty) {
      query.where(_db.tasks.type.isIn(taskTypes));
    }
    final row = await query.getSingle();
    return (row.read(_db.tasks.id.count()) ?? 0) > 0;
  }

  Future<bool> _hasRunnableTasks({Set<String>? taskTypes}) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return (await _findRunnableTasks(
      slotsAvailable: 1,
      now: now,
      taskTypes: taskTypes,
    ))
        .isNotEmpty;
  }

  Future<Duration?> _nextRunnableDelay({Set<String>? taskTypes}) async {
    if (taskTypes != null && taskTypes.isEmpty) {
      return null;
    }
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final query = _db.select(_db.tasks)
      ..where((t) => t.status.isIn(['pending', 'retrying']))
      ..where((t) => t.scheduledAt.isBiggerThanValue(now));
    if (taskTypes != null && taskTypes.isNotEmpty) {
      query.where((t) => t.type.isIn(taskTypes));
    }
    query
      ..orderBy([
        (t) => OrderingTerm(expression: t.scheduledAt, mode: OrderingMode.asc),
      ])
      ..limit(1);
    final task = await query.getSingleOrNull();
    if (task?.scheduledAt == null) return null;
    final seconds = task!.scheduledAt! - now;
    return Duration(seconds: seconds < 30 ? 30 : seconds);
  }

  String? _concurrencyKeyForTask(Task task) {
    final policy = _concurrencyPolicies[task.type];
    if (policy == null) return null;
    final currentUserId = _currentUserId;
    if (currentUserId == null) return null;

    try {
      final payloadMap = _decodePayload(task);
      final context = TaskContext(
        taskId: task.id,
        taskType: task.type,
        bizId: task.bizId,
      );
      return '${task.type}:${policy.keyFor(currentUserId, payloadMap, context)}';
    } catch (e, st) {
      _logger.warning(
        'Failed to build concurrency key for task ${task.id}',
        e,
        st,
      );
      return null;
    }
  }

  Future<bool> _hasProcessingConcurrencyConflict(
    Task task,
    String concurrencyKey,
  ) async {
    if (!_usesSameTypeDatabaseConcurrencyGuard(task, concurrencyKey)) {
      return false;
    }

    final query = _db.selectOnly(_db.tasks)
      ..addColumns([_db.tasks.id.count()])
      ..where(_db.tasks.status.equals('processing'))
      ..where(_db.tasks.type.equals(task.type));
    final row = await query.getSingle();
    return (row.read(_db.tasks.id.count()) ?? 0) > 0;
  }

  bool _usesSameTypeDatabaseConcurrencyGuard(
    Task task,
    String? concurrencyKey,
  ) {
    return concurrencyKey != null &&
        (_concurrencyPolicies[task.type]?.guardsProcessingTasksOfSameType ??
            false);
  }

  Map<String, dynamic> _decodePayload(Task task) {
    return task.payload != null
        ? jsonDecode(task.payload!) as Map<String, dynamic>
        : <String, dynamic>{};
  }

  Future<bool> _dependenciesMet(Task task) async {
    if (task.dependencies == null) return true;

    try {
      final decoded = jsonDecode(task.dependencies!);
      if (decoded is! List) {
        throw const FormatException('Task dependencies must be a list');
      }
      final legacyCondition = _legacyHardDependencyTaskTypes.contains(task.type)
          ? TaskDependencyCondition.requiresSuccess
          : TaskDependencyCondition.waitForCompletion;
      final deps = decoded
          .map(
            (value) => TaskDependency.fromJson(
              value,
              legacyCondition: legacyCondition,
            ),
          )
          .toList();
      if (deps.isEmpty) return true;

      final dependencyIds =
          deps.map((dependency) => dependency.taskId).toList();

      final dependenciesQuery = _db.selectOnly(_db.tasks)
        ..addColumns([_db.tasks.id, _db.tasks.status])
        ..where(_db.tasks.id.isIn(dependencyIds));
      final rows = await dependenciesQuery.get();
      final foundIds =
          rows.map((row) => row.read(_db.tasks.id)).whereType<String>().toSet();
      final missingIds =
          dependencyIds.where((id) => !foundIds.contains(id)).toList();
      if (missingIds.isNotEmpty) {
        await _failTask(
          task,
          'Missing dependency tasks: ${missingIds.join(', ')}',
        );
        return false;
      }

      final statusById = {
        for (final row in rows)
          if (row.read(_db.tasks.id) case final String id)
            id: row.read(_db.tasks.status),
      };
      final failedIds = deps
          .where(
            (dependency) =>
                dependency.condition ==
                    TaskDependencyCondition.requiresSuccess &&
                statusById[dependency.taskId] == 'failed',
          )
          .map((dependency) => dependency.taskId)
          .toList();
      if (failedIds.isNotEmpty) {
        await _failTask(
          task,
          'Dependency tasks failed: ${failedIds.join(', ')}',
        );
        return false;
      }

      return deps.every((dependency) {
        final status = statusById[dependency.taskId];
        return switch (dependency.condition) {
          TaskDependencyCondition.requiresSuccess => status == 'completed',
          TaskDependencyCondition.waitForCompletion =>
            status == 'completed' || status == 'failed',
        };
      });
    } catch (e) {
      _logger.warning('Failed to parse dependencies for task ${task.id}: $e');
      await _failTask(task, 'Invalid task dependencies: $e');
      return false;
    }
  }

  Future<void> _executeTask(Task task, {String? concurrencyKey}) async {
    try {
      final handler = _handlers[task.type];
      if (handler == null) {
        throw Exception('No handler registered for task type: ${task.type}');
      }

      final payloadMap = _decodePayload(task);

      final currentUserId = _currentUserId;
      if (currentUserId == null) {
        throw StateError(
          'Task execution failed: no active user ID in LocalTaskExecutor',
        );
      }

      await _tracker?.clearPause();

      await handler(
        currentUserId,
        payloadMap,
        TaskContext(taskId: task.id, taskType: task.type, bizId: task.bizId),
      );

      // Success
      await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          status: const Value('completed'),
          completedAt: Value(DateTime.now().millisecondsSinceEpoch ~/ 1000),
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch ~/ 1000),
        ),
      );

      await _tracker?.markTaskCompleted(task.id);

      _logger.info('Task ${task.id} completed');
    } catch (e, stack) {
      _logger.severe('Task ${task.id} failed', e, stack);

      // Retry Logic
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final nextRetry = task.retryCount + 1;

      if (isNetworkConnectivityError(e) &&
          _supportsWaitingForNetwork(task.type)) {
        await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
          TasksCompanion(
            status: const Value(statusWaitingForNetwork),
            scheduledAt: const Value(null),
            updatedAt: Value(now),
            error: Value(e.toString()),
          ),
        );
        await _notifyWaitingForNetwork(task, e, stack);
        _logger.info(
          'Task ${task.id} paused in $statusWaitingForNetwork until connection returns',
        );
      } else if (e is! NonRetryableTaskException &&
          nextRetry <= task.maxRetries) {
        final backoff = retryBackoffSeconds(task.retryCount);
        final nextRun = now + backoff;

        await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
          TasksCompanion(
            status: const Value('retrying'),
            retryCount: Value(nextRetry),
            updatedAt: Value(now),
            // For simple polling, we don't strictly update scheduledAt for retries currently in query logic
            // but we should if we want valid backoff.
            // Existing query handles scheduledAt logic, so updating it works.
            scheduledAt: Value(nextRun),
            error: Value(e.toString()),
          ),
        );
        _logger.info('Task ${task.id} scheduled for retry at $nextRun');
      } else {
        await _failTask(task, e, stack);
        _logger.severe('Task ${task.id} permanently failed');
      }
    } finally {
      _stopTaskHeartbeat(task.id);
      await _clearTaskExecutionMarker(task.id);
      if (concurrencyKey != null) {
        _activeConcurrencyKeys.remove(concurrencyKey);
      }

      // Trigger poll to pick up next tasks immediately upon completion of one
      if (_isRunning) {
        _scheduleNextPoll(immediate: true);
      }
    }
  }

  Future<bool> _claimTaskForExecution(
    Task task,
    int now, {
    String? concurrencyKey,
  }) async {
    final guardSameType = _usesSameTypeDatabaseConcurrencyGuard(
      task,
      concurrencyKey,
    );
    final sql = StringBuffer(
      'UPDATE tasks '
      'SET status = ?, updated_at = ? '
      'WHERE id = ? '
      'AND status IN (?, ?) '
      'AND (SELECT COUNT(*) FROM tasks WHERE status = ?) < ?',
    );
    final variables = <Variable>[
      const Variable<String>('processing'),
      Variable<int>(now),
      Variable<String>(task.id),
      const Variable<String>('pending'),
      const Variable<String>('retrying'),
      const Variable<String>('processing'),
      const Variable<int>(_maxConcurrency),
    ];

    if (guardSameType) {
      sql.write(
        ' AND NOT EXISTS ('
        'SELECT 1 FROM tasks '
        'WHERE status = ? AND type = ?'
        ')',
      );
      variables.addAll([
        const Variable<String>('processing'),
        Variable<String>(task.type),
      ]);
    }

    final updated = await _db.customUpdate(
      sql.toString(),
      variables: variables,
      updates: {_db.tasks},
    );
    if (updated == 0) return false;

    await _markTaskExecutionStarted(task, startHeartbeat: true);
    return true;
  }

  Future<void> _handlePreviousExecutionMarkers({
    Duration? minimumStaleTaskAge,
  }) async {
    try {
      final markers = await _loadTaskExecutionMarkers();
      if (markers.isEmpty) return;
      final gracefulExitMarker = await _loadGracefulExitMarker();

      for (final marker in markers) {
        await _handlePreviousExecutionMarker(
          marker,
          gracefulExitMarker,
          minimumStaleTaskAge: minimumStaleTaskAge,
        );
      }
      await _deleteGracefulExitMarker();
    } catch (e, stack) {
      _logger.severe(
        'Failed to handle previous task execution markers',
        e,
        stack,
      );
    }
  }

  Future<void> _handlePreviousExecutionMarker(
    _TaskExecutionMarker marker,
    _GracefulExitMarker? gracefulExitMarker, {
    Duration? minimumStaleTaskAge,
  }) async {
    final task = await (_db.select(
      _db.tasks,
    )..where((t) => t.id.equals(marker.taskId)))
        .getSingleOrNull();
    if (task == null || task.status != 'processing') {
      await _deleteTaskExecutionMarker(marker.taskId);
      return;
    }

    if (!marker.matchesTask(task)) {
      _logger.warning(
        'Ignoring stale crash guard marker for task ${marker.taskId}: task metadata changed',
      );
      await _deleteTaskExecutionMarker(marker.taskId);
      return;
    }

    if (gracefulExitMarker != null &&
        !gracefulExitMarker.markedAt.isBefore(marker.startedAt)) {
      _logger.info(
        'Ignoring crash guard marker for task ${marker.taskId}: previous app exit was graceful (${gracefulExitMarker.reason})',
      );
      await _deleteTaskExecutionMarker(marker.taskId);
      return;
    }

    final now = DateTime.now();
    if (minimumStaleTaskAge != null &&
        !marker.isStale(now, minimumStaleTaskAge)) {
      return;
    }

    if (now.difference(marker.startedAt) > crashLikeExitWindow) {
      _logger.info(
        'Ignoring old crash guard marker for task ${marker.taskId}; previous process likely stopped outside crash window',
      );
      await _deleteTaskExecutionMarker(marker.taskId);
      return;
    }

    final updatedMarker = marker.copyWith(crashCount: marker.crashCount + 1);
    if (updatedMarker.crashCount >= crashLoopFailureThreshold) {
      await _failTask(
        task,
        'Task failed after ${updatedMarker.crashCount} crash-like exits while processing. '
        'Marked failed to stop startup crash loop.',
      );
      await _deleteTaskExecutionMarker(marker.taskId);
      _logger.severe(
        'Task ${task.id} failed by crash loop guard after ${updatedMarker.crashCount} crash-like exits',
      );
      return;
    }

    await _saveTaskExecutionMarker(updatedMarker);
    _logger.warning(
      'Detected crash-like exit while processing task ${task.id}; crash count is ${updatedMarker.crashCount}',
    );
  }

  Future<void> _markTaskExecutionStarted(
    Task task, {
    bool startHeartbeat = false,
  }) async {
    await clearGracefulShutdownMarker();
    final existing = await _loadTaskExecutionMarker(task.id);
    final marker = _TaskExecutionMarker.fromTask(
      task,
      crashCount: existing != null && existing.matchesTask(task)
          ? existing.crashCount
          : 0,
    );
    await _saveTaskExecutionMarker(marker);
    if (startHeartbeat) {
      _startTaskHeartbeat(task.id);
    }
  }

  void _startTaskHeartbeat(String taskId) {
    _taskHeartbeatTimers[taskId]?.cancel();
    _taskHeartbeatTimers[taskId] = Timer.periodic(
      _taskHeartbeatInterval,
      (_) => unawaited(_touchTaskExecutionMarker(taskId)),
    );
  }

  void _stopTaskHeartbeat(String taskId) {
    _taskHeartbeatTimers.remove(taskId)?.cancel();
  }

  Future<void> _touchTaskExecutionMarker(String taskId) async {
    final marker = await _loadTaskExecutionMarker(taskId);
    if (marker == null) return;
    await _saveTaskExecutionMarker(
      marker.copyWith(heartbeatAt: DateTime.now()),
    );
  }

  Future<_TaskExecutionMarker?> _loadTaskExecutionMarker(String taskId) async {
    final row = await (_db.select(_db.kvStore)
          ..where((kv) => kv.key.equals(_taskExecutionMarkerKey(taskId))))
        .getSingleOrNull();
    if (row?.value == null) return null;

    try {
      return _TaskExecutionMarker.fromJson(
        jsonDecode(row!.value!) as Map<String, dynamic>,
      );
    } catch (e) {
      _logger.warning('Failed to parse task execution marker: $e');
      await _deleteTaskExecutionMarker(taskId);
      return null;
    }
  }

  Future<List<_TaskExecutionMarker>> _loadTaskExecutionMarkers() async {
    final rows = await (_db.select(
      _db.kvStore,
    )..where((kv) => kv.key.like('$_activeTaskMarkerKeyPrefix%')))
        .get();
    final markers = <_TaskExecutionMarker>[];

    for (final row in rows) {
      if (row.value == null) {
        await _deleteTaskExecutionMarkerByKey(row.key);
        continue;
      }

      try {
        markers.add(
          _TaskExecutionMarker.fromJson(
            jsonDecode(row.value!) as Map<String, dynamic>,
          ),
        );
      } catch (e) {
        _logger.warning('Failed to parse task execution marker: $e');
        await _deleteTaskExecutionMarkerByKey(row.key);
      }
    }

    return markers;
  }

  Future<_GracefulExitMarker?> _loadGracefulExitMarker() async {
    final row = await (_db.select(
      _db.kvStore,
    )..where((kv) => kv.key.equals(_gracefulExitMarkerKey)))
        .getSingleOrNull();
    if (row?.value == null) return null;

    try {
      return _GracefulExitMarker.fromJson(
        jsonDecode(row!.value!) as Map<String, dynamic>,
      );
    } catch (e) {
      _logger.warning('Failed to parse graceful exit marker: $e');
      await _deleteGracefulExitMarker();
      return null;
    }
  }

  Future<void> _deleteGracefulExitMarker() async {
    await _runCrashGuardDatabaseOperation(
      'delete graceful exit marker',
      () async {
        await (_db.delete(
          _db.kvStore,
        )..where((kv) => kv.key.equals(_gracefulExitMarkerKey)))
            .go();
      },
    );
  }

  Future<void> _saveTaskExecutionMarker(_TaskExecutionMarker marker) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await _runCrashGuardDatabaseOperation(
      'save task execution marker ${marker.taskId}',
      () async {
        await _db.into(_db.kvStore).insertOnConflictUpdate(
              KvStoreCompanion.insert(
                key: _taskExecutionMarkerKey(marker.taskId),
                value: Value(jsonEncode(marker.toJson())),
                bucket: const Value(_crashGuardBucket),
                updatedAt: Value(now),
              ),
            );
      },
    );
  }

  Future<void> _deleteTaskExecutionMarker(String taskId) {
    return _deleteTaskExecutionMarkerByKey(_taskExecutionMarkerKey(taskId));
  }

  Future<void> _deleteTaskExecutionMarkerByKey(String key) async {
    await _runCrashGuardDatabaseOperation(
      'delete task execution marker',
      () => _deleteTaskExecutionMarkerByKeyRaw(key),
    );
  }

  Future<void> _deleteTaskExecutionMarkerByKeyRaw(String key) async {
    await (_db.delete(_db.kvStore)..where((kv) => kv.key.equals(key))).go();
  }

  Future<void> _clearTaskExecutionMarker(String taskId) async {
    await _runCrashGuardDatabaseOperation(
      'clear task execution marker $taskId',
      () async {
        final marker = await _loadTaskExecutionMarker(taskId);
        if (marker == null || marker.taskId != taskId) return;
        await _deleteTaskExecutionMarkerByKeyRaw(
          _taskExecutionMarkerKey(taskId),
        );
      },
    );
  }

  Future<void> _runCrashGuardDatabaseOperation(
    String operation,
    Future<void> Function() action,
  ) async {
    try {
      await SqliteBusyRetry.run<void>(
        operation: 'crash guard $operation',
        logger: _logger,
        maxAttempts: _crashGuardDatabaseMaxAttempts,
        retryDelay: _crashGuardDatabaseRetryDelay,
        action: action,
      );
    } catch (error, stackTrace) {
      if (!SqliteBusyRetry.isDatabaseLocked(error)) rethrow;
      _logger.warning(
        'Skipped crash guard operation after database stayed locked: $operation',
        error,
        stackTrace,
      );
    }
  }

  String _taskExecutionMarkerKey(String taskId) {
    return '$_activeTaskMarkerKeyPrefix$taskId';
  }

  Future<void> _failTask(
    Task task,
    Object error, [
    StackTrace? stackTrace,
  ]) async {
    final payloadMap = _safeDecodePayload(task);
    final context = TaskContext(
      taskId: task.id,
      taskType: task.type,
      bizId: task.bizId,
    );
    final failureHandler = _failureHandlers[task.type];
    final currentUserId = _currentUserId;

    if (failureHandler != null && currentUserId != null) {
      try {
        await failureHandler(
          currentUserId,
          payloadMap,
          context,
          error,
          stackTrace,
        );
      } catch (fhError, fhStack) {
        _logger.severe('Failure handler error', fhError, fhStack);
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
      TasksCompanion(
        status: const Value('failed'),
        completedAt: Value(now),
        updatedAt: Value(now),
        error: Value(error.toString()),
      ),
    );

    await _tracker?.markTaskFailed(task.id, error);
  }

  Future<void> _notifyWaitingForNetwork(
    Task task,
    Object error, [
    StackTrace? stackTrace,
  ]) async {
    final handler = _waitingForNetworkHandlers[task.type];
    final currentUserId = _currentUserId;
    if (handler == null || currentUserId == null) return;

    try {
      await handler(
        currentUserId,
        _safeDecodePayload(task),
        TaskContext(taskId: task.id, taskType: task.type, bizId: task.bizId),
        error,
        stackTrace,
      );
    } catch (cbError, cbStack) {
      _logger.warning('Waiting-for-network handler error', cbError, cbStack);
    }
  }

  Map<String, dynamic> _safeDecodePayload(Task task) {
    try {
      return _decodePayload(task);
    } catch (e, stackTrace) {
      _logger.warning(
        'Failed to decode payload for failed task ${task.id}',
        e,
        stackTrace,
      );
      return <String, dynamic>{};
    }
  }

  @visibleForTesting
  Future<void> markTaskExecutionStartedForTesting(Task task) =>
      _markTaskExecutionStarted(task);

  @visibleForTesting
  Future<KvStoreData?> getTaskExecutionMarkerForTesting([String? taskId]) {
    if (taskId != null) {
      return (_db.select(_db.kvStore)
            ..where((kv) => kv.key.equals(_taskExecutionMarkerKey(taskId))))
          .getSingleOrNull();
    }

    return (_db.select(_db.kvStore)
          ..where((kv) => kv.key.like('$_activeTaskMarkerKeyPrefix%'))
          ..limit(1))
        .getSingleOrNull();
  }

  @visibleForTesting
  Future<List<KvStoreData>> getTaskExecutionMarkersForTesting() {
    return (_db.select(
      _db.kvStore,
    )..where((kv) => kv.key.like('$_activeTaskMarkerKeyPrefix%')))
        .get();
  }

  @visibleForTesting
  Future<KvStoreData?> getGracefulExitMarkerForTesting() {
    return (_db.select(
      _db.kvStore,
    )..where((kv) => kv.key.equals(_gracefulExitMarkerKey)))
        .getSingleOrNull();
  }

  @visibleForTesting
  bool get ownsQueueForTesting => _ownsQueue;

  @visibleForTesting
  String get queueOwnerValueForTesting => _queueLeaseValue;

  @visibleForTesting
  Future<KvStoreData?> getQueueLeaseForTesting(String userId) {
    return (_db.select(
      _db.kvStore,
    )..where((kv) => kv.key.equals(_queueLeaseKey(userId))))
        .getSingleOrNull();
  }

  /// Check if a task of [taskType] with [bizId] has failed.
  /// Returns the error string if failed, null otherwise.
  Future<String?> getTaskErrorByBizId(String taskType, String bizId) async {
    final query = _db.select(_db.tasks)
      ..where((t) => t.type.equals(taskType))
      ..where((t) => t.bizId.equals(bizId))
      ..where((t) => t.status.equals('failed'))
      ..limit(1);
    final task = await query.getSingleOrNull();
    return task?.error;
  }

  /// Update task result (called by handlers)
  Future<void> updateTaskResult(String taskId, String result) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(taskId))).write(
      TasksCompanion(
        result: Value(result),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch ~/ 1000),
      ),
    );
  }

  /// Create a completed task record with the given result directly.
  /// Useful for mocking task results that were not produced by an actual task execution.
  Future<void> saveTaskResult({
    required String userId,
    required String taskType,
    required String bizId,
    required Map<String, dynamic> result,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final taskId = nextTaskId();
    final resultStr = jsonEncode(result);

    await _db.into(_db.tasks).insert(
          TasksCompanion.insert(
            id: taskId,
            type: taskType,
            payload: const Value("{}"),
            status: 'completed',
            priority: const Value(0),
            createdAt: Value(now),
            completedAt: Value(now),
            updatedAt: Value(now),
            maxRetries: const Value(1),
            bizId: Value(bizId),
            result: Value(resultStr),
          ),
        );
  }

  /// Get task result by taskId (for resumption)
  Future<Map<String, dynamic>?> getTaskResult(String taskId) async {
    final query = _db.select(_db.tasks)..where((t) => t.id.equals(taskId));
    final task = await query.getSingleOrNull();

    if (task != null && task.result != null) {
      try {
        return jsonDecode(task.result!) as Map<String, dynamic>;
      } catch (e) {
        _logger.warning('Failed to parse task result for task ${task.id}: $e');
      }
    }
    return null;
  }

  /// Get task result by bizId
  Future<Map<String, dynamic>?> getTaskResultByBizId(
    String userId,
    String taskType,
    String bizId,
  ) async {
    final query = _db.select(_db.tasks)
      ..where((t) => t.type.equals(taskType))
      ..where((t) => t.bizId.equals(bizId))
      ..where((t) => t.status.equals('completed'))
      ..orderBy([
        (t) => OrderingTerm(expression: t.completedAt, mode: OrderingMode.desc),
      ])
      ..limit(1);

    final task = await query.getSingleOrNull();
    if (task != null && task.result != null) {
      try {
        return jsonDecode(task.result!) as Map<String, dynamic>;
      } catch (e) {
        _logger.warning('Failed to parse task result for task ${task.id}: $e');
      }
    }
    return null;
  }

  /// Get tasks with pagination
  Future<List<Task>> getTasks({int limit = 10, int offset = 0}) async {
    final query = _db.select(_db.tasks)
      ..orderBy([
        (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
      ])
      ..limit(limit, offset: offset);

    return await query.get();
  }

  /// Get the last task by type
  /// This is useful for restoring sequential dependency chains after app restart
  Future<String?> getLastTaskByType(String taskType) async {
    final query = _db.selectOnly(_db.tasks)
      ..addColumns([_db.tasks.id])
      ..where(_db.tasks.type.equals(taskType))
      ..orderBy([
        OrderingTerm(expression: _db.tasks.createdAt, mode: OrderingMode.desc),
        OrderingTerm(expression: _db.tasks.rowId, mode: OrderingMode.desc),
      ])
      ..limit(1);

    final result = await query.getSingleOrNull();
    return result?.read(_db.tasks.id);
  }
}

class _TaskExecutionMarker {
  _TaskExecutionMarker({
    required this.taskId,
    required this.taskType,
    required this.payloadHash,
    required this.startedAt,
    required this.heartbeatAt,
    required this.crashCount,
    this.bizId,
  });

  final String taskId;
  final String taskType;
  final String? bizId;
  final String payloadHash;
  final DateTime startedAt;
  final DateTime heartbeatAt;
  final int crashCount;

  factory _TaskExecutionMarker.fromTask(Task task, {required int crashCount}) {
    final now = DateTime.now();
    return _TaskExecutionMarker(
      taskId: task.id,
      taskType: task.type,
      bizId: task.bizId,
      payloadHash: _payloadHashFor(task.payload),
      startedAt: now,
      heartbeatAt: now,
      crashCount: crashCount,
    );
  }

  factory _TaskExecutionMarker.fromJson(Map<String, dynamic> json) {
    final startedAt = DateTime.fromMillisecondsSinceEpoch(
      json['started_at_ms'] as int,
    );
    return _TaskExecutionMarker(
      taskId: json['task_id'] as String,
      taskType: json['task_type'] as String,
      bizId: json['biz_id'] as String?,
      payloadHash: json['payload_hash'] as String,
      startedAt: startedAt,
      heartbeatAt: DateTime.fromMillisecondsSinceEpoch(
        json['heartbeat_at_ms'] as int? ?? startedAt.millisecondsSinceEpoch,
      ),
      crashCount: json['crash_count'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'task_id': taskId,
      'task_type': taskType,
      'biz_id': bizId,
      'payload_hash': payloadHash,
      'started_at_ms': startedAt.millisecondsSinceEpoch,
      'heartbeat_at_ms': heartbeatAt.millisecondsSinceEpoch,
      'crash_count': crashCount,
    };
  }

  _TaskExecutionMarker copyWith({int? crashCount, DateTime? heartbeatAt}) {
    return _TaskExecutionMarker(
      taskId: taskId,
      taskType: taskType,
      bizId: bizId,
      payloadHash: payloadHash,
      startedAt: startedAt,
      heartbeatAt: heartbeatAt ?? this.heartbeatAt,
      crashCount: crashCount ?? this.crashCount,
    );
  }

  bool isStale(DateTime now, Duration minimumStaleTaskAge) {
    return !now.difference(heartbeatAt).isNegative &&
        now.difference(heartbeatAt) >= minimumStaleTaskAge;
  }

  bool matchesTask(Task task) {
    return task.id == taskId &&
        task.type == taskType &&
        task.bizId == bizId &&
        _payloadHashFor(task.payload) == payloadHash;
  }

  static String _payloadHashFor(String? payload) {
    return sha256.convert(utf8.encode(payload ?? '')).toString();
  }
}

class _GracefulExitMarker {
  _GracefulExitMarker({required this.markedAt, required this.reason});

  final DateTime markedAt;
  final String reason;

  factory _GracefulExitMarker.fromJson(Map<String, dynamic> json) {
    return _GracefulExitMarker(
      markedAt: DateTime.fromMillisecondsSinceEpoch(
        json['marked_at_ms'] as int,
      ),
      reason: json['reason'] as String? ?? 'unknown',
    );
  }

  Map<String, dynamic> toJson() {
    return {'marked_at_ms': markedAt.millisecondsSinceEpoch, 'reason': reason};
  }
}
