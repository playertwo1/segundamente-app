// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/media_library_item.dart';
import 'package:memex/ui/media_library/view_models/media_library_viewmodel.dart';
import 'package:memex/ui/media_library/widgets/media_library_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMediaRouter implements MemexRouter {
  _FakeMediaRouter(this.result);

  final Result<List<MediaLibraryItem>> result;

  @override
  Future<Result<List<MediaLibraryItem>>> fetchMediaLibrary() async => result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('MediaLibraryScreen filters by kind and search query',
      (tester) async {
    final items = [
      MediaLibraryItem(
        fileName: 'foto.png',
        filePath: '/mock/foto.png',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 11, 20, 10, 0),
        sizeBytes: 2048,
        cardId: 'c1',
        cardTitle: 'Quadro do projeto',
      ),
      MediaLibraryItem(
        fileName: 'contrato.pdf',
        filePath: '/mock/contrato.pdf',
        kind: MediaLibraryKind.pdf,
        modifiedAt: DateTime(2026, 11, 19, 9, 0),
        sizeBytes: 1024 * 1024 * 2,
      ),
      MediaLibraryItem(
        fileName: 'nota_voz.m4a',
        filePath: '/mock/nota_voz.m4a',
        kind: MediaLibraryKind.audio,
        modifiedAt: DateTime(2026, 11, 18, 8, 0),
        sizeBytes: 512000,
      ),
    ];

    final vm = MediaLibraryViewModel(router: _FakeMediaRouter(Ok(items)));
    await tester.pumpWidget(
      MaterialApp(home: MediaLibraryScreen(viewModel: vm)),
    );
    await tester.pump();

    expect(find.text('Quadro do projeto'), findsOneWidget);
    expect(find.text('contrato.pdf'), findsOneWidget);
    expect(find.text('nota_voz.m4a'), findsOneWidget);

    await tester.tap(find.text('PDFs (1)'));
    await tester.pump();

    expect(find.text('Quadro do projeto'), findsNothing);
    expect(find.text('contrato.pdf'), findsOneWidget);
    expect(find.text('nota_voz.m4a'), findsNothing);

    await tester.tap(find.text('All (3)'));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.search));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Quadro');
    await tester.pump();

    expect(find.text('Quadro do projeto'), findsOneWidget);
    expect(find.text('contrato.pdf'), findsNothing);
  });

  testWidgets('MediaLibraryScreen shows empty state when no media exists',
      (tester) async {
    final vm = MediaLibraryViewModel(
      router: _FakeMediaRouter(const Ok([])),
    );
    await tester.pumpWidget(
      MaterialApp(home: MediaLibraryScreen(viewModel: vm)),
    );
    await tester.pump();

    expect(find.text('No photos, PDFs, or audios saved yet.'), findsOneWidget);
  });

  testWidgets(
      'Photos filter renders month-grouped 3-column grid with bounded thumbnails',
      (tester) async {
    final items = [
      MediaLibraryItem(
        fileName: 'dec_1.jpg',
        filePath: '/mock/dec_1.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 12, 15, 10, 0),
        sizeBytes: 2048,
        cardId: 'c1',
        cardTitle: 'Morning Coffee',
      ),
      MediaLibraryItem(
        fileName: 'dec_2.jpg',
        filePath: '/mock/dec_2.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 12, 10, 9, 0),
        sizeBytes: 3072,
      ),
      MediaLibraryItem(
        fileName: 'nov_1.jpg',
        filePath: '/mock/nov_1.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 11, 20, 8, 0),
        sizeBytes: 4096,
        cardId: 'c3',
        cardTitle: 'Autumn Trail',
      ),
      MediaLibraryItem(
        fileName: 'notes.pdf',
        filePath: '/mock/notes.pdf',
        kind: MediaLibraryKind.pdf,
        modifiedAt: DateTime(2026, 11, 18, 8, 0),
        sizeBytes: 8192,
      ),
    ];

    final vm = MediaLibraryViewModel(router: _FakeMediaRouter(Ok(items)));
    await tester.pumpWidget(
      MaterialApp(home: MediaLibraryScreen(viewModel: vm)),
    );
    await tester.pump();

    // In All filter, items render as month-grouped list rows with bounded thumbnails.
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(4));
    expect(find.byType(SliverGrid), findsNothing);

    final listPhotoImages = tester.widgetList<Image>(find.byType(Image));
    expect(listPhotoImages, isNotEmpty);
    for (final img in listPhotoImages) {
      expect(img.image, isA<ResizeImage>());
      final resized = img.image as ResizeImage;
      expect(resized.width, isNotNull);
      expect(resized.height, isNotNull);
    }

    // Switch to Photos filter -> 3-column SliverGrid grouped by month.
    await tester.tap(find.text('Photos (3)'));
    await tester.pump();

    // Selected label must stay readable on the copper fill.
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Photos (3)'),
    );
    expect(chip.selectedColor, AppColors.primary);
    expect(chip.labelStyle!.color, AppColors.onPrimary);

    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(SliverGrid), findsNWidgets(2));
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('2 photos'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('1 photo'), findsOneWidget);

    for (final grid in tester.widgetList<SliverGrid>(find.byType(SliverGrid))) {
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
    }

    final gridImages = tester.widgetList<Image>(find.byType(Image));
    expect(gridImages.length, 3);
    for (final img in gridImages) {
      expect(img.image, isA<ResizeImage>());
      final resized = img.image as ResizeImage;
      expect(resized.width, isNotNull);
      expect(resized.height, isNotNull);
    }
  });

  testWidgets(
      'tapping a photo opens swipeable PhotoViewGallery and updates app bar',
      (tester) async {
    final items = [
      MediaLibraryItem(
        fileName: 'first.jpg',
        filePath: '/mock/first.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 12, 15, 10, 0),
        sizeBytes: 2048,
        cardId: 'card-1',
        cardTitle: 'First Entry Title',
      ),
      MediaLibraryItem(
        fileName: 'second_unlinked.jpg',
        filePath: '/mock/second_unlinked.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 12, 14, 10, 0),
        sizeBytes: 2048,
      ),
      MediaLibraryItem(
        fileName: 'third.jpg',
        filePath: '/mock/third.jpg',
        kind: MediaLibraryKind.photo,
        modifiedAt: DateTime(2026, 11, 20, 10, 0),
        sizeBytes: 2048,
        cardId: 'card-3',
        cardTitle: 'Third Entry Title',
      ),
    ];

    final vm = MediaLibraryViewModel(router: _FakeMediaRouter(Ok(items)));
    await tester.pumpWidget(
      MaterialApp(home: MediaLibraryScreen(viewModel: vm)),
    );
    await tester.pump();

    await tester.tap(find.text('Photos (3)'));
    await tester.pump();

    // Tap first grid tile.
    await tester.tap(find.bySemanticsLabel('First Entry Title'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(PhotoViewGallery), findsOneWidget);
    expect(find.text('First Entry Title'), findsOneWidget);
    expect(find.byTooltip('Open record'), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);

    // Swipe left to the second (unlinked) photo.
    await tester.fling(
      find.byType(PhotoViewGallery),
      const Offset(-600, 0),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('second_unlinked.jpg'), findsOneWidget);
    expect(find.byTooltip('Open record'), findsNothing);

    // Swipe left again to the third (linked) photo.
    await tester.fling(
      find.byType(PhotoViewGallery),
      const Offset(-600, 0),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Third Entry Title'), findsOneWidget);
    expect(find.byTooltip('Open record'), findsOneWidget);
  });
}
