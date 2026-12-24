import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/core/widgets/memex_brand_title.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  tearDown(() {
    AppFlavor.init('global');
  });

  test('disables runtime font fetching', () {
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
  });

  testWidgets('AppTheme and brand title resolve bundled fonts offline',
      (tester) async {
    AppFlavor.init('globalDev');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        home: const Scaffold(
          body: Column(
            children: [
              MemexBrandTitle(),
              _ImbueSample(),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(MemexBrandTitle), findsOneWidget);
    expect(find.text('DEV'), findsOneWidget);
    expect(find.text('offline quote'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('registers OFL-Gelasio.txt in LicenseRegistry without duplicating',
      () async {
    configureBundledGoogleFonts();

    final expected = await rootBundle.loadString('google_fonts/OFL-Gelasio.txt');
    final entries = await LicenseRegistry.licenses
        .where((entry) => entry.packages.contains('Gelasio'))
        .toList();

    expect(entries, hasLength(1));
    final entry = entries.single;
    expect(entry.packages, containsAll(['google_fonts', 'Gelasio']));
    final text = entry.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
    expect(text, contains('Gelasio Project Authors'));
    expect(expected, contains('Gelasio Project Authors'));
  });

  testWidgets('HorizonteTokens.displayStyle resolves bundled Gelasio offline',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        home: Scaffold(
          body: Text(
            'Hoje',
            style: HorizonteTokens.displayStyle(fontSize: 34),
          ),
        ),
      ),
    );

    final widget = tester.widget<Text>(find.text('Hoje'));
    expect(widget.style?.fontFamily, 'Gelasio');
    expect(tester.takeException(), isNull);
  });
}

class _ImbueSample extends StatelessWidget {
  const _ImbueSample();

  @override
  Widget build(BuildContext context) {
    return Text(
      'offline quote',
      style: GoogleFonts.imbue(fontWeight: FontWeight.w700, fontSize: 24),
    );
  }
}
