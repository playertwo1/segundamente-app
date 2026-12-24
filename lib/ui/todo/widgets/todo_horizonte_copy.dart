import 'package:flutter/widgets.dart';

/// Local EN/PT strings for V3-02 Horizonte Todo surfaces.
///
/// Kept local to `lib/ui/todo/` to avoid modifying ARB files while preserving
/// the app's English/Portuguese-only contract (D-012).
abstract final class TodoHorizonteCopy {
  static bool _isEn(BuildContext context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'en';

  static String undoCompletion(BuildContext context) =>
      _isEn(context) ? 'Undo completion' : 'Desfazer conclusão';

  static String taskCompletedBanner(BuildContext context, String title) =>
      _isEn(context) ? 'Completed: $title' : 'Concluída: $title';

  static String nextOccurrenceLabel(BuildContext context, String dateLabel) =>
      _isEn(context) ? 'Next · $dateLabel' : 'Próxima · $dateLabel';

  static String addToMyDay(BuildContext context) =>
      _isEn(context) ? 'Add to my day' : 'Incluir no meu dia';

  static String removeFromMyDay(BuildContext context) =>
      _isEn(context) ? 'Remove from my day' : 'Remover do meu dia';

  static String plannedForToday(BuildContext context) =>
      _isEn(context) ? 'Planned for today' : 'No meu dia';

  static String plannedForDate(BuildContext context, String dateLabel) =>
      _isEn(context) ? 'Planned · $dateLabel' : 'Planejada · $dateLabel';

  static String plannedCountLabel(BuildContext context, int count) {
    if (_isEn(context)) {
      return count == 1 ? '1 planned for today' : '$count planned for today';
    }
    return count == 1 ? '1 escolhida para hoje' : '$count escolhidas para hoje';
  }

  static String plannedDayHint(BuildContext context) => _isEn(context)
      ? 'Does not change deadline or reminder'
      : 'Não altera o prazo nem o lembrete';

  static String repeatScopeTitle(BuildContext context) =>
      _isEn(context) ? 'Apply change to' : 'Aplicar alteração em';

  static String repeatScopeThisOccurrence(BuildContext context) =>
      _isEn(context) ? 'This occurrence only' : 'Só esta ocorrência';

  static String repeatScopeEntireSeries(BuildContext context) =>
      _isEn(context) ? 'Entire series' : 'Toda a série';

  static String switchEnabled(BuildContext context) =>
      _isEn(context) ? 'Enabled' : 'Ativado';

  static String switchDisabled(BuildContext context) =>
      _isEn(context) ? 'Disabled' : 'Desativado';

  static String calendarMonthLabel(BuildContext context, String monthYear) =>
      monthYear;

  static String calendarJournalSection(BuildContext context) =>
      _isEn(context) ? 'Journal entries' : 'Registros no diário';

  static String calendarEmptyHint(BuildContext context) =>
      _isEn(context) ? 'No records on this day' : 'Sem registros neste dia';
}
