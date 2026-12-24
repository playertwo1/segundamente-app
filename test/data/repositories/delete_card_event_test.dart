import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/card.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'delete-user';
  const cardId = '2026/12/23.md#ts_1';
  late Directory tempDir;
  late AppDatabase db;
  late List<String> removed;

  void onRemoved(EventBusMessage message) =>
      removed.add((message as CardRemovedMessage).id);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'user_id': userId,
      'language': 'en',
    });
    await UserStorage.initL10n();
    tempDir = await Directory.systemTemp.createTemp('memex_card_delete_');
    await FileSystemService.init(tempDir.path);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
    HydratedCardCache.instance.clear();
    removed = [];
    EventBusService.instance
        .addHandler(EventBusMessageType.cardRemoved, onRemoved);
    await EventBusService.instance.connect();
  });

  tearDown(() async {
    EventBusService.instance
        .removeHandler(EventBusMessageType.cardRemoved, onRemoved);
    HydratedCardCache.instance.clear();
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  // Seen on the S25: a card opened from the chat and deleted there stayed in
  // the timeline until the next refresh.
  test('deleting a card tells the timeline to drop it', () async {
    await FileSystemService.instance.safeWriteCardFile(
      userId,
      cardId,
      const CardData(
        factId: cardId,
        timestamp: 1766520000,
        status: 'completed',
        tags: [],
        title: 'Shelf',
        fact: 'Built a shelf',
        uiConfigs: [
          UiConfig(templateId: 'classic_card', data: {'content': 'Shelf'}),
        ],
      ),
    );

    expect(await deleteCardEndpoint(cardId), isTrue);
    await pumpEventQueue();
    expect(removed, [cardId]);
  });

  test('a card that does not exist sends no removal', () async {
    expect(await deleteCardEndpoint(cardId), isFalse);
    await pumpEventQueue();
    expect(removed, isEmpty);
  });
}
