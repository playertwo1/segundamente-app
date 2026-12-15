import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/hydrate_card.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/agent_background_coordinator.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/hydrated_card_cache.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/data/services/table_change_notifier.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'media_library_cache_user';
  late Directory tempDir;
  late PathProviderPlatform originalPathProvider;

  setUp(() async {
    AppFlavor.init('global');
    tempDir = await Directory.systemTemp.createTemp('media_lib_regression_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser(userId);
    await MemexRouter().ensureInitialized();
    await LocalTaskExecutor.instance.stopAndWaitForActiveTasks(
      timeout: const Duration(seconds: 5),
    );
    HydratedCardCache.instance.clear();
  });

  tearDown(() async {
    HydratedCardCache.instance.clear();
    await LocalTaskExecutor.instance.stopAndWaitForActiveTasks(
      timeout: const Duration(seconds: 5),
    );
    await AgentBackgroundCoordinator.instance.stop();
    TableChangeNotifier.instance.dispose();
    await AppDatabase.closeCurrent();
    await LocalAssetServer.stopServer();
    PathProviderPlatform.instance = originalPathProvider;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'fetchMediaLibrary preserves all 20 Timeline page-1 HydratedCardCache entries on a 500-card dataset',
      () async {
    const totalCards = 500;
    const baseTimestamp = 1780000000;
    final fs = FileSystemService.instance;
    final db = AppDatabase.instance;
    final assetsDir = Directory(fs.getAssetsPath(userId));
    await assetsDir.create(recursive: true);

    final cardsById = <String, CardData>{};
    for (var i = 1; i <= totalCards; i++) {
      final factId = '2026/06/20.md#ts_$i';
      final hasAsset = i % 5 == 0 || i == 1;
      final fileName = 'asset_$i.png';
      if (hasAsset) {
        await File(p.join(assetsDir.path, fileName)).writeAsBytes([i & 0xff]);
      }
      final cardData = CardData(
        factId: factId,
        timestamp: baseTimestamp + i,
        status: 'completed',
        tags: const ['Media'],
        title: 'Card Title $i',
        fact: 'Card body $i',
        assets: hasAsset ? ['![image](fs://$fileName)'] : const [],
        uiConfigs: [
          UiConfig(templateId: 'article', data: {'body': 'Card body $i'}),
        ],
      );
      cardsById[factId] = cardData;
      // Write YAML and index in SQLite CardCache.
      await fs.safeWriteCardFile(userId, factId, cardData);
    }

    // Warm Timeline page 1 (newest 20 cards) in HydratedCardCache.
    final page1Rows = await db.cardDao.getCards(page: 1, limit: 20);
    expect(page1Rows, hasLength(20));

    final page1Models = <String, Object>{};
    for (final row in page1Rows) {
      final hydrated = await hydrateCard(userId, row.factId);
      expect(hydrated, isNotNull);
      page1Models[row.factId] = hydrated!;
    }
    expect(HydratedCardCache.instance.length, 20);

    // Open Media Library via MemexRouter.
    final result = await MemexRouter().fetchMediaLibrary();
    expect(result.isOk, isTrue);
    final mediaItems = result.valueOrThrow;
    expect(mediaItems, hasLength(101)); // 100 multiples of 5 + card #1

    final oldestItem =
        mediaItems.firstWhere((e) => e.fileName == 'asset_1.png');
    expect(oldestItem.cardId, '2026/06/20.md#ts_1');
    expect(oldestItem.cardTitle, 'Card Title 1');

    final newestItem =
        mediaItems.firstWhere((e) => e.fileName == 'asset_500.png');
    expect(newestItem.cardId, '2026/06/20.md#ts_500');
    expect(newestItem.cardTitle, 'Card Title 500');

    // Verify zero evictions and 20/20 Timeline page-1 cache hits retained.
    expect(HydratedCardCache.instance.length, 20);
    var hits = 0;
    for (final row in page1Rows) {
      final hash = hydratedCardContentHash(cardsById[row.factId]!);
      final cached = HydratedCardCache.instance.get(userId, row.factId, hash);
      if (cached != null && identical(cached, page1Models[row.factId])) {
        hits++;
      }
    }
    expect(hits, 20);
  });
}

class _FakePathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _FakePathProviderPlatform(this.basePath);

  final String basePath;

  @override
  Future<String?> getApplicationDocumentsPath() async =>
      p.join(basePath, 'docs');

  @override
  Future<String?> getApplicationSupportPath() async =>
      p.join(basePath, 'support');

  @override
  Future<String?> getTemporaryPath() async => p.join(basePath, 'tmp');
}
