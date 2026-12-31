import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/memex_brand_title.dart';
import 'package:memex/utils/user_storage.dart';

/// Main destinations, opened from the header menu. Replaces the persistent
/// bottom bar (D-017): short list, literal names, icon always with a label.
class MainMenuDrawer extends StatelessWidget {
  const MainMenuDrawer({
    super.key,
    required this.currentTab,
    this.isTodoSelected = false,
    required this.onSelectTab,
    required this.onOpenChat,
    required this.onOpenChatHistory,
    required this.onOpenTodo,
    required this.onOpenCalendar,
    this.onOpenMap,
    required this.onOpenTags,
    required this.onOpenTopics,
    required this.onOpenSavedViews,
    required this.onOpenGlossary,
    required this.onOpenMemory,
    this.onOpenInsights,
    this.onOpenPersonas,
    this.onOpenMediaLibrary,
    required this.onOpenActivity,
    this.onOpenConnections,
    required this.onOpenProfile,
  });

  final int currentTab;
  final bool isTodoSelected;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenChatHistory;
  final VoidCallback onOpenTodo;
  final VoidCallback onOpenCalendar;
  final VoidCallback? onOpenMap;
  final VoidCallback onOpenTags;
  final VoidCallback onOpenTopics;
  final VoidCallback onOpenSavedViews;
  final VoidCallback onOpenGlossary;
  final VoidCallback onOpenMemory;
  final VoidCallback? onOpenInsights;
  final VoidCallback? onOpenPersonas;
  final VoidCallback? onOpenMediaLibrary;
  final VoidCallback onOpenActivity;
  final VoidCallback? onOpenConnections;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    // Close the drawer before acting, so pushed routes and sheets sit on top.
    VoidCallback close(VoidCallback action) => () {
          Navigator.of(context).pop();
          action();
        };

    return Drawer(
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: MemexBrandTitle(),
              ),
            ),
            _GroupHeader(label: l10n.horizonteDrawerGroupGoTo),
            _MenuItem(
              icon: Icons.chat_bubble_outline,
              label: l10n.navChat,
              onTap: close(onOpenChat),
            ),
            _MenuItem(
              icon: Icons.home_outlined,
              label: l10n.navTimeline,
              selected: currentTab == 0,
              onTap: close(() => onSelectTab(0)),
            ),
            _MenuItem(
              icon: Icons.checklist,
              label: l10n.todoTitle,
              selected: isTodoSelected,
              onTap: close(onOpenTodo),
            ),
            _MenuItem(
              icon: Icons.calendar_today_outlined,
              label: l10n.agendaTitle,
              onTap: close(onOpenCalendar),
            ),
            _GroupHeader(label: l10n.horizonteDrawerGroupLibrary),
            if (onOpenMap != null)
              _MenuItem(
                icon: Icons.map_outlined,
                label: l10n.journalMapTitle,
                onTap: close(onOpenMap!),
              ),
            _MenuItem(
              icon: Icons.folder_open_outlined,
              label: l10n.navKnowledge,
              selected: currentTab == 1,
              onTap: close(() => onSelectTab(1)),
            ),
            if (onOpenMediaLibrary != null)
              _MenuItem(
                icon: Icons.perm_media_outlined,
                label: l10n.mediaLibraryTitle,
                onTap: close(onOpenMediaLibrary!),
              ),
            _MenuItem(
              icon: Icons.folder_outlined,
              label: l10n.topicsTitle,
              onTap: close(onOpenTopics),
            ),
            _MenuItem(
              icon: Icons.sell_outlined,
              label: l10n.tagTreeTitle,
              onTap: close(onOpenTags),
            ),
            _MenuItem(
              icon: Icons.spellcheck,
              label: l10n.glossaryTitle,
              onTap: close(onOpenGlossary),
            ),
            _MenuItem(
              icon: Icons.filter_list,
              label: l10n.savedViewsTitle,
              onTap: close(onOpenSavedViews),
            ),
            _GroupHeader(label: l10n.horizonteDrawerGroupIntelligence),
            if (onOpenInsights != null)
              _MenuItem(
                icon: Icons.insights_outlined,
                label: l10n.insightsTitle,
                onTap: close(onOpenInsights!),
              ),
            _MenuItem(
              icon: Icons.bookmark_border,
              label: l10n.memoryTitle,
              onTap: close(onOpenMemory),
            ),
            if (onOpenPersonas != null)
              _MenuItem(
                icon: Icons.people_outline,
                label: l10n.personasMenu,
                onTap: close(onOpenPersonas!),
              ),
            _MenuItem(
              icon: Icons.history,
              label: l10n.conversationsTitle,
              onTap: close(onOpenChatHistory),
            ),
            _GroupHeader(label: l10n.horizonteDrawerGroupAccount),
            _MenuItem(
              icon: Icons.link_outlined,
              label: l10n.localeName.toLowerCase().startsWith('pt')
                  ? 'Conexões'
                  : 'Connections',
              onTap: close(
                onOpenConnections ?? () => context.push('/connections'),
              ),
            ),
            _MenuItem(
              icon: Icons.sync_outlined,
              label: l10n.activityMenu,
              onTap: close(onOpenActivity),
            ),
            _MenuItem(
              icon: Icons.settings_outlined,
              label: l10n.navProfile,
              onTap: close(onOpenProfile),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 4),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textPrimary;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 0.5),
        ),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        minTileHeight: 56,
        selected: selected,
        leading: Icon(icon, color: color),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 17,
            color: color,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
