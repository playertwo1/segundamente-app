import 'package:flutter/foundation.dart';

import 'package:memex/domain/models/memory_review_item.dart';
import 'package:memex/domain/use_cases/memory_precedence.dart';

/// Where review state lives. The prototype only has the in-memory version;
/// a real one would be a projection over the existing memory storage (study
/// of PR #15), never a second source of truth.
abstract class MemoryReviewStore {
  Future<List<MemoryReviewItem>> read();
  Future<void> write(List<MemoryReviewItem> items);
}

class InMemoryMemoryReviewStore implements MemoryReviewStore {
  InMemoryMemoryReviewStore(List<MemoryReviewItem> seed) : _items = [...seed];

  List<MemoryReviewItem> _items;

  @override
  Future<List<MemoryReviewItem>> read() async => [..._items];

  @override
  Future<void> write(List<MemoryReviewItem> items) async {
    _items = [...items];
  }
}

/// A scope the person can look at: every persona, or one persona.
class MemoryScopeTab {
  const MemoryScopeTab({required this.personaId, required this.label});

  /// `null` is the general scope (applies to every persona).
  final String? personaId;
  final String label;
}

/// Review of memory items by scope. Every change is an explicit action, is
/// persisted, and can be undone. Nothing is created from a suggestion unless
/// the person accepts it.
class MemoryReviewViewModel extends ChangeNotifier {
  MemoryReviewViewModel({
    required MemoryReviewStore store,
    required this.scopes,
  }) : _store = store;

  final MemoryReviewStore _store;
  final List<MemoryScopeTab> scopes;

  List<MemoryReviewItem> _items = const [];
  final List<List<MemoryReviewItem>> _undo = [];
  bool isLoading = true;

  bool get canUndo => _undo.isNotEmpty;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    _items = await _store.read();
    isLoading = false;
    notifyListeners();
  }

  /// Items shown for a scope: the persona's own and the general ones, both
  /// including unusable suggestions so the person can discard them. Discarded
  /// items stay hidden (they are tombstones, not memories).
  List<MemoryReviewItem> itemsFor(String? personaId) {
    final list = _items
        .where((i) => !i.discarded)
        .where((i) => personaId == null
            ? i.personaId == null
            : i.personaId == personaId)
        .toList()
      ..sort((a, b) {
        if (a.isDeclared != b.isDeclared) return a.isDeclared ? -1 : 1;
        return b.createdAt.compareTo(a.createdAt);
      });
    return list;
  }

  /// What a persona would actually use now, plus contradictions to review.
  MemoryContext contextFor(String? personaId) =>
      resolveMemoryContext(_items, personaId: personaId);

  bool isUsable(MemoryReviewItem item) {
    if (item.isDeclared) return true;
    final ctx = contextFor(item.personaId);
    return ctx.active.any((i) => i.id == item.id);
  }

  Future<void> accept(String id) =>
      _change(id, (i) => i.copyWith(origin: MemoryOrigin.declared));

  Future<void> edit(String id, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final target = _byId(id);
    if (target == null || !target.isDeclared) return;
    await _change(id, (i) => i.copyWith(text: clean));
  }

  /// Replaces what the person declared on the same topic with this suggestion.
  /// One explicit action and one undo step; the old item keeps a tombstone.
  Future<void> useSuggestionInstead(String suggestedId) async {
    final s = _byId(suggestedId);
    if (s == null || s.isDeclared) return;
    _undo.add(_items);
    _items = [
      for (final i in _items)
        if (i.id == suggestedId)
          i.copyWith(origin: MemoryOrigin.declared)
        else if (i.isDeclared &&
            i.topic == s.topic &&
            (i.personaId == null || i.personaId == s.personaId))
          i.copyWith(discarded: true)
        else
          i,
    ];
    await _store.write(_items);
    notifyListeners();
  }

  /// Discards a suggestion or revokes a declared item. It leaves a tombstone,
  /// so a later read does not bring it back.
  Future<void> discard(String id) =>
      _change(id, (i) => i.copyWith(discarded: true));

  /// The person removed a source: its suggestions stop being usable and stop
  /// citing it as valid.
  Future<void> removeSource(String sourceRef) async {
    _undo.add(_items);
    _items = [
      for (final i in _items)
        i.sourceRef == sourceRef ? i.copyWith(sourceAuthorized: false) : i,
    ];
    await _store.write(_items);
    notifyListeners();
  }

  Future<void> undo() async {
    if (_undo.isEmpty) return;
    _items = _undo.removeLast();
    await _store.write(_items);
    notifyListeners();
  }

  MemoryReviewItem? _byId(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<void> _change(
    String id,
    MemoryReviewItem Function(MemoryReviewItem) fn,
  ) async {
    if (_byId(id) == null) return;
    _undo.add(_items);
    _items = [for (final i in _items) i.id == id ? fn(i) : i];
    await _store.write(_items);
    notifyListeners();
  }
}

/// Fictitious data for the prototype. No real preference, person, client or
/// message appears here.
List<MemoryReviewItem> sampleMemoryReviewItems() {
  final base = DateTime(2026, 12, 1, 9);
  return [
    MemoryReviewItem(
      id: 'd1',
      topic: 'greeting',
      text: 'Prefer short answers in the morning.',
      origin: MemoryOrigin.declared,
      createdAt: base,
    ),
    MemoryReviewItem(
      id: 'd2',
      topic: 'tone',
      text: 'Keep a calm and direct tone.',
      origin: MemoryOrigin.declared,
      createdAt: base.add(const Duration(days: 1)),
      personaId: 'aria',
    ),
    MemoryReviewItem(
      id: 's1',
      topic: 'greeting',
      text: 'Likes long, detailed answers.',
      origin: MemoryOrigin.suggested,
      createdAt: base.add(const Duration(days: 3)),
      reason: 'Asked for more detail in 3 recent chats.',
      sourceRef: 'chat:sample-1',
      sourceLabel: 'Sample chat A',
    ),
    MemoryReviewItem(
      id: 's2',
      topic: 'schedule',
      text: 'Usually plans the week on Sunday evening.',
      origin: MemoryOrigin.suggested,
      createdAt: base.add(const Duration(days: 4)),
      reason: 'Created tasks on Sunday evening 4 weeks in a row.',
      sourceRef: 'todo:sample-2',
      sourceLabel: 'Sample task list',
    ),
    MemoryReviewItem(
      id: 's3',
      topic: 'music',
      text: 'Might enjoy instrumental music while working.',
      origin: MemoryOrigin.suggested,
      createdAt: base.add(const Duration(days: 5)),
    ),
    MemoryReviewItem(
      id: 's4',
      topic: 'tone',
      text: 'Likes playful jokes.',
      origin: MemoryOrigin.suggested,
      createdAt: base.add(const Duration(days: 5)),
      personaId: 'theo',
      reason: 'Replied with laughter to jokes twice.',
      sourceRef: 'chat:sample-3',
      sourceLabel: 'Sample chat B',
    ),
  ];
}

const sampleMemoryScopes = [
  MemoryScopeTab(personaId: null, label: 'General'),
  MemoryScopeTab(personaId: 'aria', label: 'Aria'),
  MemoryScopeTab(personaId: 'theo', label: 'Theo'),
];
