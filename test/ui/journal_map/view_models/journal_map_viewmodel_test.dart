import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/ui/journal_map/view_models/journal_map_viewmodel.dart';
import 'package:memex/utils/result.dart';

class _FakeMapRouter implements MemexRouter {
  _FakeMapRouter(this._loader);

  final Future<Result<List<JournalMapEntry>>> Function() _loader;
  int fetchCount = 0;

  @override
  Future<Result<List<JournalMapEntry>>> fetchJournalMapEntries() {
    fetchCount++;
    return _loader();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    EventBusService.instance.clearHandlers();
    await EventBusService.instance.connect();
  });

  tearDown(() {
    EventBusService.instance.clearHandlers();
  });

  test('load populates entries and pin groups', () async {
    final router = _FakeMapRouter(() async {
      return const Ok([
        JournalMapEntry(
          id: '2026/06/18.md#ts_1',
          title: 'Walk in the park',
          timestamp: 1781790000,
          latitude: -23.5874,
          longitude: -46.6576,
          placeName: 'Parque Ibirapuera',
        ),
        JournalMapEntry(
          id: '2026/06/19.md#ts_1',
          title: 'Morning run',
          timestamp: 1781876400,
          latitude: -23.5874,
          longitude: -46.6576,
          placeName: 'Parque Ibirapuera',
        ),
      ]);
    });

    final vm = JournalMapViewModel(router: router);
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.hasLoaded, isTrue);
    expect(vm.isLoading, isFalse);
    expect(vm.errorMessage, isNull);
    expect(vm.entries.length, 2);
    expect(vm.pinGroups.length, 1);
    expect(vm.pinGroups.single.count, 2);
  });

  test('load records errorMessage when router returns Error', () async {
    final router = _FakeMapRouter(() async {
      return Error(Exception('disk unreadable'));
    });

    final vm = JournalMapViewModel(router: router);
    addTearDown(vm.dispose);

    await vm.load();

    expect(vm.hasLoaded, isTrue);
    expect(vm.isLoading, isFalse);
    expect(vm.errorMessage, isNotNull);
    expect(vm.pinGroups, isEmpty);
  });

  test('reloads automatically when cardUpdated event arrives', () async {
    var items = <JournalMapEntry>[];
    final router = _FakeMapRouter(() async => Ok(items));
    final vm = JournalMapViewModel(router: router);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.pinGroups, isEmpty);
    expect(router.fetchCount, 1);

    items = const [
      JournalMapEntry(
        id: '2026/06/20.md#ts_1',
        title: 'Updated pin',
        timestamp: 1781962800,
        latitude: -23.5505,
        longitude: -46.6333,
        placeName: 'Centro',
      ),
    ];

    EventBusService.instance.emitEvent(
      CardUpdatedMessage(
        id: '2026/06/20.md#ts_1',
        html: '',
        timestamp: 1781962800,
        tags: const [],
        status: 'completed',
        uiConfigs: const [],
        address: 'Centro',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(router.fetchCount, 2);
    expect(vm.pinGroups.length, 1);
    expect(vm.pinGroups.single.placeName, 'Centro');
  });

  test('failed reload preserves previously loaded entries and pin groups',
      () async {
    var shouldFail = false;
    final router = _FakeMapRouter(() async {
      if (shouldFail) {
        return Error(Exception('transient reload error'));
      }
      return const Ok([
        JournalMapEntry(
          id: '2026/06/20.md#ts_1',
          title: 'Morning coffee',
          timestamp: 1781962800,
          latitude: -23.5505,
          longitude: -46.6333,
          placeName: 'Centro',
        ),
      ]);
    });

    final vm = JournalMapViewModel(router: router);
    addTearDown(vm.dispose);

    await vm.load();
    expect(vm.hasLoaded, isTrue);
    expect(vm.errorMessage, isNull);
    expect(vm.entries.length, 1);
    expect(vm.pinGroups.length, 1);

    shouldFail = true;
    await vm.load();

    expect(vm.hasLoaded, isTrue);
    expect(vm.isLoading, isFalse);
    expect(vm.errorMessage, isNotNull);
    expect(vm.entries.length, 1);
    expect(vm.pinGroups.length, 1);
    expect(vm.pinGroups.single.placeName, 'Centro');

    shouldFail = false;
    await vm.load();

    expect(vm.errorMessage, isNull);
    expect(vm.pinGroups.length, 1);
  });
}
