import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/card.dart';
import 'package:memex/data/repositories/get_timeline_cards.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'fav-user';
  late Directory tempDir;
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'user_id': userId,
      'language': 'en',
    });
    await UserStorage.initL10n();
    tempDir = await Directory.systemTemp.createTemp('memex_card_favorite_');
    await FileSystemService.init(tempDir.path);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
    HydratedCardCache.instance.clear();
  });

  tearDown(() async {
    HydratedCardCache.instance.clear();
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'legacy cards default to isFavorite=false, toggle persists to YAML/cache, and favoritesOnly filters correctly',
    () async {
      final fs = FileSystemService.instance;
      const legacyId = '2026/11/07.md#ts_1';
      const otherId = '2026/11/07.md#ts_2';

      // Write a legacy YAML card without an is_favorite key.
      await fs.safeWriteCardFile(
        userId,
        legacyId,
        const CardData(
          factId: legacyId,
          timestamp: 1762400000,
          status: 'completed',
          tags: ['journal'],
          title: 'Legacy entry',
          fact: 'Morning coffee',
          uiConfigs: [
            UiConfig(
              templateId: 'classic_card',
              data: {'content': 'Morning coffee'},
            ),
          ],
        ),
      );
      await fs.safeWriteCardFile(
        userId,
        otherId,
        const CardData(
          factId: otherId,
          timestamp: 1762400100,
          status: 'completed',
          tags: ['journal'],
          title: 'Second entry',
          fact: 'Evening walk',
          uiConfigs: [
            UiConfig(
              templateId: 'classic_card',
              data: {'content': 'Evening walk'},
            ),
          ],
        ),
      );

      // 1. Legacy card defaults to false in timeline and detail.
      final initialCards = await getTimelineCards(page: 1, limit: 20);
      expect(initialCards, hasLength(2));
      expect(initialCards.every((c) => !c.isFavorite), isTrue);

      final initialDetail = await getCardDetail(legacyId);
      expect(initialDetail.isFavorite, isFalse);

      expect(
        await getTimelineCards(page: 1, limit: 20, favoritesOnly: true),
        isEmpty,
      );

      // 2. Toggle favorite on legacyId and verify event bus + YAML + cache.
      final emitted = <CardUpdatedMessage>[];
      await EventBusService.instance.connect();
      void handler(EventBusMessage msg) {
        if (msg is CardUpdatedMessage) emitted.add(msg);
      }

      EventBusService.instance.addHandler(
        EventBusMessageType.cardUpdated,
        handler,
      );
      addTearDown(() {
        EventBusService.instance.removeHandler(
          EventBusMessageType.cardUpdated,
          handler,
        );
      });

      final toggledOn = await toggleCardFavoriteEndpoint(legacyId);
      expect(toggledOn, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(emitted.last.id, legacyId);
      expect(emitted.last.isFavorite, isTrue);

      // Detail and favoritesOnly timeline reflect the persisted favorite.
      final favDetail = await getCardDetail(legacyId);
      expect(favDetail.isFavorite, isTrue);

      final favTimeline =
          await getTimelineCards(page: 1, limit: 20, favoritesOnly: true);
      expect(favTimeline.map((c) => c.id), [legacyId]);
      expect(favTimeline.single.isFavorite, isTrue);

      // 3. Rebuild cache (backup/restore path) preserves favorite status.
      await db.cardDao.clearCache();
      HydratedCardCache.instance.clear();
      await fs.rebuildCardCache(userId);

      final restoredFavs =
          await getTimelineCards(page: 1, limit: 20, favoritesOnly: true);
      expect(restoredFavs.map((c) => c.id), [legacyId]);
      expect(restoredFavs.single.isFavorite, isTrue);

      // 4. Explicit setCardFavoriteEndpoint(false) unfavorites and updates cache.
      final setOff = await setCardFavoriteEndpoint(legacyId, false);
      expect(setOff, isFalse);
      expect(
        await getTimelineCards(page: 1, limit: 20, favoritesOnly: true),
        isEmpty,
      );
    },
  );
}
