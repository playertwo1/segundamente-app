import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:memex/data/services/avatar_media_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/db/app_database.dart' show PersonaChatMessage;
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/persona_notification_text.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

/// Platform notification contract for persona messages (daily and initiative).
abstract class PersonaDailyNotificationBackend {
  Future<PersonaDailyNotificationStatus> readStatus();
  Future<bool?> requestPermission();
  Future<bool?> openAppNotificationSettings();

  /// [messageId] is the chat message to show. [neutralBody] is only the
  /// fallback for when there is no message or it cannot be read.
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
    String? userId,
    int? messageId,
  });
}

/// Latest chat messages of a persona, in any order.
typedef PersonaNotificationConversationLoader = Future<List<PersonaChatMessage>>
    Function(
  String characterId,
  String? userId,
);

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

/// Shared Android notifier for all persona outreach (initiative and daily
/// messages). Shows the message and the recent conversation (D-096).
/// [NotificationVisibility.private] leaves the lock screen to the phone's own
/// setting for sensitive content. Message text never goes to the logs.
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
    PersonaNotificationConversationLoader? conversationLoader,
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
        _getNotificationChannels = getNotificationChannels,
        _conversationLoader = conversationLoader ?? _defaultConversationLoader;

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
    PersonaNotificationConversationLoader? conversationLoader,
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
        conversationLoader: conversationLoader,
      );

  static final PersonaMessageNotifier instance = PersonaMessageNotifier._();

  static const String channelId = 'persona_messages';

  static const int _maxConversationMessages = 6;
  static const Duration _conversationWindow = Duration(hours: 24);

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
  final PersonaNotificationConversationLoader _conversationLoader;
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

  static Future<List<PersonaChatMessage>> _defaultConversationLoader(
    String characterId,
    String? userId,
  ) =>
      PersonaChatService.instance.getMessages(
        characterId,
        limit: _maxConversationMessages,
        userId: userId,
      );

  static String _defaultUserLabel() {
    try {
      return UserStorage.l10n.youLabel;
    } catch (_) {
      return 'You';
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

  /// Shows an Android notification when a persona initiates contact while the
  /// app is not in the foreground.
  ///
  /// With [messageId], the message and the recent conversation come from the
  /// chat history; otherwise [body] is shown.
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
        neutralBody: _bodyOrNeutral(body),
        payload: buildPayload(characterId: characterId, messageId: messageId),
        channelName: _channelNameProvider(),
        timestamp: timestamp ?? _clock(),
        messageId: messageId,
      );
      return posted
          ? PersonaNotificationOutcome.posted
          : PersonaNotificationOutcome.failed;
    } catch (e, st) {
      _logger.warning('Persona notification failed', e, st);
      return PersonaNotificationOutcome.failed;
    }
  }

  String _bodyOrNeutral(String? body) {
    final text = PersonaNotificationText.fromMessage(body ?? '');
    return text.isEmpty ? _neutralBodyProvider() : text;
  }

  /// The conversation up to now, oldest first and ending in persona lines.
  /// Empty when [messageId] is not in the loaded history, so a message from
  /// another conversation is never shown.
  Future<List<Message>> _loadConversation({
    required String characterId,
    required String? userId,
    required int? messageId,
    required Person persona,
  }) async {
    if (messageId == null) return const [];
    try {
      final loaded = [...await _conversationLoader(characterId, userId)]
        ..sort((a, b) => a.id.compareTo(b.id));
      final index = loaded.indexWhere(
        (m) => m.id == messageId && m.isFromCharacter,
      );
      if (index < 0) return const [];
      final since = loaded[index].timestamp.subtract(_conversationWindow);
      final messages = <Message>[
        for (final m in loaded)
          if (m.messageType != PersonaChatMessageTypes.action &&
              !m.timestamp.isBefore(since))
            if (PersonaNotificationText.fromMessage(m.content) case final text
                when text.isNotEmpty)
              // No person means the phone's owner.
              Message(text, m.timestamp, m.isFromCharacter ? persona : null),
      ];
      if (messages.isEmpty || messages.last.person == null) return const [];
      return messages;
    } catch (e, st) {
      _logger.warning('Persona notification conversation unavailable', e, st);
      return const [];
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
    String? userId,
    int? messageId,
  }) async {
    if (!_isAndroid()) return false;
    if (_showHandler == null) {
      await _ensureReady();
    }

    AndroidIcon<Object>? icon;
    if (AvatarMediaService.isBundledAsset(avatarPath)) {
      icon = FlutterBitmapAssetAndroidIcon(
        AvatarMediaService.bundledAssetKey(avatarPath!),
      );
    } else if (avatarPath != null &&
        avatarPath.isNotEmpty &&
        File(avatarPath).existsSync()) {
      icon = BitmapFilePathAndroidIcon(avatarPath);
    }

    final person = Person(
      name: characterName,
      key: characterId,
      icon: icon,
    );

    final conversation = await _loadConversation(
      characterId: characterId,
      userId: userId,
      messageId: messageId,
      persona: person,
    );
    final messages = conversation.isEmpty
        ? [Message(neutralBody, timestamp, person)]
        : conversation;
    final body = messages.last.text;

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
          Person(name: _defaultUserLabel(), key: 'local_user'),
          conversationTitle: characterName,
          messages: messages,
        ),
      ),
    );

    try {
      final handler = _showHandler;
      if (handler != null) {
        await handler(
          id: id,
          title: title,
          body: body,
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
          body: body,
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
