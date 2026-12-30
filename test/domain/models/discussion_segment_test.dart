import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/use_cases/persona_reply_segments.dart';

void main() {
  const personas = [
    (id: 'lia', name: 'Lia'),
    (id: 'rui', name: 'Rui Atento'),
  ];

  test('keeps order, authors and targets, including a returning persona', () {
    final segments = buildDiscussionSegments(
      'Ok.\n\n**Lia:** Lança sexta.\n\n**Rui Atento → Lia:** E os bugs?\n\n'
      '**Lia -> Rui Atento:** Então segunda.',
      personas,
    );
    expect(segments.map((s) => s.authorId), [null, 'lia', 'rui', 'lia']);
    expect(segments.map((s) => s.replyTo), [null, null, 's1', 's2']);
    expect(segments.last.text, 'Então segunda.');
  });

  test('a target that has not spoken, is unknown or is the author is dropped',
      () {
    for (final label in ['Lia → Rui Atento', 'Lia → Beto', 'Lia → Lia']) {
      final segments = buildDiscussionSegments('**$label:** Oi.', personas);
      expect(segments.single.authorId, 'lia', reason: label);
      expect(segments.single.replyTo, isNull, reason: label);
    }
  });

  test('homonyms keep the name without guessing an ID', () {
    final segments = buildDiscussionSegments('**Lia:** Oi.', [
      ...personas,
      (id: 'lia2', name: 'Lia'),
    ]);
    expect(segments.single.authorName, 'Lia');
    expect(segments.single.authorId, isNull);
  });

  test('survives a JSON round trip and rejects malformed lists', () {
    final segments = buildDiscussionSegments(
      'Ok.\n\n**Lia:** Um.\n\n**Rui Atento → Lia:** Dois.',
      personas,
    );
    final json = segments.map((s) => s.toJson()).toList();
    final back = DiscussionSegment.listFromJson(json)!;
    expect(back.map((s) => s.toJson()), json);

    expect(DiscussionSegment.listFromJson(null), isNull);
    expect(DiscussionSegment.listFromJson([]), isNull);
    expect(
      DiscussionSegment.listFromJson([
        {'id': 's0', 'text': 'a', 'reply_to': 's1'},
        {'id': 's1', 'text': 'b'},
      ]),
      isNull,
    );
    expect(
      DiscussionSegment.listFromJson([
        {'id': 's0', 'text': 'a'},
        {'id': 's0', 'text': 'b'},
      ]),
      isNull,
    );
  });
}
