import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_file_page.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as path;
import 'package:memex/ui/core/themes/app_colors.dart';

class KnowledgeFileCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isPinned;
  final bool isPinning;
  final VoidCallback? onTogglePin;
  final VoidCallback? onReturn;
  final MemexRouter? router;

  const KnowledgeFileCard({
    super.key,
    required this.item,
    this.isPinned = false,
    this.isPinning = false,
    this.onTogglePin,
    this.onReturn,
    this.router,
  });

  @override
  Widget build(BuildContext context) {
    final name = item['name'] ?? '';
    final isMd = path.extension(name).toLowerCase() == '.md';
    final modified = item['modified'];
    // Only the recent list knows when a file changed and the record behind it.
    final changedAt =
        modified is int ? DateTime.fromMillisecondsSinceEpoch(modified) : null;
    final latestFactId = item['latest_fact_id'] as String?;
    final bool isAiGenerated =
        changedAt == null && (item['is_ai_generated'] ?? true);

    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.divider, width: 0.5),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: () async {
                    if (isMd) {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => KnowledgeFilePage(
                            filePath: item['path'],
                            router: router,
                          ),
                        ),
                      );
                      onReturn?.call();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(UserStorage.l10n.onlyMarkdownPreview),
                        ),
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.3,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              if (changedAt != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  UserStorage.l10n.knowledgeChangedOn(
                                    DateFormat('dd/MM/yyyy').format(changedAt),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              if (isAiGenerated) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    SvgPicture.asset(
                                      'assets/icons/ai_sparkle.svg',
                                      width: 13,
                                      height: 13,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      UserStorage.l10n.aiGeneratedLabel,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w400,
                                        height: 16 / 12,
                                        letterSpacing: -0.15,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (latestFactId != null)
              IconButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        TimelineCardDetailScreen(cardId: latestFactId),
                  ),
                ),
                tooltip: UserStorage.l10n.knowledgeSeeRecord,
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                icon: const Icon(
                  Icons.auto_stories_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            if (onTogglePin != null)
              IconButton(
                onPressed: isPinning ? null : onTogglePin,
                tooltip: isPinned
                    ? UserStorage.l10n.unpinDocument
                    : UserStorage.l10n.pinDocument,
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                icon: Icon(
                  isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 20,
                  color: isPinning
                      ? AppColors.textSecondary.withValues(alpha: 0.38)
                      : (isPinned
                          ? AppColors.primary
                          : AppColors.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
