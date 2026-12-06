import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/memory_review_item.dart';
import 'package:memex/domain/use_cases/memory_precedence.dart';

MemoryReviewItem item(
  String id, {
  String topic = 't',
  String text = 'x',
  MemoryOrigin origin = MemoryOrigin.suggested,
  String? persona,
  String? reason = 'why',
  String? ref = 'src:1',
  bool authorized = true,
  bool discarded = false,
  int day = 1,
}) =>
    MemoryReviewItem(
      id: id,
      topic: topic,
      text: text,
      origin: origin,
      createdAt: DateTime(2026, 12, day),
      personaId: persona,
      reason: reason,
      sourceRef: ref,
      sourceAuthorized: authorized,
      discarded: discarded,
    );

List<String> ids(MemoryContext c) => c.active.map((i) => i.id).toList()..sort();

void main() {
  group('resolveMemoryContext', () {
    test('a declared item beats a contradicting suggestion', () {
      final ctx = resolveMemoryContext([
        item('d', origin: MemoryOrigin.declared, text: 'short'),
        item('s', text: 'long'),
      ], personaId: null);
      expect(ids(ctx), ['d']);
      expect(ctx.divergences, hasLength(1));
      expect(ctx.divergences.single.declared.id, 'd');
      expect(ctx.divergences.single.suggested.id, 's');
    });

    test('the same text is a duplicate, not a divergence', () {
      final ctx = resolveMemoryContext([
        item('d', origin: MemoryOrigin.declared, text: 'Short  answers'),
        item('s', text: 'short answers'),
      ], personaId: null);
      expect(ids(ctx), ['d']);
      expect(ctx.divergences, isEmpty);
    });

    test('a suggestion without evidence never enters the context', () {
      for (final bad in [
        item('s', reason: null),
        item('s', reason: '   '),
        item('s', ref: null),
        item('s', authorized: false),
      ]) {
        expect(ids(resolveMemoryContext([bad], personaId: null)), isEmpty);
      }
    });

    test('a suggestion from another persona is not used', () {
      final theo = item('s', persona: 'theo');
      expect(ids(resolveMemoryContext([theo], personaId: 'aria')), isEmpty);
      expect(ids(resolveMemoryContext([theo], personaId: 'theo')), ['s']);
      expect(ids(resolveMemoryContext([theo], personaId: null)), isEmpty);
    });

    test('a general item reaches every persona', () {
      final general = item('s');
      expect(ids(resolveMemoryContext([general], personaId: 'aria')), ['s']);
    });

    test('a discarded item is not used and not a divergence', () {
      final ctx = resolveMemoryContext([
        item('d', origin: MemoryOrigin.declared, text: 'a', discarded: true),
        item('s', text: 'b', discarded: true),
      ], personaId: null);
      expect(ctx.active, isEmpty);
      expect(ctx.divergences, isEmpty);
    });

    test('only the newest usable suggestion of a topic stays', () {
      final ctx = resolveMemoryContext([
        item('old', day: 1),
        item('new', day: 5),
      ], personaId: null);
      expect(ids(ctx), ['new']);
    });

    test('a suggestion never turns into a declared item by itself', () {
      final ctx = resolveMemoryContext([item('s')], personaId: null);
      expect(ctx.active.single.origin, MemoryOrigin.suggested);
    });
  });
}
