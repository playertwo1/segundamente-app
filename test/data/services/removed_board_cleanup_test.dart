import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/removed_board_cleanup.dart';
import 'package:memex/utils/secret_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Literal on purpose: these are the names already stored on devices.
  const secretKeys = ['esp32_mqtt_pairing_v1', 'esp32_ble_key_v1'];
  const prefsKeys = [
    'esp32_ble_allowed_apps',
    'esp32_ble_legacy_cleaned_v1',
    'esp32_mqtt_task_meta_v1',
    'esp32_pending_sync_tasks',
  ];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      for (final key in secretKeys) key: 'board',
      'lumen_sync_token': 'other',
    });
    SharedPreferences.setMockInitialValues({
      'esp32_ble_allowed_apps': <String>['call'],
      'esp32_ble_legacy_cleaned_v1': true,
      'esp32_mqtt_task_meta_v1': '{}',
      'esp32_pending_sync_tasks': '[]',
      'language': 'pt',
    });
  });

  Future<void> expectBoardDataGone() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in secretKeys) {
      expect(await SecretStorage.read(key), isNull, reason: key);
    }
    for (final key in prefsKeys) {
      expect(prefs.containsKey(key), isFalse, reason: key);
    }
  }

  test('deletes the board keys and keeps everything else', () async {
    await cleanRemovedBoardData();

    await expectBoardDataGone();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('language'), 'pt');
    expect(await SecretStorage.read('lumen_sync_token'), 'other');
  });

  test('runs only once', () async {
    final deleted = <String>[];
    Future<void> deleteSecret(String key) async => deleted.add(key);

    await cleanRemovedBoardData(deleteSecret: deleteSecret);
    await cleanRemovedBoardData(deleteSecret: deleteSecret);

    expect(deleted, secretKeys);
  });

  test('a keystore failure does not propagate and is retried', () async {
    await cleanRemovedBoardData(
      deleteSecret: (_) async => throw StateError('keystore'),
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(kRemovedBoardCleanedPrefsKey), isNull);

    await cleanRemovedBoardData();

    await expectBoardDataGone();
    expect(prefs.getBool(kRemovedBoardCleanedPrefsKey), isTrue);
  });

  test('a preferences failure does not propagate', () async {
    await expectLater(
      cleanRemovedBoardData(
        prefsProvider: () async => throw StateError('prefs'),
      ),
      completes,
    );
  });
}
