import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/settings/widgets/system_authorization_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const permissionChannel =
      MethodChannel('flutter.baseflow.com/permissions/methods');

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
      if (call.method == 'checkPermissionStatus') {
        return 1; // granted
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, null);
  });

  testWidgets(
      'inherits high-contrast AppBar title and back icon under AMOLED theme',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SystemAuthorizationPage(),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.foregroundColor, isNull);

    final titleElement =
        tester.element(find.text(UserStorage.l10n.systemAuthorization));
    final titleColor = DefaultTextStyle.of(titleElement).style.color!;
    final appBarTheme = Theme.of(titleElement).appBarTheme;
    final bgColor = appBarTheme.backgroundColor!;

    expect(bgColor, AppColors.background);
    expect(titleColor, AppColors.textPrimary);
    expect(_contrastRatio(titleColor, bgColor), greaterThanOrEqualTo(4.5));

    final backButtonElement = tester.element(find.byType(BackButton));
    final iconColor = IconTheme.of(backButtonElement).color!;
    expect(iconColor, AppColors.textPrimary);
    expect(_contrastRatio(iconColor, bgColor), greaterThanOrEqualTo(4.5));
  });
}
