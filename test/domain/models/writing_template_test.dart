import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/writing_template.dart';

void main() {
  group('WritingTemplate', () {
    const sample = WritingTemplate(
      id: 'custom_1',
      title: 'Morning Check-In',
      body: '## Morning Check-In\n\n**How I feel:** \n\n**Priorities:**\n- \n',
    );

    test(
        'applyTo empty draft inserts body and positions cursor at first prompt',
        () {
      final result = sample.applyTo('', mode: TemplateApplyMode.append);

      expect(result.text, sample.body);
      expect(
        result.text.substring(0, result.cursorOffset),
        '## Morning Check-In\n\n**How I feel:** ',
      );
    });

    test('applyTo non-empty draft with replace overwrites existing text', () {
      final result = sample.applyTo(
        'Existing thoughts',
        mode: TemplateApplyMode.replace,
      );

      expect(result.text, sample.body);
      expect(
        result.text.substring(0, result.cursorOffset),
        '## Morning Check-In\n\n**How I feel:** ',
      );
    });

    test('applyTo non-empty draft with append preserves existing text above',
        () {
      final result = sample.applyTo(
        'Existing thoughts   ',
        mode: TemplateApplyMode.append,
      );

      expect(result.text, 'Existing thoughts\n\n${sample.body}');
      expect(
        result.text.substring(0, result.cursorOffset),
        'Existing thoughts\n\n## Morning Check-In\n\n**How I feel:** ',
      );
    });

    test('computeCursorOffset falls back to end of content when no prompt line',
        () {
      const plain = 'Plain note without prompt markers';
      expect(WritingTemplate.computeCursorOffset(plain), plain.length);
    });

    test('toJson and fromJson round-trip custom template cleanly', () {
      final updatedAt = DateTime.utc(2026, 12, 25, 9, 30);
      final custom = WritingTemplate(
        id: 'custom_42',
        title: '1:1 Notes',
        body: '## Agenda\n- ',
        updatedAt: updatedAt,
      );

      final parsed = WritingTemplate.fromJson(custom.toJson());
      expect(parsed, equals(custom));
      expect(parsed?.isBuiltIn, isFalse);
    });

    test('fromJson returns null for incomplete entries', () {
      expect(WritingTemplate.fromJson({'id': '', 'title': 'A', 'body': 'B'}),
          isNull);
      expect(WritingTemplate.fromJson({'id': '1', 'title': '  ', 'body': 'B'}),
          isNull);
      expect(WritingTemplate.fromJson({'id': '1', 'title': 'A', 'body': '  '}),
          isNull);
    });
  });
}
