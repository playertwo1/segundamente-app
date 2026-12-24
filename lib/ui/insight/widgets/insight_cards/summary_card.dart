import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class SummaryMetric {
  final String label;
  final String value;
  final String? color;
  final String? icon;

  SummaryMetric(
      {required this.label, required this.value, this.color, this.icon});

  factory SummaryMetric.fromJson(Map<String, dynamic> json) {
    return SummaryMetric(
      label: cardText(json['label']) ?? '',
      value: (json['value'] ?? '').toString(),
      color: cardText(json['color']),
      icon: cardText(json['icon']),
    );
  }
}

class SummaryHighlight {
  final String url;
  final String? label;

  SummaryHighlight({required this.url, this.label});

  factory SummaryHighlight.fromJson(Map<String, dynamic> json) {
    return SummaryHighlight(
      url: cardText(json['url']) ?? '',
      label: cardText(json['label']),
    );
  }
}

class SummaryCard extends StatelessWidget {
  final String tag;
  final String title;
  final String date;
  final Map<String, dynamic>? badge;
  final String insightTitle;
  final String insightContent;
  final List<SummaryMetric> metrics;
  final String highlightsTitle;
  final List<SummaryHighlight> highlights;
  final VoidCallback? onTap;

  const SummaryCard({
    super.key,
    required this.tag,
    required this.title,
    required this.date,
    this.badge,
    this.insightTitle = 'Agent Insight',
    required this.insightContent,
    this.metrics = const [],
    this.highlightsTitle = 'Highlights',
    this.highlights = const [],
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tag + Badge row
            SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    tag.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      height: 16 / 14,
                      letterSpacing: 0.6,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  if (badge != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (badge!['icon'] != null)
                          SvgPicture.asset(
                            'assets/icons/icon_rocket.svg',
                            width: 16,
                            height: 16,
                          ),
                        if (badge!['icon'] != null) const SizedBox(width: 4),
                        Text(
                          cardText(badge!['text']) ?? '',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 16 / 14,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                height: 28 / 20,
                letterSpacing: 0.07,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),

            // Date
            Text(
              date,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                height: 16 / 12,
                letterSpacing: -0.15,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 16),

            // Insight section
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/icons/icon_agent_insight.svg',
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      insightTitle,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Metrics row
            if (metrics.isNotEmpty) ...[
              Row(
                children: metrics.asMap().entries.map((entry) {
                  final index = entry.key;
                  final metric = entry.value;
                  final isLast = index == metrics.length - 1;

                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: isLast ? 0 : 10),
                      child: Column(
                        children: [
                          Text(
                            metric.label,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: AppColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            metric.value,
                            style: GoogleFonts.inter(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              height: 32 / 24,
                              letterSpacing: 0.07,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
            ],

            // Highlights
            if (highlights.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: highlightsTitle.split('(').first.trim(),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (highlightsTitle.contains('('))
                            TextSpan(
                              text: '  (${highlightsTitle.split('(').last}',
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: AppColors.textTertiary,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surface,
                    ),
                    child: Center(
                      child: Text(
                        '${highlights.length}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          height: 16 / 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: highlights.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final item = highlights[index];
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LocalImage(
                        url: item.url,
                        width: 120,
                        height: 120,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120,
                          height: 120,
                          color: AppColors.background,
                          child: const Icon(Icons.broken_image,
                              color: AppColors.textTertiary),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
