import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

/// Platform notification contract for persona messages (daily and initiative).
abstract class PersonaDailyNotificationBackend {
  Future<PersonaDailyNotificationStatus> readStatus();
  Future<bool?> requestPermission();
  Future<bool?> openAppNotificationSettings();
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  });
}

enum PersonaNotificationOutcome {
  posted,
  suppressedForeground,
  suppressedUnsupportedPlatform,
  failed,
}

typedef PersonaNotificationShowHandler = Future<void> Function({
  required int id,
  required String title,
  required String body,
  required NotificationDetails notificationDetails,
  required String payload,
});

typedef PersonaNotificationShower = PersonaNotificationShowHandler;

/// Shared privacy-safe Android notifier for all persona outreach (initiative
/// and daily messages). Always uses [NotificationVisibility.private] and
/// neutral lock-screen copy—never raw message text or note excerpts.
class PersonaMessageNotifier implements PersonaDailyNotificationBackend {
  PersonaMessageNotifier._({
    FlutterLocalNotificationsPlugin? plugin,
    bool Function()? isAndroid,
    AppLifecycleState? Function()? lifecycleStateProvider,
    bool Function()? isPluginInitialized,
    String Function()? neutralBodyProvider,
    String Function()? channelNameProvider,
    DateTime Function()? clock,
    PersonaNotificationShowHandler? showHandler,
    Future<PersonaDailyNotificationStatus> Function()? statusReader,
    Future<bool?> Function()? areNotificationsEnabled,
    Future<List<AndroidNotificationChannel>?> Function()?
        getNotificationChannels,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _isAndroid = isAndroid ?? (() => Platform.isAndroid),
        _lifecycleStateProvider =
            lifecycleStateProvider ?? _defaultLifecycleState,
        _isPluginInitialized = isPluginInitialized ??
            (() => TodoAlarmService.instance.isInitialized),
        _neutralBodyProvider = neutralBodyProvider ?? _defaultNeutralBody,
        _channelNameProvider = channelNameProvider ?? _defaultChannelName,
        _clock = clock ?? DateTime.now,
        _showHandler = showHandler,
        _statusReader = statusReader,
        _areNotificationsEnabled = areNotificationsEnabled,
        _getNotificationChannels = getNotificationChannels;

  @visibleForTesting
  factory PersonaMessageNotifier.forTesting({
    FlutterLocalNotificationsPlugin? plugin,
    bool Function()? isAndroid,
    AppLifecycleState? Function()? lifecycleStateProvider,
    AppLifecycleState? Function()? lifecycleState,
    bool Function()? isPluginInitialized,
    String Function()? neutralBodyProvider,
    String Function()? channelNameProvider,
    DateTime Function()? clock,
    PersonaNotificationShowHandler? showHandler,
    PersonaNotificationShower? showNotification,
    Future<PersonaDailyNotificationStatus> Function()? statusReader,
    Future<bool?> Function()? areNotificationsEnabled,
    Future<List<AndroidNotificationChannel>?> Function()?
        getNotificationChannels,
  }) =>
      PersonaMessageNotifier._(
        plugin: plugin,
        isAndroid: isAndroid,
        lifecycleStateProvider: lifecycleStateProvider ?? lifecycleState,
        isPluginInitialized: isPluginInitialized,
        neutralBodyProvider: neutralBodyProvider,
        channelNameProvider: channelNameProvider,
        clock: clock,
        showHandler: showHandler ?? showNotification,
        statusReader: statusReader,
        areNotificationsEnabled: areNotificationsEnabled,
        getNotificationChannels: getNotificationChannels,
      );

  static final PersonaMessageNotifier instance = PersonaMessageNotifier._();

  static const String channelId = 'persona_messages';

  final FlutterLocalNotificationsPlugin _plugin;
  final bool Function() _isAndroid;
  final AppLifecycleState? Function() _lifecycleStateProvider;
  final bool Function() _isPluginInitialized;
  final String Function() _neutralBodyProvider;
  final String Function() _channelNameProvider;
  final DateTime Function() _clock;
  final PersonaNotificationShowHandler? _showHandler;
  final Future<PersonaDailyNotificationStatus> Function()? _statusReader;
  final Future<bool?> Function()? _areNotificationsEnabled;
  final Future<List<AndroidNotificationChannel>?> Function()?
      _getNotificationChannels;
  final _logger = getLogger('PersonaMessageNotifier');
  var _ready = false;

  static AppLifecycleState? _defaultLifecycleState() {
    try {
      return WidgetsBinding.instance.lifecycleState;
    } catch (_) {
      return null;
    }
  }

  static String _defaultNeutralBody() {
    try {
      return UserStorage.l10n.personaDailyNotificationNeutralBody;
    } catch (_) {
      return 'You have a new message';
    }
  }

  static String _defaultChannelName() {
    try {
      return UserStorage.l10n.personaMessagesChannelName;
    } catch (_) {
      return 'Persona messages';
    }
  }

  static String buildPayload({
    required String characterId,
    int? messageId,
  }) {
    if (messageId == null) return 'persona:$characterId';
    return 'persona:$characterId:$messageId';
  }

  static int notificationIdForCharacter(String characterId) {
    return 2000000000 + (characterId.hashCode.abs() % 100000000);
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> _ensureReady() async {
    if (_ready) return;
    if (!_isPluginInitialized()) {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_todo_notification'),
        ),
      );
    }
    _ready = true;
  }

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async {
    if (_statusReader != null) {
      return _statusReader();
    }
    if (!_isAndroid()) {
      return const PersonaDailyNotificationStatus(
        notificationsEnabled: false,
        channelEnabled: false,
        isSupported: false,
      );
    }
    if (_showHandler != null) {
      final appEnabled = _areNotificationsEnabled != null
          ? (await _areNotificationsEnabled() ?? false)
          : true;
      final channels = _getNotificationChannels != null
          ? await _getNotificationChannels()
          : null;
      var channelEnabled = true;
      if (channels != null) {
        for (final channel in channels) {
          if (channel.id == channelId) {
            channelEnabled = channel.importance != Importance.none;
            break;
          }
        }
      }
      return PersonaDailyNotificationStatus(
        notificationsEnabled: appEnabled,
        channelEnabled: channelEnabled,
      );
    }
    await _ensureReady();
    final android = _android;
    if (android == null) {
      return const PersonaDailyNotificationStatus(
        notificationsEnabled: false,
        channelEnabled: false,
        isSupported: false,
      );
    }
    final appEnabled = await (_areNotificationsEnabled != null
            ? _areNotificationsEnabled()
            : android.areNotificationsEnabled()) ??
        false;
    final channels = await (_getNotificationChannels != null
        ? _getNotificationChannels()
        : android.getNotificationChannels());
    var channelEnabled = true;
    if (channels != null) {
      for (final channel in channels) {
        if (channel.id == channelId) {
          channelEnabled = channel.importance != Importance.none;
          break;
        }
      }
    }
    return PersonaDailyNotificationStatus(
      notificationsEnabled: appEnabled,
      channelEnabled: channelEnabled,
    );
  }

  @override
  Future<bool?> requestPermission() async {
    if (!_isAndroid()) return false;
    await _ensureReady();
    return _android?.requestNotificationsPermission();
  }

  @override
  Future<bool?> openAppNotificationSettings() async {
    if (!_isAndroid()) return false;
    await _ensureReady();
    return _android?.openAppNotificationSettings();
  }

  /// Shows a privacy-safe Android notification when a persona initiates
  /// contact while the app is not in the foreground.
  ///
  /// Any [body] argument is intentionally ignored so raw message text is never
  /// shown on lock screens; neutral localized preview copy is always used.
  Future<PersonaNotificationOutcome> notify({
    required String characterId,
    required String characterName,
    String? body,
    int? messageId,
    String? avatarPath,
    DateTime? timestamp,
  }) async {
    if (!_isAndroid()) {
      return PersonaNotificationOutcome.suppressedUnsupportedPlatform;
    }
    // The chat already shows the message when the app is in front.
    if (_lifecycleStateProvider() == AppLifecycleState.resumed) {
      return PersonaNotificationOutcome.suppressedForeground;
    }
    try {
      final status = await readStatus();
      if (!status.canPost) {
        _logger.warning(
          'Persona notification blocked: enabled=${status.notificationsEnabled} '
          'channelEnabled=${status.channelEnabled}',
        );
        return PersonaNotificationOutcome.failed;
      }
      final posted = await showDailyNotification(
        id: notificationIdForCharacter(characterId),
        characterId: characterId,
        characterName: characterName,
        avatarPath: avatarPath,
        title: characterName,
        neutralBody: _neutralBodyProvider(),
        payload: buildPayload(characterId: characterId, messageId: messageId),
        channelName: _channelNameProvider(),
        timestamp: timestamp ?? _clock(),
      );
      return posted
          ? PersonaNotificationOutcome.posted
          : PersonaNotificationOutcome.failed;
    } catch (e, st) {
      _logger.warning('Persona notification failed', e, st);
      return PersonaNotificationOutcome.failed;
    }
  }

  @override
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  }) async {
    if (!_isAndroid()) return false;
    if (_showHandler == null) {
      await _ensureReady();
    }

    AndroidIcon<Object>? icon;
    if (avatarPath != null &&
        avatarPath.isNotEmpty &&
        File(avatarPath).existsSync()) {
      icon = BitmapFilePathAndroidIcon(avatarPath);
    }

    final person = Person(
      name: characterName,
      key: characterId,
      icon: icon,
    );

    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        visibility: NotificationVisibility.private,
        showWhen: true,
        category: AndroidNotificationCategory.message,
        styleInformation: MessagingStyleInformation(
          person,
          conversationTitle: characterName,
          messages: [
            Message(neutralBody, timestamp, person),
          ],
        ),
      ),
    );

    try {
      final handler = _showHandler;
      if (handler != null) {
        await handler(
          id: id,
          title: title,
          body: neutralBody,
          notificationDetails: notificationDetails,
          payload: payload,
        );
      } else {
        await _android?.createNotificationChannel(
          AndroidNotificationChannel(
            channelId,
            channelName,
            importance: Importance.defaultImportance,
            enableVibration: true,
            showBadge: true,
          ),
        );
        await _plugin.show(
          id: id,
          title: title,
          body: neutralBody,
          notificationDetails: notificationDetails,
          payload: payload,
        );
      }
      return true;
    } catch (e, st) {
      _logger.warning('Persona notification failed', e, st);
      return false;
    }
  }
}
