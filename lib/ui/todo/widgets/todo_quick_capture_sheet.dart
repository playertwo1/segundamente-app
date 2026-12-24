import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/todo_date_suggestion.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/utils/user_storage.dart';

sealed class TodoQuickCaptureResult {
  const TodoQuickCaptureResult({
    required this.text,
    required this.due,
    required this.priority,
  });

  final String text;
  final String due;
  final TodoPriority priority;
}

class TodoQuickCaptureSaved extends TodoQuickCaptureResult {
  const TodoQuickCaptureSaved({
    required super.text,
    required super.due,
    required super.priority,
  });
}

class TodoQuickCaptureMoreOptions extends TodoQuickCaptureResult {
  const TodoQuickCaptureMoreOptions({
    required super.text,
    required super.due,
    required super.priority,
  });
}

/// Opens the short AMOLED quick-capture sheet for "+ Nova tarefa".
///
/// Only title is required. Optional chips (Hoje, Amanhã, Data, Prioridade)
/// and removable local date suggestions are progressive; "Mais opções" hands
/// off the draft to the full editor. Tabs never pre-fill hidden dates/times.
Future<TodoQuickCaptureResult?> showTodoQuickCaptureSheet({
  required BuildContext context,
  required DateTime Function() now,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<TodoQuickCaptureResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HorizonteTokens.sheetBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    sheetAnimationStyle: disableAnimations
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: HorizonteTokens.actionDuration,
            reverseDuration: HorizonteTokens.actionDuration,
            curve: HorizonteTokens.sheetCurve,
            reverseCurve: HorizonteTokens.sheetCurve,
          ),
    builder: (_) => _TodoQuickCaptureSheet(now: now),
  );
}

class _TodoQuickCaptureSheet extends StatefulWidget {
  const _TodoQuickCaptureSheet({required this.now});

  final DateTime Function() now;

  @override
  State<_TodoQuickCaptureSheet> createState() => _TodoQuickCaptureSheetState();
}

class _TodoQuickCaptureSheetState extends State<_TodoQuickCaptureSheet> {
  final _titleController = TextEditingController();
  DateTime? _selectedDate;
  TodoPriority _priority = TodoPriority.normal;
  String? _textError;
  String? _dismissedSuggestionPhrase;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  DateTime get _today => TodoScheduleCalculator.dateForShortcut(
        TodoDateShortcut.today,
        now: widget.now(),
      );

  DateTime get _tomorrow => TodoScheduleCalculator.dateForShortcut(
        TodoDateShortcut.tomorrow,
        now: widget.now(),
      );

  bool _sameDay(DateTime? a, DateTime b) =>
      a != null && a.year == b.year && a.month == b.month && a.day == b.day;

  String get _dueIso {
    final date = _selectedDate;
    if (date == null) return '';
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  TodoDateSuggestion? _activeSuggestion() {
    if (_selectedDate != null) return null;
    final suggestion = detectTodoDateSuggestion(
      _titleController.text,
      now: widget.now(),
    );
    if (suggestion == null) return null;
    if (_dismissedSuggestionPhrase == suggestion.matchedPhrase) return null;
    return suggestion;
  }

  String _formatShortDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).toString();
    final today = _today;
    return date.year == today.year
        ? DateFormat.MMMd(locale).format(date)
        : DateFormat.yMMMd(locale).format(date);
  }

  String _suggestionDisplayDate(
    BuildContext context,
    AppLocalizations l10n,
    TodoDateSuggestion suggestion,
  ) {
    final shortDate = _formatShortDate(context, suggestion.date);
    if (_sameDay(suggestion.date, _today)) {
      return '${l10n.todoShortcutToday} ($shortDate)';
    }
    if (_sameDay(suggestion.date, _tomorrow)) {
      return '${l10n.todoShortcutTomorrow} ($shortDate)';
    }
    return shortDate;
  }

  void _togglePresetDate(DateTime target) {
    setState(() {
      if (_sameDay(_selectedDate, target)) {
        _selectedDate = null;
      } else {
        _selectedDate = target;
      }
    });
  }

  Future<void> _pickCustomDate() async {
    final today = _today;
    final initial = _selectedDate ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(today.year - 5, 1, 1),
      lastDate: DateTime(today.year + 10, 12, 31),
      builder: (context, child) {
        final base = Theme.of(context);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              surface: AppColors.surface,
              primary: AppColors.primary,
              onPrimary: AppColors.onPrimary,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = DateTime.utc(picked.year, picked.month, picked.day);
    });
  }

  void _save() {
    final text = _titleController.text.trim();
    if (text.isEmpty) {
      setState(() => _textError = UserStorage.l10n.todoTextRequired);
      return;
    }
    Navigator.of(context).pop(
      TodoQuickCaptureSaved(
        text: text,
        due: _dueIso,
        priority: _priority,
      ),
    );
  }

  void _openMoreOptions() {
    Navigator.of(context).pop(
      TodoQuickCaptureMoreOptions(
        text: _titleController.text,
        due: _dueIso,
        priority: _priority,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final hasTitle = _titleController.text.trim().isNotEmpty;
    final isToday = _sameDay(_selectedDate, _today);
    final isTomorrow = _sameDay(_selectedDate, _tomorrow);
    final isCustomDate = _selectedDate != null && !isToday && !isTomorrow;
    final suggestion = _activeSuggestion();

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            key: const ValueKey('todo_quick_capture_sheet'),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: ExcludeSemantics(
                      child: Icon(
                        Icons.radio_button_unchecked,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('todo_quick_title'),
                      controller: _titleController,
                      autofocus: true,
                      minLines: 1,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontSize: 18,
                            color: AppColors.textPrimary,
                          ),
                      decoration: InputDecoration(
                        hintText: l10n.todoTextHint,
                        errorText: _textError,
                        hintStyle:
                            const TextStyle(color: AppColors.textTertiary),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onChanged: (_) => setState(() {
                        _textError = null;
                      }),
                      onSubmitted: (_) => _save(),
                    ),
                  ),
                  if (_titleController.text.isNotEmpty)
                    IconButton(
                      key: const ValueKey('todo_quick_title_clear'),
                      tooltip: l10n.todoClearText,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => setState(() {
                        _titleController.clear();
                        _dismissedSuggestionPhrase = null;
                        _textError = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    key: const ValueKey('todo_quick_chip_today'),
                    label: Text(l10n.todoShortcutToday),
                    selected: isToday,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _togglePresetDate(_today),
                  ),
                  ChoiceChip(
                    key: const ValueKey('todo_quick_chip_tomorrow'),
                    label: Text(l10n.todoShortcutTomorrow),
                    selected: isTomorrow,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _togglePresetDate(_tomorrow),
                  ),
                  ChoiceChip(
                    key: const ValueKey('todo_quick_chip_date'),
                    label: Text(
                      isCustomDate
                          ? _formatShortDate(context, _selectedDate!)
                          : l10n.todoQuickDateChip,
                    ),
                    selected: isCustomDate,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => _pickCustomDate(),
                  ),
                  if (_selectedDate != null)
                    ActionChip(
                      key: const ValueKey('todo_quick_clear_date'),
                      avatar: const Icon(Icons.close, size: 16),
                      label: Text(l10n.todoQuickClearDate),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onPressed: () => setState(() => _selectedDate = null),
                    ),
                  _priorityChip(context, l10n),
                ],
              ),
              if (suggestion != null) ...[
                const SizedBox(height: 8),
                Container(
                  key: const ValueKey('todo_quick_date_suggestion'),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey(
                            'todo_quick_date_suggestion_apply',
                          ),
                          onTap: () => setState(() {
                            _selectedDate = suggestion.date;
                          }),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.event_available_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.todoQuickSuggestionApply(
                                      _suggestionDisplayDate(
                                        context,
                                        l10n,
                                        suggestion,
                                      ),
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey(
                          'todo_quick_date_suggestion_dismiss',
                        ),
                        tooltip: l10n.todoQuickSuggestionDismiss,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => setState(() {
                          _dismissedSuggestionPhrase =
                              suggestion.matchedPhrase;
                        }),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1, thickness: 1, color: AppColors.divider),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton.icon(
                    key: const ValueKey('todo_quick_more_options'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: _openMoreOptions,
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(l10n.todoQuickMoreOptions),
                  ),
                  FilledButton(
                    key: const ValueKey('todo_quick_save'),
                    style: FilledButton.styleFrom(
                      backgroundColor: hasTitle
                          ? AppColors.primary
                          : AppColors.cardBackground,
                      foregroundColor:
                          hasTitle ? AppColors.onPrimary : AppColors.textTertiary,
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: _save,
                    child: Text(l10n.todoSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _priorityChip(BuildContext context, AppLocalizations l10n) {
    final hasPriority = _priority != TodoPriority.normal;
    final label = hasPriority
        ? '${l10n.todoPriorityLabel}: ${todoPriorityLabel(l10n, _priority)}'
        : l10n.todoPriorityLabel;
    return PopupMenuButton<TodoPriority>(
      key: const ValueKey('todo_quick_chip_priority'),
      tooltip: l10n.todoPriorityLabel,
      onSelected: (value) => setState(() => _priority = value),
      itemBuilder: (_) => [
        for (final p in TodoPriority.values)
          PopupMenuItem(
            value: p,
            child: Text(
              todoPriorityLabel(l10n, p),
              style: TextStyle(color: todoPriorityColor(p)),
            ),
          ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Chip(
            avatar: Icon(
              Icons.flag_outlined,
              size: 16,
              color:
                  hasPriority ? todoPriorityColor(_priority) : AppColors.textSecondary,
            ),
            label: Text(label),
            side: BorderSide(
              color: hasPriority ? AppColors.primary : AppColors.divider,
            ),
            backgroundColor:
                hasPriority ? AppColors.tagActiveBg : AppColors.background,
            labelStyle: TextStyle(
              color: hasPriority
                  ? todoPriorityColor(_priority)
                  : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
