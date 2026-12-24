import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/use_cases/persona_outreach_policy.dart';

void main() {
  // São Paulo is UTC-3; the default silence goes from 00:00 to 08:00.
  DateTime local(int day, int hour, [int minute = 0]) =>
      DateTime.utc(2026, 7, day, hour + 3, minute);
  final settings = ActiveAssistantSettings();

  CharacterConversationTurn turn(
    int id, {
    bool mine = true,
    String origin = 'initiative',
    String? episode,
  }) =>
      CharacterConversationTurn(
        id: id,
        isFromCharacter: mine,
        content: 'texto $id',
        timestamp: local(10, 9),
        origin: origin,
        contactEpisodeId: episode,
      );

  group('nextWake', () {
    test('keeps a wake the persona chose for a normal hour', () {
      expect(
        PersonaOutreachPolicy.nextWake(
          wanted: local(10, 18),
          now: local(10, 10),
          settings: settings,
        ),
        local(10, 18),
      );
    });

    test('a wake too close to the last thought waits the smallest gap', () {
      expect(
        PersonaOutreachPolicy.nextWake(
          wanted: local(10, 10, 5),
          now: local(10, 10),
          settings: settings,
        ),
        local(10, 12),
      );
    });

    test('waits longer after two contacts without an answer', () {
      expect(
        PersonaOutreachPolicy.nextWake(
          wanted: local(10, 11),
          now: local(10, 10),
          settings: settings,
          unansweredContacts: 2,
        ),
        local(10, 16),
      );
    });

    test('a wake in the night goes to after the morning message', () {
      for (final wanted in [local(11, 0), local(11, 3), local(11, 7, 59)]) {
        expect(
          PersonaOutreachPolicy.nextWake(
            wanted: wanted,
            now: local(10, 20),
            settings: settings,
          ),
          local(11, 12),
          reason: '$wanted',
        );
      }
    });

    test('silence that crosses midnight ends on the right day', () {
      final evening = ActiveAssistantSettings(
        quietHoursStartMinutes: 21 * 60,
        quietHoursEndMinutes: 8 * 60,
      );
      expect(
        PersonaOutreachPolicy.outsideSilence(local(10, 22), evening),
        local(11, 12),
      );
      expect(
        PersonaOutreachPolicy.outsideSilence(local(11, 2), evening),
        local(11, 12),
      );
    });

    test('a manual silence that ends at night still waits for the morning', () {
      final silenced = ActiveAssistantSettings(
        silencedUntilIso: local(11, 2).toIso8601String(),
      );
      expect(
        PersonaOutreachPolicy.outsideSilence(local(10, 15), silenced),
        local(11, 12),
      );
    });

    test('without quiet hours the night is a normal hour', () {
      expect(
        PersonaOutreachPolicy.outsideSilence(
          local(11, 3),
          ActiveAssistantSettings(quietHoursEnabled: false),
        ),
        local(11, 3),
      );
    });
  });

  group('canNotify', () {
    bool can(List<DateTime> used, {int unanswered = 0}) =>
        PersonaOutreachPolicy.canNotify(
          now: local(10, 20),
          notifiedToday: used,
          unansweredContacts: unanswered,
        );

    test('allows up to three a day, three hours apart', () {
      expect(can([]), isTrue);
      expect(can([local(10, 9)]), isTrue);
      expect(can([local(10, 9), local(10, 13)]), isTrue);
      expect(can([local(10, 18)]), isFalse);
      expect(can([local(10, 9), local(10, 12), local(10, 15)]), isFalse);
    });

    test('goes back to one a day when nobody answers', () {
      expect(can([], unanswered: 2), isTrue);
      expect(can([local(10, 9)], unanswered: 2), isFalse);
    });
  });

  group('unansweredContacts', () {
    test('counts a burst once and stops at the user message', () {
      expect(
        PersonaOutreachPolicy.unansweredContacts([
          turn(1, episode: 'old'),
          turn(2, mine: false),
          turn(3, episode: 'a'),
          turn(4, episode: 'a'),
          turn(5, episode: 'b'),
        ]),
        2,
      );
    });

    test('an answer to the user is not contact without an answer', () {
      expect(
        PersonaOutreachPolicy.unansweredContacts([
          turn(1, mine: false),
          turn(2, origin: 'conversation'),
        ]),
        0,
      );
      expect(PersonaOutreachPolicy.unansweredContacts(const []), 0);
    });
  });
}
