import 'package:flutter/material.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';

/// Builds the localized priority filter label (e.g. "Prioridade: Urgente").
String todoPriorityFilterSummary(
  AppLocalizations l10n,
  TodoPriority priority,
) =>
    '${l10n.todoPriorityLabel}: ${todoPriorityLabel(l10n, priority)}';

/// Toolbar menu button to pick or clear the global [TodoPriority] filter.
class TodoPriorityFilterButton extends StatelessWidget {
  const TodoPriorityFilterButton({
    super.key,
    required this.l10n,
    required this.selected,
    required this.onSelected,
  });

  final AppLocalizations l10n;
  final TodoPriority? selected;
  final ValueChanged<TodoPriority?> onSelected;

  @override
  Widget build(BuildContext context) {
    final activeSummary =
        selected != null ? todoPriorityFilterSummary(l10n, selected!) : null;
    final isFiltered = selected != null;
    final tooltip = activeSummary == null
        ? l10n.todoPriorityFilterTitle
        : '${l10n.todoPriorityFilterTitle} ($activeSummary)';
    return PopupMenuButton<String>(
      tooltip: tooltip,
      icon: Badge(
        isLabelVisible: isFiltered,
        backgroundColor: AppColors.primary,
        smallSize: 8,
        child: Icon(
          isFiltered ? Icons.filter_alt : Icons.filter_list,
          color: isFiltered ? AppColors.primary : null,
        ),
      ),
      onSelected: (value) => onSelected(
        value == 'all'
            ? null
            : TodoPriority.values
                .firstWhere((priority) => priority.name == value),
      ),
      itemBuilder: (_) => [
        _buildMenuItem(
          value: 'all',
          label: l10n.todoFilterAll,
          isSelected: selected == null,
        ),
        for (final priority in TodoPriority.values)
          _buildMenuItem(
            value: priority.name,
            label: todoPriorityLabel(l10n, priority),
            isSelected: selected == priority,
            color: todoPriorityColor(priority),
          ),
      ],
    );
  }

  PopupMenuItem<String> _buildMenuItem({
    required String value,
    required String label,
    required bool isSelected,
    Color? color,
  }) {
    return PopupMenuItem<String>(
      value: value,
      child: Semantics(
        selected: isSelected,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: color == null ? null : TextStyle(color: color),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 12),
              Icon(
                Icons.check,
                size: 18,
                color: color ?? AppColors.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Banner indicating active list/search filters with a clear action.
class TodoActiveFilterBar extends StatelessWidget {
  const TodoActiveFilterBar({
    super.key,
    required this.clearButtonKey,
    required this.l10n,
    required this.summary,
    required this.priority,
    required this.onClear,
  });

  final Key clearButtonKey;
  final AppLocalizations l10n;
  final String summary;
  final TodoPriority? priority;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.filter_list,
                size: 16,
                color: priority != null
                    ? todoPriorityColor(priority!)
                    : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  summary,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                      ),
                ),
              ),
            ],
          ),
          TextButton(
            key: clearButtonKey,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: onClear,
            child: Text(l10n.todoFilterClear),
          ),
        ],
      ),
    );
  }
}
