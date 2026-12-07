/// Who wrote a memory item. A declared item was written or edited by the
/// person; a suggested item was inferred and waits for review.
enum MemoryOrigin { declared, suggested }

/// One reviewable memory item (prototype of the transparent-memory study,
/// PR #15). Pure data: no Flutter, no storage.
class MemoryReviewItem {
  const MemoryReviewItem({
    required this.id,
    required this.topic,
    required this.text,
    required this.origin,
    required this.createdAt,
    this.personaId,
    this.reason,
    this.sourceRef,
    this.sourceLabel,
    this.sourceAuthorized = true,
    this.discarded = false,
  });

  final String id;

  /// Items about the same thing share a topic; it drives precedence.
  final String topic;
  final String text;
  final MemoryOrigin origin;
  final DateTime createdAt;

  /// `null` means the item applies to every persona.
  final String? personaId;

  /// Why the item was suggested. Missing evidence makes a suggestion unusable.
  final String? reason;

  /// Opaque local identifier of the source. Never the raw content.
  final String? sourceRef;
  final String? sourceLabel;

  /// False once the person revoked the source or it was removed.
  final bool sourceAuthorized;

  /// Tombstone: a discarded item is never recreated by a later read.
  final bool discarded;

  bool get isDeclared => origin == MemoryOrigin.declared;

  /// A suggestion is usable only with a reason, a source reference and an
  /// authorized source. Evidence is never invented.
  bool get hasEvidence =>
      (reason ?? '').trim().isNotEmpty &&
      (sourceRef ?? '').trim().isNotEmpty &&
      sourceAuthorized;

  MemoryReviewItem copyWith({
    String? text,
    MemoryOrigin? origin,
    bool? sourceAuthorized,
    bool? discarded,
  }) {
    return MemoryReviewItem(
      id: id,
      topic: topic,
      text: text ?? this.text,
      origin: origin ?? this.origin,
      createdAt: createdAt,
      personaId: personaId,
      reason: reason,
      sourceRef: sourceRef,
      sourceLabel: sourceLabel,
      sourceAuthorized: sourceAuthorized ?? this.sourceAuthorized,
      discarded: discarded ?? this.discarded,
    );
  }
}

/// A suggestion that contradicts something the person declared.
class MemoryDivergence {
  const MemoryDivergence({required this.declared, required this.suggested});

  final MemoryReviewItem declared;
  final MemoryReviewItem suggested;
}

/// What a persona may use right now, and what needs the person's attention.
class MemoryContext {
  const MemoryContext({required this.active, required this.divergences});

  final List<MemoryReviewItem> active;
  final List<MemoryDivergence> divergences;
}
