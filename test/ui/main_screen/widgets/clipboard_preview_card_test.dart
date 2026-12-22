import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/clipboard_preview_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/main_screen/widgets/clipboard_preview_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'user_id': 'preview-card-test'});
    await UserStorage.initL10n();
  });

  testWidgets('renders compact preview and exposes paste and dismiss actions', (
    tester,
  ) async {
    var pasteCount = 0;
    var dismissCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ClipboardPreviewCard(
            candidate: const ClipboardPreviewCandidate(
              type: ClipboardPreviewCandidateType.text,
              text: 'first line\n\nsecond line',
              previewText: 'first line second line',
              hash: 'hash',
              characterCount: 24,
            ),
            onPaste: () => pasteCount += 1,
            onDismiss: () => dismissCount += 1,
          ),
        ),
      ),
    );

    expect(find.text(UserStorage.l10n.clipboardPreviewTitle), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.clipboardPreviewUnprocessed),
      findsOneWidget,
    );
    expect(find.text('first line second line'), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.clipboardPreviewPasteToInput));
    await tester.pump();
    await tester.tap(find.byTooltip(UserStorage.l10n.ignore));
    await tester.pump();

    expect(pasteCount, 1);
    expect(dismissCount, 1);
  });

  testWidgets('renders image clipboard candidate with add image action', (
    tester,
  ) async {
    var pasteCount = 0;
    var dismissCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ClipboardPreviewCard(
            candidate: const ClipboardPreviewCandidate(
              type: ClipboardPreviewCandidateType.image,
              hash: 'image-hash',
              previewText: '',
              imageUri: 'file:///tmp/clipboard.png',
              mimeType: 'image/png',
              fileName: 'clipboard.png',
            ),
            onPaste: () => pasteCount += 1,
            onDismiss: () => dismissCount += 1,
          ),
        ),
      ),
    );

    expect(
      find.text(UserStorage.l10n.clipboardPreviewImageTitle),
      findsOneWidget,
    );
    expect(
      find.text(UserStorage.l10n.clipboardPreviewImageDescription),
      findsOneWidget,
    );
    expect(
      find.text(UserStorage.l10n.clipboardPreviewAddImageToInput),
      findsOneWidget,
    );

    await tester.tap(
      find.text(UserStorage.l10n.clipboardPreviewAddImageToInput),
    );
    await tester.pump();
    await tester.tap(find.byTooltip(UserStorage.l10n.ignore));
    await tester.pump();

    expect(pasteCount, 1);
    expect(dismissCount, 1);
  });

  testWidgets(
      'uses flat AMOLED v3 surface, primary CTA contrast, and 48dp close target',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: ClipboardPreviewCard(
            candidate: const ClipboardPreviewCandidate(
              type: ClipboardPreviewCandidateType.text,
              text: 'clipboard sample',
              previewText: 'clipboard sample',
              hash: 'sample-hash',
              characterCount: 16,
            ),
            onPaste: () {},
            onDismiss: () {},
          ),
        ),
      ),
    );

    final cardFinder = find.byType(ClipboardPreviewCard);

    // Card uses AppColors.surface with AppColors.divider border and zero BoxShadow.
    final cardMaterial = tester.widget<Material>(
      find.descendant(of: cardFinder, matching: find.byType(Material)).first,
    );
    expect(cardMaterial.color, AppColors.surface);
    expect(cardMaterial.elevation, 0);

    final containers = tester.widgetList<Container>(
      find.descendant(of: cardFinder, matching: find.byType(Container)),
    );
    for (final container in containers) {
      final decoration = container.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow, anyOf(isNull, isEmpty));
      }
    }

    final outerCardDecoration = containers.first.decoration! as BoxDecoration;
    expect(outerCardDecoration.color, AppColors.surface);
    expect(
        (outerCardDecoration.border! as Border).top.color, AppColors.divider);

    // Primary FilledButton uses AppColors.primary background and AppColors.onPrimary foreground.
    final button = tester.widget<FilledButton>(
      find.descendant(of: cardFinder, matching: find.byType(FilledButton)),
    );
    final bgColor = button.style!.backgroundColor!.resolve({});
    final fgColor = button.style!.foregroundColor!.resolve({});
    expect(bgColor, AppColors.primary);
    expect(fgColor, AppColors.onPrimary);
    expect(_contrastRatio(fgColor!, bgColor!), greaterThanOrEqualTo(4.5));
    expect(
      _contrastRatio(bgColor, AppColors.surface),
      greaterThanOrEqualTo(3.0),
    );

    // Close IconButton touch target is at least 48x48dp.
    final closeButtonFinder = find.descendant(
      of: cardFinder,
      matching: find.byType(IconButton),
    );
    final closeSize = tester.getSize(closeButtonFinder);
    expect(closeSize.width, greaterThanOrEqualTo(48));
    expect(closeSize.height, greaterThanOrEqualTo(48));
  });
}

double _contrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}
