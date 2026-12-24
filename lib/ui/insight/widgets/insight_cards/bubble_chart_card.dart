import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class InsightBubble {
  final String label;
  final num value;
  final String color;
  final String? subLabel;
  final bool isHighlight;

  InsightBubble({
    required this.label,
    required this.value,
    this.color = '#F3EEE6',
    this.subLabel,
    this.isHighlight = false,
  });

  factory InsightBubble.fromJson(Map<String, dynamic> json) {
    return InsightBubble(
      label: cardText(json['label']) ?? '',
      value: cardNumber(json['value']) ?? 1,
      color: cardText(json['color']) ?? '#F3EEE6',
      subLabel: cardText(json['sub_label']),
      isHighlight: cardBool(json['is_highlight']) ?? false,
    );
  }
}

class BubbleChartCard extends StatelessWidget {
  final String title;
  final List<InsightBubble> bubbles;
  final String? footer;
  final String? insight;
  final VoidCallback? onTap;

  const BubbleChartCard({
    super.key,
    required this.title,
    this.bubbles = const [],
    this.footer,
    this.insight,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Sort bubbles so highlight is first (or handle in layout)
    // Actually, for Wrap, having the big one in the middle is hard.
    // We will use a custom Flow or just Wrap for now.
    // If there is a highlight bubble, we might want to place it prominently.
    // Simple approach: Just Wrap centered.

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
                height: 20 / 14,
                letterSpacing: -0.08,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),

            // Bubbles Area — Figma exact positions
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final s = w / 330;

                final sorted = List<InsightBubble>.from(bubbles);
                sorted.sort((a, b) {
                  if (a.isHighlight && !b.isHighlight) return -1;
                  if (!a.isHighlight && b.isHighlight) return 1;
                  return b.value.compareTo(a.value);
                });

                // Figma: center, top-left, top-right, bottom-left, bottom-right
                final specs = <Map<String, double>>[
                  {'left': 95, 'top': 84, 'size': 140},
                  {'left': 10, 'top': 34, 'size': 90},
                  {'left': 206, 'top': 8, 'size': 100},
                  {'left': 32, 'top': 211, 'size': 100},
                  {'left': 216, 'top': 193, 'size': 100},
                ];

                return SizedBox(
                  height: 310 * s,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (int i = 0;
                          i < sorted.length && i < specs.length;
                          i++)
                        Positioned(
                          left: specs[i]['left']! * s,
                          top: specs[i]['top']! * s,
                          child: _buildBubble(
                            sorted[i],
                            specs[i]['size']! * s,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 24),

            // Footer
            if (footer != null)
              Text(
                footer!,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textTertiary,
                  height: 18 / 12,
                  letterSpacing: 0,
                ),
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBubble(InsightBubble bubble, double size) {
    final bool isSolid = bubble.isHighlight;

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isSolid ? AppColors.textPrimary : AppColors.surface,
        shape: BoxShape.circle,
        border: isSolid ? null : Border.all(color: AppColors.divider),
      ),
      child: Center(
        child: Text(
          bubble.label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSolid ? AppColors.background : AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: isSolid ? 18 : 14,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
