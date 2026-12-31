import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/ui/settings/widgets/persona_voice_pilot_setting.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const switchKey = ValueKey('persona-voice-pilot-switch');

  tearDown(() {
    VoiceComposer.enabled = false;
  });

  testWidgets(
    'PersonaVoicePilotSetting starts on, toggles persistence and VoiceComposer.enabled, and exposes accessible semantics',
    (tester) async {
      VoiceComposer.enabled = false;
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: PersonaVoicePilotSetting())),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('persona-voice-pilot-setting')),
          findsOneWidget,
        );
        expect(find.text('Piloto de vozes das personas'), findsOneWidget);
        expect(
          find.text(
            'Aplica o tom direto nas 5 personas piloto. Você pode reverter a qualquer momento.',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
          isTrue,
        );
        expect(VoiceComposer.enabled, isTrue);
        expect(await UserStorage.isPersonaVoicePilotEnabled(), isTrue);

        final semanticsFinder = find.bySemanticsLabel(
          RegExp('Piloto de vozes das personas'),
        );
        expect(semanticsFinder, findsOneWidget);
        final initialSemantics = tester.getSemantics(semanticsFinder);
        expect(
            initialSemantics.label, contains('Piloto de vozes das personas'));
        expect(initialSemantics.flagsCollection.isToggled, Tristate.isTrue);

        // Turn OFF first, since the pilot now starts on.
        await tester.tap(find.byKey(switchKey));
        await tester.pumpAndSettle();
        expect(VoiceComposer.enabled, isFalse);

        // Toggle ON.
        await tester.tap(find.byKey(switchKey));
        await tester.pumpAndSettle();

        expect(
          tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
          isTrue,
        );
        expect(VoiceComposer.enabled, isTrue);
        expect(await UserStorage.isPersonaVoicePilotEnabled(), isTrue);
        expect(
          tester.getSemantics(semanticsFinder).flagsCollection.isToggled,
          Tristate.isTrue,
        );

        // Toggle OFF.
        await tester.tap(find.byKey(switchKey));
        await tester.pumpAndSettle();

        expect(
          tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
          isFalse,
        );
        expect(VoiceComposer.enabled, isFalse);
        expect(await UserStorage.isPersonaVoicePilotEnabled(), isFalse);
        expect(
          tester.getSemantics(semanticsFinder).flagsCollection.isToggled,
          Tristate.isFalse,
        );

        // Re-mounting loads saved value and renders EN copy at large text scale.
        await tester.pumpWidget(const SizedBox.shrink());
        SharedPreferences.setMockInitialValues({
          'language': 'en',
          'persona_voice_pilot_enabled': true,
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
                body: SingleChildScrollView(child: PersonaVoicePilotSetting()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Persona voices pilot'), findsOneWidget);
        expect(
          find.text(
            'Applies the direct tone to the 5 pilot personas. You can revert this at any time.',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<SwitchListTile>(find.byKey(switchKey)).value,
          isTrue,
        );
        expect(VoiceComposer.enabled, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
