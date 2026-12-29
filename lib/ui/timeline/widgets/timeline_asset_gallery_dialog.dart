import 'package:flutter/material.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/timeline/widgets/timeline/asset_header_gallery.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

/// Full-screen media gallery for viewing a card's image and audio assets.
class TimelineAssetGalleryDialog extends StatefulWidget {
  const TimelineAssetGalleryDialog({
    super.key,
    required this.assets,
    required this.initialIndex,
  });

  final List<AssetData> assets;
  final int initialIndex;

  @override
  State<TimelineAssetGalleryDialog> createState() =>
      _TimelineAssetGalleryDialogState();
}

class _TimelineAssetGalleryDialogState
    extends State<TimelineAssetGalleryDialog> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            scrollPhysics: const BouncingScrollPhysics(),
            builder: (BuildContext context, int index) {
              final asset = widget.assets[index];
              if (asset.isImage) {
                return PhotoViewGalleryPageOptions(
                  imageProvider: LocalImage.provider(asset.url),
                  initialScale: PhotoViewComputedScale.contained,
                  heroAttributes: PhotoViewHeroAttributes(tag: asset.url),
                );
              }
              return PhotoViewGalleryPageOptions.customChild(
                child: Container(
                  color: AppColors.background,
                  child: Center(child: AudioPlayerWidget(url: asset.url)),
                ),
                initialScale: PhotoViewComputedScale.contained,
                heroAttributes: PhotoViewHeroAttributes(tag: asset.url),
              );
            },
            itemCount: widget.assets.length,
            loadingBuilder: (context, event) => const Center(
              child: CircularProgressIndicator(color: AppColors.textPrimary),
            ),
            pageController: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
          ),
          PositionedDirectional(
            top: 42,
            start: 8,
            child: AppIconActionButton(
              semanticLabel: UserStorage.l10n.close,
              tooltip: UserStorage.l10n.close,
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: AppColors.overlayScrimLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  color: AppColors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
          if (widget.assets.length > 1)
            Positioned(
              top: 50,
              right: 0,
              left: 0,
              child: IgnorePointer(
                child: Center(
                  child: Text(
                    '${_currentIndex + 1}/${widget.assets.length}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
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
