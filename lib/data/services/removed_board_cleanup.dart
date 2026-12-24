import 'package:memex/utils/logger.dart';
import 'package:memex/utils/secret_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keystore entries left by the removed ESP32-S3 board (BLE, then MQTT).
const List<String> kRemovedBoardSecretKeys = [
  'esp32_mqtt_pairing_v1',
  'esp32_ble_key_v1',
];

/// Preferences left by the removed ESP32-S3 board.
const List<String> kRemovedBoardPrefsKeys = [
  'esp32_ble_allowed_apps',
  'esp32_ble_legacy_cleaned_v1',
  'esp32_mqtt_task_meta_v1',
  'esp32_pending_sync_tasks',
];

const String kRemovedBoardCleanedPrefsKey = 'removed_board_cleaned_v1';

/// Deletes exactly the keys above, once. Never throws: if anything fails,
/// nothing is marked as done and the next app start tries again.
Future<void> cleanRemovedBoardData({
  Future<void> Function(String key) deleteSecret = SecretStorage.delete,
  Future<SharedPreferences> Function() prefsProvider =
      SharedPreferences.getInstance,
}) async {
  try {
    final prefs = await prefsProvider();
    if (prefs.getBool(kRemovedBoardCleanedPrefsKey) ?? false) return;
    for (final key in kRemovedBoardSecretKeys) {
      await deleteSecret(key);
    }
    for (final key in kRemovedBoardPrefsKeys) {
      await prefs.remove(key);
    }
    await prefs.setBool(kRemovedBoardCleanedPrefsKey, true);
  } catch (error) {
    getLogger('RemovedBoardCleanup').warning(
      'Cleanup failed, will retry on next start (${error.runtimeType})',
    );
  }
}
