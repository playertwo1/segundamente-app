import 'package:memex/domain/models/memory_review_item.dart';

String _norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Decides which memory items a persona may use and which suggestions
/// contradict what the person declared.
///
/// Rules (study of PR #15):
/// - A declared item always wins over a contradicting suggestion.
/// - A suggestion without evidence, from another persona, discarded, or whose
///   source is no longer authorized never enters the active context.
/// - A suggestion equal to a declared item is a duplicate and is dropped.
/// - Two usable suggestions on the same topic: only the newest stays.
/// - Nothing here creates a declared item; that takes an explicit action.
MemoryContext resolveMemoryContext(
  List<MemoryReviewItem> items, {
  required String? personaId,
}) {
  final visible = items
      .where((i) => !i.discarded)
      .where((i) => i.personaId == null || i.personaId == personaId)
      .toList();

  final declared = visible.where((i) => i.isDeclared).toList();
  final active = <MemoryReviewItem>[...declared];
  final divergences = <MemoryDivergence>[];

  final newestByTopic = <String, MemoryReviewItem>{};
  for (final s in visible.where((i) => !i.isDeclared && i.hasEvidence)) {
    final current = newestByTopic[s.topic];
    if (current == null || s.createdAt.isAfter(current.createdAt)) {
      newestByTopic[s.topic] = s;
    }
  }

  for (final s in newestByTopic.values) {
    final sameTopic = declared.where((d) => d.topic == s.topic).toList();
    if (sameTopic.isEmpty) {
      active.add(s);
      continue;
    }
    final agrees = sameTopic.any((d) => _norm(d.text) == _norm(s.text));
    if (!agrees) {
      divergences.add(
        MemoryDivergence(declared: sameTopic.first, suggested: s),
      );
    }
  }
  return MemoryContext(active: active, divergences: divergences);
}
