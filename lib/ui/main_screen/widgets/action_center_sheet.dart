import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/data/services/card_attachment_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/ui/card_attachments/card_attachment_factory.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';

class ActionCenterSheet extends StatefulWidget {
  const ActionCenterSheet({
    super.key,
    this.loadPendingAttachments,
  });

  final Future<List<CardAttachmentData>> Function()? loadPendingAttachments;

  @override
  State<ActionCenterSheet> createState() => _ActionCenterSheetState();
}

class _ActionCenterSheetState extends State<ActionCenterSheet>
    with SingleTickerProviderStateMixin {
  static final _logger = getLogger('ActionCenterSheet');

  List<CardAttachmentData>? _items;
  bool _isLoading = true;
  bool _hasLoadError = false;
  bool _isDismissing = false;

  late final AnimationController _fadeController;
  late final CurvedAnimation _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _load();
    EventBusService.instance.addHandler(
      EventBusMessageType.attachmentsChanged,
      _onAttachmentsChanged,
    );
    EventBusService.instance.addHandler(
      EventBusMessageType.cardUpdated,
      _onCardUpdated,
    );
  }

  @override
  void dispose() {
    _fadeAnimation.dispose();
    _fadeController.dispose();
    EventBusService.instance.removeHandler(
      EventBusMessageType.attachmentsChanged,
      _onAttachmentsChanged,
    );
    EventBusService.instance.removeHandler(
      EventBusMessageType.cardUpdated,
      _onCardUpdated,
    );
    super.dispose();
  }

  void _onAttachmentsChanged(EventBusMessage message) {
    _load();
  }

  void _onCardUpdated(EventBusMessage message) {
    _load();
  }

  Future<void> _load() async {
    final loadAttachments = widget.loadPendingAttachments ??
        CardAttachmentService.instance.getPendingAttachments;
    try {
      final items = await loadAttachments();
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
        _hasLoadError = false;
      });
      if (items.isEmpty) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _fadeController.value = 1.0;
        } else {
          _fadeController.forward();
        }
      } else {
        _fadeController.reset();
      }
    } catch (e, st) {
      _logger.warning('Failed to load pending attachments', e, st);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
    }
  }

  Future<void> _retryLoad() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _hasLoadError = false;
    });
    await _load();
  }

  /// Count items by type.
  Map<String, int> _countByType() {
    final items = _items ?? [];
    final counts = <String, int>{};
    for (final item in items) {
      counts[item.type] = (counts[item.type] ?? 0) + 1;
    }
    return counts;
  }

  /// Clear all — direct action.
  Future<void> _clearAll() async {
    await _performDismiss(null);
  }

  /// Show per-type options via dropdown.
  void _showTypeMenu() {
    final counts = _countByType();
    if (counts.isEmpty) return;

    final l10n = UserStorage.l10n;
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _DismissOptionsSheet(
        counts: counts,
        l10n: l10n,
        colorScheme: colorScheme,
        onDismiss: (String? type) {
          Navigator.pop(ctx);
          _performDismiss(type);
        },
      ),
    );
  }

  Future<void> _performDismiss(String? type) async {
    if (_isDismissing) return;
    setState(() => _isDismissing = true);

    HapticFeedback.mediumImpact();

    final count = await CardAttachmentService.instance.dismissAllPending(
      type: type,
    );

    if (!mounted) return;

    setState(() => _isDismissing = false);

    if (count > 0) {
      final l10n = UserStorage.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.dismissedCount(count)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppDatabase.isInitialized) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: const BoxDecoration(color: AppColors.background),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.98,
        minHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          ExcludeSemantics(
            child: Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),

          // Header
          _buildHeader(colorScheme),

          // Divider
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),

          // Content
          Expanded(child: _buildContent(colorScheme)),
        ],
      ),
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    final l10n = UserStorage.l10n;
    final attachmentCount = _hasLoadError ? 0 : (_items?.length ?? 0);
    final hasItems = attachmentCount > 0;
    final hasMultipleTypes = !_hasLoadError && _countByType().length > 1;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 16, 16),
      child: Row(
        children: [
          // Title + count badge
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.actionCenterTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                if (hasItems) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$attachmentCount',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Clear button
          if (hasItems) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Align(
                alignment: Alignment.centerRight,
                child: _ClearButtonGroup(
                  isDismissing: _isDismissing,
                  hasMultipleTypes: hasMultipleTypes,
                  onClearAll: _clearAll,
                  onShowTypeMenu: _showTypeMenu,
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),

          // Close button
          AppIconActionButton(
            semanticLabel: UserStorage.l10n.close,
            tooltip: UserStorage.l10n.close,
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close_rounded,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(ColorScheme colorScheme) {
    if (_isLoading) {
      return const Center(child: AgentLogoLoading());
    }

    if (_hasLoadError) {
      final l10n = UserStorage.l10n;
      return Semantics(
        liveRegion: true,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: colorScheme.error,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.dataLoadFailedRetry,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _retryLoad,
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final items = _items ?? const [];

    if (items.isEmpty) {
      return FadeTransition(
        opacity: _fadeAnimation,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.4,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inbox_rounded,
                  size: 48,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                UserStorage.l10n.noPendingActions,
                style: TextStyle(
                  fontSize: 15,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final item = items[index];
        return KeyedSubtree(
          key: ValueKey(item.id),
          child: CardAttachmentFactory.build(item),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Clear button group: [Clear All] [▼]
// ---------------------------------------------------------------------------

class _ClearButtonGroup extends StatelessWidget {
  const _ClearButtonGroup({
    required this.isDismissing,
    required this.hasMultipleTypes,
    required this.onClearAll,
    required this.onShowTypeMenu,
  });

  final bool isDismissing;
  final bool hasMultipleTypes;
  final VoidCallback onClearAll;
  final VoidCallback onShowTypeMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Main clear text button
          Flexible(
            child: Semantics(
              container: true,
              button: true,
              enabled: !isDismissing,
              label: l10n.dismissAllNotifications,
              excludeSemantics: true,
              onTap: isDismissing ? null : onClearAll,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: isDismissing ? null : onClearAll,
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: kMinInteractiveDimension,
                      minHeight: kMinInteractiveDimension,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isDismissing)
                            const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: AppColors.textTertiary,
                              ),
                            )
                          else
                            const Icon(
                              Icons.clear_all_rounded,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              l10n.dismissAllNotifications,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Dropdown arrow (only if multiple types)
          if (hasMultipleTypes)
            AppIconActionButton(
              semanticLabel: l10n.dismissByType,
              tooltip: l10n.dismissByType,
              onTap: isDismissing ? null : onShowTypeMenu,
              child: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: AppColors.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dismiss options bottom sheet (per-type selection)
// ---------------------------------------------------------------------------

class _DismissOptionsSheet extends StatelessWidget {
  const _DismissOptionsSheet({
    required this.counts,
    required this.l10n,
    required this.colorScheme,
    required this.onDismiss,
  });

  final Map<String, int> counts;
  final AppLocalizations l10n;
  final ColorScheme colorScheme;
  final void Function(String? type) onDismiss;

  String _typeLabel(String type) {
    switch (type) {
      case CardAttachmentType.systemAction:
        return l10n.dismissTypeSystemAction;
      case CardAttachmentType.clarificationRequest:
        return l10n.dismissTypeClarification;
      case CardAttachmentType.cardDetailNotification:
        return l10n.dismissTypeCardUpdate;
      default:
        return type;
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case CardAttachmentType.systemAction:
        return Icons.event_note_rounded;
      case CardAttachmentType.clarificationRequest:
        return Icons.help_outline_rounded;
      case CardAttachmentType.cardDetailNotification:
        return Icons.article_outlined;
      default:
        return Icons.circle_outlined;
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case CardAttachmentType.systemAction:
        return AppColors.success;
      case CardAttachmentType.clarificationRequest:
        return AppColors.warning;
      case CardAttachmentType.cardDetailNotification:
        return AppColors.primary;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Row(
              children: [
                Icon(
                  Icons.filter_list_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.dismissByType,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),

          Divider(
            height: 1,
            indent: 24,
            endIndent: 24,
            color: colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),

          const SizedBox(height: 8),

          // Per-type options
          ...counts.entries.map(
            (entry) => _DismissOptionTile(
              icon: _typeIcon(entry.key),
              iconColor: _typeColor(entry.key),
              label: _typeLabel(entry.key),
              count: entry.value,
              onTap: () => onDismiss(entry.key),
            ),
          ),

          const SizedBox(height: 12),

          // Cancel
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  backgroundColor: colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                ),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DismissOptionTile extends StatelessWidget {
  const _DismissOptionTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: iconColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
