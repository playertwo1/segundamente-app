import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/grow_transition.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/focus_screen.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_landscape_banner.dart';
import 'package:memex/utils/user_storage.dart';

/// A task of the day, for [TodayTabScreen].
class TodayTask {
  const TodayTask({
    required this.title,
    this.meta,
    this.hour,
    this.onComplete,
  });

  final String title;
  final String? meta;

  /// Hour of the day it is due, with minutes as a fraction. Null without one.
  final double? hour;
  final Future<void> Function()? onComplete;
}

/// A record of the day, for [TodayTabScreen].
class TodayEntry {
  const TodayEntry({required this.title, required this.meta, this.onOpen});

  final String title;
  final String meta;

  /// Called with where the row is, so the entry can grow out of it.
  final ValueChanged<Rect?>? onOpen;
}

/// "Hoje": the landscape at the hour of the day, one sentence about the day,
/// the next task and what happened (DESIGN.md).
class TodayTabScreen extends StatefulWidget {
  const TodayTabScreen({
    super.key,
    required this.onOpenJournal,
    required this.onOpenTasks,
    required this.onOpenCalendar,
    this.onMenuTap,
    this.onOpenSearch,
    this.onOrbitTap,
    this.isOrbitActive = false,
    this.onOpenChat,
    this.tasks = const [],
    this.overdueCount = 0,
    this.entries = const [],
    this.entriesToday = 0,
    DateTime? now,
  }) : _now = now;

  final VoidCallback onOpenJournal;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenCalendar;
  final VoidCallback? onMenuTap;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;
  final VoidCallback? onOpenChat;

  /// Open tasks due by today, in the order they come.
  final List<TodayTask> tasks;
  final int overdueCount;

  /// Latest records, newest first.
  final List<TodayEntry> entries;
  final int entriesToday;
  final DateTime? _now;

  @override
  State<TodayTabScreen> createState() => _TodayTabScreenState();
}

class _TodayTabScreenState extends State<TodayTabScreen> {
  static const _minHour = 5.0;
  static const _maxHour = 23.0;
  static const _landscapeHeight = 300.0;

  /// Hour being looked at. Null means now.
  double? _previewHour;
  bool _dragging = false;

  DateTime get _now => widget._now ?? DateTime.now();

  static double _hourOf(DateTime time) => time.hour + time.minute / 60.0;

  void _startPreview() => setState(() {
        _previewHour ??= _hourOf(_now).clamp(_minHour, _maxHour);
      });

  void _backToNow() => setState(() => _previewHour = null);

  void _dragSun(DragUpdateDetails details, double width) {
    final from = _previewHour ?? _hourOf(_now).clamp(_minHour, _maxHour);
    final moved = (details.primaryDelta ?? 0) / width * (_maxHour - _minHour);
    setState(() {
      _dragging = true;
      _previewHour = (from + moved).clamp(_minHour, _maxHour);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final now = _now;
    final preview = _previewHour;
    final minutes = preview == null ? 0 : (preview * 60).round();
    final shownTime = preview == null
        ? now
        : DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);

    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildLandscape(l10n, now, shownTime),
          if (preview != null) _buildHourControl(l10n, shownTime),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            child: Text(
              '${l10n.todayTasksSummary(widget.tasks.length)} '
              '${l10n.todayEntriesSummary(widget.entriesToday)}',
              key: const Key('horizonte_today_summary'),
              style: const TextStyle(
                fontSize: 17,
                color: HorizonteTokens.ivory,
                height: 1.4,
              ),
            ),
          ),
          _buildNextTask(l10n, shownTime),
          EditorialSectionLabel(l10n.todayHappened, horizontalPadding: 24),
          if (widget.entries.isEmpty)
            _row(
              key: const Key('horizonte_today_shortcut_journal'),
              title: l10n.horizonteTodayOpenJournal,
              subtitle: l10n.todayEntriesSummary(0),
              onTap: widget.onOpenJournal,
            )
          else
            for (final (index, entry) in widget.entries.indexed)
              Builder(
                builder: (rowContext) => _row(
                  key: index == 0
                      ? const Key('horizonte_today_shortcut_journal')
                      : null,
                  title: entry.title,
                  subtitle: entry.meta,
                  onTap: () {
                    if (entry.onOpen case final open?) {
                      open(growOriginOf(rowContext));
                    } else {
                      widget.onOpenJournal();
                    }
                  },
                ),
              ),
          const SizedBox(height: 24),
          if (widget.onOpenChat case final openChat?)
            _row(
              key: const Key('horizonte_today_chat'),
              title: l10n.todayTalk,
              subtitle: l10n.todayTalkHint,
              onTap: openChat,
            ),
          _row(
            key: const Key('horizonte_today_shortcut_calendar'),
            title: l10n.horizonteTodayOpenCalendar,
            onTap: widget.onOpenCalendar,
          ),
        ],
      ),
    );
  }

  Widget _row({
    Key? key,
    required String title,
    required VoidCallback onTap,
    String? subtitle,
  }) =>
      EditorialRow(
        key: key,
        horizontalPadding: 24,
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: HorizonteTokens.muted,
          size: 20,
        ),
      );

  Widget _buildLandscape(
    AppLocalizations l10n,
    DateTime now,
    DateTime shownTime,
  ) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final isPt = locale.startsWith('pt');
    final date = DateFormat(
      isPt ? "EEEE, d 'de' MMMM 'de' y" : 'EEEE, MMMM d, y',
      isPt ? 'pt_BR' : locale,
    ).format(now);

    return Stack(
      children: [
        Semantics(
          button: true,
          label: l10n.horizonteTodayLastLightExplore,
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              key: const Key('horizonte_last_light_banner'),
              behavior: HitTestBehavior.opaque,
              onTap: _previewHour == null ? _startPreview : _backToNow,
              onHorizontalDragUpdate: (details) =>
                  _dragSun(details, constraints.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _dragging = false),
              onHorizontalDragCancel: () => setState(() => _dragging = false),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  // Black behind the header and the title, for contrast.
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      HorizonteTokens.bg.withValues(alpha: 0.72),
                      HorizonteTokens.bg.withValues(alpha: 0),
                      HorizonteTokens.bg.withValues(alpha: 0),
                      HorizonteTokens.bg,
                    ],
                    stops: const [0, 0.3, 0.55, 0.92],
                  ),
                ),
                child: HorizonteLandscapeBanner(
                  height: _landscapeHeight,
                  borderRadius: 0,
                  dateTime: shownTime,
                  followsFinger: _dragging,
                ),
              ),
            ),
          ),
        ),
        HorizonteHeader(
          backgroundColor: Colors.transparent,
          onMenuTap:
              widget.onMenuTap ?? () => Scaffold.maybeOf(context)?.openDrawer(),
          onSearchTap: widget.onOpenSearch ?? widget.onOpenJournal,
          onOrbitTap: widget.onOrbitTap,
          isOrbitActive: widget.isOrbitActive,
        ),
        // Grows down past the landscape with large text.
        Padding(
          padding: const EdgeInsets.fromLTRB(24, _landscapeHeight - 72, 24, 0),
          child: IgnorePointer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.navToday,
                    style: HorizonteTokens.displayStyle(
                      fontSize: 38,
                      letterSpacing: -0.5,
                      height: 1.12,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  date.isEmpty
                      ? date
                      : date[0].toUpperCase() + date.substring(1),
                  style: const TextStyle(
                    fontSize: 15,
                    color: HorizonteTokens.ivory,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The same choice as dragging the sun, by a simple tap.
  Widget _buildHourControl(AppLocalizations l10n, DateTime shownTime) {
    final time = DateFormat('HH:mm').format(shownTime);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  time,
                  key: const Key('horizonte_last_light_time'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: HorizonteTokens.copperSoft,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              TextButton(
                key: const Key('horizonte_last_light_close'),
                onPressed: _backToNow,
                style: TextButton.styleFrom(
                  foregroundColor: HorizonteTokens.copperSoft,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(l10n.todayBackToNow),
              ),
            ],
          ),
          Slider(
            key: const Key('horizonte_last_light_slider'),
            value: _previewHour!,
            min: _minHour,
            max: _maxHour,
            semanticFormatterCallback: (_) => time,
            activeColor: HorizonteTokens.copper,
            inactiveColor: HorizonteTokens.divider,
            onChanged: (value) => setState(() {
              _dragging = true;
              _previewHour = value;
            }),
            onChangeEnd: (_) => setState(() => _dragging = false),
          ),
        ],
      ),
    );
  }

  Widget _buildNextTask(AppLocalizations l10n, DateTime shownTime) {
    final preview = _previewHour;
    final TodayTask? task;
    if (preview == null) {
      task = widget.tasks.firstOrNull;
    } else {
      final later = [
        for (final task in widget.tasks)
          if (task.hour case final hour? when hour >= preview) task,
      ]..sort((a, b) => a.hour!.compareTo(b.hour!));
      task = later.firstOrNull;
    }
    final title = task?.title ??
        (preview == null
            ? l10n.horizonteTodayOpenTasks
            : l10n.todayNothingAfter);
    final meta = task != null
        ? task.meta
        : (preview == null
            ? l10n.horizonteTodayGreeting
            : l10n.todayRestIsYours);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  preview == null
                      ? l10n.horizonteTodayNextTask
                      : l10n.todayAfterTime(
                          DateFormat('HH:mm').format(shownTime),
                        ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: HorizonteTokens.copperSoft,
                  ),
                ),
              ),
              if (widget.overdueCount > 0)
                Text(
                  l10n.todayOverdue(widget.overdueCount),
                  key: const Key('horizonte_today_overdue_count'),
                  style: const TextStyle(
                    fontSize: 14,
                    color: HorizonteTokens.muted,
                  ),
                ),
            ],
          ),
        ),
        InkWell(
          key: const Key('horizonte_today_shortcut_tasks'),
          onTap: widget.onOpenTasks,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : HorizonteTokens.actionDuration,
              switchInCurve: Curves.easeOutCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: AlignmentDirectional.topStart,
                children: [...previous, if (current != null) current],
              ),
              child: SizedBox(
                key: ValueKey(title),
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: HorizonteTokens.displayStyle(
                        fontSize: 28,
                        height: 1.18,
                      ),
                    ),
                    if (meta != null && meta.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        meta.trim(),
                        style: const TextStyle(
                          fontSize: 15,
                          color: HorizonteTokens.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (task != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextButton(
                key: const Key('horizonte_today_focus_toggle'),
                onPressed: () => Navigator.of(context).push(
                  FocusScreen.route(
                    title: task!.title,
                    onComplete: task.onComplete,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: HorizonteTokens.copperSoft,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(l10n.focusStart),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
