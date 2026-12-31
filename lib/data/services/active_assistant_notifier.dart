import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/active_assistant_notices.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ActiveAssistantNotificationAction {
  const ActiveAssistantNotificationAction({
    required this.id,
    required this.label,
  });

  final String id;
  final String label;
}

abstract class ActiveAssistantNotificationBackend {
  Future<bool> notificationsEnabled();

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelName,
    List<ActiveAssistantNotificationAction> actions = const [],
  });

  Future<void> cancel({required int id});

  Future<void> requestPermission();

  Future<void> openSettings();
}

abstract class ActiveAssistantPostedStore {
  Future<Set<String>> read();

  Future<void> write(Set<String> keys);

  Future<bool> wasPermissionAsked();

  Future<void> markPermissionAsked();
}

class ActiveAssistantLaunchRequest {
  const ActiveAssistantLaunchRequest(this.payload);

  final String payload;
}

class ActiveAssistantLaunch {
  ActiveAssistantLaunch._();

  static final pending = ValueNotifier<ActiveAssistantLaunchRequest?>(null);

  static void ask(String payload) {
    pending.value = ActiveAssistantLaunchRequest(payload);
  }

  /// One tap, one open. A second read before the next [ask] returns null.
  static String? take() {
    final payload = pending.value?.payload;
    if (payload == null) return null;
    pending.value = null;
    return payload;
  }
}

/// Coordinates notification intents between the platform response handler,
/// `MainScreen` (which enforces app lock and avoids duplicate `/todo` routes),
/// and `TodoScreen` / `TodoViewModel`.
class TodoNotificationLaunch {
  TodoNotificationLaunch._();

  static final List<TodoNotificationIntent> _pendingQueue = [];
  static final pendingRevision = ValueNotifier<int>(0);
  static final pendingScreenTarget = ValueNotifier<TodoNotificationIntent?>(
    null,
  );
  static final mutationRevision = ValueNotifier<int>(0);

  static bool get hasPending => _pendingQueue.isNotEmpty;

  static void enqueue(TodoNotificationIntent intent) {
    _pendingQueue.add(intent);
    pendingRevision.value++;
  }

  static TodoNotificationIntent? takeNext() {
    if (_pendingQueue.isEmpty) return null;
    return _pendingQueue.removeAt(0);
  }

  static void askScreenTarget(TodoNotificationIntent intent) {
    pendingScreenTarget.value = intent;
  }

  /// One tap, one open. A second read before the next [askScreenTarget]
  /// returns null.
  static TodoNotificationIntent? takeScreenTarget() {
    final intent = pendingScreenTarget.value;
    if (intent == null) return null;
    pendingScreenTarget.value = null;
    return intent;
  }

  static void notifyMutation() {
    mutationRevision.value++;
  }

  @visibleForTesting
  static void resetForTesting() {
    _pendingQueue.clear();
    pendingScreenTarget.value = null;
  }
}

class ActiveAssistantNotifier {
  ActiveAssistantNotifier({
    required ActiveAssistantNotificationBackend backend,
    required ActiveAssistantPostedStore posted,
    required bool enabled,
  })  : _backend = backend,
        _posted = posted,
        _enabled = enabled;

  static final ActiveAssistantNotifier instance = ActiveAssistantNotifier(
    backend: _PluginActiveAssistantBackend(),
    posted: _PrefsPostedStore(),
    enabled: Platform.isAndroid,
  );

  final ActiveAssistantNotificationBackend _backend;
  final ActiveAssistantPostedStore _posted;
  final bool _enabled;
  final _logger = getLogger('ActiveAssistantNotifier');

  Future<void> publish(
    ActiveAssistantState state, {
    required DateTime now,
  }) async {
    if (!_enabled) return;
    try {
      final already = await _posted.read();
      final notices = ActiveAssistantNotices.plan(
        state: state,
        now: now,
        alreadyPosted: already,
      );
      if (notices.isEmpty) return;
      if (!await _backend.notificationsEnabled()) return;
      final l10n = UserStorage.l10n;
      final shown = <String>{};
      for (final notice in notices) {
        final text = _text(notice, l10n);
        if (text.title.isEmpty || text.body.isEmpty) continue;
        await _backend.show(
          id: _noticeId(notice.dedupKey),
          title: text.title,
          body: text.body,
          payload: notice.payload,
          channelName: l10n.activeAssistantTitle,
          actions: _actions(notice, l10n),
        );
        shown.add(notice.dedupKey);
      }
      if (shown.isEmpty) return;
      final kept = [...already, ...shown];
      final tail = kept.length > 200 ? kept.sublist(kept.length - 200) : kept;
      await _posted.write(tail.toSet());
    } catch (error, stack) {
      _logger.warning('Active assistant notice failed', error, stack);
    }
  }

  /// Loads tasks in the background isolate and publishes the current window.
  static Future<bool> publishLoaded() async {
    if (!instance._enabled) return true;
    try {
      await UserStorage.initL10n();
      final router = MemexRouter();
      await router.ensureInitialized();
      final result = await router.loadTodos();
      final items = result.when(
        onOk: (value) => value,
        onError: (_, __) => const <TodoItem>[],
      );
      final state = await ActiveAssistantService.instance.buildState(items);
      await instance.publish(state, now: DateTime.now());
      return true;
    } catch (error, stack) {
      getLogger('ActiveAssistantNotifier')
          .warning('Background assistant notice failed', error, stack);
      return true;
    } finally {
      await ActiveAssistantService.instance.scheduleNextBriefing();
    }
  }

  /// The first tap asks for permission once. Later taps only open settings.
  Future<void> openNotificationSettings() async {
    if (!_enabled) return;
    try {
      final asked = await _posted.wasPermissionAsked();
      if (!asked) {
        await _posted.markPermissionAsked();
        await _backend.requestPermission();
        return;
      }
      await _backend.openSettings();
    } catch (error, stack) {
      _logger.warning('Notification settings failed', error, stack);
    }
  }

  Future<void> cancelTaskNotice(String taskId) async {
    if (!_enabled || taskId.isEmpty) return;
    try {
      await _backend.cancel(id: _noticeId('stalled:$taskId'));
    } catch (error, stack) {
      _logger.warning('Active assistant notice cancel failed', error, stack);
    }
  }

  static List<ActiveAssistantNotificationAction> _actions(
    ActiveAssistantNotice notice,
    AppLocalizations l10n,
  ) {
    return switch (notice.kind) {
      ActiveAssistantNoticeKind.stalledOne => [
          ActiveAssistantNotificationAction(
            id: 'complete',
            label: l10n.todoAlarmCompleteAction,
          ),
          ActiveAssistantNotificationAction(
            id: 'edit',
            label: l10n.activeAssistantEditAction,
          ),
        ],
      ActiveAssistantNoticeKind.briefingMorning ||
      ActiveAssistantNoticeKind.briefingAfternoon ||
      ActiveAssistantNoticeKind.stalledMany ||
      ActiveAssistantNoticeKind.suggestion =>
        const [],
    };
  }

  static _NoticeText _text(
      ActiveAssistantNotice notice, AppLocalizations l10n) {
    return switch (notice.kind) {
      ActiveAssistantNoticeKind.briefingMorning => _NoticeText(
          l10n.activeAssistantMorningBriefing,
          notice.body,
        ),
      ActiveAssistantNoticeKind.briefingAfternoon => _NoticeText(
          l10n.activeAssistantAfternoonBriefing,
          notice.body,
        ),
      ActiveAssistantNoticeKind.stalledOne => _NoticeText(
          notice.title,
          l10n.activeAssistantStalledDays(notice.count),
        ),
      ActiveAssistantNoticeKind.stalledMany => _NoticeText(
          l10n.activeAssistantStalledMany(notice.count),
          notice.body,
        ),
      ActiveAssistantNoticeKind.suggestion => _NoticeText(
          notice.title,
          notice.body,
        ),
    };
  }
}

class _NoticeText {
  const _NoticeText(this.title, this.body);

  final String title;
  final String body;
}

int _noticeId(String key) {
  var hash = 2166136261;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return 2100000000 + (hash % 10000000);
}

class _PrefsPostedStore implements ActiveAssistantPostedStore {
  static const _keys = 'active_assistant_posted_notices';
  static const _asked = 'active_assistant_notification_permission_asked';

  @override
  Future<Set<String>> read() async {
    final prefs = await SharedPreferences.getInstance();
    // The background worker posts from another isolate with its own cache.
    await prefs.reload();
    final raw = prefs.getString(_keys);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! List) return {};
    return {
      for (final item in decoded)
        if (item is String) item
    };
  }

  @override
  Future<void> write(Set<String> keys) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keys, jsonEncode(keys.toList()));
  }

  @override
  Future<bool> wasPermissionAsked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_asked) ?? false;
  }

  @override
  Future<void> markPermissionAsked() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_asked, true);
  }
}

class _PluginActiveAssistantBackend
    implements ActiveAssistantNotificationBackend {
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _ensureReady() async {
    if (_ready) return;
    // TodoAlarmService registers the app's response callback on the shared
    // Android plugin; re-initializing without it would clear that handler.
    if (!TodoAlarmService.instance.isInitialized) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_todo_notification'),
        ),
      );
    }
    _ready = true;
  }

  @override
  Future<bool> notificationsEnabled() async {
    await _ensureReady();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelName,
    List<ActiveAssistantNotificationAction> actions = const [],
  }) async {
    await _ensureReady();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'active_assistant',
          channelName,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          visibility: NotificationVisibility.secret,
          category: AndroidNotificationCategory.reminder,
          actions: [
            for (final action in actions)
              AndroidNotificationAction(
                action.id,
                action.label,
                showsUserInterface: true,
              ),
          ],
        ),
      ),
      payload: payload,
    );
  }

  @override
  Future<void> cancel({required int id}) async {
    await _ensureReady();
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> requestPermission() async {
    await _ensureReady();
    await _android?.requestNotificationsPermission();
  }

  @override
  Future<void> openSettings() async {
    await _ensureReady();
    await _android?.openAppNotificationSettings();
  }
}
