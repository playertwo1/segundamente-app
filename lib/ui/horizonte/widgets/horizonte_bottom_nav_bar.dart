import 'package:flutter/material.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Horizonte floating pill bottom navigation bar matching the V3 references
/// (`01-01.png`, `02-11.png`, `03-20.png`, `04-02.png`).
///
/// Order: Hoje (0), Tarefas (1), Diário (2, initial), Caixa (3).
class HorizonteBottomNavBar extends StatelessWidget {
  const HorizonteBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.trailing,
  });

  /// Main action, always at the same place beside the tabs.
  final Widget? trailing;

  static const int todayIndex = 0;
  static const int tasksIndex = 1;
  static const int journalIndex = 2;
  static const int inboxIndex = 3;

  static const Color backgroundColor = HorizonteTokens.bg;
  static const Color pillColor = HorizonteTokens.surface;
  static const Color dividerColor = HorizonteTokens.divider;
  static const Color activeColor = HorizonteTokens.copper;
  static const Color inactiveColor = HorizonteTokens.muted;

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final items = <_NavItem>[
      _NavItem(
        key: const Key('horizonte_nav_today'),
        index: todayIndex,
        icon: Icons.today_outlined,
        activeIcon: Icons.today_rounded,
        label: l10n.navToday,
      ),
      _NavItem(
        key: const Key('horizonte_nav_tasks'),
        index: tasksIndex,
        icon: Icons.check_box_outlined,
        activeIcon: Icons.check_box_rounded,
        label: l10n.navTasks,
      ),
      _NavItem(
        key: const Key('horizonte_nav_journal'),
        index: journalIndex,
        icon: Icons.book_outlined,
        activeIcon: Icons.book_rounded,
        label: l10n.navJournal,
      ),
      _NavItem(
        key: const Key('horizonte_nav_inbox'),
        index: inboxIndex,
        icon: Icons.mail_outline_rounded,
        activeIcon: Icons.mail_rounded,
        label: l10n.navInbox,
      ),
    ];

    return Container(
      color: backgroundColor,
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.fromLTRB(16, 8, trailing == null ? 16 : 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: dividerColor, width: 1),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Stack(
                  children: [
                    Row(
                      children: [
                        for (final item in items)
                          Expanded(
                            child: _NavButton(
                              item: item,
                              selected: currentIndex == item.index,
                              disableAnimations: disableAnimations,
                              onTap: () => onTap(item.index),
                            ),
                          ),
                      ],
                    ),
                    Positioned(
                      top: 4,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: AnimatedAlign(
                          key: const Key('horizonte_nav_indicator'),
                          duration: disableAnimations
                              ? Duration.zero
                              : HorizonteTokens.actionDuration,
                          curve: Curves.easeOutCubic,
                          alignment: AlignmentDirectional(
                            -1 + 2 * currentIndex / (items.length - 1),
                            0,
                          ),
                          child: FractionallySizedBox(
                            widthFactor: 1 / items.length,
                            child: Center(
                              child: Container(
                                width: 20,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: activeColor,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.key,
    required this.index,
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final Key key;
  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.disableAnimations,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final bool disableAnimations;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? HorizonteBottomNavBar.activeColor
        : HorizonteBottomNavBar.inactiveColor;
    final duration =
        disableAnimations ? Duration.zero : HorizonteTokens.tabDuration;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkWell(
        key: item.key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        splashColor: HorizonteBottomNavBar.activeColor.withValues(alpha: 0.14),
        highlightColor: HorizonteBottomNavBar.activeColor.withValues(
          alpha: 0.06,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Room for the indicator that slides between the tabs.
                const SizedBox(height: 6.5),
                AnimatedScale(
                  scale: selected ? 1.0 : 0.94,
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    color: color,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    letterSpacing: 0.15,
                    height: 1.2,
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
