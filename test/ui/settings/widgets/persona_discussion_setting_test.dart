import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/settings/widgets/persona_discussion_setting.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'PersonaDiscussionSetting renders 4 options + token note in PT and EN and saves selected value',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: PersonaDiscussionSetting()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Debate entre personas'), findsOneWidget);
    expect(find.text('Falas extras usam mais tokens.'), findsOneWidget);
    expect(find.text('Uma chamada por mensagem'), findsOneWidget);
    expect(find.text('Até 1 fala extra'), findsOneWidget);
    expect(find.text('Até 3 falas extras'), findsOneWidget);
    expect(find.text('Até 5 falas extras'), findsOneWidget);

    for (final turns in UserStorage.personaExtraTurnOptions) {
      final option = find.byKey(ValueKey('persona-discussion-option-$turns'));
      expect(option, findsOneWidget);
      expect(tester.getSize(option).height, greaterThanOrEqualTo(48.0));
    }

    await tester.tap(find.byKey(const ValueKey('persona-discussion-option-3')));
    await tester.pumpAndSettle();
    expect(await UserStorage.getPersonaExtraTurns(), 3);

    await tester.tap(find.byKey(const ValueKey('persona-discussion-option-5')));
    await tester.pumpAndSettle();
    expect(await UserStorage.getPersonaExtraTurns(), 5);

    // Re-mounting loads the saved setting.
    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'persona_extra_turns': 1,
    });
    await UserStorage.initL10n();

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: SingleChildScrollView(child: PersonaDiscussionSetting()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Persona discussion'), findsOneWidget);
    expect(find.text('Extra turns use more tokens.'), findsOneWidget);
    expect(find.text('One call per message'), findsOneWidget);
    expect(find.text('Up to 1 extra turn'), findsOneWidget);
    expect(find.text('Up to 3 extra turns'), findsOneWidget);
    expect(find.text('Up to 5 extra turns'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
