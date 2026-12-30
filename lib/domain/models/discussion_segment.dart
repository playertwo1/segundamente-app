/// One speaker's part of a main-chat reply, with a stable author and target.
///
/// A turn stays a single `ai` message. Its segments are stored next to the
/// readable text under [storageKey], so a renamed persona keeps its authorship
/// and old messages without the key still open.
class DiscussionSegment {
  const DiscussionSegment({
    required this.id,
    required this.text,
    this.authorId,
    this.authorName,
    this.replyTo,
  });

  static const storageKey = 'persona_segments_v1';

  /// Unique within the message, in speaking order: `s0`, `s1`…
  final String id;
  final String text;

  /// Persona ID, or null for the central answer and for ambiguous names.
  final String? authorId;

  /// Name shown when the segment was written. Null for the central answer.
  final String? authorName;

  /// ID of the earlier segment being answered. Null means the user.
  final String? replyTo;

  bool get isPersona => authorName != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        if (authorId != null) 'author_id': authorId,
        if (authorName != null) 'author_name': authorName,
        if (replyTo != null) 'reply_to': replyTo,
      };

  /// Reads a stored list. Returns null when anything is malformed, so the
  /// caller falls back to the message text instead of showing half a talk.
  static List<DiscussionSegment>? listFromJson(Object? json) {
    if (json is! List || json.isEmpty) return null;
    final seen = <String>{};
    final segments = <DiscussionSegment>[];
    for (final raw in json) {
      if (raw is! Map) return null;
      final id = raw['id'];
      final text = raw['text'];
      final authorId = raw['author_id'];
      final authorName = raw['author_name'];
      final replyTo = raw['reply_to'];
      if (id is! String || id.isEmpty || text is! String) return null;
      if (authorId is! String? || authorName is! String?) return null;
      if (replyTo is! String?) return null;
      if (replyTo != null && !seen.contains(replyTo)) return null;
      if (!seen.add(id)) return null;
      segments.add(
        DiscussionSegment(
          id: id,
          text: text,
          authorId: authorId,
          authorName: authorName,
          replyTo: replyTo,
        ),
      );
    }
    return segments;
  }
}
