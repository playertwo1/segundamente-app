import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';

enum ActiveAssistantFocusKind { task, suggestion, briefing, panel }

/// Where a tray notice should land. A missing target never substitutes another
/// item: the panel opens with an explanation instead.
class ActiveAssistantFocus {
  const ActiveAssistantFocus._({
    required this.kind,
    required this.missing,
    this.id,
    this.dateKey,
    this.period,
  });

  const ActiveAssistantFocus.task(String id)
      : this._(kind: ActiveAssistantFocusKind.task, id: id, missing: false);

  const ActiveAssistantFocus.suggestion(String id)
      : this._(
          kind: ActiveAssistantFocusKind.suggestion,
          id: id,
          missing: false,
        );

  const ActiveAssistantFocus.briefing({
    required String dateKey,
    required DailyBriefingPeriod period,
  }) : this._(
          kind: ActiveAssistantFocusKind.briefing,
          dateKey: dateKey,
          period: period,
          missing: false,
        );

  const ActiveAssistantFocus.panel()
      : this._(kind: ActiveAssistantFocusKind.panel, missing: false);

  const ActiveAssistantFocus.missing()
      : this._(kind: ActiveAssistantFocusKind.panel, missing: true);

  final ActiveAssistantFocusKind kind;
  final bool missing;
  final String? id;
  final String? dateKey;
  final DailyBriefingPeriod? period;
}

ActiveAssistantFocus resolveActiveAssistantFocus({
  required String payload,
  required Iterable<TodoItem> items,
  required ActiveAssistantState state,
}) {
  if (payload.startsWith('aa:task:')) {
    final id = payload.substring('aa:task:'.length);
    final open = items.any(
      (item) => item.id == id && !item.done && !item.isTombstoned,
    );
    if (id.isEmpty || !open) return const ActiveAssistantFocus.missing();
    return ActiveAssistantFocus.task(id);
  }
  if (payload.startsWith('aa:suggestion:')) {
    final id = payload.substring('aa:suggestion:'.length);
    final available = state.personaSuggestions.any(
      (suggestion) => suggestion.id == id && !suggestion.dismissed,
    );
    if (id.isEmpty || !available) return const ActiveAssistantFocus.missing();
    return ActiveAssistantFocus.suggestion(id);
  }
  if (payload.startsWith('aa:briefing:')) {
    final rest = payload.substring('aa:briefing:'.length);
    final parts = rest.split(':');
    if (parts.length != 2 || parts[0].isEmpty) {
      return const ActiveAssistantFocus.missing();
    }
    final period = switch (parts[1]) {
      'morning' => DailyBriefingPeriod.morning,
      'afternoon' => DailyBriefingPeriod.afternoon,
      _ => null,
    };
    final briefing = state.briefing;
    if (period == null ||
        briefing == null ||
        briefing.dateKey != parts[0] ||
        briefing.period != period) {
      return const ActiveAssistantFocus.missing();
    }
    return ActiveAssistantFocus.briefing(dateKey: parts[0], period: period);
  }
  if (payload == 'aa:assistant') return const ActiveAssistantFocus.panel();
  return const ActiveAssistantFocus.missing();
}
