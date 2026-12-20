import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:memex/utils/logger.dart';

enum PersonaNotificationOutcome {
  posted,
  suppressedForeground,
  suppressedUnsupportedPlatform,
  failed,
}

typedef PersonaNotificationShower = Future<void> Function({
  required int id,
  required String title,
  required String body,
  required NotificationDetails notificationDetails,
  required String payload,
});

/// Shows a system notification when a persona starts contact on her own.
/// The plugin is already initialized by TodoAlarmService (same singleton).
class PersonaMessageNotifier {
  PersonaMessageNotifier._({
    bool Function()? isAndroid,
    AppLifecycleState? Function()? lifecycleState,
    PersonaNotificationShower? showNotification,
    Future<bool?> Function()? areNotificationsEnabled,
    Future<List<AndroidNotificationChannel>?> Function()?
        getNotificationChannels,
  })  : _isAndroid = isAndroid ?? (() => Platform.isAndroid),
        _lifecycleState =
            lifecycleState ?? (() => WidgetsBinding.instance.lifecycleState),
        _showNotification = showNotification,
        _areNotificationsEnabled = areNotificationsEnabled,
        _getNotificationChannels = getNotificationChannels;

  static final PersonaMessageNotifier instance = PersonaMessageNotifier._();

  @visibleForTesting
  factory PersonaMessageNotifier.forTesting({
    required bool Function() isAndroid,
    required AppLifecycleState? Function() lifecycleState,
    required PersonaNotificationShower showNotification,
    Future<bool?> Function()? areNotificationsEnabled,
    Future<List<AndroidNotificationChannel>?> Function()?
        getNotificationChannels,
  }) {
    return PersonaMessageNotifier._(
      isAndroid: isAndroid,
      lifecycleState: lifecycleState,
      showNotification: showNotification,
      areNotificationsEnabled: areNotificationsEnabled,
      getNotificationChannels: getNotificationChannels,
    );
  }

  static const channelId = 'persona_messages';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _logger = getLogger('PersonaMessageNotifier');
  final bool Function() _isAndroid;
  final AppLifecycleState? Function() _lifecycleState;
  final PersonaNotificationShower? _showNotification;
  final Future<bool?> Function()? _areNotificationsEnabled;
  final Future<List<AndroidNotificationChannel>?> Function()?
      _getNotificationChannels;

  Future<PersonaNotificationOutcome> notify({
    required String characterId,
    required String characterName,
    required String body,
  }) async {
    if (!_isAndroid()) {
      return PersonaNotificationOutcome.suppressedUnsupportedPlatform;
    }
    // The chat already shows the message when the app is in front.
    if (_lifecycleState() == AppLifecycleState.resumed) {
      return PersonaNotificationOutcome.suppressedForeground;
    }
    try {
      final show = _showNotification;
      final android = show == null
          ? _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          : null;
      final enabled = await (_areNotificationsEnabled != null
          ? _areNotificationsEnabled.call()
          : android?.areNotificationsEnabled());
      if (enabled == false) {
        _logger.warning('Persona notification blocked: notifications disabled');
        return PersonaNotificationOutcome.failed;
      }
      final channels = await (_getNotificationChannels != null
          ? _getNotificationChannels.call()
          : android?.getNotificationChannels());
      if (channels != null) {
        for (final channel in channels) {
          if (channel.id == channelId &&
              channel.importance == Importance.none) {
            _logger.warning(
              'Persona notification blocked: channel $channelId disabled',
            );
            return PersonaNotificationOutcome.failed;
          }
        }
      }
      final notificationId = 2000000000 + (characterId.hashCode.abs() % 100000000);
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Persona messages',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
        ),
      );
      final payload = 'persona:$characterId';
      if (show != null) {
        await show(
          id: notificationId,
          title: characterName,
          body: body,
          notificationDetails: details,
          payload: payload,
        );
      } else {
        await _plugin.show(
          id: notificationId,
          title: characterName,
          body: body,
          notificationDetails: details,
          payload: payload,
        );
      }
      return PersonaNotificationOutcome.posted;
    } catch (e, st) {
      _logger.warning('Persona notification failed', e, st);
      return PersonaNotificationOutcome.failed;
    }
  }
}
