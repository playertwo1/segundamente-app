import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/card.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/journal_map_service.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const userId = 'map_service_user';
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.saveUser(userId);
    await UserStorage.setLocale(const Locale('en'));
    tempDir = await Directory.systemTemp.createTemp('memex_journal_map_');
    await FileSystemService.init(tempDir.path);
    EventBusService.instance.clearHandlers();
    await EventBusService.instance.connect();
  });

  tearDown(() async {
    EventBusService.instance.clearHandlers();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'lists non-deleted geotagged cards including those updated via updateCardLocationEndpoint',
      () async {
    const cardWithLocation = '2026/06/18.md#ts_1';
    const cardUpdatedViaEndpoint = '2026/06/19.md#ts_1';
    const cardWithoutLocation = '2026/06/20.md#ts_1';
    const deletedCardWithLocation = '2026/06/21.md#ts_1';
    const invalidCoordsCard = '2026/06/22.md#ts_1';

    final fs = FileSystemService.instance;
    await fs.safeWriteCardFile(
      userId,
      cardWithLocation,
      const CardData(
        factId: cardWithLocation,
        timestamp: 1781790000,
        status: 'completed',
        tags: ['trip'],
        title: 'Coffee in Pinheiros',
        fact: 'Quiet espresso before the rain.',
        userFixedLocation: UserFixedLocation(
          lat: -23.5667,
          lng: -46.6908,
          name: 'Pinheiros, São Paulo',
        ),
        uiConfigs: [],
      ),
    );

    await fs.safeWriteCardFile(
      userId,
      cardUpdatedViaEndpoint,
      const CardData(
        factId: cardUpdatedViaEndpoint,
        timestamp: 1781876400,
        status: 'completed',
        tags: ['walk'],
        title: 'Afternoon at Ibirapuera',
        fact: 'Walked by the lake.',
        uiConfigs: [],
      ),
    );
    final updated = await updateCardLocationEndpoint(
      cardUpdatedViaEndpoint,
      -23.5874,
      -46.6576,
      'Parque Ibirapuera',
    );
    expect(updated, isTrue);

    await fs.safeWriteCardFile(
      userId,
      cardWithoutLocation,
      const CardData(
        factId: cardWithoutLocation,
        timestamp: 1781962800,
        status: 'completed',
        tags: [],
        title: 'No coordinates',
        fact: 'Just a note at home.',
        uiConfigs: [],
      ),
    );

    await fs.safeWriteCardFile(
      userId,
      deletedCardWithLocation,
      const CardData(
        factId: deletedCardWithLocation,
        timestamp: 1782049200,
        status: 'completed',
        tags: [],
        title: 'Deleted entry',
        deleted: true,
        userFixedLocation: UserFixedLocation(
          lat: -23.5505,
          lng: -46.6333,
          name: 'Centro',
        ),
        uiConfigs: [],
      ),
    );

    await fs.safeWriteCardFile(
      userId,
      invalidCoordsCard,
      const CardData(
        factId: invalidCoordsCard,
        timestamp: 1782135600,
        status: 'completed',
        tags: [],
        title: 'Out of range',
        userFixedLocation: UserFixedLocation(
          lat: 999.0,
          lng: -46.6333,
          name: 'Invalid',
        ),
        uiConfigs: [],
      ),
    );

    final service = JournalMapService();
    final entries = await service.listAll();

    expect(entries.length, 2);
    expect(entries[0].id, cardUpdatedViaEndpoint);
    expect(entries[0].placeName, 'Parque Ibirapuera');
    expect(entries[0].latitude, closeTo(-23.5874, 0.00001));
    expect(entries[0].longitude, closeTo(-46.6576, 0.00001));

    expect(entries[1].id, cardWithLocation);
    expect(entries[1].placeName, 'Pinheiros, São Paulo');
    expect(entries[1].title, 'Coffee in Pinheiros');
    expect(entries[1].preview, 'Quiet espresso before the rain.');
  });

  test('scans a 1,000-entry vault asynchronously in under 500ms', () async {
    final cardsDir = Directory(
      '${FileSystemService.instance.getCardsPath(userId)}/2026/06',
    );
    await cardsDir.create(recursive: true);

    // Create 1,000 card YAML files (200 geotagged, 800 without location).
    final writes = <Future<void>>[];
    for (var i = 0; i < 1000; i++) {
      final day = ((i % 28) + 1).toString().padLeft(2, '0');
      final file = File('${cardsDir.path}/${day}_ts_$i.yaml');
      final hasLocation = i % 5 == 0;
      final content = StringBuffer()
        ..writeln('fact_id: "2026/06/$day.md#ts_$i"')
        ..writeln('timestamp: ${1780000000 + i * 60}')
        ..writeln('status: completed')
        ..writeln('title: "Entry $i"')
        ..writeln('tags: []')
        ..writeln('ui_configs: []');
      if (hasLocation) {
        final lat = -23.55 + (i % 20) * 0.001;
        final lng = -46.63 - (i % 20) * 0.001;
        content
          ..writeln('user_fixed_location:')
          ..writeln('  lat: $lat')
          ..writeln('  lng: $lng')
          ..writeln('  name: "Place ${i % 20}"');
      }
      writes.add(file.writeAsString(content.toString()));
    }
    await Future.wait(writes);

    final service = JournalMapService();
    final stopwatch = Stopwatch()..start();
    final entries = await service.listAll();
    stopwatch.stop();

    expect(entries.length, 200);
    expect(
      stopwatch.elapsedMilliseconds,
      lessThan(500),
      reason: 'Scanning 1,000 entries took ${stopwatch.elapsedMilliseconds}ms',
    );
  });
}
