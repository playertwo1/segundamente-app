import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/explicit_due.dart';
import 'package:memex/domain/models/session_report.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_proposal.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/use_cases/complete_todo_task.dart';
import 'package:memex/domain/use_cases/todo_schedule_calculator.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_horizonte_copy.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:photo_view/photo_view.dart';
import 'package:uuid/uuid.dart';

typedef TodoDraft = ({
  String text,
  String due,
  TodoRecurrence? recurrence,
  TodoPriority priority,
  List<TodoSubtask> subtasks,
  int alertMinutes,
  List<String> attachments,
  bool onlyThisOccurrence,
});

/// Opens the full-screen task detail and editor shared by the task list,
/// global search, Active Assistant, and notifications.
///
/// [notice] is shown under the fields; the floating "+ tarefa" sheet passes
/// the F11-06 content notice (F15-05). The Todo screen passes none. [photos]
/// adds the photo buttons when given (the view model picks and stores them).
/// Pops a [TodoDraft] on save, null on cancel.
Future<TodoDraft?> showTodoEditorDialog({
  required BuildContext context,
  required TodoShortcutSettings settings,
  TodoItem? item,
  TodoProposal? proposal,
  TodoDraft? initialDraft,
  Widget? notice,
  TodoViewModel? photos,
  Future<CompleteTodoResult> Function(TodoItem item)? onComplete,
  Future<bool> Function(TodoItem item)? onReopen,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<TodoDraft>(
    context: context,
    barrierDismissible: false,
    transitionDuration:
        disableAnimations ? Duration.zero : HorizonteTokens.detailDuration,
    pageBuilder: (_, __, ___) => _TodoEditorPage(
      item: item,
      proposal: proposal,
      initialDraft: initialDraft,
      settings: settings,
      notice: notice,
      photos: photos,
      onComplete: onComplete,
      onReopen: onReopen,
    ),
  );
}

enum _EditorPanel { date, time, repeat, advanced }

Widget _editorDivider() => const Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      color: AppColors.divider,
    );

TextStyle? _valueStyle(BuildContext context, {required bool muted}) =>
    Theme.of(context).textTheme.bodyLarge?.copyWith(
          color: muted ? AppColors.textSecondary : AppColors.textPrimary,
        );

InputDecoration _plainInput({
  String? hintText,
  String? labelText,
  String? errorText,
}) =>
    InputDecoration(
      hintText: hintText,
      labelText: labelText,
      errorText: errorText,
      hintStyle: const TextStyle(color: AppColors.textTertiary),
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      filled: false,
      isDense: true,
      contentPadding: EdgeInsets.zero,
    );

/// One line of the editor block: an outline icon, the value and an optional
/// trailing control.
class _EditorLine extends StatelessWidget {
  const _EditorLine({
    super.key,
    required this.icon,
    required this.child,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final line = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(icon, size: 22, color: AppColors.textSecondary),
            ),
            const SizedBox(width: 20),
            Expanded(child: child),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
    if (onTap == null) return line;
    return InkWell(onTap: onTap, child: line);
  }
}

class _TodoEditorPage extends StatefulWidget {
  const _TodoEditorPage({
    this.item,
    this.proposal,
    this.initialDraft,
    required this.settings,
    this.notice,
    this.photos,
    this.onComplete,
    this.onReopen,
  }) : assert(item == null || proposal == null);

  final TodoItem? item;
  final TodoProposal? proposal;
  final TodoDraft? initialDraft;
  final TodoShortcutSettings settings;
  final Widget? notice;
  final TodoViewModel? photos;
  final Future<CompleteTodoResult> Function(TodoItem item)? onComplete;
  final Future<bool> Function(TodoItem item)? onReopen;

  @override
  State<_TodoEditorPage> createState() => _TodoEditorPageState();
}

class _TodoEditorPageState extends State<_TodoEditorPage> {
  late final _text = TextEditingController(
    text: widget.proposal?.title ??
        widget.item?.text ??
        widget.initialDraft?.text ??
        '',
  );
  late final _due = TextEditingController(
    text: _initialDate(widget.item, widget.proposal, widget.initialDraft),
  );
  late final _time = TextEditingController(
    text: _initialTime(widget.item, widget.proposal, widget.initialDraft),
  );
  late int _alertMinutes = widget.item?.alertMinutes ??
      widget.initialDraft?.alertMinutes ??
      widget.settings.defaultAlertMinutes;
  late final _newSubtask = TextEditingController();
  late final List<TodoSubtask> _subtasks = [
    ...?widget.item?.subtasks,
    ...?widget.initialDraft?.subtasks,
  ];
  // Stored `fs://` references, or local paths of photos picked in this session
  // that are copied into the workspace only when the task is saved.
  late final List<String> _photos = [
    ...?widget.item?.attachments,
    ...?widget.initialDraft?.attachments,
  ];
  final Map<String, Future<String?>> _photoPaths = {};
  bool _saving = false;
  bool _confirmingDiscard = false;
  bool _togglingDone = false;
  late final String _initialText;
  late final String _initialDue;
  late final String _initialTimeText;
  late final TodoRecurrence? _initialRecurrence;
  late final TodoPriority _initialPriority;
  late final List<TodoSubtask> _initialSubtasks;
  late final int _initialAlertMinutes;
  late final List<String> _initialPhotos;
  late TodoPriority _priority = widget.item?.priority ??
      widget.initialDraft?.priority ??
      TodoPriority.normal;
  late TodoRepeatFrequency? _frequency = widget.item?.recurrence?.frequency ??
      widget.initialDraft?.recurrence?.frequency;
  late final Set<int> _weekdays = () {
    final rec = widget.item?.recurrence ?? widget.initialDraft?.recurrence;
    if (rec?.frequency == TodoRepeatFrequency.weekly) {
      return rec!.weekdays.toSet();
    }
    return {_anchorDate().weekday};
  }();
  late final Set<_EditorPanel> _open = {
    if (widget.item?.recurrence != null ||
        widget.initialDraft?.recurrence != null)
      _EditorPanel.repeat,
    if ((widget.item?.priority ??
                widget.initialDraft?.priority ??
                TodoPriority.normal) !=
            TodoPriority.normal ||
        (widget.item?.subtasks ?? widget.initialDraft?.subtasks ?? const [])
            .isNotEmpty ||
        widget.item?.source != null)
      _EditorPanel.advanced,
  };
  // Bumped only when the wheel must be redrawn from outside (chips, clear).
  int _wheelVersion = 0;
  String? _textError;
  String? _scheduleError;
  bool _confirmedNoDate = false;
  bool _confirmedNoTime = false;
  bool _applyToEntireSeries = true;
  late bool _plannedForToday = _initialPlannedForToday;
  late final bool _initialPlannedForToday = widget.item != null &&
      widget.photos != null &&
      widget.photos!.isPlannedForToday(widget.item!);

  @override
  void initState() {
    super.initState();
    _initialText = _text.text.trim();
    _initialDue = _due.text.trim();
    _initialTimeText = _time.text.trim();
    _initialRecurrence = _recurrence();
    _initialPriority = _priority;
    _initialSubtasks = List<TodoSubtask>.unmodifiable(_subtasks);
    _initialAlertMinutes = _alertMinutes;
    _initialPhotos = List<String>.unmodifiable(_photos);
  }

  bool get _hasUnsavedChanges =>
      _hasTaskChanges || _plannedForToday != _initialPlannedForToday;

  bool get _hasTaskChanges =>
      _text.text.trim() != _initialText ||
      _due.text.trim() != _initialDue ||
      _time.text.trim() != _initialTimeText ||
      !_sameRecurrence(_recurrence(), _initialRecurrence) ||
      _priority != _initialPriority ||
      !_sameSubtasks(_subtasks, _initialSubtasks) ||
      _alertMinutes != _initialAlertMinutes ||
      !listEquals(_photos, _initialPhotos);

  static bool _sameRecurrence(TodoRecurrence? a, TodoRecurrence? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.frequency == b.frequency &&
        a.dayOfMonth == b.dayOfMonth &&
        listEquals(a.weekdays, b.weekdays);
  }

  static bool _sameSubtasks(List<TodoSubtask> a, List<TodoSubtask> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].text != b[i].text ||
          a[i].done != b[i].done) {
        return false;
      }
    }
    return true;
  }

  Future<void> _confirmDiscardAndPop() async {
    if (_saving || _confirmingDiscard) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    _confirmingDiscard = true;
    try {
      final l10n = UserStorage.l10n;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(l10n.discardChangesTitle),
          content: Text(l10n.discardChangesMessage),
          actions: [
            TextButton(
              key: const ValueKey('todo_discard_keep'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              key: const ValueKey('todo_discard_confirm'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                l10n.discardButton,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _confirmingDiscard = false;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _due.dispose();
    _time.dispose();
    _newSubtask.dispose();
    super.dispose();
  }

  TodoTaskState? _existingItemState() {
    final item = widget.item;
    if (item == null) return null;
    if (widget.photos != null) return widget.photos!.stateFor(item);
    if (item.done) return TodoTaskState.completed;
    return switch (TodoScheduleCalculator.statusFor(
      dueDate: item.dueDate,
      dueTime: item.dueTime,
      now: DateTime.now(),
      timeZone: item.timeZone,
    )) {
      TodoDateStatus.noDate => TodoTaskState.noDate,
      TodoDateStatus.today => TodoTaskState.today,
      TodoDateStatus.upcoming => TodoTaskState.upcoming,
      TodoDateStatus.overdue => TodoTaskState.overdue,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final proposal = widget.proposal;
    final hasTime = _time.text.trim().isNotEmpty;
    final hasTitle = _text.text.trim().isNotEmpty;
    final itemState = _existingItemState();
    return PopScope<TodoDraft>(
      canPop: !_hasUnsavedChanges && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmDiscardAndPop();
      },
      child: Scaffold(
        backgroundColor: HorizonteTokens.bg,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: HorizonteTokens.bg,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            proposal != null
                ? l10n.todoProposalReviewTitle
                : widget.item == null
                    ? l10n.todoNewTask
                    : l10n.todoEdit,
            style: HorizonteTokens.displayStyle(
              fontSize: 22,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        body: SingleChildScrollView(
          key: const ValueKey('todo_editor_scroll'),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (itemState != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                  child: _detailHeaderRow(context, l10n, itemState),
                ),
              ] else
                const SizedBox(height: 24),
              _editorBlock(context, l10n, hasTime),
              if (proposal?.dateState == TodoProposalDateState.ambiguous &&
                  !_hasValidDate) ...[
                const SizedBox(height: 8),
                Text(l10n.todoProposalDateUnclear),
                CheckboxListTile(
                  key: const ValueKey('todo_proposal_no_date'),
                  contentPadding: EdgeInsets.zero,
                  value: _confirmedNoDate,
                  title: Text(l10n.todoProposalUseNoDate),
                  onChanged: (value) => setState(() {
                    _confirmedNoDate = value ?? false;
                    if (_confirmedNoDate) {
                      _due.clear();
                      _time.clear();
                      _confirmedNoTime = true;
                    }
                    _scheduleError = null;
                  }),
                ),
              ],
              if (proposal?.timeState == TodoProposalTimeState.ambiguous &&
                  !hasTime) ...[
                const SizedBox(height: 8),
                Text(l10n.todoProposalTimeUnclear),
                CheckboxListTile(
                  key: const ValueKey('todo_proposal_no_time'),
                  contentPadding: EdgeInsets.zero,
                  value: _confirmedNoTime,
                  title: Text(l10n.todoProposalUseNoTime),
                  onChanged: (value) => setState(() {
                    _confirmedNoTime = value ?? false;
                    _scheduleError = null;
                  }),
                ),
              ],
              if (_scheduleError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _scheduleError!,
                    key: const ValueKey('todo_schedule_error'),
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (widget.notice != null) ...[
                const SizedBox(height: 12),
                widget.notice!,
              ],
            ],
          ),
        ),
        bottomNavigationBar: _bottomPill(context, l10n, hasTitle),
      ),
    );
  }

  Widget _detailHeaderRow(
    BuildContext context,
    AppLocalizations l10n,
    TodoTaskState itemState,
  ) {
    final item = widget.item!;
    final canComplete = !item.done &&
        (widget.onComplete != null || widget.photos != null) &&
        !item.isTombstoned;
    final canReopen = item.done &&
        (widget.onReopen != null || widget.photos != null) &&
        !item.isTombstoned;
    final statusText = Text(
      '${l10n.todoStatusLabel}: ${todoTaskStateLabel(l10n, itemState)}',
      key: const ValueKey('todo_editor_status'),
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: itemState == TodoTaskState.overdue
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
    );
    if (!canComplete && !canReopen) return statusText;

    final actionButton = item.done
        ? Semantics(
            button: true,
            label: l10n.todoReopenTask,
            child: OutlinedButton.icon(
              key: const ValueKey('todo_detail_complete'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: _togglingDone ? null : _toggleDone,
              icon: _togglingDone
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.replay, size: 18),
              label: Text(l10n.todoDetailReopenAction),
            ),
          )
        : Semantics(
            button: true,
            label: l10n.todoMarkDone,
            child: FilledButton.icon(
              key: const ValueKey('todo_detail_complete'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: _togglingDone ? null : _toggleDone,
              icon: _togglingDone
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(l10n.todoDetailCompleteAction),
            ),
          );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        statusText,
        actionButton,
      ],
    );
  }

  Future<void> _toggleDone() async {
    final item = widget.item;
    if (item == null || _togglingDone || _saving) return;
    final l10n = UserStorage.l10n;
    setState(() => _togglingDone = true);
    try {
      if (!item.done) {
        final complete = widget.onComplete ?? widget.photos?.completeFromDetail;
        if (complete == null) return;
        final result = await complete(item);
        if (!mounted) return;
        switch (result.status) {
          case CompleteTodoStatus.completed:
          case CompleteTodoStatus.alreadyCompleted:
            Navigator.of(context).pop();
            return;
          case CompleteTodoStatus.missing:
            ToastHelper.showError(context, l10n.todoNotificationUnavailable);
          case CompleteTodoStatus.loadFailed:
          case CompleteTodoStatus.writeFailed:
            ToastHelper.showError(
              context,
              l10n.todoNotificationCompleteFailed,
            );
        }
      } else {
        final reopen = widget.onReopen ?? widget.photos?.reopenFromDetail;
        if (reopen == null) return;
        final ok = await reopen(item);
        if (!mounted) return;
        if (ok) {
          Navigator.of(context).pop();
          return;
        }
        ToastHelper.showError(context, l10n.todoDetailReopenFailed);
      }
    } finally {
      if (mounted) setState(() => _togglingDone = false);
    }
  }

  Widget _sectionLabel(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
        ),
      );

  Widget _sectionCard(Widget child) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: child,
      );

  Widget _editorBlock(
    BuildContext context,
    AppLocalizations l10n,
    bool hasTime,
  ) {
    final hasDate = _due.text.trim().isNotEmpty;
    final hasTitle = _text.text.trim().isNotEmpty;
    final source = widget.item?.source;
    final showOccurrenceNote = hasTime &&
        (_frequency != null || widget.item?.recurrence != null) &&
        _hasValidDate;
    final advancedOpen = _open.contains(_EditorPanel.advanced);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionCard(_titleBlock(context, l10n, hasTitle)),
        _sectionLabel(context, l10n.todoEditorScheduleSection),
        _sectionCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EditorLine(
                key: const ValueKey('todo_date_row'),
                icon: Icons.calendar_today_outlined,
                onTap: () => _togglePanel(_EditorPanel.date),
                trailing: hasDate
                    ? _removeButton(
                        const ValueKey('todo_clear_date'),
                        l10n.todoClearDate,
                        _clearDate,
                      )
                    : null,
                child: Text(
                  _dateLabel(context, l10n),
                  style: _valueStyle(context, muted: !hasDate),
                ),
              ),
              if (_open.contains(_EditorPanel.date)) _datePanel(context, l10n),
              _editorDivider(),
              _EditorLine(
                key: const ValueKey('todo_time_row'),
                icon: Icons.schedule_outlined,
                onTap: () => _togglePanel(_EditorPanel.time),
                trailing: hasTime
                    ? _removeButton(
                        const ValueKey('todo_clear_time'),
                        l10n.todoClearTime,
                        _clearTime,
                      )
                    : null,
                child: Text(
                  _timeLabel(context, l10n),
                  style: _valueStyle(context, muted: !hasTime),
                ),
              ),
              if (_open.contains(_EditorPanel.time)) _timePanel(context, l10n),
              if (widget.item != null && widget.photos != null) ...[
                _editorDivider(),
                _EditorLine(
                  key: const ValueKey('todo_planned_day_row'),
                  icon: Icons.wb_sunny_outlined,
                  onTap: () =>
                      setState(() => _plannedForToday = !_plannedForToday),
                  trailing: Switch(
                    key: const ValueKey('todo_planned_day_switch'),
                    activeThumbColor: HorizonteTokens.copper,
                    value: _plannedForToday,
                    onChanged: (value) =>
                        setState(() => _plannedForToday = value),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _plannedForToday
                            ? TodoHorizonteCopy.plannedForToday(context)
                            : TodoHorizonteCopy.addToMyDay(context),
                        style: _valueStyle(context, muted: !_plannedForToday),
                      ),
                      Text(
                        TodoHorizonteCopy.plannedDayHint(context),
                        style: const TextStyle(
                          color: HorizonteTokens.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        _sectionLabel(context, l10n.todoEditorReminderSection),
        _sectionCard(
          hasTime
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _EditorLine(
                      key: const ValueKey('todo_alert_row'),
                      icon: Icons.notifications_active_outlined,
                      onTap: _openAlertPage,
                      child: Text(
                        todoAlertLabel(l10n, _alertMinutes),
                        style: _valueStyle(context, muted: _alertMinutes == 0),
                      ),
                    ),
                    if (showOccurrenceNote)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
                        child: Text(
                          l10n.todoAlertOccurrenceNote(
                            _dateLabel(context, l10n),
                          ),
                          key: const ValueKey('todo_alert_occurrence_note'),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const ExcludeSemantics(
                        child: Icon(
                          Icons.notifications_off_outlined,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Text(
                          l10n.todoNoTime,
                          key: const ValueKey('todo_no_time'),
                          style: const TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        _sectionLabel(context, l10n.todoEditorRepeatSection),
        _sectionCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EditorLine(
                key: const ValueKey('todo_repeat_row'),
                icon: Icons.repeat,
                onTap: () => _togglePanel(_EditorPanel.repeat),
                child: Text(
                  todoRepeatSummary(l10n, context, _recurrence()),
                  style: _valueStyle(context, muted: _frequency == null),
                ),
              ),
              if (_open.contains(_EditorPanel.repeat))
                _repeatPanel(context, l10n),
            ],
          ),
        ),
        _sectionLabel(context, l10n.todoEditorAdvancedSection),
        _sectionCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EditorLine(
                key: const ValueKey('todo_advanced_toggle'),
                icon: Icons.tune_outlined,
                onTap: () => _togglePanel(_EditorPanel.advanced),
                trailing: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: AnimatedRotation(
                    turns: advancedOpen ? 0.5 : 0,
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    child: const Icon(
                      Icons.expand_more,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.todoEditorAdvancedSection,
                      style: _valueStyle(context, muted: false),
                    ),
                    if (!advancedOpen)
                      Text(
                        l10n.todoEditorAdvancedSummary,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (advancedOpen) ...[
                _editorDivider(),
                _EditorLine(
                  icon: Icons.flag_outlined,
                  child: DropdownButtonFormField<TodoPriority>(
                    key: const ValueKey('todo_priority_editor'),
                    initialValue: _priority,
                    isExpanded: true,
                    decoration: _plainInput(labelText: l10n.todoPriorityLabel),
                    items: [
                      for (final priority in TodoPriority.values)
                        DropdownMenuItem(
                          value: priority,
                          child: Text(
                            todoPriorityLabel(l10n, priority),
                            style:
                                TextStyle(color: todoPriorityColor(priority)),
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _priority = value);
                    },
                  ),
                ),
                _editorDivider(),
                _subtaskSection(context, l10n),
                if (source != null) ...[
                  _editorDivider(),
                  _EditorLine(
                    key: const ValueKey('todo_editor_source'),
                    icon: Icons.description_outlined,
                    child: Text(
                      '${l10n.todoSourceOriginLabel}: ${source.clock ?? ''} "${source.excerpt}"',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// The task text: a larger multi-line field, then the photo buttons and thumbnails.
  Widget _titleBlock(
    BuildContext context,
    AppLocalizations l10n,
    bool hasTitle,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.radio_button_unchecked,
                    size: 22,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: TextField(
                  key: const ValueKey('todo_text'),
                  controller: _text,
                  minLines: 2,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                  ),
                  decoration: _plainInput(
                    hintText: l10n.todoTextHint,
                    errorText: _textError,
                  ),
                  onChanged: (_) => setState(() => _textError = null),
                ),
              ),
              if (hasTitle)
                IconButton(
                  key: const ValueKey('todo_text_clear'),
                  tooltip: l10n.todoClearText,
                  icon: const Icon(
                    Icons.close,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: _clearText,
                ),
            ],
          ),
          if (widget.photos != null)
            Padding(
              padding: const EdgeInsets.only(left: 56),
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('todo_photo_gallery'),
                    tooltip: l10n.todoPhotoFromGallery,
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                  ),
                  IconButton(
                    key: const ValueKey('todo_photo_camera'),
                    tooltip: l10n.todoPhotoFromCamera,
                    icon: const Icon(
                      Icons.photo_camera_outlined,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => _pickPhoto(ImageSource.camera),
                  ),
                ],
              ),
            ),
          if (_photos.isNotEmpty) _photoStrip(l10n),
        ],
      ),
    );
  }

  Widget _photoStrip(AppLocalizations l10n) => SizedBox(
        height: 80,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(56, 8, 8, 8),
          itemCount: _photos.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) => _photoThumb(l10n, index),
        ),
      );

  Widget _photoThumb(AppLocalizations l10n, int index) {
    final photo = _photos[index];
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              button: true,
              label: l10n.todoPhotoOpen,
              child: InkWell(
                key: ValueKey('todo_photo_$index'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openPhoto(photo),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: FutureBuilder<String?>(
                    future: _localPath(photo),
                    builder: (context, snapshot) {
                      final path = snapshot.data;
                      if (path == null) {
                        return const ColoredBox(
                          color: AppColors.iconBgLight,
                          child: Icon(
                            Icons.image_outlined,
                            color: AppColors.textSecondary,
                          ),
                        );
                      }
                      return LocalImage(
                        url: path,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -12,
            right: -12,
            child: IconButton(
              key: ValueKey('todo_photo_remove_$index'),
              tooltip: l10n.todoPhotoRemove,
              icon: const Icon(
                Icons.cancel,
                size: 20,
                color: AppColors.textPrimary,
              ),
              onPressed: () => setState(() => _photos.removeAt(index)),
            ),
          ),
        ],
      ),
    );
  }

  /// Local file of a photo: stored references are resolved once and cached.
  Future<String?> _localPath(String photo) => _photoPaths.putIfAbsent(
        photo,
        () => _isStoredPhoto(photo)
            ? (widget.photos?.photoPath(photo) ?? Future.value(null))
            : Future.value(photo),
      );

  Future<void> _openPhoto(String photo) async {
    final path = await _localPath(photo);
    if (path == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _TodoPhotoViewer(path: path)),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final l10n = UserStorage.l10n;
    final photos = widget.photos;
    if (photos == null) return;
    String? path;
    try {
      path = await photos.pickPhoto(source);
    } catch (_) {
      if (mounted) ToastHelper.showError(context, l10n.todoPhotoSaveFailed);
      return;
    }
    if (path == null || !mounted) return;
    final picked = path;
    setState(() => _photos.add(picked));
  }

  static bool _isStoredPhoto(String photo) => photo.startsWith('fs://');

  /// Copies the photos picked in this session into the workspace. References
  /// already stored are kept; the result follows the order shown.
  Future<List<String>> _storedPhotos() async {
    final pending = [
      for (final photo in _photos)
        if (!_isStoredPhoto(photo)) photo,
    ];
    if (pending.isEmpty) return List<String>.of(_photos);
    final stored = await widget.photos!.storePhotos(pending);
    var next = 0;
    return [
      for (final photo in _photos)
        if (_isStoredPhoto(photo)) photo else stored[next++],
    ];
  }

  Widget _removeButton(Key key, String tooltip, VoidCallback onPressed) =>
      IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: const Icon(Icons.remove_circle, color: AppColors.danger),
      );

  Widget _datePanel(BuildContext context, AppLocalizations l10n) {
    final anchor = _anchorDate();
    final initial = DateTime(anchor.year, anchor.month, anchor.day);
    final base = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: AppColors.primary,
              onPrimary: AppColors.onPrimary,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: CalendarDatePicker(
            // Rebuilt when the date changes so the shown month follows it.
            key: ValueKey('todo_calendar_${_due.text}'),
            initialDate: initial,
            firstDate: DateTime(initial.year - 5, 1, 1),
            lastDate: DateTime(initial.year + 10, 12, 31),
            onDateChanged: (picked) => setState(() {
              _due.text = _formatDate(picked);
              _scheduleError = null;
              _confirmedNoDate = false;
            }),
          ),
        ),
        _horizontalChips([
          for (final shortcut in TodoDateShortcut.values)
            if (widget.settings.enabledDateShortcuts.contains(shortcut))
              ActionChip(
                key: ValueKey('todo_date_shortcut_${shortcut.name}'),
                label: Text(_dateShortcutLabel(shortcut, l10n)),
                onPressed: () => _applyDateShortcut(shortcut),
              ),
        ]),
      ],
    );
  }

  Widget _timePanel(BuildContext context, AppLocalizations l10n) {
    final parsed = _parsedTime() ?? const TimeOfDay(hour: 9, minute: 0);
    final now = DateTime.now();
    final shortcuts = widget.settings.timeShortcutsMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 180,
          child: CupertinoTheme(
            data: const CupertinoThemeData(
              brightness: Brightness.dark,
              primaryColor: AppColors.primary,
              textTheme: CupertinoTextThemeData(
                dateTimePickerTextStyle: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                ),
              ),
            ),
            child: CupertinoDatePicker(
              key: ValueKey('todo_time_wheel_$_wheelVersion'),
              mode: CupertinoDatePickerMode.time,
              use24hFormat: MediaQuery.of(context).alwaysUse24HourFormat,
              minuteInterval: parsed.minute % 5 == 0 ? 5 : 1,
              initialDateTime: DateTime(
                now.year,
                now.month,
                now.day,
                parsed.hour,
                parsed.minute,
              ),
              onDateTimeChanged: _onWheelChanged,
            ),
          ),
        ),
        _horizontalChips([
          for (var index = 0; index < shortcuts.length; index++)
            ActionChip(
              key: ValueKey('todo_time_shortcut_$index'),
              label: Text(_formatTime(context, shortcuts[index])),
              onPressed: () => _applyTimeShortcut(shortcuts[index]),
            ),
          ActionChip(
            key: const ValueKey('todo_time_in_1h'),
            label: Text(l10n.todoInOneHour),
            onPressed: () => _applyInHours(1),
          ),
          ActionChip(
            key: const ValueKey('todo_time_in_2h'),
            label: Text(l10n.todoInTwoHours),
            onPressed: () => _applyInHours(2),
          ),
        ]),
      ],
    );
  }

  Widget _horizontalChips(List<Widget> chips) => SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          children: [
            for (final chip in chips)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: chip,
              ),
          ],
        ),
      );

  Widget _repeatPanel(BuildContext context, AppLocalizations l10n) => Padding(
        padding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _repeatChip(null, l10n.todoRepeatNone),
                _repeatChip(TodoRepeatFrequency.daily, l10n.todoRepeatDaily),
                _repeatChip(
                  TodoRepeatFrequency.weekly,
                  l10n.todoRepeatWeekly,
                ),
                _repeatChip(
                  TodoRepeatFrequency.monthly,
                  l10n.todoRepeatMonthly,
                ),
              ],
            ),
            if (_frequency == TodoRepeatFrequency.weekly) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                children: [
                  for (var weekday = 1; weekday <= 7; weekday++)
                    FilterChip(
                      key: ValueKey('todo_repeat_weekday_$weekday'),
                      label: Text(todoShortWeekday(context, weekday)),
                      selected: _weekdays.contains(weekday),
                      onSelected: (selected) => _toggleWeekday(
                        weekday,
                        selected,
                      ),
                    ),
                ],
              ),
            ],
            if (_frequency == TodoRepeatFrequency.monthly)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.todoMonthlyDayRule,
                  style: const TextStyle(
                    color: AppColors.textTertiary,
                    fontSize: 13,
                  ),
                ),
              ),
            if (_frequency != null && _hasValidDate) ...[
              const SizedBox(height: 10),
              Builder(builder: (context) {
                final nextDate = todoPreviewNextOccurrence(
                  _anchorDate(),
                  _recurrence(),
                );
                if (nextDate == null) return const SizedBox.shrink();
                final locale = Localizations.localeOf(context).toString();
                final formatted = DateFormat.yMMMEd(locale).format(nextDate);
                return Row(
                  key: const ValueKey('todo_repeat_next_occurrence'),
                  children: [
                    const Icon(
                      Icons.event_repeat_outlined,
                      size: 16,
                      color: HorizonteTokens.copper,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        TodoHorizonteCopy.nextOccurrenceLabel(
                          context,
                          formatted,
                        ),
                        style: const TextStyle(
                          color: HorizonteTokens.copperSoft,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
            if (widget.item?.recurrence != null) ...[
              const SizedBox(height: 12),
              Text(
                TodoHorizonteCopy.repeatScopeTitle(context),
                style: const TextStyle(
                  color: HorizonteTokens.muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                key: const ValueKey('todo_repeat_scope_selector'),
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    key: const ValueKey('todo_repeat_scope_this'),
                    label: Text(
                      TodoHorizonteCopy.repeatScopeThisOccurrence(context),
                    ),
                    selected: !_applyToEntireSeries,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) =>
                        setState(() => _applyToEntireSeries = false),
                  ),
                  ChoiceChip(
                    key: const ValueKey('todo_repeat_scope_series'),
                    label: Text(
                      TodoHorizonteCopy.repeatScopeEntireSeries(context),
                    ),
                    selected: _applyToEntireSeries,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) =>
                        setState(() => _applyToEntireSeries = true),
                  ),
                ],
              ),
            ],
          ],
        ),
      );

  Widget _subtaskSection(BuildContext context, AppLocalizations l10n) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 12, 16, 0),
            child: Text(
              l10n.todoSubtasksTitle,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ),
          _EditorLine(
            icon: Icons.checklist_outlined,
            trailing: IconButton(
              key: const ValueKey('todo_subtask_add'),
              tooltip: l10n.todoSubtaskAdd,
              onPressed: _addSubtask,
              icon: const Icon(Icons.add, color: AppColors.primary),
            ),
            child: TextField(
              key: const ValueKey('todo_subtask_new'),
              controller: _newSubtask,
              decoration: _plainInput(hintText: l10n.todoSubtaskHint),
              onSubmitted: (_) => _addSubtask(),
            ),
          ),
          for (var index = 0; index < _subtasks.length; index++)
            ListTile(
              key: ValueKey('todo_subtask_editor_${_subtasks[index].id}'),
              dense: true,
              contentPadding: const EdgeInsets.only(left: 56, right: 8),
              leading: Checkbox(
                value: _subtasks[index].done,
                onChanged: (value) => setState(() {
                  _subtasks[index] = _subtasks[index].copyWith(
                    done: value ?? false,
                  );
                }),
              ),
              title: Text(_subtasks[index].text),
              trailing: IconButton(
                tooltip: l10n.todoSubtaskRemove,
                onPressed: () => setState(() => _subtasks.removeAt(index)),
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      );

  Widget _bottomPill(
    BuildContext context,
    AppLocalizations l10n,
    bool hasTitle,
  ) =>
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Material(
              color: AppColors.surface,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      key: const ValueKey('todo_dialog_cancel'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: _saving ? null : _confirmDiscardAndPop,
                      child: Text(l10n.cancel),
                    ),
                    Container(
                      width: 1,
                      height: 24,
                      color: AppColors.divider,
                    ),
                    TextButton(
                      key: const ValueKey('todo_dialog_save'),
                      style: TextButton.styleFrom(
                        foregroundColor: hasTitle
                            ? AppColors.primary
                            : AppColors.textTertiary,
                        minimumSize: const Size(48, 48),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              key: ValueKey('todo_dialog_save_loading'),
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(widget.proposal == null
                              ? l10n.todoSave
                              : l10n.todoProposalConfirm),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Future<void> _save() async {
    if (_saving) return;
    final l10n = UserStorage.l10n;
    if (_text.text.trim().isEmpty) {
      setState(() => _textError = l10n.todoTextRequired);
      return;
    }
    if (widget.proposal?.dateState == TodoProposalDateState.ambiguous &&
        !_hasValidDate &&
        !_confirmedNoDate) {
      setState(() => _scheduleError = l10n.todoProposalDateMustResolve);
      return;
    }
    if (widget.proposal?.timeState == TodoProposalTimeState.ambiguous &&
        _time.text.trim().isEmpty &&
        !_confirmedNoTime) {
      setState(() => _scheduleError = l10n.todoProposalTimeMustResolve);
      return;
    }
    final TodoRecurrence? recurrence = _recurrence();
    if (_time.text.trim().isNotEmpty && !_validTime) {
      setState(() => _scheduleError = l10n.todoTimeInvalid);
      return;
    }
    if (_time.text.trim().isNotEmpty && !_hasValidDate) {
      setState(() => _scheduleError = l10n.todoTimeRequiresDate);
      return;
    }
    if (recurrence != null && !_hasValidDate) {
      setState(() => _scheduleError = l10n.todoRepeatRequiresDate);
      return;
    }
    final onlyThisOccurrence = !_applyToEntireSeries &&
        widget.item?.recurrence != null &&
        _hasTaskChanges;
    setState(() => _saving = true);
    List<String> photos;
    try {
      photos = await _storedPhotos();
    } catch (_) {
      if (mounted) ToastHelper.showError(context, l10n.todoPhotoSaveFailed);
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    if (_plannedForToday != _initialPlannedForToday) {
      await widget.photos!.togglePlannedForToday(widget.item!);
      if (!mounted) return;
    }
    Navigator.of(context).pop<TodoDraft>((
      text: _text.text,
      due: _combinedDue,
      recurrence: recurrence,
      priority: _priority,
      subtasks: List<TodoSubtask>.unmodifiable(_subtasks),
      alertMinutes: _alertMinutes,
      attachments: List<String>.unmodifiable(photos),
      onlyThisOccurrence: onlyThisOccurrence,
    ));
  }

  Future<void> _openAlertPage() async {
    final minutes = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => _TodoAlertPage(minutes: _alertMinutes),
      ),
    );
    if (minutes == null || !mounted) return;
    setState(() => _alertMinutes = minutes);
  }

  void _togglePanel(_EditorPanel panel) => setState(() {
        if (!_open.remove(panel)) _open.add(panel);
      });

  void _clearText() => setState(() => _text.clear());

  void _clearDate() => setState(() {
        _due.clear();
        _time.clear();
        _frequency = null;
        _open.removeAll({
          _EditorPanel.date,
          _EditorPanel.time,
          _EditorPanel.repeat,
        });
        _confirmedNoDate = false;
        _confirmedNoTime = false;
        _scheduleError = null;
      });

  void _clearTime() => setState(() {
        _time.clear();
        _open.remove(_EditorPanel.time);
        _confirmedNoTime = false;
        _scheduleError = null;
      });

  void _onWheelChanged(DateTime value) {
    if (!_hasValidDate && _due.text.trim().isEmpty) {
      _due.text = _formatDate(_anchorDate());
    }
    _time.text = _formatClock(value);
    setState(() {
      _scheduleError = null;
      _confirmedNoTime = false;
    });
  }

  void _addSubtask() {
    final text = _newSubtask.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add(TodoSubtask(id: const Uuid().v4(), text: text));
      _newSubtask.clear();
    });
  }

  Widget _repeatChip(TodoRepeatFrequency? frequency, String label) =>
      ChoiceChip(
        key: ValueKey('todo_repeat_${frequency?.name ?? 'none'}'),
        label: Text(label),
        selected: _frequency == frequency,
        onSelected: (_) {
          if (frequency != null && _due.text.trim().isEmpty) {
            _applyDateShortcut(TodoDateShortcut.today);
          }
          setState(() => _frequency = frequency);
        },
      );

  String _dateShortcutLabel(TodoDateShortcut shortcut, AppLocalizations l10n) =>
      switch (shortcut) {
        TodoDateShortcut.today => l10n.todoShortcutToday,
        TodoDateShortcut.tomorrow => l10n.todoShortcutTomorrow,
        TodoDateShortcut.inThreeDays => l10n.todoShortcutInThreeDays,
        TodoDateShortcut.nextMonday => l10n.todoShortcutNextMonday,
      };

  String _formatTime(BuildContext context, int minutes) => TimeOfDay(
        hour: minutes ~/ 60,
        minute: minutes % 60,
      ).format(context);

  String _dateLabel(BuildContext context, AppLocalizations l10n) {
    final text = _due.text.trim();
    if (text.isEmpty) return l10n.todoEditorDate;
    final explicit = parseExplicitDue(text);
    if (explicit == null) return text;
    final now = DateTime.now();
    final date = explicit.date;
    if (_sameDay(
        date,
        TodoScheduleCalculator.dateForShortcut(
          TodoDateShortcut.today,
          now: now,
        ))) {
      return l10n.todoShortcutToday;
    }
    if (_sameDay(
        date,
        TodoScheduleCalculator.dateForShortcut(
          TodoDateShortcut.tomorrow,
          now: now,
        ))) {
      return l10n.todoShortcutTomorrow;
    }
    return DateFormat.yMMMEd(Localizations.localeOf(context).toString())
        .format(date);
  }

  String _timeLabel(BuildContext context, AppLocalizations l10n) {
    final text = _time.text.trim();
    if (text.isEmpty) return l10n.todoEditorTime;
    final time = _parsedTime();
    return time == null ? text : time.format(context);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  DateTime _anchorDate() {
    final explicit = parseExplicitDue(_due.text);
    if (explicit != null) {
      return DateTime.utc(
        explicit.date.year,
        explicit.date.month,
        explicit.date.day,
      );
    }
    return TodoScheduleCalculator.dateForShortcut(
      TodoDateShortcut.today,
      now: DateTime.now(),
    );
  }

  bool get _hasValidDate => parseExplicitDue(_due.text) != null;

  TimeOfDay? _parsedTime() {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(_time.text.trim());
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour >= 24 || minute >= 60) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  bool get _validTime => _parsedTime() != null;

  String get _combinedDue => _time.text.trim().isEmpty
      ? _due.text
      : '${_due.text.trim()} ${_time.text.trim()}';

  String _initialDate(
    TodoItem? item,
    TodoProposal? proposal,
    TodoDraft? initialDraft,
  ) {
    if (proposal?.dateState == TodoProposalDateState.explicit) {
      return proposal!.dueDate!;
    }
    if (item == null) {
      final raw = initialDraft?.due.trim() ?? '';
      if (raw.isEmpty || raw == reportDueUnknown) return '';
      final explicit = parseExplicitDue(raw);
      return explicit == null ? raw : _formatDate(explicit.date);
    }
    if (item.due == reportDueUnknown) return '';
    if (item.dueDate != null) return item.dueDate!;
    final explicit = parseExplicitDue(item.due);
    return explicit == null ? item.due : _formatDate(explicit.date);
  }

  String _initialTime(
    TodoItem? item,
    TodoProposal? proposal,
    TodoDraft? initialDraft,
  ) {
    if (proposal?.timeState == TodoProposalTimeState.explicit) {
      return proposal!.dueTime!;
    }
    if (item == null) {
      final raw = initialDraft?.due.trim() ?? '';
      if (raw.isEmpty) return '';
      final explicit = parseExplicitDue(raw);
      return explicit?.hasTime == true ? _formatClock(explicit!.date) : '';
    }
    if (item.dueTime != null) return item.dueTime!;
    final explicit = parseExplicitDue(item.due);
    return explicit?.hasTime == true ? _formatClock(explicit!.date) : '';
  }

  void _applyDateShortcut(TodoDateShortcut shortcut) {
    final date = TodoScheduleCalculator.dateForShortcut(
      shortcut,
      now: DateTime.now(),
    );
    setState(() {
      _due.text = _formatDate(date);
      _scheduleError = null;
      _confirmedNoDate = false;
    });
  }

  void _applyTimeShortcut(int minutes) {
    if (!_hasValidDate && _due.text.trim().isEmpty) {
      _due.text = _formatDate(_anchorDate());
    }
    _time.text = '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
        '${(minutes % 60).toString().padLeft(2, '0')}';
    setState(() {
      _wheelVersion++;
      _scheduleError = null;
      _confirmedNoTime = false;
    });
  }

  /// Sets the due to the current time plus [hours], rounded up to a 5 minute step.
  void _applyInHours(int hours) {
    final target = DateTime.now().add(Duration(hours: hours));
    final rounded = DateTime(
      target.year,
      target.month,
      target.day,
      target.hour,
      target.minute,
    ).add(Duration(minutes: (5 - target.minute % 5) % 5));
    setState(() {
      _due.text = _formatDate(rounded);
      _time.text = _formatClock(rounded);
      _wheelVersion++;
      _scheduleError = null;
      _confirmedNoDate = false;
      _confirmedNoTime = false;
    });
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _formatClock(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  void _toggleWeekday(int weekday, bool selected) {
    setState(() {
      if (selected) {
        _weekdays.add(weekday);
      } else if (_weekdays.length > 1) {
        _weekdays.remove(weekday);
      }
    });
  }

  TodoRecurrence? _recurrence() => switch (_frequency) {
        null => null,
        TodoRepeatFrequency.daily => TodoRecurrence.daily(),
        TodoRepeatFrequency.weekly => TodoRecurrence.weekly(_weekdays),
        TodoRepeatFrequency.monthly =>
          TodoRecurrence.monthly(_anchorDate().day),
      };
}

/// Full-screen view of one task photo, with pinch zoom.
class _TodoPhotoViewer extends StatelessWidget {
  const _TodoPhotoViewer({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
        ),
        body: PhotoView(
          imageProvider: LocalImage.provider(path),
          minScale: PhotoViewComputedScale.contained,
          backgroundDecoration:
              const BoxDecoration(color: AppColors.background),
        ),
      );
}

/// Full-page early alert picker; pops the chosen minutes, or null on back.
class _TodoAlertPage extends StatefulWidget {
  const _TodoAlertPage({required this.minutes});

  final int minutes;

  @override
  State<_TodoAlertPage> createState() => _TodoAlertPageState();
}

class _TodoAlertPageState extends State<_TodoAlertPage> {
  static const _presets = [0, 10, 15, 60, 1440];

  late bool _custom = !_presets.contains(widget.minutes);
  late bool _hours = widget.minutes >= 60;
  late int _amount = _hours
      ? _clampInt((widget.minutes / 60).round(), 1, 23)
      : _clampInt(widget.minutes, 1, 59);
  late final _amountWheel =
      FixedExtentScrollController(initialItem: _amount - 1);
  late final _unitWheel =
      FixedExtentScrollController(initialItem: _hours ? 1 : 0);

  @override
  void dispose() {
    _amountWheel.dispose();
    _unitWheel.dispose();
    super.dispose();
  }

  int get _value => _hours ? _amount * 60 : _amount;

  void _selectCustom() {
    if (_custom) return;
    setState(() {
      _custom = true;
      _hours = false;
      _amount = 30;
    });
    _alignWheel(_amountWheel, _amount - 1);
    _alignWheel(_unitWheel, 0);
  }

  void _setUnit(bool hours) {
    if (_hours == hours) return;
    setState(() {
      _hours = hours;
      _amount = hours ? 1 : 30;
    });
    _alignWheel(_amountWheel, _amount - 1);
  }

  /// Wheels are only attached while they are on screen, so jump after the frame.
  void _alignWheel(FixedExtentScrollController wheel, int index) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _custom && wheel.hasClients) {
          wheel.jumpToItem(index);
        }
      });

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final amountMax = _hours ? 23 : 59;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          l10n.todoAlertPageTitle,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
        ),
        actions: [
          if (_custom)
            TextButton(
              key: const ValueKey('todo_alert_done'),
              onPressed: () => Navigator.of(context).pop<int>(_value),
              child: Text(l10n.todoAlertDone),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                for (final minutes in _presets) ...[
                  _AlertOption(
                    key: ValueKey('todo_alert_option_$minutes'),
                    label: todoAlertLabel(l10n, minutes),
                    selected: !_custom && widget.minutes == minutes,
                    onTap: () => Navigator.of(context).pop<int>(minutes),
                  ),
                  _editorDivider(),
                ],
                _AlertOption(
                  key: const ValueKey('todo_alert_option_custom'),
                  label: l10n.todoAlertCustom,
                  subtitle: _custom ? todoAlertLabel(l10n, _value) : null,
                  selected: _custom,
                  onTap: _selectCustom,
                ),
                if (_custom)
                  SizedBox(
                    height: 200,
                    child: Row(
                      children: [
                        Expanded(
                          child: CupertinoPicker(
                            key: const ValueKey('todo_alert_amount'),
                            scrollController: _amountWheel,
                            itemExtent: 44,
                            selectionOverlay:
                                const CupertinoPickerDefaultSelectionOverlay(
                              background: CupertinoColors.transparent,
                            ),
                            onSelectedItemChanged: (index) =>
                                setState(() => _amount = index + 1),
                            children: [
                              for (var amount = 1;
                                  amount <= amountMax;
                                  amount++)
                                Center(
                                  child: Text(
                                    '$amount',
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 24,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: CupertinoPicker(
                            key: const ValueKey('todo_alert_unit'),
                            scrollController: _unitWheel,
                            itemExtent: 44,
                            selectionOverlay:
                                const CupertinoPickerDefaultSelectionOverlay(
                              background: CupertinoColors.transparent,
                            ),
                            onSelectedItemChanged: (index) =>
                                _setUnit(index == 1),
                            children: [
                              Center(
                                child: Text(
                                  l10n.todoAlertUnitMinutes,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 24,
                                  ),
                                ),
                              ),
                              Center(
                                child: Text(
                                  l10n.todoAlertUnitHours,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 24,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

int _clampInt(int value, int low, int high) =>
    value < low ? low : (value > high ? high : value);

class _AlertOption extends StatelessWidget {
  const _AlertOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 22,
                    color:
                        selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
