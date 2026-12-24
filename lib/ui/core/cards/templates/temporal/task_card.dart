import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/card_props.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/l10n/app_localizations_en.dart';
import 'package:memex/ui/core/cards/ui/glass_card.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';
import 'package:memex/utils/date_util.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class TaskCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final VoidCallback? onTap;
  final String? cardId;
  final int? configIndex;
  final Function(String cardId, int configIndex, Map<String, dynamic> data)?
      onUpdate;

  const TaskCard({
    super.key,
    required this.data,
    this.onTap,
    this.cardId,
    this.configIndex,
    this.onUpdate,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  late bool _isCompleted;
  late List<dynamic> _subtasks;

  @override
  void initState() {
    super.initState();
    _initializeState();
  }

  @override
  void didUpdateWidget(TaskCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data) {
      _initializeState();
    }
  }

  void _initializeState() {
    _subtasks = (cardList(widget.data['subtasks']) ?? const [])
        .whereType<Map>()
        .map((task) => Map<String, dynamic>.from(task))
        .toList();
    _isCompleted = isCardTaskChecked(widget.data['is_completed']) ||
        (_subtasks.isNotEmpty &&
            _subtasks.every((task) => isCardTaskChecked(task['completed'])));
    if (_isCompleted && _subtasks.isNotEmpty) {
      _subtasks = _setSubtasksCompletion(_subtasks, completed: true);
    }
  }

  void _toggleCompletion() {
    setState(() {
      _isCompleted = !_isCompleted;
      if (_subtasks.isNotEmpty) {
        _subtasks = _setSubtasksCompletion(_subtasks, completed: _isCompleted);
      }
    });
    _updateData();
  }

  void _toggleSubtask(int index) {
    setState(() {
      final task = Map<String, dynamic>.from(_subtasks[index]);
      task['completed'] = !isCardTaskChecked(task['completed']);
      _subtasks[index] = task;
      _isCompleted = _subtasks.isNotEmpty &&
          _subtasks.every((task) => isCardTaskChecked(task['completed']));
    });
    _updateData();
  }

  void _updateData() {
    if (widget.cardId != null &&
        widget.configIndex != null &&
        widget.onUpdate != null) {
      widget.onUpdate!(widget.cardId!, widget.configIndex!, {
        'is_completed': _isCompleted,
        'subtasks': _subtasks,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsEn();
    final String title = cardText(widget.data['title']) ?? 'Task';
    final bool hasSubtasks = _subtasks.isNotEmpty;
    final dueDate = parseLocalDateTime(widget.data['due_date']);
    final dueDateLabel = dueDate == null
        ? widget.data['due_date']?.toString()
        : DateFormat.yMd(UserStorage.l10n.localeName).add_Hm().format(dueDate);

    return GlassCard(
      onTap: widget.onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header (Main Title)
          Row(
            children: [
              AppIconActionButton(
                key: widget.cardId == null
                    ? null
                    : ValueKey('task_card_toggle_${widget.cardId}'),
                semanticLabel:
                    _isCompleted ? l10n.todoReopenTask : l10n.todoMarkDone,
                checked: _isCompleted,
                onTap: _toggleCompletion,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary,
                      width: 2,
                    ),
                    color:
                        _isCompleted ? AppColors.primary : Colors.transparent,
                  ),
                  child: _isCompleted
                      ? const Icon(
                          Icons.check,
                          size: 12,
                          color: AppColors.onPrimary,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    decoration:
                        _isCompleted ? TextDecoration.lineThrough : null,
                    decorationColor: AppColors.textTertiary,
                  ),
                ),
              ),
              if (widget.data['priority'] == 'high')
                const Icon(
                  Icons.priority_high,
                  size: 16,
                  color: Color(0xFFF43F5E),
                ),
            ],
          ),
          if (hasSubtasks) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ..._subtasks.asMap().entries.map((entry) {
              final int index = entry.key;
              final Map<String, dynamic> task = entry.value;
              final bool done = isCardTaskChecked(task['completed']);
              return Row(
                children: [
                  AppIconActionButton(
                    key: widget.cardId == null
                        ? null
                        : ValueKey(
                            'task_card_subtask_${widget.cardId}_$index',
                          ),
                    semanticLabel:
                        done ? l10n.todoReopenTask : l10n.todoMarkDone,
                    checked: done,
                    onTap: () => _toggleSubtask(index),
                    child: Icon(
                      done ? Icons.check_box : Icons.check_box_outline_blank,
                      size: 18,
                      color: done
                          ? AppColors.textTertiary
                          : AppColors.textSecondary,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      task['title'] ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        color: done
                            ? AppColors.textTertiary
                            : AppColors.textSecondary,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                ],
              );
            }),
          ] else ...[
            if (dueDateLabel != null && dueDateLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 32),
                child: Text(
                  dueDateLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

List<Map<String, dynamic>> _setSubtasksCompletion(
  List<dynamic> subtasks, {
  required bool completed,
}) {
  return subtasks
      .whereType<Map>()
      .map(
        (task) => {...Map<String, dynamic>.from(task), 'completed': completed},
      )
      .toList();
}
