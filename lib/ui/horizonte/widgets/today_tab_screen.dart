import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos_extra.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_landscape_banner.dart';
import 'package:memex/utils/user_storage.dart';

/// "Hoje" tab matching reference `01-01.png` in the Horizonte AMOLED style.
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
    this.onCapture,
    this.onOpenShortcuts,
    this.nextTaskTitle,
    this.nextTaskMeta,
    this.overdueCount = 0,
    this.latestEntryTitle,
    this.latestEntryMeta,
    this.onOpenLatestEntry,
    DateTime? now,
  }) : _now = now;

  final VoidCallback onOpenJournal;
  final VoidCallback onOpenTasks;
  final VoidCallback onOpenCalendar;
  final VoidCallback? onMenuTap;
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;
  final VoidCallback? onCapture;
  final VoidCallback? onOpenShortcuts;
  final String? nextTaskTitle;
  final String? nextTaskMeta;
  final int overdueCount;
  final String? latestEntryTitle;
  final String? latestEntryMeta;
  final VoidCallback? onOpenLatestEntry;
  final DateTime? _now;

  @override
  State<TodayTabScreen> createState() => _TodayTabScreenState();
}

class _TodayTabScreenState extends State<TodayTabScreen> {
  double? _previewHour;
  bool _focusMode = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final now = widget._now ?? DateTime.now();
    final bannerTime = _previewHour == null
        ? now
        : DateTime(
            now.year,
            now.month,
            now.day,
            _previewHour!.floor().clamp(0, 23),
            ((_previewHour! - _previewHour!.floor()) * 60).round().clamp(0, 59),
          );
    final locale = Localizations.localeOf(context).toLanguageTag();
    final datePattern = locale.startsWith('pt')
        ? "EEEE, d 'de' MMMM 'de' y"
        : 'EEEE, MMMM d, y';
    final dateLabel = _capitalize(
      DateFormat(
        datePattern,
        locale.startsWith('pt') ? 'pt_BR' : locale,
      ).format(now),
    );
    final hasLatestEntry = widget.latestEntryTitle != null &&
        widget.latestEntryTitle!.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      body: Column(
        children: [
          HorizonteHeader(
            onMenuTap:
                widget.onMenuTap ?? () => Scaffold.maybeOf(context)?.openDrawer(),
            onSearchTap: widget.onOpenSearch ?? widget.onOpenJournal,
            onOrbitTap: widget.onOrbitTap,
            isOrbitActive: widget.isOrbitActive,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.navToday,
                    style: HorizonteTokens.displayStyle(
                      fontSize: 34,
                      letterSpacing: -0.5,
                      height: 1.12,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateLabel,
                  style: const TextStyle(
                    fontSize: 15,
                    color: HorizonteTokens.muted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  button: true,
                  label: l10n.horizonteTodayLastLightExplore,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('horizonte_last_light_banner'),
                      splashColor:
                          HorizonteTokens.copper.withValues(alpha: 0.16),
                      highlightColor:
                          HorizonteTokens.copper.withValues(alpha: 0.08),
                      onTap: () {
                        setState(() {
                          _previewHour = _previewHour == null
                              ? (now.hour + now.minute / 60.0).clamp(6.0, 20.0)
                              : null;
                        });
                      },
                      child: HorizonteLandscapeBanner(
                        height: 168,
                        dateTime: bannerTime,
                      ),
                    ),
                  ),
                ),
                if (_previewHour != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${bannerTime.hour.toString().padLeft(2, '0')}:${bannerTime.minute.toString().padLeft(2, '0')}',
                        key: const Key('horizonte_last_light_time'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: HorizonteTokens.copper,
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          key: const Key('horizonte_last_light_slider'),
                          value: _previewHour!,
                          min: 6,
                          max: 20,
                          activeColor: HorizonteTokens.copper,
                          inactiveColor: HorizonteTokens.divider,
                          onChanged: (value) {
                            setState(() => _previewHour = value);
                          },
                        ),
                      ),
                      IconButton(
                        key: const Key('horizonte_last_light_close'),
                        tooltip: l10n.close,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: HorizonteTokens.muted,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed: () => setState(() => _previewHour = null),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                EclipseFocusView(
                  focusedIndex: _focusMode ? 0 : null,
                  onExitFocus: () => setState(() => _focusMode = false),
                  itemSpacing: 0,
                  items: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.horizonteTodayNextTask,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: HorizonteTokens.copper,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                            if (widget.overdueCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Text(
                                  l10n.activeAssistantStalledMany(
                                    widget.overdueCount,
                                  ),
                                  key: const Key('horizonte_today_overdue_count'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: HorizonteTokens.copperSoft,
                                  ),
                                ),
                              ),
                            if (widget.nextTaskTitle != null &&
                                widget.nextTaskTitle!.trim().isNotEmpty &&
                                !_focusMode)
                              IconButton(
                                key: const Key('horizonte_today_focus_toggle'),
                                tooltip: l10n.horizonteTodayNextTask,
                                icon: const Icon(
                                  Icons.center_focus_strong_outlined,
                                  size: 18,
                                  color: HorizonteTokens.muted,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                onPressed: () =>
                                    setState(() => _focusMode = true),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          key: const Key('horizonte_today_shortcut_tasks'),
                          onTap: widget.onOpenTasks,
                          borderRadius: BorderRadius.circular(12),
                          splashColor:
                              HorizonteTokens.copper.withValues(alpha: 0.12),
                          highlightColor:
                              HorizonteTokens.copper.withValues(alpha: 0.06),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.nextTaskTitle != null &&
                                            widget.nextTaskTitle!
                                                .trim()
                                                .isNotEmpty
                                        ? widget.nextTaskTitle!.trim()
                                        : l10n.horizonteTodayOpenTasks,
                                    style: HorizonteTokens.displayStyle(
                                      fontSize: 28,
                                      height: 1.18,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.nextTaskMeta != null &&
                                            widget.nextTaskMeta!
                                                .trim()
                                                .isNotEmpty
                                        ? widget.nextTaskMeta!.trim()
                                        : l10n.horizonteTodayGreeting,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: HorizonteTokens.muted,
                                      height: 1.35,
                                    ),
                                  ),
                                  if (widget.nextTaskTitle == null ||
                                      widget.nextTaskTitle!
                                          .trim()
                                          .isEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      l10n.horizonteTodaySubtitle,
                                      style: const TextStyle(
                                        fontSize: 14,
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
                        const SizedBox(height: 12),
                      ],
                    ),
                    Column(
                      children: [
                        const Divider(
                          color: HorizonteTokens.divider,
                          height: 1,
                          thickness: 1,
                        ),
                        _EditorialRow(
                          key: const Key('horizonte_today_shortcut_journal'),
                          icon: Icons.book_outlined,
                          title: hasLatestEntry
                              ? widget.latestEntryTitle!.trim()
                              : l10n.horizonteTodayOpenJournal,
                          subtitle: hasLatestEntry
                              ? (widget.latestEntryMeta?.trim().isNotEmpty ==
                                      true
                                  ? widget.latestEntryMeta!.trim()
                                  : l10n.navJournal)
                              : l10n.navJournal,
                          onTap: hasLatestEntry
                              ? (widget.onOpenLatestEntry ??
                                  widget.onOpenJournal)
                              : widget.onOpenJournal,
                        ),
                        const Divider(
                          color: HorizonteTokens.divider,
                          height: 1,
                          thickness: 1,
                        ),
                        _EditorialRow(
                          key: const Key('horizonte_today_shortcut_calendar'),
                          icon: Icons.calendar_today_outlined,
                          title: l10n.horizonteTodayOpenCalendar,
                          subtitle: l10n.horizonteTodayShortcutsLabel,
                          onTap: widget.onOpenCalendar,
                        ),
                        const Divider(
                          color: HorizonteTokens.divider,
                          height: 1,
                          thickness: 1,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      key: const Key('horizonte_today_capture_button'),
                      onPressed: widget.onCapture ?? widget.onOpenJournal,
                      style: TextButton.styleFrom(
                        foregroundColor: HorizonteTokens.copper,
                        overlayColor: HorizonteTokens.copper.withValues(
                          alpha: 0.12,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 22),
                      label: Text(
                        l10n.horizonteTodayCaptureAction,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                    if (widget.onOpenShortcuts != null)
                      TextButton.icon(
                        key: const Key('horizonte_today_shortcuts_button'),
                        onPressed: widget.onOpenShortcuts,
                        style: TextButton.styleFrom(
                          foregroundColor: HorizonteTokens.ivory,
                          overlayColor: HorizonteTokens.copper.withValues(
                            alpha: 0.12,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(
                          Icons.format_list_bulleted_rounded,
                          size: 20,
                        ),
                        label: Text(
                          l10n.horizonteShortcutsListTitle,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _EditorialRow extends StatelessWidget {
  const _EditorialRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: HorizonteTokens.copper.withValues(alpha: 0.12),
      highlightColor: HorizonteTokens.copper.withValues(alpha: 0.06),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                child: Icon(icon, color: HorizonteTokens.copper, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: HorizonteTokens.ivory,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: HorizonteTokens.muted,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: HorizonteTokens.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
