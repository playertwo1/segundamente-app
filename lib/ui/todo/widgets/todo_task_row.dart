import 'package:flutter/material.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/calendar_slot.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_done_circle.dart';
import 'package:memex/ui/todo/widgets/todo_horizonte_copy.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/ui/todo/widgets/todo_priority_style.dart';
import 'package:memex/utils/user_storage.dart';

enum TodoTaskAction { edit, planToday, delete, calendar }

bool shouldShowTodoSyncStatus(TodoSyncStatus status) =>
    status.paired ||
    status.pendingOutbox > 0 ||
    status.state == TodoSyncBadgeState.syncing ||
    status.state == TodoSyncBadgeState.error ||
    status.state == TodoSyncBadgeState.offline ||
    status.state == TodoSyncBadgeState.revoked ||
    status.conflicts.isNotEmpty;

const _enterCurve = Cubic(0.16, 1, 0.3, 1);
const _completeExitMs = 1080;
const _reducedExitMs = 150;
const _enterMs = 820;
const _cardEnterMs = 380;
const _sweepStartMs = 120;
const _sweepMs = 700;

/// Completion animation length, and the fade that replaces it when the system
/// asks for reduced motion. The screen passes the same length to the view model.
const todoCompleteExit = Duration(milliseconds: _completeExitMs);
const todoReducedExit = Duration(milliseconds: _reducedExitMs);

/// Pulse of the completion circle: 0 to 1 and back, over one unit of time.
double _pulse(double s) => s < 0.5
    ? _enterCurve.transform(s * 2)
    : 1 - _enterCurve.transform((s - 0.5) * 2);

class TodoTaskRow extends StatefulWidget {
  const TodoTaskRow({
    super.key,
    required this.item,
    required this.viewModel,
    required this.onEdit,
    required this.onDone,
    required this.onSubtask,
    required this.onAction,
    required this.onOpenSource,
    this.animated = true,
    this.showExplicitState = false,
  });

  final TodoItem item;
  final TodoViewModel viewModel;
  final VoidCallback onEdit;
  final ValueChanged<bool> onDone;
  final ValueChanged<TodoSubtask> onSubtask;
  final ValueChanged<TodoTaskAction> onAction;
  final VoidCallback onOpenSource;

  /// False in search results: completion and entry then only change the state.
  final bool animated;

  /// True in global search results so both open and completed tasks show
  /// their state label alongside the date.
  final bool showExplicitState;

  @override
  State<TodoTaskRow> createState() => _TodoTaskRowState();
}

class _TodoTaskRowState extends State<TodoTaskRow>
    with TickerProviderStateMixin {
  // Entry runs over _enterMs; idle at 1. Exit runs over _completeExitMs, or
  // _reducedExitMs when motion is reduced; idle at 0.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _enterMs),
    value: 1,
  );
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _completeExitMs),
  );
  bool _entryChecked = false;
  bool _completing = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entryChecked) return;
    if (!widget.animated || !widget.viewModel.isEntering(widget.item.id)) {
      _entryChecked = true;
      return;
    }
    // A task saved in the editor is listed while that route still covers this
    // screen; tickers are muted then, so the entry waits until the screen shows.
    if (!TickerMode.valuesOf(context).enabled) return;
    _entryChecked = true;
    if (MediaQuery.disableAnimationsOf(context)) return;
    _enter.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant TodoTaskRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The write failed or the task was reopened: show the stored state again.
    if (_completing && _exit.isCompleted && !widget.item.done) {
      setState(() {
        _completing = false;
        _exit.reset();
      });
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _exit.dispose();
    super.dispose();
  }

  void _onCheck(bool value) {
    if (_completing) return;
    if (!widget.animated || !value || widget.item.done) {
      widget.onDone(value);
      return;
    }
    _completing = true;
    _reduced = MediaQuery.disableAnimationsOf(context);
    _exit
      ..duration = Duration(
        milliseconds: _reduced ? _reducedExitMs : _completeExitMs,
      )
      ..forward(from: 0);
    widget.onDone(true);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        // Both controllers drive this card, so it rebuilds on every tick.
        animation: Listenable.merge([_enter, _exit]),
        builder: (context, _) => _buildCard(context),
      );

  Widget _buildCard(BuildContext context) {
    final l10n = UserStorage.l10n;
    final item = widget.item;
    final viewModel = widget.viewModel;
    final style = TodoPriorityStyle.of(item.priority);
    final textTheme = Theme.of(context).textTheme;
    final source = item.source;
    final nextOccurrence = item.done ? viewModel.nextOccurrenceFor(item) : null;
    final showSync = shouldShowTodoSyncStatus(viewModel.syncStatus);
    final plannedDay = viewModel.effectivePlannedDay(item);
    final isPlannedToday = viewModel.isPlannedForToday(item);
    final showPlannedBadge = !item.done &&
        plannedDay != null &&
        (isPlannedToday || plannedDay != item.dueDate);

    // Completion values. While completing they come from the exit controller
    // only, so a reload that marks the task done does not skip the animation.
    final completing = _completing;
    final reduced = completing && _reduced;
    final exitMs = _exit.duration!.inMilliseconds.toDouble();
    double seg(double start, double end) => reduced
        ? 1
        : ((_exit.value * exitMs - start) / (end - start)).clamp(0.0, 1.0);
    final staticDone = item.done ? 1.0 : 0.0;
    final fillT = completing ? _enterCurve.transform(seg(0, 180)) : staticDone;
    final tickT = completing ? _enterCurve.transform(seg(120, 340)) : staticDone;
    final strikeT =
        completing ? _enterCurve.transform(seg(200, 500)) : staticDone;
    final gradFade =
        completing ? _enterCurve.transform(seg(260, 780)) : staticDone;
    final pulse = completing && !reduced ? _pulse(seg(0, 320)) : 0.0;
    final collapse = completing && !reduced && widget.animated
        ? 1 - _enterCurve.transform(seg(760, 1080))
        : 1.0;
    final exitOpacity = reduced
        ? 1 - _exit.value
        : completing && widget.animated
            ? 1 - seg(760, 980)
            : 1.0;

    // Entry values: card growth, slide, scale and fade, then the light sweep.
    final enterMs = _enter.value * _enterMs;
    final enterT =
        _enterCurve.transform((enterMs / _cardEnterMs).clamp(0.0, 1.0));
    final enterFade =
        Curves.easeOut.transform((enterMs / _cardEnterMs).clamp(0.0, 1.0));
    final sweepT = ((enterMs - _sweepStartMs) / _sweepMs).clamp(0.0, 1.0);
    final sweeping = _enter.isAnimating && sweepT > 0 && sweepT < 1;

    // A task that was just completed shows its live state, not the stored one.
    final showDoneMeta = item.done && !completing;
    final dueState = viewModel.placementStateFor(item);
    final overdue = !showDoneMeta && dueState == TodoTaskState.overdue;
    final metaStyle = textTheme.bodySmall?.copyWith(
      fontSize: 12,
      color: AppColors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final dueText = (showDoneMeta || (widget.showExplicitState && !completing))
        ? todoStatusAndDate(item, viewModel, l10n, context)
        : todoDueLabel(l10n, item, dueState, context);

    final meta = <Widget>[
      if (dueText != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (overdue) ...[
              Icon(
                Icons.alarm,
                size: 14,
                color: AppColors.primary,
                semanticLabel: l10n.todoStatusOverdue,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                dueText,
                key: ValueKey('todo_status_date_${item.id}'),
                style: metaStyle?.copyWith(
                  color: overdue ? AppColors.primary : null,
                ),
              ),
            ),
          ],
        ),
      if (style.pillText case final pillText?)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 8),
          decoration: BoxDecoration(
            color: style.pillBackground,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            todoPriorityLabel(l10n, item.priority),
            key: ValueKey('todo_priority_${item.id}'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: pillText,
            ),
          ),
        ),
      if (item.attachments.isNotEmpty)
        Row(
          key: ValueKey('todo_photos_${item.id}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.photo_outlined,
                size: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              l10n.todoPhotoCount(item.attachments.length),
              style: metaStyle,
            ),
          ],
        ),
      if (showPlannedBadge)
        Container(
          key: ValueKey('todo_planned_badge_${item.id}'),
          padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 8),
          decoration: BoxDecoration(
            color: HorizonteTokens.copper.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: HorizonteTokens.copper.withValues(alpha: 0.45),
            ),
          ),
          child: Text(
            isPlannedToday
                ? TodoHorizonteCopy.plannedForToday(context)
                : TodoHorizonteCopy.plannedForDate(context, plannedDay),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: HorizonteTokens.copperSoft,
            ),
          ),
        ),
      if (item.recurrence != null)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.repeat,
                size: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              todoRepeatSummary(l10n, context, item.recurrence),
              key: ValueKey('todo_repeat_summary_${item.id}'),
              style: metaStyle,
            ),
          ],
        ),
    ];

    final card = Stack(
      children: [
        Container(
          key: ValueKey('todo_card_${item.id}'),
          decoration: style.cardDecoration(fade: gradFade),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: ValueKey('todo_${item.id}'),
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              onTap: widget.onEdit,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    checked: item.done,
                    button: true,
                    label: item.done ? l10n.todoReopenTask : l10n.todoMarkDone,
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: InkWell(
                        key: ValueKey('todo_done_${item.id}'),
                        customBorder: const CircleBorder(),
                        onTap: () => _onCheck(!item.done),
                        child: Center(
                          child: TodoDoneCircle(
                            ring: style.ring,
                            fill: style.fill,
                            fillProgress: fillT,
                            tickProgress: tickT,
                            scale: 1 + 0.22 * pulse,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 14, 4, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              Text(
                                item.text,
                                style: textTheme.bodyLarge?.copyWith(
                                  fontSize: 15,
                                  height: 1.3,
                                  color: Color.lerp(
                                    AppColors.textPrimary,
                                    AppColors.textTertiary,
                                    strikeT,
                                  ),
                                ),
                              ),
                              if (strikeT > 0)
                                Positioned.fill(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor: strikeT,
                                      child: Container(
                                        height: 1.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (meta.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: meta,
                            ),
                          ],
                          if (showSync)
                            Text(
                              viewModel.isItemSynced(item)
                                  ? l10n.todoSyncSynced
                                  : l10n.todoSyncSavedOnDevice,
                              key: ValueKey('todo_item_sync_label_${item.id}'),
                              style: textTheme.bodySmall?.copyWith(
                                color: viewModel.isItemSynced(item)
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                              ),
                            ),
                          if (item.sourceStale) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.todoSourceChanged,
                              key: ValueKey('todo_source_stale_${item.id}'),
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.warning,
                              ),
                            ),
                          ],
                          if (nextOccurrence != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${l10n.todoSeriesActive} · '
                              '${l10n.todoSeriesNext(todoFormatScheduleDate(nextOccurrence, context))}',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          for (final subtask in item.subtasks)
                            CheckboxListTile(
                              key: ValueKey(
                                  'todo_subtask_${item.id}_${subtask.id}'),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: subtask.done,
                              onChanged: (_) => widget.onSubtask(subtask),
                              title: Text(
                                subtask.text,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: subtask.done
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                  decoration: subtask.done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                          if (source != null)
                            InkWell(
                              key: ValueKey('todo_source_${item.id}'),
                              onTap: widget.onOpenSource,
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 48),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.description_outlined,
                                        size: 16,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '${l10n.todoOpenSource}: ${source.clock ?? ''} '
                                          '"${source.excerpt}"',
                                          style:
                                              textTheme.bodySmall?.copyWith(
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton<TodoTaskAction>(
                    key: ValueKey('todo_actions_${item.id}'),
                    tooltip: l10n.todoTaskActions,
                    onSelected: widget.onAction,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: TodoTaskAction.edit,
                        child: Text(l10n.todoEdit),
                      ),
                      if (!item.done)
                        PopupMenuItem(
                          key: ValueKey('todo_action_plan_today_${item.id}'),
                          value: TodoTaskAction.planToday,
                          child: Text(
                            isPlannedToday
                                ? TodoHorizonteCopy.removeFromMyDay(context)
                                : TodoHorizonteCopy.addToMyDay(context),
                          ),
                        ),
                      if (!item.done && calendarSlotFor(item.due) != null)
                        PopupMenuItem(
                          value: TodoTaskAction.calendar,
                          child: Text(l10n.addToCalendar),
                        ),
                      PopupMenuItem(
                        value: TodoTaskAction.delete,
                        child: Text(l10n.delete),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (sweeping)
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(18)),
                child: Align(
                  // Moves the band from fully left of the card to fully right.
                  alignment: Alignment(-4 + 8 * sweepT, 0),
                  child: FractionallySizedBox(
                    widthFactor: 0.6,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            style.fill.withValues(alpha: 0),
                            style.fill.withValues(alpha: 0.35),
                            style.fill.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: (enterT * collapse).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - enterT)),
            child: Transform.scale(
              scale: 0.97 + 0.03 * enterT,
              child: Opacity(
                opacity: (enterFade * exitOpacity).clamp(0.0, 1.0),
                child: card,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
