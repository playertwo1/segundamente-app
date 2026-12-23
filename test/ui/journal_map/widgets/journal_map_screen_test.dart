import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/journal_map/view_models/journal_map_viewmodel.dart';
import 'package:memex/ui/journal_map/widgets/journal_map_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1x1 dark PNG used by [_MemoryTileProvider] so [FlutterMap] renders
/// deterministically in widget tests without live network requests.
final Uint8List _darkTileBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _MemoryTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_darkTileBytes);
  }
}

class _FakeTileImage extends Fake implements TileImage {}

class _FakeMapRouter implements MemexRouter {
  _FakeMapRouter(this._loader);

  final Future<Result<List<JournalMapEntry>>> Function() _loader;

  @override
  Future<Result<List<JournalMapEntry>>> fetchJournalMapEntries() => _loader();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildTestApp({
  required Widget home,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    EventBusService.instance.clearHandlers();
  });

  tearDown(() {
    EventBusService.instance.clearHandlers();
  });

  testWidgets(
      'populated map renders pins and tapping a single pin opens sheet and navigates to card',
      (tester) async {
    final openedCards = <JournalMapEntry>[];
    const entries = [
      JournalMapEntry(
        id: '2026/06/18.md#ts_1',
        title: 'Espresso in Pinheiros',
        preview: 'Warm pastry and quiet morning rain.',
        timestamp: 1781790000,
        latitude: -23.5667,
        longitude: -46.6908,
        placeName: 'Pinheiros, São Paulo',
      ),
      JournalMapEntry(
        id: '2026/06/19.md#ts_1',
        title: 'Museum afternoon',
        timestamp: 1781876400,
        latitude: -23.5614,
        longitude: -46.6559,
        placeName: 'MASP',
      ),
    ];

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async => const Ok(entries)),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
          onOpenCard: openedCards.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('2 memories · 2 places'), findsOneWidget);

    final pinKey = ValueKey(
      'journal_map_pin_${coordinateGroupKey(-23.5667, -46.6908)}',
    );
    expect(find.byKey(pinKey), findsOneWidget);

    await tester.tap(find.byKey(pinKey));
    await tester.pumpAndSettle();

    expect(find.text('Pinheiros, São Paulo'), findsOneWidget);
    expect(find.text('1 entry'), findsOneWidget);
    expect(find.text('Espresso in Pinheiros'), findsOneWidget);
    expect(find.text('Warm pastry and quiet morning rain.'), findsOneWidget);

    await tester.tap(find.text('Espresso in Pinheiros'));
    await tester.pumpAndSettle();

    expect(openedCards.map((e) => e.id).toList(), ['2026/06/18.md#ts_1']);
  });

  testWidgets(
      'multi-entry overlapping location shows count badge and lists all entries in bottom sheet',
      (tester) async {
    final openedCards = <JournalMapEntry>[];
    const entries = [
      JournalMapEntry(
        id: '2026/06/10.md#ts_1',
        title: 'First morning run',
        timestamp: 1781098800,
        latitude: -23.58741,
        longitude: -46.65761,
        placeName: 'Parque Ibirapuera',
      ),
      JournalMapEntry(
        id: '2026/06/15.md#ts_1',
        title: 'Picnic by the lake',
        timestamp: 1781530800,
        latitude: -23.58742,
        longitude: -46.65762,
        placeName: 'Parque Ibirapuera',
      ),
      JournalMapEntry(
        id: '2026/06/20.md#ts_1',
        title: 'Sunday sunset walk',
        timestamp: 1781962800,
        latitude: -23.58740,
        longitude: -46.65760,
        placeName: 'Parque Ibirapuera',
      ),
    ];

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async => const Ok(entries)),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
          onOpenCard: openedCards.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 memories · 1 place'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    final groupedPinKey = ValueKey(
      'journal_map_pin_${coordinateGroupKey(-23.58741, -46.65761)}',
    );
    await tester.tap(find.byKey(groupedPinKey));
    await tester.pumpAndSettle();

    expect(find.text('Parque Ibirapuera'), findsOneWidget);
    expect(find.text('3 entries'), findsOneWidget);
    expect(find.text('Sunday sunset walk'), findsOneWidget);
    expect(find.text('Picnic by the lake'), findsOneWidget);
    expect(find.text('First morning run'), findsOneWidget);

    await tester.tap(find.text('Picnic by the lake'));
    await tester.pumpAndSettle();

    expect(openedCards.map((e) => e.id).toList(), ['2026/06/15.md#ts_1']);
  });

  testWidgets(
      'zero-location vault shows calm empty-state banner without blocking back navigation',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async => const Ok([])),
    );

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => JournalMapScreen(
                      viewModel: vm,
                      tileProvider: _MemoryTileProvider(),
                    ),
                  ),
                );
              },
              child: const Text('Abrir mapa'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir mapa'));
    await tester.pumpAndSettle();

    expect(find.text('Mapa'), findsOneWidget);
    expect(find.text('Nenhuma memória com localização ainda'), findsOneWidget);
    expect(
      find.text(
        'Abra qualquer registro e adicione uma localização para ver suas memórias no mapa.',
      ),
      findsOneWidget,
    );

    // Back navigation works cleanly.
    await tester.tap(find.byType(AppBackButton));
    await tester.pumpAndSettle();

    expect(find.text('Abrir mapa'), findsOneWidget);
  });

  testWidgets('error state displays retry button and reloads entries on tap',
      (tester) async {
    var shouldFail = true;
    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async {
        if (shouldFail) {
          return Error(Exception('boom'));
        }
        return const Ok([
          JournalMapEntry(
            id: '2026/06/18.md#ts_1',
            title: 'Recovered memory',
            timestamp: 1781790000,
            latitude: -23.5505,
            longitude: -46.6333,
            placeName: 'Centro',
          ),
        ]);
      }),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
        find.text('Could not load map locations right now.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('1 memory · 1 place'), findsOneWidget);
  });

  testWidgets(
      'reload error after initial pin load shows retryable top banner without hiding existing pins',
      (tester) async {
    var shouldFail = false;
    const initialEntries = [
      JournalMapEntry(
        id: '2026/06/18.md#ts_1',
        title: 'Espresso in Pinheiros',
        timestamp: 1781790000,
        latitude: -23.5667,
        longitude: -46.6908,
        placeName: 'Pinheiros, São Paulo',
      ),
    ];

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async {
        if (shouldFail) {
          return Error(Exception('reload failed'));
        }
        return const Ok(initialEntries);
      }),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pinKey = ValueKey(
      'journal_map_pin_${coordinateGroupKey(-23.5667, -46.6908)}',
    );
    expect(find.byKey(pinKey), findsOneWidget);
    expect(find.text('Could not load map locations right now.'), findsNothing);

    // Trigger a failing reload after pins are already loaded.
    shouldFail = true;
    await tester.tap(find.byKey(const ValueKey('journal_map_refresh_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(pinKey), findsOneWidget);
    expect(
        find.text('Could not load map locations right now.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    // Retrying clears the banner and keeps pins visible.
    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.byKey(pinKey), findsOneWidget);
    expect(find.text('Could not load map locations right now.'), findsNothing);
  });

  testWidgets(
      'AppBar refresh action has tooltip, triggers reload, and shows progress while loading',
      (tester) async {
    var fetchCount = 0;
    Completer<Result<List<JournalMapEntry>>>? pendingReload;
    const entries = [
      JournalMapEntry(
        id: '2026/06/18.md#ts_1',
        title: 'Morning walk',
        timestamp: 1781790000,
        latitude: -23.5505,
        longitude: -46.6333,
        placeName: 'Centro',
      ),
    ];

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() {
        fetchCount++;
        if (fetchCount == 1) {
          return Future.value(const Ok(entries));
        }
        pendingReload = Completer<Result<List<JournalMapEntry>>>();
        return pendingReload!.future;
      }),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(fetchCount, 1);
    final refreshFinder =
        find.byKey(const ValueKey('journal_map_refresh_button'));
    expect(refreshFinder, findsOneWidget);
    expect(find.byTooltip('Refresh map'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('journal_map_reload_progress')),
      findsNothing,
    );

    // Tap refresh -> starts reload and shows both AppBar spinner and top linear progress bar.
    await tester.tap(refreshFinder);
    await tester.pump();

    expect(fetchCount, 2);
    expect(
      find.byKey(const ValueKey('journal_map_reload_progress')),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final disabledButton = tester.widget<IconButton>(refreshFinder);
    expect(disabledButton.onPressed, isNull);

    // Complete reload -> progress indicators hide and button re-enables.
    pendingReload!.complete(const Ok(entries));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('journal_map_reload_progress')),
      findsNothing,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final enabledButton = tester.widget<IconButton>(refreshFinder);
    expect(enabledButton.onPressed, isNotNull);
  });

  testWidgets(
      'TileLayer errorTileCallback debounces failures, shows dismissible offline notice without hiding pins, and clears on successful reload',
      (tester) async {
    const entries = [
      JournalMapEntry(
        id: '2026/06/18.md#ts_1',
        title: 'Offline pin',
        timestamp: 1781790000,
        latitude: -23.5667,
        longitude: -46.6908,
        placeName: 'Pinheiros',
      ),
    ];

    final vm = JournalMapViewModel(
      router: _FakeMapRouter(() async => const Ok(entries)),
    );

    await tester.pumpWidget(
      _buildTestApp(
        home: JournalMapScreen(
          viewModel: vm,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pinKey = ValueKey(
      'journal_map_pin_${coordinateGroupKey(-23.5667, -46.6908)}',
    );
    expect(find.byKey(pinKey), findsOneWidget);
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsNothing,
    );

    final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(tileLayer.errorTileCallback, isNotNull);

    // Trigger multiple rapid tile errors; debounce prevents immediate rebuild.
    final fakeTile = _FakeTileImage();
    for (var i = 0; i < 5; i++) {
      tileLayer.errorTileCallback!(fakeTile, Exception('offline $i'), null);
    }
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsNothing,
    );

    // After the debounce window elapses, the notice renders once without hiding pins.
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsOneWidget,
    );
    expect(
      find.text('Map tiles unavailable offline. Your pins still work.'),
      findsOneWidget,
    );
    expect(find.byKey(pinKey), findsOneWidget);

    // Dismissing hides the notice.
    await tester.tap(
      find.byKey(const ValueKey('journal_map_offline_notice_dismiss')),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsNothing,
    );

    // Subsequent tile errors stay dismissed until a reload succeeds.
    tileLayer.errorTileCallback!(fakeTile, Exception('still offline'), null);
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsNothing,
    );

    // A successful reload resets the offline state, so future tile errors can surface again.
    await tester.tap(find.byKey(const ValueKey('journal_map_refresh_button')));
    await tester.pumpAndSettle();

    tileLayer.errorTileCallback!(fakeTile, Exception('offline again'), null);
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsOneWidget,
    );

    // Another successful reload automatically clears the visible offline notice.
    await tester.tap(find.byKey(const ValueKey('journal_map_refresh_button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('journal_map_offline_notice')),
      findsNothing,
    );
  });
}
