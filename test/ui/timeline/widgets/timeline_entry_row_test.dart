import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/timeline_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting('pt');
  });

  testWidgets('timeline entry: time column left, content right, divider below',
      (tester) async {
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day, 9, 30);
    var taps = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TimelineEntryItem(
          card: TimelineCardModel(
            id: 'c1',
            timestamp: at,
            tags: const [],
            status: 'completed',
            uiConfigs: [
              const UiConfig(
                templateId: 'classic_card',
                data: {'content': 'Caminhada cedo'},
              ),
            ],
          ),
          attachments: const [],
          onTap: () => taps++,
        ),
      ),
    ));
    await tester.pump();

    final time = find.text(DateFormat.Hm('pt').format(at));
    final content = find.textContaining('Caminhada cedo');
    expect(time, findsOneWidget);
    expect(content, findsOneWidget);
    expect(tester.getTopLeft(time).dx, lessThan(tester.getTopLeft(content).dx));

    final row = tester.widget<DecoratedBox>(
        find.ancestor(of: time, matching: find.byType(DecoratedBox)).last);
    final border = (row.decoration as BoxDecoration).border! as Border;
    expect(border.bottom.color, AppColors.divider);

    await tester.tap(content);
    expect(taps, 1);
  });

  testWidgets('time column widens with text scale so a date wraps at its space',
      (tester) async {
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day, 9, 30)
        .subtract(const Duration(days: 1));

    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: Scaffold(
          body: TimelineEntryItem(
            card: TimelineCardModel(
              id: 'c2',
              timestamp: at,
              tags: const [],
              status: 'completed',
              uiConfigs: [
                const UiConfig(
                  templateId: 'classic_card',
                  data: {'content': 'Caminhada cedo'},
                ),
              ],
            ),
            attachments: const [],
            onTap: () {},
          ),
        ),
      ),
    ));
    await tester.pump();

    final column = find
        .ancestor(
          of: find.byWidgetPredicate((w) =>
              w is Text &&
              (w.data ?? '').contains(DateFormat.Hm('pt').format(at))),
          matching: find.byType(SizedBox),
        )
        .first;
    // 60 * 2.0 = 120, capped at 96 so the content keeps room.
    expect(tester.getSize(column).width, 96);
  });

  testWidgets(
      'shows subtle amber favorite indicator only when card is favorite',
      (tester) async {
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day, 10, 0);

    Future<void> pumpCard(
        {required String id, required bool isFavorite}) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TimelineEntryItem(
            card: TimelineCardModel(
              id: id,
              timestamp: at,
              tags: const [],
              status: 'completed',
              isFavorite: isFavorite,
              uiConfigs: [
                const UiConfig(
                  templateId: 'classic_card',
                  data: {'content': 'Nota importante'},
                ),
              ],
            ),
            attachments: const [],
            onTap: () {},
          ),
        ),
      ));
      await tester.pump();
    }

    await pumpCard(id: 'fav-1', isFavorite: true);
    final favIconFinder =
        find.byKey(const ValueKey('timeline-card-favorite-fav-1'));
    expect(favIconFinder, findsOneWidget);
    final favIcon = tester.widget<Icon>(favIconFinder);
    expect(favIcon.icon, Icons.bookmark);
    expect(favIcon.color, AppColors.primary);

    await pumpCard(id: 'plain-1', isFavorite: false);
    expect(
      find.byKey(const ValueKey('timeline-card-favorite-plain-1')),
      findsNothing,
    );
  });

  testWidgets(
      'TimelineEntryItem forwards onRetryTap to waiting_for_network ClassicCard badge',
      (tester) async {
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day, 11, 15);
    var cardTaps = 0;
    var retryTaps = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TimelineEntryItem(
          card: TimelineCardModel(
            id: 'offline-1',
            timestamp: at,
            tags: const [],
            status: 'waiting_for_network',
            uiConfigs: const [
              UiConfig(
                templateId: 'classic_card',
                data: {'content': 'Nota capturada offline'},
              ),
            ],
          ),
          attachments: const [],
          onTap: () => cardTaps++,
          onRetryTap: () => retryTaps++,
        ),
      ),
    ));
    await tester.pump();

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();

    expect(retryTaps, 1);
    expect(cardTaps, 0);
  });

  testWidgets('shows the photo large only when the card does not show it',
      (tester) async {
    Future<void> pump(Map<String, dynamic> data) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: TimelineEntryItem(
                  card: TimelineCardModel(
                    id: 'p1',
                    timestamp: DateTime(2026, 5, 12, 7, 45),
                    tags: const [],
                    status: 'completed',
                    assets: [
                      AssetData(type: 'image', url: 'x/lago_800x600.jpg')
                    ],
                    uiConfigs: [
                      UiConfig(templateId: 'classic_card', data: data),
                    ],
                  ),
                  attachments: const [],
                  onTap: () {},
                ),
              ),
            ),
          ),
        );

    await pump({'content': 'Caminhada'});
    final photo = find.byKey(const ValueKey('timeline_photo_p1'));
    expect(photo, findsOneWidget);
    expect(tester.getSize(photo).width, 800);

    await pump({
      'content': 'Caminhada',
      'images': ['x/lago_800x600.jpg', 'x/pato_800x600.jpg'],
    });
    expect(photo, findsNothing);
  });
}
