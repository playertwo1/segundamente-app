import 'package:flutter/material.dart';

import 'package:memex/ui/core/themes/app_colors.dart';

/// Horizonte "Semana elástica" horizontal week strip matching the V3 reference
/// (`docs/v3/imagens/02-11.png` and `docs/v3/palco.html`).
///
/// Renders a row of days (typically 7) with the weekday initial and the day
/// number. One vertical copper pill ([AppColors.primary]) slides to the
/// selected day, whose text turns black ([AppColors.onPrimary]); days that have
/// tasks get a small copper dot below.
class HorizonteWeekStrip extends StatelessWidget {
  const HorizonteWeekStrip({
    super.key,
    required this.days,
    required this.selectedDate,
    required this.onSelectDate,
    this.hasItemsForDay,
  });

  final List<DateTime> days;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final bool Function(DateTime)? hasItemsForDay;

  static const Duration animationDuration = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isEnglish =
        Localizations.maybeLocaleOf(context)?.languageCode == 'en';
    final duration = disableAnimations ? Duration.zero : animationDuration;

    final selectedIndex =
        days.indexWhere((day) => _isSameDay(day, selectedDate));

    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final day in days)
          Expanded(
            child: _WeekDayItem(
              day: day,
              selected: _isSameDay(day, selectedDate),
              hasItems: hasItemsForDay?.call(day) ?? false,
              isEnglish: isEnglish,
              duration: duration,
              onTap: () => onSelectDate(day),
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Stack(
        children: [
          if (selectedIndex >= 0)
            Positioned.fill(
              bottom: _WeekDayItem.dotSpace,
              child: IgnorePointer(
                child: AnimatedAlign(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  alignment: AlignmentDirectional(
                    days.length < 2
                        ? 0
                        : selectedIndex * 2 / (days.length - 1) - 1,
                    0,
                  ),
                  child: FractionallySizedBox(
                    widthFactor: 1 / days.length,
                    heightFactor: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: DecoratedBox(
                        key: const Key('horizonte_week_pill'),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          row,
        ],
      ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _WeekDayItem extends StatelessWidget {
  const _WeekDayItem({
    required this.day,
    required this.selected,
    required this.hasItems,
    required this.isEnglish,
    required this.duration,
    required this.onTap,
  });

  /// The dot and its margins, below the pill.
  static const double dotSpace = 13;

  final DateTime day;
  final bool selected;
  final bool hasItems;
  final bool isEnglish;
  final Duration duration;
  final VoidCallback onTap;

  static const List<String> _ptInitials = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
  static const List<String> _enInitials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const List<String> _ptWeekdays = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
    'Domingo',
  ];
  static const List<String> _enWeekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final index = (day.weekday - 1).clamp(0, 6);
    final initial = isEnglish ? _enInitials[index] : _ptInitials[index];
    final weekdayName = isEnglish ? _enWeekdays[index] : _ptWeekdays[index];
    final semanticsLabel = hasItems
        ? '$weekdayName, ${day.day}, ${isEnglish ? 'with tasks' : 'com tarefas'}'
        : '$weekdayName, ${day.day}';

    final weekdayColor =
        selected ? AppColors.onPrimary : AppColors.textSecondary;
    final dayNumberColor =
        selected ? AppColors.onPrimary : AppColors.textPrimary;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('horizonte_week_day_${day.year}_${day.month}_${day.day}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          initial,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: weekdayColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${day.day}',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: dayNumberColor,
                            fontSize: 18,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w600,
                            height: 1.1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                AnimatedContainer(
                  key: hasItems
                      ? Key(
                          'horizonte_week_dot_${day.year}_${day.month}_${day.day}',
                        )
                      : null,
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  width: hasItems ? 5 : 0,
                  height: 5,
                  decoration: BoxDecoration(
                    color: hasItems ? AppColors.primary : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(height: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
