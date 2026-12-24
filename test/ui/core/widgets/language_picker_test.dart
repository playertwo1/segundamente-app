import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/widgets/language_picker.dart';

void main() {
  testWidgets('compact language value stays inline without code or subtitle',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              const Expanded(child: Text('Choose Language')),
              LanguageValueButton(
                localeTag: 'pt',
                compact: true,
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Português'), findsOneWidget);
    expect(find.text('Portuguese'), findsNothing);
    expect(find.text('PT'), findsNothing);
    expect(find.byIcon(Icons.translate_outlined), findsNothing);
  });

  testWidgets('previews selected language and only applies on confirmation',
      (tester) async {
    String? selectedTag;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    selectedTag = await showLanguagePickerSheet(
                      context: context,
                      selectedLocaleTag: 'en',
                      title: 'Choose Language',
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text('EN'), findsNothing);
    expect(find.text('PT'), findsNothing);
    expect(find.byKey(const Key('language_picker_preview')), findsOneWidget);

    // Apply button stays disabled while selection is unchanged.
    final applyBefore = tester.widget<FilledButton>(
      find.byKey(const Key('language_picker_apply')),
    );
    expect(applyBefore.onPressed, isNull);

    await tester.scrollUntilVisible(
      find.text('Português'),
      200,
      scrollable: find.byType(Scrollable).last,
    );

    await tester.tap(find.text('Português'));
    await tester.pumpAndSettle();

    // Sheet stays open with Portuguese preview until explicitly confirmed.
    expect(find.byType(LanguagePickerSheet), findsOneWidget);
    expect(find.text('Prévia'), findsOneWidget);
    expect(find.text('Bom te ver por aqui'), findsOneWidget);
    expect(selectedTag, isNull);

    await tester.tap(find.byKey(const Key('language_picker_apply')));
    await tester.pumpAndSettle();

    expect(selectedTag, 'pt');
  });

  testWidgets('canceling after preview returns null and leaves original intact',
      (tester) async {
    String? selectedTag = 'sentinel';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    selectedTag = await showLanguagePickerSheet(
                      context: context,
                      selectedLocaleTag: 'en',
                      title: 'Choose Language',
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Português'));
    await tester.pumpAndSettle();
    expect(find.text('Prévia'), findsOneWidget);

    await tester.tap(find.byKey(const Key('language_picker_cancel')));
    await tester.pumpAndSettle();
    expect(selectedTag, isNull);
  });
}
