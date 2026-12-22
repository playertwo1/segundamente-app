import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/reminder_diagnosis.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Privacy-safe persisted observation state for reminder delivery tracking.
///
/// Stores only `{taskId -> scheduledAtUtcIso}` and bounded opaque occurrence
/// keys (`{occurrenceKey -> recordedAtUtcIso}`), never task text or note
/// content.
class TodoAlarmObservationSnapshot {
  const TodoAlarmObservationSnapshot({
    this.pendingObservationDates = const {},
    this.recordedOccurrenceTimestamps = const {},
  });

  final Map<String, DateTime> pendingObservationDates;
  final Map<String, DateTime> recordedOccurrenceTimestamps;

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'pendingObservationDates': {
          for (final entry in pendingObservationDates.entries)
            entry.key: entry.value.toUtc().toIso8601String(),
        },
        'recordedOccurrenceTimestamps': {
          for (final entry in recordedOccurrenceTimestamps.entries)
            entry.key: entry.value.toUtc().toIso8601String(),
        },
      };

  factory TodoAlarmObservationSnapshot.fromJson(Map<String, dynamic> json) {
    Map<String, DateTime> decodeDateMap(String key) {
      final raw = json[key];
      if (raw is! Map) return const {};
      final out = <String, DateTime>{};
      for (final entry in raw.entries) {
        final mapKey = entry.key;
        final mapValue = entry.value;
        if (mapKey is String && mapKey.isNotEmpty && mapValue is String) {
          final parsed = DateTime.tryParse(mapValue);
          if (parsed != null) {
            out[mapKey] = parsed.toUtc();
          }
        }
      }
      return out;
    }

    return TodoAlarmObservationSnapshot(
      pendingObservationDates: decodeDateMap('pendingObservationDates'),
      recordedOccurrenceTimestamps:
          decodeDateMap('recordedOccurrenceTimestamps'),
    );
  }
}

/// Storage contract for persisting [TodoAlarmService] observation dates across
/// Android process kills, restarts, and reboots.
abstract interface class TodoAlarmObservationStore {
  Future<TodoAlarmObservationSnapshot> load();
  Future<void> save(TodoAlarmObservationSnapshot snapshot);
}

/// In-memory observation store for deterministic unit tests.
class InMemoryTodoAlarmObservationStore implements TodoAlarmObservationStore {
  TodoAlarmObservationSnapshot _snapshot = const TodoAlarmObservationSnapshot();

  @override
  Future<TodoAlarmObservationSnapshot> load() async {
    return TodoAlarmObservationSnapshot(
      pendingObservationDates: Map.of(_snapshot.pendingObservationDates),
      recordedOccurrenceTimestamps:
          Map.of(_snapshot.recordedOccurrenceTimestamps),
    );
  }

  @override
  Future<void> save(TodoAlarmObservationSnapshot snapshot) async {
    _snapshot = TodoAlarmObservationSnapshot(
      pendingObservationDates: Map.of(snapshot.pendingObservationDates),
      recordedOccurrenceTimestamps:
          Map.of(snapshot.recordedOccurrenceTimestamps),
    );
  }
}

class _SharedPrefsTodoAlarmObservationStore
    implements TodoAlarmObservationStore {
  _SharedPrefsTodoAlarmObservationStore({
    Future<SharedPreferences> Function()? getInstance,
  }) : _getInstance = getInstance ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _getInstance;
  static const storageKey = 'todo_alarm_pending_observations_v1';

  @override
  Future<TodoAlarmObservationSnapshot> load() async {
    final prefs = await _getInstance();
    await prefs.reload();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const TodoAlarmObservationSnapshot();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return TodoAlarmObservationSnapshot.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const TodoAlarmObservationSnapshot();
  }

  @override
  Future<void> save(TodoAlarmObservationSnapshot snapshot) async {
    final prefs = await _getInstance();
    await prefs.setString(storageKey, jsonEncode(snapshot.toJson()));
  }
}

typedef TodoAlarmActionHandler = FutureOr<void> Function(
  NotificationResponse response,
);

/// Abstraction over platform local notifications so [TodoAlarmService] can be
/// tested deterministically without Android channels.
abstract interface class TodoAlarmBackend {
  bool get isSupported;

  Future<bool?> initialize({
    required TodoAlarmActionHandler onAction,
  });

  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails();

  Future<TodoAlarmStatus> readStatus({required String channelId});

  Future<bool?> areNotificationsEnabled();

  Future<bool?> exactAlarmsEnabled();

  /// Null when the platform cannot list channels. True when the channel is
  /// missing: it has not been created, so it is not blocked.
  Future<bool?> channelEnabled({required String channelId});

  Future<bool?> openAppNotificationSettings();

  Future<bool?> requestNotificationsPermission();

  Future<bool?> requestExactAlarmsPermission();

  Future<List<PendingNotificationRequest>> pendingNotificationRequests();

  Future<List<ActiveNotification>> getActiveNotifications();

  Future<void> cancel({required int id});

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationDetails notificationDetails,
    required String payload,
  });

  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required String payload,
  });
}

class _PluginTodoAlarmBackend implements TodoAlarmBackend {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _androidNotifications =>
      _notifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  @override
  bool get isSupported => Platform.isAndroid;

  @override
  Future<bool?> initialize({required TodoAlarmActionHandler onAction}) =>
      _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_todo_notification'),
        ),
        onDidReceiveNotificationResponse: onAction,
      );

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() =>
      _notifications.getNotificationAppLaunchDetails();

  @override
  Future<TodoAlarmStatus> readStatus({required String channelId}) async {
    final android = _androidNotifications;
    if (android == null) return TodoAlarmStatus.unavailable;
    final appNotificationsEnabled =
        await android.areNotificationsEnabled() ?? false;
    final channels = await android.getNotificationChannels();
    final todoChannel = channels?.where((channel) => channel.id == channelId);
    final todoChannelEnabled = todoChannel == null ||
        todoChannel.isEmpty ||
        todoChannel.first.importance != Importance.none;
    final exactAlarmsEnabled =
        await android.canScheduleExactNotifications() ?? false;
    return switch ((
      appNotificationsEnabled && todoChannelEnabled,
      exactAlarmsEnabled,
    )) {
      (true, true) => TodoAlarmStatus.ready,
      (false, false) => TodoAlarmStatus.bothPermissionsDenied,
      (false, true) => TodoAlarmStatus.notificationsDenied,
      (true, false) => TodoAlarmStatus.exactAlarmsDenied,
    };
  }

  @override
  Future<bool?> areNotificationsEnabled() async =>
      _androidNotifications?.areNotificationsEnabled();

  @override
  Future<bool?> exactAlarmsEnabled() async =>
      _androidNotifications?.canScheduleExactNotifications();

  @override
  Future<bool?> channelEnabled({required String channelId}) async {
    final android = _androidNotifications;
    if (android == null) return null;
    final channels = await android.getNotificationChannels();
    if (channels == null) return null;
    for (final channel in channels) {
      if (channel.id == channelId) {
        return channel.importance != Importance.none;
      }
    }
    return true;
  }

  @override
  Future<bool?> openAppNotificationSettings() async =>
      _androidNotifications?.openAppNotificationSettings();

  @override
  Future<bool?> requestNotificationsPermission() async =>
      _androidNotifications?.requestNotificationsPermission();

  @override
  Future<bool?> requestExactAlarmsPermission() async =>
      _androidNotifications?.requestExactAlarmsPermission();

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() =>
      _notifications.pendingNotificationRequests();

  @override
  Future<List<ActiveNotification>> getActiveNotifications() =>
      _notifications.getActiveNotifications();

  @override
  Future<void> cancel({required int id}) => _notifications.cancel(id: id);

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required NotificationDetails notificationDetails,
    required String payload,
  }) =>
      _notifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required String payload,
  }) =>
      _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: androidScheduleMode,
        payload: payload,
      );
}

class TodoAlarmService {
  TodoAlarmService._({
    TodoAlarmBackend? backend,
    DateTime Function()? now,
    PersonaMetricsService? metricsService,
    TodoAlarmObservationStore? observationStore,
  })  : _backend = backend ?? _PluginTodoAlarmBackend(),
        _now = now ?? DateTime.now,
        _metricsService = metricsService,
        _observationStore =
            observationStore ?? _SharedPrefsTodoAlarmObservationStore();

  @visibleForTesting
  TodoAlarmService.forTesting({
    required TodoAlarmBackend backend,
    DateTime Function()? now,
    PersonaMetricsService? metricsService,
    TodoAlarmObservationStore? observationStore,
  }) : this._(
          backend: backend,
          now: now,
          metricsService: metricsService,
          observationStore:
              observationStore ?? InMemoryTodoAlarmObservationStore(),
        );

  @visibleForTesting
  static TodoAlarmObservationStore createSharedPrefsStore({
    Future<SharedPreferences> Function()? getInstance,
  }) =>
      _SharedPrefsTodoAlarmObservationStore(getInstance: getInstance);

  @visibleForTesting
  static const String observationStorageKey =
      _SharedPrefsTodoAlarmObservationStore.storageKey;

  static final TodoAlarmService instance = TodoAlarmService._(
    metricsService: PersonaMetricsService.instance,
  );
  static const _payloadPrefix = 'todoAlarm:';
  static const testPayload = 'todoAlarmTest';
  static const testNotificationId = 7;
  static const _channelId = 'todo_reminders';
  static const _notificationIdBase = 1000000000;
  static const _notificationIdRange = 1000000000;
  static const _maxRecordedOccurrenceKeys = 500;
  static const Duration reminderOnTimeWindow =
      PersonaMetricsService.defaultReminderOnTimeWindow;
  static const Duration reminderMissedThreshold = Duration(minutes: 15);

  final Logger _logger = getLogger('TodoAlarmService');
  final TodoAlarmBackend _backend;
  final DateTime Function() _now;
  final PersonaMetricsService? _metricsService;
  final TodoAlarmObservationStore _observationStore;
  final Map<String, tz.TZDateTime> _lastScheduledDates = {};
  final Map<String, DateTime> _pendingObservationDates = {};
  final Map<String, DateTime> _recordedOccurrenceTimestamps = {};

  bool _initialized = false;
  bool get isInitialized => _initialized;
  bool _observationsLoaded = false;
  bool _requestedNotificationPermission = false;
  NotificationResponse? _launchResponse;
  TodoAlarmActionHandler? _actionHandler;

  /// Acknowledges that the user tapped a reminder notification for [taskId].
  ///
  /// When a reminder is tapped before [synchronize] observes it in the Android
  /// notification tray, Android removes it from `getActiveNotifications()`.
  /// Calling this method loads persisted observations if needed, records the
  /// delivery outcome if this occurrence has not yet been recorded, removes
  /// [taskId] from pending observations so a later [synchronize] will not
  /// misclassify it as `missed`, persists the observation snapshot, and returns
  /// the matched `scheduledAt` timestamp so
  /// [PersonaMetricsService.recordReminderTargetOpen] can correlate with the
  /// same `occurrenceKey`.
  Future<DateTime?> recordNotificationTapped({
    required String taskId,
    DateTime? observedAt,
  }) async {
    final trimmedId = taskId.trim();
    if (trimmedId.isEmpty) return null;
    await _ensureObservationsLoaded();
    final scheduledAt = _pendingObservationDates.remove(trimmedId);
    if (scheduledAt == null) return null;

    final observed = observedAt ?? _now();
    final observedUtc = observed.toUtc();
    final occurrenceKey =
        PersonaMetricsService.reminderOccurrenceKey(trimmedId, scheduledAt);
    final metrics = _metricsService;
    if (metrics != null &&
        !_recordedOccurrenceTimestamps.containsKey(occurrenceKey)) {
      _recordedOccurrenceTimestamps[occurrenceKey] = observedUtc;
      await metrics.recordReminderDelivery(
        taskId: trimmedId,
        scheduledAt: scheduledAt,
        observedAt: observed,
        onTimeWindow: reminderOnTimeWindow,
      );
    }
    await _persistObservations();
    return scheduledAt;
  }

  /// Cancels both pending alarms and displayed notifications for the given task IDs.
  Future<void> cancelNotificationsForTaskIds(Iterable<String> taskIds) async {
    if (!_backend.isSupported) return;
    final ids = taskIds.toSet();
    if (ids.isEmpty) return;
    await initialize();
    await _ensureObservationsLoaded();
    final allIds = notificationIdsForTaskIds(ids);
    var observationsChanged = false;
    for (final taskId in ids) {
      final notifId = allIds[taskId];
      if (notifId != null) {
        _lastScheduledDates.remove(taskId);
        if (_pendingObservationDates.remove(taskId) != null) {
          observationsChanged = true;
        }
        await _backend.cancel(id: notifId);
      }
    }
    if (observationsChanged) {
      await _persistObservations();
    }
  }

  Future<NotificationResponse?> initialize({
    TodoAlarmActionHandler? onAction,
  }) async {
    if (onAction != null) _actionHandler = onAction;
    if (!_backend.isSupported) return null;
    if (!_initialized) {
      tzdata.initializeTimeZones();
      final initialized = await _backend.initialize(
        onAction: _dispatchAction,
      );
      if (initialized != true) {
        throw StateError('Todo notifications failed to initialize');
      }
      _initialized = true;
      await _ensureObservationsLoaded();
      final launch = await _backend.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        _launchResponse = launch?.notificationResponse;
      }
    }
    final response = _launchResponse;
    _launchResponse = null;
    return response;
  }

  Future<TodoAlarmStatus> status() async {
    if (!_backend.isSupported) return TodoAlarmStatus.unsupported;
    try {
      await initialize();
      return await _backend.readStatus(channelId: _channelId);
    } catch (error, stackTrace) {
      _logger.warning(
          'Could not read Todo alarm permissions', error, stackTrace);
      return TodoAlarmStatus.unavailable;
    }
  }

  Future<TodoAlarmStatus> requestPermissions() async {
    if (!_backend.isSupported) return TodoAlarmStatus.unsupported;
    try {
      await initialize();
      var currentStatus = await _backend.readStatus(channelId: _channelId);
      if (currentStatus == TodoAlarmStatus.unavailable) {
        return currentStatus;
      }

      if (!_hasNotificationPermission(currentStatus)) {
        final appNotificationsEnabled =
            await _backend.areNotificationsEnabled() ?? false;
        if (appNotificationsEnabled || _requestedNotificationPermission) {
          await _backend.openAppNotificationSettings();
        } else {
          _requestedNotificationPermission = true;
          await _backend.requestNotificationsPermission();
        }
        currentStatus = await _backend.readStatus(channelId: _channelId);
        if (!_hasNotificationPermission(currentStatus)) return currentStatus;
      }

      if (!_hasExactAlarmPermission(currentStatus)) {
        await _backend.requestExactAlarmsPermission();
        currentStatus = await _backend.readStatus(channelId: _channelId);
      }
      return currentStatus;
    } catch (error, stackTrace) {
      _logger.warning(
          'Could not request Todo alarm permissions', error, stackTrace);
      return TodoAlarmStatus.unavailable;
    }
  }

  Future<TodoAlarmStatus> synchronize(List<TodoItem> items) async {
    if (!_backend.isSupported) return TodoAlarmStatus.unsupported;
    try {
      await initialize();
      final status = await _backend.readStatus(channelId: _channelId);
      final pending = await _backend.pendingNotificationRequests();
      final activeNotifications = await _readActiveChannelNotifications();
      final active = [
        for (final item in items)
          if (!item.done && !item.isTombstoned && item.hasAlarmTime) item,
      ];
      final now = _now();
      final scheduledDates = <String, tz.TZDateTime>{};
      for (final item in active) {
        final date = TodoScheduleCalculator.alarmDateTimeFor(
          dueDate: item.dueDate,
          dueTime: item.dueTime,
          timeZone: item.timeZone,
          alertMinutes: item.alertMinutes,
          snoozedUntil: item.snoozedUntil,
          now: now,
        );
        if (date != null) scheduledDates[item.id] = date;
      }
      final allIds = notificationIdsForTaskIds(items.map((item) => item.id));
      final itemById = <int, TodoItem>{
        for (final item in items) allIds[item.id]!: item,
      };
      final cancelledIds = <int>{};
      Future<void> cancelOnce(int id) async {
        if (cancelledIds.add(id)) {
          await _backend.cancel(id: id);
        }
      }

      final canSchedule = _hasNotificationPermission(status);
      final seenPendingTaskIds = <String>{};
      for (final request in pending) {
        final payload = request.payload;
        if (payload?.startsWith(_payloadPrefix) != true) continue;
        final taskId = payload!.substring(_payloadPrefix.length);
        final isDuplicatePending = !seenPendingTaskIds.add(taskId);
        if (!canSchedule ||
            !scheduledDates.containsKey(taskId) ||
            request.id != allIds[taskId] ||
            isDuplicatePending) {
          await cancelOnce(request.id);
        }
      }

      // Observe reminder delivery reliability (on-time, late, missed,
      // duplicate) for previously scheduled occurrences whose fire time passed.
      await _ensureObservationsLoaded();
      final observedChanged = await _observeReminderDeliveries(
        items: items,
        allIds: allIds,
        pending: pending,
        activeNotifications: activeNotifications,
        now: now,
      );
      if (observedChanged) {
        await _persistObservations();
      }

      var observationsChanged = false;
      // Cancel by deterministic id even when the notification already fired
      // and left pendingNotificationRequests().
      for (final item in items) {
        final hasFutureSchedule = scheduledDates.containsKey(item.id);
        final nextSchedule = scheduledDates[item.id];
        final prevSchedule = _lastScheduledDates[item.id];
        final isRescheduled = hasFutureSchedule &&
            prevSchedule != null &&
            prevSchedule != nextSchedule;
        final isActiveSnoozed = !item.done &&
            !item.isTombstoned &&
            item.snoozedUntil != null &&
            hasFutureSchedule;
        if (item.done ||
            item.isTombstoned ||
            !hasFutureSchedule ||
            isActiveSnoozed ||
            isRescheduled) {
          await cancelOnce(allIds[item.id]!);
        }
        if (item.done || item.isTombstoned || !hasFutureSchedule) {
          _lastScheduledDates.remove(item.id);
        }
        if (item.done || item.isTombstoned || isActiveSnoozed) {
          if (_pendingObservationDates.remove(item.id) != null) {
            observationsChanged = true;
          }
        }
      }

      for (final notification in activeNotifications) {
        final id = notification.id;
        if (id == null) continue;
        final item = itemById[id];
        final nextSchedule = item == null ? null : scheduledDates[item.id];
        final prevSchedule = item == null ? null : _lastScheduledDates[item.id];
        final isRescheduled = nextSchedule != null &&
            prevSchedule != null &&
            prevSchedule != nextSchedule;
        final shouldKeep = item != null &&
            !item.done &&
            !item.isTombstoned &&
            scheduledDates.containsKey(item.id) &&
            item.snoozedUntil == null &&
            !isRescheduled;
        if (!shouldKeep) {
          await cancelOnce(id);
        }
      }

      if (!canSchedule) {
        if (observationsChanged) {
          await _persistObservations();
        }
        return status;
      }

      final scheduleMode = status == TodoAlarmStatus.ready
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      for (final item in active) {
        final scheduledDate = scheduledDates[item.id];
        if (scheduledDate == null) continue;
        _lastScheduledDates[item.id] = scheduledDate;
        final scheduledUtc = scheduledDate.toUtc();
        if (_pendingObservationDates[item.id] != scheduledUtc) {
          _pendingObservationDates[item.id] = scheduledUtc;
          observationsChanged = true;
        }
        await _backend.zonedSchedule(
          id: allIds[item.id]!,
          title: UserStorage.l10n.todoAlarmNotificationTitle,
          body: UserStorage.l10n.todoAlarmNotificationBody(
            item.text,
            item.dueTime!,
          ),
          scheduledDate: scheduledDate,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              UserStorage.l10n.todoAlarmChannelName,
              channelDescription: UserStorage.l10n.todoAlarmChannelDescription,
              icon: 'ic_todo_notification',
              importance: Importance.high,
              priority: Priority.high,
              category: AndroidNotificationCategory.reminder,
              visibility: NotificationVisibility.private,
              actions: [
                AndroidNotificationAction(
                  'snooze',
                  UserStorage.l10n.todoAlarmSnoozeAction,
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  'complete',
                  UserStorage.l10n.todoAlarmCompleteAction,
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  'open',
                  UserStorage.l10n.todoAlarmOpenAction,
                  showsUserInterface: true,
                ),
              ],
            ),
          ),
          androidScheduleMode: scheduleMode,
          payload: '$_payloadPrefix${item.id}',
        );
      }
      if (observationsChanged) {
        await _persistObservations();
      }
      return status;
    } catch (error, stackTrace) {
      _logger.warning('Could not synchronize Todo alarms', error, stackTrace);
      return TodoAlarmStatus.unavailable;
    }
  }

  Future<List<ActiveNotification>> _readActiveChannelNotifications() async {
    try {
      final active = await _backend.getActiveNotifications();
      return [
        for (final notification in active)
          if (notification.channelId == _channelId) notification,
      ];
    } catch (error, stackTrace) {
      _logger.fine(
        'Active Todo notifications unavailable',
        error,
        stackTrace,
      );
      return const [];
    }
  }

  Future<void> _ensureObservationsLoaded() async {
    if (_observationsLoaded) return;
    _observationsLoaded = true;
    try {
      final snapshot = await _observationStore.load();
      _pendingObservationDates.addAll(snapshot.pendingObservationDates);
      _recordedOccurrenceTimestamps
          .addAll(snapshot.recordedOccurrenceTimestamps);
      if (_pruneObservations(_now())) {
        await _persistObservations();
      }
    } catch (error, stackTrace) {
      _logger.fine(
        'Could not load persisted Todo alarm observations',
        error,
        stackTrace,
      );
    }
  }

  bool _pruneObservations(DateTime now) {
    final cutoff = now.toUtc().subtract(PersonaMetricsService.retentionWindow);
    final pendingBefore = _pendingObservationDates.length;
    final recordedBefore = _recordedOccurrenceTimestamps.length;
    _pendingObservationDates.removeWhere(
      (_, scheduledAt) => scheduledAt.toUtc().isBefore(cutoff),
    );
    _recordedOccurrenceTimestamps.removeWhere(
      (_, recordedAt) => recordedAt.toUtc().isBefore(cutoff),
    );
    if (_recordedOccurrenceTimestamps.length > _maxRecordedOccurrenceKeys) {
      final sorted = _recordedOccurrenceTimestamps.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      _recordedOccurrenceTimestamps
        ..clear()
        ..addEntries(sorted.take(_maxRecordedOccurrenceKeys));
    }
    return _pendingObservationDates.length != pendingBefore ||
        _recordedOccurrenceTimestamps.length != recordedBefore;
  }

  Future<void> _persistObservations() async {
    _pruneObservations(_now());
    try {
      await _observationStore.save(
        TodoAlarmObservationSnapshot(
          pendingObservationDates: Map.of(_pendingObservationDates),
          recordedOccurrenceTimestamps: Map.of(_recordedOccurrenceTimestamps),
        ),
      );
    } catch (error, stackTrace) {
      _logger.fine(
        'Could not persist Todo alarm observations',
        error,
        stackTrace,
      );
    }
  }

  Future<bool> _observeReminderDeliveries({
    required List<TodoItem> items,
    required Map<String, int> allIds,
    required List<PendingNotificationRequest> pending,
    required List<ActiveNotification> activeNotifications,
    required DateTime now,
  }) async {
    final metrics = _metricsService;
    if (metrics == null || _pendingObservationDates.isEmpty) return false;

    final itemsById = <String, TodoItem>{
      for (final item in items) item.id: item,
    };
    final pendingTaskIds = <String>{
      for (final request in pending)
        if (request.payload?.startsWith(_payloadPrefix) == true)
          request.payload!.substring(_payloadPrefix.length),
    };
    final activeCountByNotifId = <int, int>{};
    for (final notification in activeNotifications) {
      final id = notification.id;
      if (id != null) {
        activeCountByNotifId[id] = (activeCountByNotifId[id] ?? 0) + 1;
      }
    }

    var changed = false;
    final nowUtc = now.toUtc();
    for (final entry
        in _pendingObservationDates.entries.toList(growable: false)) {
      final taskId = entry.key;
      final scheduledAt = entry.value;
      if (nowUtc.isBefore(scheduledAt)) continue;

      final item = itemsById[taskId];
      if (item == null || item.done || item.isTombstoned) {
        if (_pendingObservationDates.remove(taskId) != null) {
          changed = true;
        }
        continue;
      }

      final notifId = allIds[taskId];
      final activeCount =
          notifId == null ? 0 : (activeCountByNotifId[notifId] ?? 0);
      final occurrenceKey =
          PersonaMetricsService.reminderOccurrenceKey(taskId, scheduledAt);

      if (activeCount > 0) {
        if (!_recordedOccurrenceTimestamps.containsKey(occurrenceKey)) {
          _recordedOccurrenceTimestamps[occurrenceKey] = nowUtc;
          changed = true;
          await metrics.recordReminderDelivery(
            taskId: taskId,
            scheduledAt: scheduledAt,
            observedAt: now,
            onTimeWindow: reminderOnTimeWindow,
          );
        }
        if (activeCount > 1) {
          for (var i = 1; i < activeCount; i++) {
            await metrics.recordReminderDelivery(
              taskId: taskId,
              scheduledAt: scheduledAt,
              observedAt: now,
              explicitStatus: ReminderDeliveryStatus.duplicate,
            );
          }
        }
        if (_pendingObservationDates.remove(taskId) != null) {
          changed = true;
        }
      } else if (!pendingTaskIds.contains(taskId) &&
          item.snoozedUntil == null &&
          nowUtc.difference(scheduledAt) >= reminderMissedThreshold) {
        if (!_recordedOccurrenceTimestamps.containsKey(occurrenceKey)) {
          _recordedOccurrenceTimestamps[occurrenceKey] = nowUtc;
          changed = true;
          await metrics.recordReminderDelivery(
            taskId: taskId,
            scheduledAt: scheduledAt,
            observedAt: now,
            explicitStatus: ReminderDeliveryStatus.missed,
          );
        }
        if (_pendingObservationDates.remove(taskId) != null) {
          changed = true;
        }
      }
    }
    return changed;
  }

  Future<ReminderPlatformFacts> inspect(Iterable<String> taskIds) async {
    if (!_backend.isSupported) return const ReminderPlatformFacts.unsupported();
    try {
      await initialize();
      final notifications = await _readBool(_backend.areNotificationsEnabled);
      final channel = await _readBool(
        () => _backend.channelEnabled(channelId: _channelId),
      );
      final exact = await _readBool(_backend.exactAlarmsEnabled);
      final pending = await _readPendingTaskIds();
      final active = await _readActiveTaskIds(taskIds);
      return ReminderPlatformFacts(
        supported: true,
        notificationsEnabled: notifications,
        channelEnabled: channel,
        exactAlarmsEnabled: exact,
        pendingTaskIds: pending.ids,
        pendingReadable: pending.readable,
        activeTaskIds: active.ids,
        activeReadable: active.readable,
      );
    } catch (error, stackTrace) {
      _logger.warning('Could not inspect Todo reminders', error, stackTrace);
      return const ReminderPlatformFacts(
        supported: true,
        notificationsEnabled: null,
        channelEnabled: null,
        exactAlarmsEnabled: null,
        pendingTaskIds: {},
        pendingReadable: false,
        activeTaskIds: {},
        activeReadable: false,
      );
    }
  }

  /// Posts a labeled synthetic notice. Does not create a task, sync, or ask
  /// for a permission.
  Future<ReminderTestResult> postTestReminder({
    required String title,
    required String body,
  }) async {
    final facts = await inspect(const []);
    if (!facts.supported) return ReminderTestResult.unsupported;
    if (facts.notificationsEnabled == null || facts.channelEnabled == null) {
      return ReminderTestResult.unverified;
    }
    if (facts.notificationsEnabled != true || facts.channelEnabled != true) {
      return ReminderTestResult.blocked;
    }
    try {
      await _backend.show(
        id: testNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            UserStorage.l10n.todoAlarmChannelName,
            channelDescription: UserStorage.l10n.todoAlarmChannelDescription,
            icon: 'ic_todo_notification',
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.private,
          ),
        ),
        payload: testPayload,
      );
      return ReminderTestResult.posted;
    } catch (error, stackTrace) {
      _logger.warning('Could not post the reminder test', error, stackTrace);
      return ReminderTestResult.unverified;
    }
  }

  Future<void> cancelTestReminder() async {
    if (!_backend.isSupported) return;
    try {
      await initialize();
      await _backend.cancel(id: testNotificationId);
    } catch (error, stackTrace) {
      _logger.warning('Could not cancel the reminder test', error, stackTrace);
    }
  }

  Future<bool?> _readBool(Future<bool?> Function() read) async {
    try {
      return await read();
    } catch (error, stackTrace) {
      _logger.fine('Reminder fact unavailable', error, stackTrace);
      return null;
    }
  }

  Future<({Set<String> ids, bool readable})> _readPendingTaskIds() async {
    try {
      final pending = await _backend.pendingNotificationRequests();
      return (
        readable: true,
        ids: {
          for (final request in pending)
            if (request.payload?.startsWith(_payloadPrefix) == true)
              request.payload!.substring(_payloadPrefix.length),
        },
      );
    } catch (error, stackTrace) {
      _logger.fine('Pending Todo alarms unavailable', error, stackTrace);
      return (ids: const <String>{}, readable: false);
    }
  }

  /// Returns task IDs currently present in the Android notification tray on
  /// [_channelId]. `getActiveNotifications` excludes dismissed or cancelled
  /// notifications, so absence only means not active in the tray right now.
  Future<({Set<String> ids, bool readable})> _readActiveTaskIds(
    Iterable<String> taskIds,
  ) async {
    try {
      final active = await _backend.getActiveNotifications();
      final onChannel = {
        for (final notification in active)
          if (notification.channelId == _channelId && notification.id != null)
            notification.id!,
      };
      final taskByNotification = notificationIdsForTaskIds(taskIds);
      return (
        readable: true,
        ids: {
          for (final entry in taskByNotification.entries)
            if (onChannel.contains(entry.value)) entry.key,
        },
      );
    } catch (error, stackTrace) {
      _logger.fine('Active Todo notifications unavailable', error, stackTrace);
      return (ids: const <String>{}, readable: false);
    }
  }

  void _dispatchAction(NotificationResponse response) {
    final handler = _actionHandler;
    if (handler != null) {
      unawaited(Future.sync(() => handler(response)).catchError(
        (Object error, StackTrace stackTrace) {
          _logger.warning(
              'Could not handle Todo alarm action', error, stackTrace);
        },
      ));
    }
  }

  bool _hasNotificationPermission(TodoAlarmStatus status) =>
      status == TodoAlarmStatus.ready ||
      status == TodoAlarmStatus.exactAlarmsDenied;

  bool _hasExactAlarmPermission(TodoAlarmStatus status) =>
      status == TodoAlarmStatus.ready ||
      status == TodoAlarmStatus.notificationsDenied;

  static Map<String, int> notificationIdsForTaskIds(Iterable<String> taskIds) {
    final ids = taskIds.toSet().toList()..sort();
    final used = <int>{};
    final result = <String, int>{};
    for (final id in ids) {
      var candidate = deterministicNotificationId(id);
      while (!used.add(candidate)) {
        candidate = candidate == _notificationIdBase + _notificationIdRange - 1
            ? _notificationIdBase
            : candidate + 1;
      }
      result[id] = candidate;
    }
    return result;
  }

  static int deterministicNotificationId(String taskId) {
    var hash = 0x811c9dc5;
    for (final unit in 'todo:$taskId'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return _notificationIdBase + hash % _notificationIdRange;
  }
}
