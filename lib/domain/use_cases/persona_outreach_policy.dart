import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/todo_item.dart';

/// When a persona may think about contacting the user, and when that contact
/// may notify (D-095).
///
/// Whether to speak and what to say stays with the persona. This only keeps
/// the rhythm: no model call while the user asked for silence, no second
/// thought right after the last one, and fewer notifications when the persona
/// is talking alone.
abstract final class PersonaOutreachPolicy {
  /// Least time between two thoughts about contact.
  static const Duration minThoughtGap = Duration(hours: 2);

  /// The same gap when the last messages got no answer.
  static const Duration unansweredThoughtGap = Duration(hours: 6);

  /// A wake that falls in the silence moves this far past its end, so the
  /// daily message of the morning comes first.
  static const Duration afterSilence = Duration(hours: 4);

  /// Persona notifications per local day, the daily message included.
  static const int maxNotificationsPerDay = 3;

  static const Duration minNotificationGap = Duration(hours: 3);

  /// Messages in a row without an answer after which the persona steps back.
  static const int unansweredLimit = 2;

  static Duration thoughtGap(int unansweredContacts) =>
      unansweredContacts >= unansweredLimit
          ? unansweredThoughtGap
          : minThoughtGap;

  /// Next moment, not before [wanted], in which the persona may think.
  static DateTime nextWake({
    required DateTime wanted,
    required DateTime now,
    required ActiveAssistantSettings settings,
    int unansweredContacts = 0,
    String timeZone = todoTimeZone,
  }) {
    final earliest = now.add(thoughtGap(unansweredContacts));
    final spaced = wanted.isBefore(earliest) ? earliest : wanted;
    return outsideSilence(spaced, settings, timeZone: timeZone);
  }

  /// [moment] itself, or a time after the silence that covers it.
  static DateTime outsideSilence(
    DateTime moment,
    ActiveAssistantSettings settings, {
    String timeZone = todoTimeZone,
  }) {
    if (!settings.isSilencedAt(moment, timeZone: timeZone)) return moment;
    return settings
        .silenceEndAfter(moment, timeZone: timeZone)
        .add(afterSilence);
  }

  /// Whether one more persona notification fits today. [notifiedToday] holds
  /// the times already used on the local day of [now].
  static bool canNotify({
    required DateTime now,
    required List<DateTime> notifiedToday,
    int unansweredContacts = 0,
  }) {
    if (notifiedToday.isEmpty) return true;
    if (unansweredContacts >= unansweredLimit) return false;
    if (notifiedToday.length >= maxNotificationsPerDay) return false;
    return notifiedToday.every(
      (time) => now.difference(time).abs() >= minNotificationGap,
    );
  }

  /// How many times in a row the persona made contact without an answer.
  /// Bubbles of one burst count once. [recentChat] is oldest first.
  static int unansweredContacts(List<CharacterConversationTurn> recentChat) {
    final episodes = <String>{};
    for (final turn in recentChat.reversed) {
      if (!turn.isFromCharacter) break;
      if (turn.origin != 'initiative') break;
      episodes.add(turn.contactEpisodeId ?? 'message:${turn.id}');
    }
    return episodes.length;
  }
}
