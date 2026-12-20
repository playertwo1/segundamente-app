// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets(
    'TimelineCardDetailFavoriteButton toggles between outline and amber filled bookmark',
    (tester) async {
      var isFavorite = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return TimelineCardDetailFavoriteButton(
                  isFavorite: isFavorite,
                  onPressed: () => setState(() => isFavorite = !isFavorite),
                );
              },
            ),
          ),
        ),
      );

      final buttonFinder =
          find.byKey(const ValueKey('card-detail-favorite-button'));
      expect(buttonFinder, findsOneWidget);

      final initialButton = tester.widget<IconButton>(buttonFinder);
      expect(initialButton.tooltip, UserStorage.l10n.addToFavorites);
      final initialIcon = initialButton.icon as Icon;
      expect(initialIcon.icon, Icons.bookmark_border);
      expect(initialIcon.color, AppColors.textPrimary);
      expect(tester.getSize(buttonFinder).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(buttonFinder).height, greaterThanOrEqualTo(48));

      await tester.tap(buttonFinder);
      await tester.pump();

      final activeButton = tester.widget<IconButton>(buttonFinder);
      expect(activeButton.tooltip, UserStorage.l10n.removeFromFavorites);
      final activeIcon = activeButton.icon as Icon;
      expect(activeIcon.icon, Icons.bookmark);
      expect(activeIcon.color, AppColors.primary);

      await tester.tap(buttonFinder);
      await tester.pump();

      final revertedButton = tester.widget<IconButton>(buttonFinder);
      expect(revertedButton.tooltip, UserStorage.l10n.addToFavorites);
      final revertedIcon = revertedButton.icon as Icon;
      expect(revertedIcon.icon, Icons.bookmark_border);
      expect(revertedIcon.color, AppColors.textPrimary);
    },
  );
}
