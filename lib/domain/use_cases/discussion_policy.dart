import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';

/// Why a persona was invited to speak.
enum InviteReason {
  /// Called by `@name` or by written name.
  called,

  /// The user opened the floor ("o que vocês acham?", "todos podem opinar").
  openFloor,

  /// Its interests cover something in the message nobody else covers.
  coverage,

  /// Nobody matched; it answers so the message is not left alone (D-090).
  fallback,

  /// Another persona questioned it by name and it has not answered yet.
  questioned,

  /// The talk raised a subject only this persona covers.
  newTopic,
}

typedef DiscussionInvite = ({CharacterModel character, InviteReason reason});

/// Who may speak in a turn, in order. [exclusive] closes the group: nobody
/// outside [invites] may join later in the turn.
typedef DiscussionPlan = ({List<DiscussionInvite> invites, bool exclusive});

/// Local, pure decisions about who speaks in the main chat. No model call, no
/// I/O. There is no participant cap: a persona enters when it adds something.
abstract final class DiscussionPolicy {
  /// Chooses the opening group for [message] among [enabled] personas.
  ///
  /// [recentUserMessages] (oldest first) supply the subject when [message] only
  /// points back to it ("e no domingo?"). [recentSpeakerIds] lets a request for
  /// "outro ponto de vista" bring someone who has not spoken yet.
  static DiscussionPlan open({
    required String message,
    required List<CharacterModel> enabled,
    List<String> recentUserMessages = const [],
    List<String> recentSpeakerIds = const [],
  }) =>
      throw UnimplementedError();

  /// Reassesses the whole catalog after [segments] and returns the one persona
  /// worth a further model call, or null when the talk is done.
  ///
  /// [attempted] holds the `personaId|reason` keys already tried in this turn;
  /// the same key never returns, so the talk always ends.
  static DiscussionInvite? next({
    required String message,
    required DiscussionPlan plan,
    required List<DiscussionSegment> segments,
    required List<CharacterModel> enabled,
    required Set<String> attempted,
  }) =>
      throw UnimplementedError();

  /// Whether [text] only repeats what [earlier] segments already said. Numbers,
  /// negations and exceptions count as new information.
  static bool isRedundant(String text, List<DiscussionSegment> earlier) =>
      throw UnimplementedError();
}
