import 'package:flutter/material.dart';

import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/utils/user_storage.dart';

/// Horizontally scrollable "On this day" memory strip for the Calendar screen.
///
/// Renders nothing when [cards] is empty so users without prior-year memories
/// on today's date see no noisy empty state.
class OnThisDaySection extends StatelessWidget {
  const OnThisDaySection({
    super.key,
    required this.cards,
    required this.onCardTap,
  });

  final List<OnThisDayCard> cards;
  final ValueChanged<OnThisDayCard> onCardTap;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return const SizedBox.shrink();
    }

    final l10n = UserStorage.l10n;

    return Padding(
      key: const ValueKey('calendar_on_this_day_section'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.calendarOnThisDay,
                  key: const ValueKey('calendar_on_this_day_title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            key: const ValueKey('calendar_on_this_day_strip'),
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  _OnThisDayCardTile(
                    card: cards[i],
                    onTap: () => onCardTap(cards[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.divider),
        ],
      ),
    );
  }
}

class _OnThisDayCardTile extends StatelessWidget {
  const _OnThisDayCardTile({
    required this.card,
    required this.onTap,
  });

  final OnThisDayCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final yearsAgoLabel = l10n.calendarYearsAgo(card.yearsAgo);
    final hasThumbnail =
        card.thumbnailPath != null && card.thumbnailPath!.isNotEmpty;

    return Semantics(
      button: true,
      label: '$yearsAgoLabel, ${card.title}',
      child: SizedBox(
        width: 248,
        child: Material(
          color: AppColors.cardBackground,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: AppColors.divider),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('on_this_day_card_${card.id}'),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 88),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tagActiveBg,
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.4),
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              yearsAgoLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${card.year}',
                          style: const TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                card.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (card.snippet.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  card.snippet,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasThumbnail) ...[
                          const SizedBox(width: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LocalImage(
                              url: card.thumbnailPath!,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
