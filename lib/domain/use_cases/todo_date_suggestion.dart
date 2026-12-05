import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';

enum TodoDateSuggestionKind { today, tomorrow, explicitDate, weekday }

/// A non-destructive date suggestion detected in free-form task text.
///
/// Never auto-applies itself and never mutates the task title; the UI presents
/// it as a removable pill that the user can accept or dismiss.
class TodoDateSuggestion {
  const TodoDateSuggestion({
    required this.date,
    required this.isoDate,
    required this.matchedPhrase,
    required this.kind,
  });

  final DateTime date;
  final String isoDate;
  final String matchedPhrase;
  final TodoDateSuggestionKind kind;
}

final _isoPattern = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
final _brPattern = RegExp(r'\b(\d{1,2})/(\d{1,2})(?:/(\d{4}))?\b');
final _wordPattern = RegExp(
  r'(?:^|\s)([^\s,.;:!?]+(?:-[^\s,.;:!?]+)?)(?=$|\s|[,.;:!?])',
);

const Map<String, int> _weekdayTokens = {
  'segunda': DateTime.monday,
  'segunda-feira': DateTime.monday,
  'monday': DateTime.monday,
  'terca': DateTime.tuesday,
  'terca-feira': DateTime.tuesday,
  'tuesday': DateTime.tuesday,
  'quarta': DateTime.wednesday,
  'quarta-feira': DateTime.wednesday,
  'wednesday': DateTime.wednesday,
  'quinta': DateTime.thursday,
  'quinta-feira': DateTime.thursday,
  'thursday': DateTime.thursday,
  'sexta': DateTime.friday,
  'sexta-feira': DateTime.friday,
  'friday': DateTime.friday,
  'sabado': DateTime.saturday,
  'saturday': DateTime.saturday,
  'domingo': DateTime.sunday,
  'sunday': DateTime.sunday,
};

/// Scans [text] locally (no network, no AI) for an explicit or relative date
/// cue and returns a suggestion, or null when none is found.
TodoDateSuggestion? detectTodoDateSuggestion(
  String text, {
  required DateTime now,
  String timeZone = todoTimeZone,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;

  final today = TodoScheduleCalculator.dateForShortcut(
    TodoDateShortcut.today,
    now: now,
    timeZone: timeZone,
  );

  // 1) Explicit ISO date (YYYY-MM-DD)
  final isoMatch = _isoPattern.firstMatch(trimmed);
  if (isoMatch != null) {
    final date = _validDate(
      int.parse(isoMatch.group(1)!),
      int.parse(isoMatch.group(2)!),
      int.parse(isoMatch.group(3)!),
    );
    if (date != null) {
      return TodoDateSuggestion(
        date: date,
        isoDate: _formatIso(date),
        matchedPhrase: isoMatch.group(0)!,
        kind: TodoDateSuggestionKind.explicitDate,
      );
    }
  }

  // 2) Explicit BR date (DD/MM or DD/MM/YYYY)
  final brMatch = _brPattern.firstMatch(trimmed);
  if (brMatch != null) {
    final day = int.parse(brMatch.group(1)!);
    final month = int.parse(brMatch.group(2)!);
    final explicitYear = brMatch.group(3);
    var year = explicitYear != null ? int.parse(explicitYear) : today.year;
    var date = _validDate(year, month, day);
    if (date != null && explicitYear == null && date.isBefore(today)) {
      date = _validDate(year + 1, month, day);
    }
    if (date != null) {
      return TodoDateSuggestion(
        date: date,
        isoDate: _formatIso(date),
        matchedPhrase: brMatch.group(0)!,
        kind: TodoDateSuggestionKind.explicitDate,
      );
    }
  }

  // 3) Relative tokens ("hoje", "amanhã", weekdays)
  for (final match in _wordPattern.allMatches(trimmed)) {
    final raw = match.group(1)!;
    final token = _foldDiacritics(raw.toLowerCase());
    if (token == 'hoje' || token == 'today') {
      return TodoDateSuggestion(
        date: today,
        isoDate: _formatIso(today),
        matchedPhrase: raw,
        kind: TodoDateSuggestionKind.today,
      );
    }
    if (token == 'amanha' || token == 'tomorrow') {
      final tomorrow = today.add(const Duration(days: 1));
      return TodoDateSuggestion(
        date: tomorrow,
        isoDate: _formatIso(tomorrow),
        matchedPhrase: raw,
        kind: TodoDateSuggestionKind.tomorrow,
      );
    }
    final targetWeekday = _weekdayTokens[token];
    if (targetWeekday != null) {
      var delta = (targetWeekday - today.weekday + 7) % 7;
      if (delta == 0) delta = 7;
      final nextWeekday = today.add(Duration(days: delta));
      return TodoDateSuggestion(
        date: nextWeekday,
        isoDate: _formatIso(nextWeekday),
        matchedPhrase: raw,
        kind: TodoDateSuggestionKind.weekday,
      );
    }
  }

  return null;
}

DateTime? _validDate(int year, int month, int day) {
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return null;
  }
  return date;
}

String _formatIso(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _foldDiacritics(String input) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    final idx = from.indexOf(ch);
    buffer.write(idx >= 0 ? to[idx] : ch);
  }
  return buffer.toString();
}
