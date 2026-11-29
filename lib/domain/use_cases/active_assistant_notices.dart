import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';

enum ActiveAssistantNoticeKind {
  briefingMorning,
  briefingAfternoon,
  stalledOne,
  stalledMany,
  suggestion,
}

class ActiveAssistantNotice {
  const ActiveAssistantNotice({
    required this.dedupKey,
    required this.payload,
    required this.kind,
    required this.title,
    required this.body,
    this.count = 0,
  });

  final String dedupKey;
  final String payload;
  final ActiveAssistantNoticeKind kind;
  final String title;
  final String body;
  final int count;
}

/// Chooses which Assistente Ativo rows become a tray notice.
///
/// One pass never replays an older briefing: only the briefing already in
/// [state] is eligible. Several stalled tasks become one notice, so a restart
/// does not dump one alert per overdue task.
class ActiveAssistantNotices {
  ActiveAssistantNotices._();

  static const assistantPayload = 'aa:assistant';

  static List<ActiveAssistantNotice> plan({
    required ActiveAssistantState state,
    required DateTime now,
    required Set<String> alreadyPosted,
    String timeZone = todoTimeZone,
  }) {
    final settings = state.settings;
    if (settings.isSilencedAt(now, timeZone: timeZone)) return const [];

    final notices = <ActiveAssistantNotice>[];
    final briefing = state.briefing;
    if (briefing != null && !briefing.isEmpty) {
      final allowed = switch (briefing.period) {
        DailyBriefingPeriod.morning => settings.morningBriefingEnabled,
        DailyBriefingPeriod.afternoon => settings.afternoonBriefingEnabled,
      };
      if (allowed) {
        final body = _itemTitles([
          ...briefing.overdueItems,
          ...briefing.todayCommitments,
          ...briefing.priorityItems,
        ]);
        if (body.isNotEmpty) {
          final key = 'briefing:${briefing.dateKey}:${briefing.period.name}';
          notices.add(
            ActiveAssistantNotice(
              dedupKey: key,
              payload: 'aa:briefing:${briefing.dateKey}:${briefing.period.name}',
              kind: briefing.period == DailyBriefingPeriod.morning
                  ? ActiveAssistantNoticeKind.briefingMorning
                  : ActiveAssistantNoticeKind.briefingAfternoon,
              title: '',
              body: body,
            ),
          );
        }
      }
    }

    if (settings.stalledReminderEnabled && state.stalledNudges.isNotEmpty) {
      final nudges = [
        for (final nudge in state.stalledNudges)
          if (nudge.item.text.trim().isNotEmpty) nudge,
      ];
      if (nudges.length == 1) {
        final nudge = nudges.single;
        notices.add(
          ActiveAssistantNotice(
            dedupKey: 'stalled:${nudge.item.id}',
            payload: 'aa:task:${nudge.item.id}',
            kind: ActiveAssistantNoticeKind.stalledOne,
            title: nudge.item.text.trim(),
            body: '',
            count: nudge.stalledDays,
          ),
        );
      } else if (nudges.length > 1) {
        final ids = [for (final nudge in nudges) nudge.item.id]..sort();
        notices.add(
          ActiveAssistantNotice(
            dedupKey: 'stalled:${ids.join(',')}',
            payload: assistantPayload,
            kind: ActiveAssistantNoticeKind.stalledMany,
            title: '',
            body: _rawTitles([for (final nudge in nudges) nudge.item.text]),
            count: nudges.length,
          ),
        );
      }
    }

    if (settings.personaSuggestionsEnabled) {
      final today = TodoScheduleCalculator.dateTimeInTimeZone(now, timeZone);
      for (final suggestion in state.personaSuggestions) {
        final created = DateTime.tryParse(suggestion.createdAt);
        if (created == null || suggestion.message.trim().isEmpty) continue;
        final local =
            TodoScheduleCalculator.dateTimeInTimeZone(created, timeZone);
        final sameDay = local.year == today.year &&
            local.month == today.month &&
            local.day == today.day;
        if (!sameDay) continue;
        notices.add(
          ActiveAssistantNotice(
            dedupKey: 'suggestion:${suggestion.id}',
            payload: 'aa:suggestion:${suggestion.id}',
            kind: ActiveAssistantNoticeKind.suggestion,
            title: suggestion.characterName,
            body: suggestion.message.trim(),
          ),
        );
      }
    }

    return [
      for (final notice in notices)
        if (!alreadyPosted.contains(notice.dedupKey)) notice,
    ];
  }

  static String _itemTitles(List<TodoItem> items) =>
      _rawTitles([for (final item in items) item.text]);

  static String _rawTitles(List<String> titles) {
    final texts = <String>[];
    for (final title in titles) {
      final text = title.trim();
      if (text.isEmpty || texts.contains(text)) continue;
      texts.add(text);
      if (texts.length == 3) break;
    }
    return texts.join(' · ');
  }
}
