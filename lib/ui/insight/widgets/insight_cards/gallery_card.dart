import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class ChronicleImage {
  final String url;
  final String label;

  ChronicleImage({required this.url, required this.label});

  factory ChronicleImage.fromJson(Map<String, dynamic> json) {
    return ChronicleImage(
      url: cardText(json['url']) ?? '',
      label: cardText(json['label']) ?? '',
    );
  }
}

class GalleryCard extends StatelessWidget {
  final String title;
  final String headline;
  final List<ChronicleImage> images;
  final String? content;
  final String? insight;
  final VoidCallback? onTap;

  const GalleryCard({
    super.key,
    required this.title,
    required this.headline,
    this.images = const [],
    this.content,
    this.insight,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                height: 24 / 16,
                letterSpacing: -0.15,
                color: AppColors.textPrimary,
              ),
            ),

            // Subtitle (headline)
            Text(
              headline,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 20 / 14,
                letterSpacing: -0.15,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 15),

            // Images Carousel
            if (images.isNotEmpty) ...[
              SizedBox(
                height: 220,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: images.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    return SizedBox(
                      width: 280,
                      child: _buildImageItem(context, images[index]),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Content
            if (content != null)
              Text(
                content!,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textSecondary, // Slate-500
                  height: 1.6,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageItem(BuildContext context, ChronicleImage image) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Image
          LocalImage(
            url: image.url,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: AppColors.background,
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.image_not_supported_outlined,
                      color: AppColors.divider,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      error.toString(),
                      style: const TextStyle(
                          fontSize: 8, color: AppColors.textTertiary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),

          // Gradient Overlay & Label
          Positioned(
            bottom: 12,
            left: 12,
            right: 12, // Constrain width
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                image.label,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
