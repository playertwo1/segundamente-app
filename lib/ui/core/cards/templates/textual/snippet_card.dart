import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:memex/ui/core/cards/ui/glass_card.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class SnippetCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback? onTap;

  const SnippetCard({super.key, required this.data, this.onTap});

  @override
  Widget build(BuildContext context) {
    final String text = cardText(data['text']) ?? '';
    final String style = cardText(data['style']) ?? 'default';
    final List<String> tags = cardTexts(data['tags']);

    return SizedBox(
      width: double.infinity,
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MarkdownBody(
              data: text,
              softLineBreak: true,
              styleSheet: MarkdownStyleSheet(
                p: _getTextStyle(style),
                code: const TextStyle(
                  backgroundColor: AppColors.background,
                  color: AppColors.textPrimary,
                  fontFamily: 'monospace',
                ),
                codeblockDecoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: tags
                    .map((tag) => Text(
                          '#$tag',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            color: AppColors.primary,
                          ),
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  TextStyle _getTextStyle(String style) {
    switch (style) {
      case 'mono':
        return const TextStyle(
          fontFamily: 'monospace',
          fontSize: 15,
          height: 1.5,
          color: AppColors.textSecondary,
        );
      case 'handwritten':
        return const TextStyle(
          fontStyle: FontStyle.italic,
          fontSize: 18,
          height: 1.4,
          color: AppColors.textPrimary,
        );
      default:
        return const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.6,
          color: AppColors.textSecondary,
        );
    }
  }
}
