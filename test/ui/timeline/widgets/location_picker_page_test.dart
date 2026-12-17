import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/location_picker_page.dart';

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
  testWidgets(
      'tapping a suggestion closes overlay and emits zero follow-up requests after 500ms',
      (tester) async {
    final requestedQueries = <String>[];
    final client = MockClient((request) async {
      requestedQueries.add(request.url.queryParameters['q'] ?? '');
      return http.Response(
        json.encode([
          {
            'lat': '-23.58742',
            'lon': '-46.65763',
            'display_name': 'Parque Ibirapuera, Vila Mariana, São Paulo, SP',
          },
          {
            'lat': '-23.59104',
            'lon': '-46.66018',
            'display_name': 'Portão 3 - Parque Ibirapuera, Moema, São Paulo',
          },
        ]),
        200,
      );
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Parque');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(requestedQueries, ['Parque']);
    expect(find.text('Parque Ibirapuera'), findsOneWidget);
    expect(find.text('Vila Mariana, São Paulo, SP'), findsOneWidget);

    await tester.tap(find.text('Parque Ibirapuera'));
    await tester.pump();

    // Wait beyond the 500ms debounce window to confirm no follow-up search fires.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(requestedQueries, ['Parque']);
    expect(find.text('Vila Mariana, São Paulo, SP'), findsNothing);
    expect(find.text('Coordinates: -23.58742, -46.65763'), findsOneWidget);
  });

  testWidgets(
      'auto-locating initialName runs once, moves map, and keeps suggestion panel closed',
      (tester) async {
    final requestedQueries = <String>[];
    final client = MockClient((request) async {
      requestedQueries.add(request.url.queryParameters['q'] ?? '');
      return http.Response(
        json.encode([
          {
            'lat': '-23.56141',
            'lon': '-46.65588',
            'display_name': 'Avenida Paulista, Bela Vista, São Paulo, SP',
          },
        ]),
        200,
      );
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          initialName: 'Avenida Paulista',
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );

    // Post-frame callback triggers auto-locate; wait past debounce window.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(requestedQueries, ['Avenida Paulista']);
    expect(find.text('Bela Vista, São Paulo, SP'), findsNothing);
    expect(find.text('Coordinates: -23.56141, -46.65588'), findsOneWidget);
  });

  testWidgets(
      'shows loading state during request and discards stale responses when a newer query starts',
      (tester) async {
    final firstCompleter = Completer<http.Response>();
    final secondCompleter = Completer<http.Response>();
    var callCount = 0;

    final client = MockClient((request) {
      callCount++;
      if (callCount == 1) return firstCompleter.future;
      return secondCompleter.future;
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    // First query enters loading state.
    await tester.enterText(find.byType(TextField), 'Old Query');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Searching places...'), findsOneWidget);

    // Newer query starts before first resolves.
    await tester.enterText(find.byType(TextField), 'New Query');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(callCount, 2);

    // Resolve the second (newer) query first.
    secondCompleter.complete(
      http.Response(
        json.encode([
          {
            'lat': '-23.55000',
            'lon': '-46.63000',
            'display_name': 'New Place, Centro, São Paulo',
          },
        ]),
        200,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Place'), findsOneWidget);

    // Now resolve the stale first query — it must be discarded.
    firstCompleter.complete(
      http.Response(
        json.encode([
          {
            'lat': '-22.90685',
            'lon': '-43.17290',
            'display_name': 'Stale Place, Rio de Janeiro',
          },
        ]),
        200,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Place'), findsOneWidget);
    expect(find.text('Stale Place'), findsNothing);
  });

  testWidgets('empty response displays localized empty phrase and clear action',
      (tester) async {
    final client = MockClient((request) async {
      return http.Response('[]', 200);
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'NowhereXYZ');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('No places found for this search.'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(find.text('No places found for this search.'), findsNothing);
    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.controller?.text, isEmpty);
  });

  testWidgets(
      'non-200 HTTP response displays localized error phrase and working retry button',
      (tester) async {
    var attempts = 0;
    final client = MockClient((request) async {
      attempts++;
      if (attempts == 1) {
        return http.Response('Service Unavailable', 503);
      }
      return http.Response(
        json.encode([
          {
            'lat': '-23.58742',
            'lon': '-46.65763',
            'display_name': 'Parque Ibirapuera, São Paulo',
          },
        ]),
        200,
      );
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Ibirapuera');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(
      find.text(
          'Could not search places. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Parque Ibirapuera'), findsOneWidget);
  });

  testWidgets(
      'thrown exception displays localized error phrase and working retry button',
      (tester) async {
    var attempts = 0;
    final client = MockClient((request) async {
      attempts++;
      if (attempts == 1) {
        throw http.ClientException('Network unreachable');
      }
      return http.Response(
        json.encode([
          {
            'lat': '-23.58357',
            'lon': '-46.65891',
            'display_name': 'Museu Afro Brasil, Parque Ibirapuera',
          },
        ]),
        200,
      );
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Museu Afro');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(
      find.text(
          'Could not search places. Check your connection and try again.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Museu Afro Brasil'), findsOneWidget);
  });

  testWidgets(
      'search field provides semantic search icon when empty and 48dp clear button when non-empty',
      (tester) async {
    final client = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Search location'), findsOneWidget);
    expect(find.byTooltip('Clear search'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Paulista');
    await tester.pump();

    final clearFinder = find.byTooltip('Clear search');
    expect(clearFinder, findsOneWidget);
    expect(find.bySemanticsLabel('Clear search'), findsOneWidget);
    final clearSize = tester.getSize(clearFinder);
    expect(clearSize.width, greaterThanOrEqualTo(48));
    expect(clearSize.height, greaterThanOrEqualTo(48));

    await tester.tap(clearFinder);
    await tester.pump();

    // Advance past debounce to ensure clearing canceled pending timer.
    await tester.pump(const Duration(milliseconds: 600));
    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.controller?.text, isEmpty);
    expect(find.bySemanticsLabel('Search location'), findsOneWidget);
  });

  testWidgets(
      'applies AMOLED contrast, SafeArea bottom panel, zero BoxShadow, and zero Colors.grey',
      (tester) async {
    final client = MockClient((request) async {
      return http.Response(
        json.encode([
          {
            'lat': '-23.58742',
            'lon': '-46.65763',
            'display_name': 'Parque Ibirapuera, Vila Mariana, São Paulo',
          },
        ]),
        200,
      );
    });

    await tester.pumpWidget(
      _buildTestApp(
        home: LocationPickerPage(
          initialPoint: const LatLng(-23.58742, -46.65763),
          httpClient: client,
          tileProvider: _MemoryTileProvider(),
        ),
      ),
    );
    await tester.pump();

    // Trigger results so dropdown widgets are also inspected.
    await tester.enterText(find.byType(TextField), 'Ibirapuera');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    // Verify confirmation button uses AppColors.onPrimary on AppColors.primary.
    final confirmButton =
        tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(
      confirmButton.style?.backgroundColor?.resolve({}),
      AppColors.primary,
    );
    expect(
      confirmButton.style?.foregroundColor?.resolve({}),
      AppColors.onPrimary,
    );
    final confirmText = tester.widget<Text>(find.text('Confirm location'));
    expect(confirmText.style?.color, AppColors.onPrimary);

    // Verify bottom panel wraps content in SafeArea(top: false).
    final bottomSafeAreas = tester
        .widgetList<SafeArea>(find.byType(SafeArea))
        .where((safeArea) => !safeArea.top)
        .toList();
    expect(bottomSafeAreas, isNotEmpty);

    // Verify zero BoxShadow decorations in the widget tree.
    for (final container
        in tester.widgetList<Container>(find.byType(Container))) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow, isNull);
      }
    }
    for (final decorated
        in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
      final decoration = decorated.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow, isNull);
      }
    }

    // Verify zero Colors.grey text colors in the widget tree.
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(text.style?.color, isNot(Colors.grey));
    }
  });

  testWidgets(
      'confirmation dialog disposes controller cleanly on cancel and confirm',
      (tester) async {
    LocationPickerResult? pickerResult;
    final client = MockClient((request) async => http.Response('[]', 200));

    await tester.pumpWidget(
      _buildTestApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  pickerResult = await Navigator.push<LocationPickerResult>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LocationPickerPage(
                        initialPoint: const LatLng(-23.58742, -46.65763),
                        initialName: 'Parque Ibirapuera',
                        httpClient: client,
                        tileProvider: _MemoryTileProvider(),
                      ),
                    ),
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();

    // Open dialog and cancel.
    await tester.tap(find.text('Confirm location'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm location name'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm location name'), findsNothing);
    expect(pickerResult, isNull);

    // Open dialog again, edit name, and confirm.
    await tester.tap(find.text('Confirm location'));
    await tester.pumpAndSettle();

    final dialogTextField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogTextField, 'Ibirapuera Gate 3');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(pickerResult, isNotNull);
    expect(pickerResult!.name, 'Ibirapuera Gate 3');
    expect(pickerResult!.point.latitude, closeTo(-23.58742, 0.0001));
    expect(pickerResult!.point.longitude, closeTo(-46.65763, 0.0001));
    expect(tester.takeException(), isNull);
  });
}
