import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/ui/core/widgets/emoji_icon.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class TimelineItem {
  final String time;
  final String? title;
  final String? content;
  final String? icon;
  final String? color;
  final bool isFilledDot;

  TimelineItem({
    required this.time,
    this.title,
    this.content,
    this.icon,
    this.color,
    this.isFilledDot = false,
  });

  factory TimelineItem.fromJson(Map<String, dynamic> json) {
    return TimelineItem(
      time: cardText(json['time']) ?? '--:--',
      title: cardText(json['title']),
      content: cardText(json['content']),
      icon: cardText(json['icon']),
      color: cardText(json['color']),
      isFilledDot: cardBool(json['is_filled_dot']) ?? false,
    );
  }
}

class TimelineCard extends StatelessWidget {
  final String title;
  final List<TimelineItem> items;
  final String? insight;
  final VoidCallback? onTap;

  const TimelineCard({
    super.key,
    required this.title,
    this.items = const [],
    this.insight,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 24),

            // Timeline items
            ...items.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              final isLast = index == items.length - 1;
              final dotColor = item.isFilledDot
                  ? AppColors.textPrimary
                  : AppColors.textSecondary;

              return _buildTimelineItem(item, dotColor, isLast);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineItem(TimelineItem item, Color dotColor, bool isLast) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: dot + line
          SizedBox(
            width: 32,
            child: Column(
              children: [
                const SizedBox(height: 4),
                // Solid filled dot
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                // Vertical line
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1,
                      color: AppColors.divider,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Right: content
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Time + icon row
                  SizedBox(
                    height: 30,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item.time,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: AppColors.textTertiary,
                            height: 19.5 / 13,
                            letterSpacing: -0.08,
                          ),
                        ),
                        if (item.icon != null)
                          EmojiIcon(emoji: item.icon!, size: 16),
                      ],
                    ),
                  ),
                  if (item.title != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.title!,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: item.isFilledDot
                            ? AppColors.textTertiary
                            : AppColors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (item.content != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.content!,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textTertiary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
