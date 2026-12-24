import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/widgets/send_confirmation_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    AppFlavor.init('global');
    SharedPreferences.setMockInitialValues(<String, Object>{'language': 'pt'});
    await UserStorage.initL10n();
  });

  group('V3-07 · Conversas, PC, voz e missão', () {
    testWidgets('07-11 SendConfirmationView toggles PrivacyCurtain preview',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 520,
              child: SendConfirmationView(
                outgoingText: 'Trecho confidencial de teste',
                timestampsFound: true,
                pdfUnsupported: false,
                onConfirm: () {},
                onCancel: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(PrivacyCurtain), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('send_privacy_curtain_toggle')));
      await tester.pumpAndSettle();

      final curtain =
          tester.widget<PrivacyCurtain>(find.byType(PrivacyCurtain));
      expect(curtain.obscured, isTrue);
    });
  });
}
