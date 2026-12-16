import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/ui/media_library/view_models/media_library_viewmodel.dart';
import 'package:memex/utils/result.dart';

class _FakeRouter implements MemexRouter {
  _FakeRouter(this.result);

  Result<List<MediaLibraryItem>> result;

  @override
  Future<Result<List<MediaLibraryItem>>> fetchMediaLibrary() async => result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('load populates counts, filters by kind and search, and exposes errors',
      () async {
    final items = [
      MediaLibraryItem(
        fileName: 'img_1.png',
        filePath: '/a/img_1.png',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 11, 20),
        sizeBytes: 100,
        cardId: 'c1',
        cardTitle: 'Quadro branco',
      ),
      MediaLibraryItem(
        fileName: 'doc_1.pdf',
        filePath: '/a/doc_1.pdf',
        kind: MediaLibraryKind.pdf,
        modifiedAt: DateTime(2026, 11, 19),
        sizeBytes: 200,
      ),
      MediaLibraryItem(
        fileName: 'rec_1.m4a',
        filePath: '/a/rec_1.m4a',
        kind: MediaLibraryKind.audio,
        modifiedAt: DateTime(2026, 11, 18),
        sizeBytes: 300,
      ),
    ];
    final router = _FakeRouter(Ok(items));
    final vm = MediaLibraryViewModel(router: router);

    await vm.load();

    expect(vm.isLoading, isFalse);
    expect(vm.errorMessage, isNull);
    expect(vm.totalCount, 3);
    expect(vm.photoCount, 1);
    expect(vm.pdfCount, 1);
    expect(vm.audioCount, 1);

    vm.setFilter(MediaLibraryFilter.pdf);
    expect(vm.items.map((e) => e.fileName), ['doc_1.pdf']);

    vm.setFilter(MediaLibraryFilter.all);
    vm.setSearchQuery('quadro');
    expect(vm.items.map((e) => e.fileName), ['img_1.png']);

    router.result = Error(Exception('disk error'));
    await vm.load();
    expect(vm.errorMessage, contains('disk error'));
  });

  test('sections groups filtered items by month and year and exposes photos',
      () async {
    final items = [
      MediaLibraryItem(
        fileName: 'dec_1.jpg',
        filePath: '/a/dec_1.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 12, 15),
        sizeBytes: 100,
        cardId: 'c1',
        cardTitle: 'December Morning',
      ),
      MediaLibraryItem(
        fileName: 'dec_2.pdf',
        filePath: '/a/dec_2.pdf',
        kind: MediaLibraryKind.pdf,
        modifiedAt: DateTime(2026, 12, 5),
        sizeBytes: 200,
      ),
      MediaLibraryItem(
        fileName: 'nov_1.jpg',
        filePath: '/a/nov_1.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 11, 20),
        sizeBytes: 300,
        cardId: 'c2',
        cardTitle: 'November Hike',
      ),
    ];

    final vm = MediaLibraryViewModel(router: _FakeRouter(Ok(items)));
    await vm.load();

    expect(vm.sections.length, 2);
    expect(vm.sections[0].year, 2026);
    expect(vm.sections[0].month, 12);
    expect(vm.sections[0].items.map((e) => e.fileName),
        ['dec_1.jpg', 'dec_2.pdf']);
    expect(vm.sections[1].year, 2026);
    expect(vm.sections[1].month, 11);
    expect(vm.sections[1].items.map((e) => e.fileName), ['nov_1.jpg']);
    expect(
        vm.filteredPhotos.map((e) => e.fileName), ['dec_1.jpg', 'nov_1.jpg']);

    vm.setFilter(MediaLibraryFilter.photo);
    expect(vm.sections.length, 2);
    expect(vm.sections[0].items.map((e) => e.fileName), ['dec_1.jpg']);
    expect(vm.sections[1].items.map((e) => e.fileName), ['nov_1.jpg']);

    vm.setSearchQuery('hike');
    expect(vm.sections.length, 1);
    expect(vm.sections[0].month, 11);
    expect(vm.filteredPhotos.map((e) => e.fileName), ['nov_1.jpg']);
  });
}
