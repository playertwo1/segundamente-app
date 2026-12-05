import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/use_cases/todo_date_suggestion.dart';

void main() {
  // 2026-11-13 15:00 UTC = 2026-11-13 12:00 BRT (Friday)
  final fixedNow = DateTime.utc(2026, 11, 13, 15);

  test('detects "amanhã" inside a phrase without modifying original text', () {
    final suggestion = detectTodoDateSuggestion(
      'relatório de amanhã da diretoria',
      now: fixedNow,
    );
    expect(suggestion, isNotNull);
    expect(suggestion!.kind, TodoDateSuggestionKind.tomorrow);
    expect(suggestion.isoDate, '2026-11-14');
    expect(suggestion.matchedPhrase, 'amanhã');
  });

  test('detects "hoje", explicit ISO/BR dates, and weekdays', () {
    expect(
      detectTodoDateSuggestion('Pagar conta hoje', now: fixedNow)?.isoDate,
      '2026-11-13',
    );
    expect(
      detectTodoDateSuggestion('Entrega 20/12', now: fixedNow)?.isoDate,
      '2026-12-20',
    );
    expect(
      detectTodoDateSuggestion('Prazo 2026-12-25', now: fixedNow)?.isoDate,
      '2026-12-25',
    );
    // Fixed now is Friday 2026-11-13 -> next Monday is 2026-11-16
    expect(
      detectTodoDateSuggestion('Reunião segunda', now: fixedNow)?.isoDate,
      '2026-11-16',
    );
  });

  test('ignores impossible dates and plain text', () {
    expect(
      detectTodoDateSuggestion('Reunião 31/02', now: fixedNow),
      isNull,
    );
    expect(
      detectTodoDateSuggestion('Comprar café', now: fixedNow),
      isNull,
    );
  });
}
