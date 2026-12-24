import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logging/logging.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/domain/models/todo_item.dart' show todoTimeZone;
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Notification permission state for daily journaling reminders.
enum JournalReminderPermissionStatus {
  granted,
  denied,
  unknown,
}

/// Platform backend abstraction so [JournalReminderService] can be unit-tested
/// without touching platform notification plugins.
abstract interface class JournalReminderNotificationBackend {
  Future<bool?> areNotificationsEnabled();
  Future<bool?> requestNotificationsPermission();
  Future<bool?> openAppNotificationSettings();
  Future<void> cancel({required int id});
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required DateTimeComponents matchDateTimeComponents,
    required String payload,
  });
}

class _PluginJournalReminderBackend
    implements JournalReminderNotificationBackend {
  _PluginJournalReminderBackend([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  @override
  Future<bool?> areNotificationsEnabled() async {
    if (Platform.isAndroid) {
      return _android?.areNotificationsEnabled();
    }
    if (Platform.isIOS) {
      final perms = await _ios?.checkPermissions();
      return perms?.isEnabled;
    }
    return true;
  }

  @override
  Future<bool?> requestNotificationsPermission() async {
    if (Platform.isAndroid) {
      return _android?.requestNotificationsPermission();
    }
    if (Platform.isIOS) {
      return _ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
    return true;
  }

  @override
  Future<bool?> openAppNotificationSettings() async {
    if (Platform.isAndroid) {
      return _android?.openAppNotificationSettings();
    }
    return null;
  }

  @override
  Future<void> cancel({required int id}) => _plugin.cancel(id: id);

  @override
  Future<void> zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    required DateTimeComponents matchDateTimeComponents,
    required String payload,
  }) =>
      _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: androidScheduleMode,
        matchDateTimeComponents: matchDateTimeComponents,
        payload: payload,
      );
}

/// Manages scheduled local daily journaling reminders.
///
/// Uses a dedicated Android channel (`journal_daily_reminder`) and reserved
/// notification IDs (`91001..91007`, one per ISO weekday 1..7) completely
/// disjoint from `TodoAlarmService` (`1000000000..1999999999`),
/// `Esp32MqttAgentAlerts` (`1900000001`), and `PersonaDailyMessageService`
/// (`2000000007`).
class JournalReminderService {
  JournalReminderService._({
    JournalReminderNotificationBackend? backend,
    DateTime Function()? now,
    Future<SharedPreferences> Function()? getPrefs,
  })  : _backend = backend ?? _PluginJournalReminderBackend(),
        _now = now ?? DateTime.now,
        _getPrefs = getPrefs ?? SharedPreferences.getInstance;

  @visibleForTesting
  JournalReminderService.forTesting({
    required JournalReminderNotificationBackend backend,
    DateTime Function()? now,
    Future<SharedPreferences> Function()? getPrefs,
  }) : this._(
          backend: backend,
          now: now,
          getPrefs: getPrefs,
        );

  static final JournalReminderService instance = JournalReminderService._();

  static const String storageKey = 'journal_reminder_settings_v1';
  static const String channelId = 'journal_daily_reminder';
  static const String payloadNewEntry = 'journal_reminder:new_entry';

  /// Reserved notification ID range: `91001..91007` (Mon..Sun).
  static const int notificationIdBase = 91000;

  static int notificationIdForWeekday(int weekday) {
    assert(weekday >= 1 && weekday <= 7);
    return notificationIdBase + weekday;
  }

  final JournalReminderNotificationBackend _backend;
  final DateTime Function() _now;
  final Future<SharedPreferences> Function() _getPrefs;
  final Logger _logger = getLogger('JournalReminderService');
  bool _timeZoneInitialized = false;

  void _ensureTimeZoneInitialized() {
    if (_timeZoneInitialized) return;
    tzdata.initializeTimeZones();
    _timeZoneInitialized = true;
  }

  /// Loads persisted settings from SharedPreferences.
  Future<JournalReminderSettings> loadSettings() async {
    final prefs = await _getPrefs();
    return JournalReminderSettings.fromJsonString(prefs.getString(storageKey));
  }

  /// Persists settings and synchronizes scheduled local notifications.
  Future<void> saveAndSync(JournalReminderSettings settings) async {
    final prefs = await _getPrefs();
    await prefs.setString(storageKey, settings.toJsonString());
    await syncSchedule(settings);
  }

  /// Checks whether system notifications are currently enabled for this app.
  Future<JournalReminderPermissionStatus> checkPermissionStatus() async {
    try {
      final enabled = await _backend.areNotificationsEnabled();
      if (enabled == true) return JournalReminderPermissionStatus.granted;
      if (enabled == false) return JournalReminderPermissionStatus.denied;
      return JournalReminderPermissionStatus.unknown;
    } catch (e, st) {
      _logger.warning('Could not check notification permission status', e, st);
      return JournalReminderPermissionStatus.unknown;
    }
  }

  /// Requests system notification permission when supported.
  Future<JournalReminderPermissionStatus> requestPermission() async {
    try {
      final granted = await _backend.requestNotificationsPermission();
      if (granted == true) return JournalReminderPermissionStatus.granted;
      if (granted == false) return JournalReminderPermissionStatus.denied;
      return await checkPermissionStatus();
    } catch (e, st) {
      _logger.warning('Could not request notification permission', e, st);
      return JournalReminderPermissionStatus.unknown;
    }
  }

  /// Opens the platform app notification settings screen when supported.
  Future<bool> openSystemSettings() async {
    try {
      return (await _backend.openAppNotificationSettings()) ?? false;
    } catch (e, st) {
      _logger.warning('Could not open app notification settings', e, st);
      return false;
    }
  }

  /// Cancels all 7 weekday reminder notifications.
  Future<void> cancelAll() async {
    for (var weekday = 1; weekday <= 7; weekday++) {
      await _backend.cancel(id: notificationIdForWeekday(weekday));
    }
  }

  /// Synchronizes scheduled weekly notifications to match [settings].
  Future<void> syncSchedule(JournalReminderSettings settings) async {
    await cancelAll();
    if (!settings.enabled) return;

    final days = settings.normalizedWeekdays;
    if (days.isEmpty) return;

    _ensureTimeZoneInitialized();

    final l10n = UserStorage.l10n;
    final trimmedPrompt = settings.customPrompt.trim();
    final title = l10n.journalReminderDefaultNotificationTitle;
    final body = trimmedPrompt.isNotEmpty
        ? trimmedPrompt
        : l10n.journalReminderDefaultNotificationBody;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        l10n.journalReminderChannelName,
        channelDescription: l10n.journalReminderChannelDescription,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.private,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: false,
        presentSound: true,
      ),
    );

    final referenceNow = _now();
    for (final weekday in days) {
      final scheduledDate = nextInstanceOfWeekdayAndTime(
        now: referenceNow,
        weekday: weekday,
        hour: settings.hour,
        minute: settings.minute,
      );
      await _backend.zonedSchedule(
        id: notificationIdForWeekday(weekday),
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: payloadNewEntry,
      );
    }
  }

  /// Computes the next local [tz.TZDateTime] matching [weekday] (1..7),
  /// [hour], and [minute] strictly after [now].
  @visibleForTesting
  tz.TZDateTime nextInstanceOfWeekdayAndTime({
    required DateTime now,
    required int weekday,
    required int hour,
    required int minute,
  }) {
    _ensureTimeZoneInitialized();
    // `tz.local` is UTC here: the app never sets it. Use the same zone as the
    // Todo alarms so the reminder fires at the time the user picked.
    final location = tz.getLocation(todoTimeZone);
    final localNow = tz.TZDateTime.from(now, location);
    var candidate = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );
    var daysUntil = (weekday - candidate.weekday) % 7;
    if (daysUntil < 0) daysUntil += 7;
    candidate = candidate.add(Duration(days: daysUntil));
    if (!candidate.isAfter(localNow)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }
}
