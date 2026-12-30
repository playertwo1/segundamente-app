import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:memex/data/services/photo_thumbnail_service.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/asset_picker_text.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';

const Key reliableThumbnailLoadingKey = Key('reliable-thumbnail-loading');
const Key reliableThumbnailFailureKey = Key('reliable-thumbnail-failure');
const Key reliableThumbnailImageKey = Key('reliable-thumbnail-image');

enum PhotoPickerBackend { platformDefault, reliableApple }

@visibleForTesting
PhotoPickerBackend photoPickerBackendFor(TargetPlatform platform) {
  return switch (platform) {
    TargetPlatform.iOS ||
    TargetPlatform.macOS =>
      PhotoPickerBackend.reliableApple,
    _ => PhotoPickerBackend.platformDefault,
  };
}

FilterOptionGroup _imagePickerFilterOptions() => FilterOptionGroup(
      containsPathModified: true,
      createTimeCond: DateTimeCond.def().copyWith(ignore: true),
      updateTimeCond: DateTimeCond.def().copyWith(ignore: true),
      videoOption: const FilterOption(
        durationConstraint: DurationConstraint(
          min: Duration.zero,
          max: Duration.zero,
        ),
      ),
    );

@visibleForTesting
AssetPickerConfig buildPlatformDefaultImagePickerConfig({
  required int maxAssets,
  Locale? locale,
}) {
  return AssetPickerConfig(
    maxAssets: maxAssets,
    textDelegate: assetPickerTextFor(locale),
    pathNameBuilder: assetPathNameFor(locale),
    requestType: RequestType.image,
    filterOptions: _imagePickerFilterOptions(),
  );
}

/// A picker grid thumbnail that participates in bounded, cancellable loading.
class ReliableAssetThumbnail extends StatefulWidget {
  const ReliableAssetThumbnail({
    super.key,
    required this.asset,
    this.size = const ThumbnailSize.square(200),
    this.service,
  });

  final AssetEntity asset;
  final ThumbnailSize size;
  final PhotoThumbnailService? service;

  @override
  State<ReliableAssetThumbnail> createState() => _ReliableAssetThumbnailState();
}

class _ReliableAssetThumbnailState extends State<ReliableAssetThumbnail> {
  PhotoThumbnailRequest? _request;
  Uint8List? _bytes;
  bool _loading = true;
  int _attempt = 0;

  PhotoThumbnailService get _service =>
      widget.service ?? PhotoThumbnailService.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ReliableAssetThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id ||
        oldWidget.size != widget.size ||
        oldWidget.service != widget.service) {
      _cancelRequest();
      _bytes = null;
      _attempt = 0;
      _load();
    }
  }

  void _load() {
    _attempt += 1;
    final request = _service.request(widget.asset, size: widget.size);
    _request = request;
    if (mounted) {
      setState(() => _loading = true);
    }
    request.future.then((bytes) {
      if (!mounted || !identical(_request, request)) return;
      if (bytes == null && _attempt < 2) {
        _request = null;
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 120), () {
            if (mounted && _request == null) {
              _load();
            }
          }),
        );
        return;
      }
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    });
  }

  void _retry() {
    _cancelRequest();
    _attempt = 0;
    _load();
  }

  void _cancelRequest() {
    final request = _request;
    _request = null;
    request?.cancel();
  }

  @override
  void dispose() {
    _cancelRequest();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_bytes case final bytes?) {
      return Image.memory(
        bytes,
        key: reliableThumbnailImageKey,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }
    if (_loading) {
      return ColoredBox(
        color: AppColors.mediaPlaceholder,
        child: Center(
          child: SizedBox.square(
            key: reliableThumbnailLoadingKey,
            dimension: 18,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: AppColors.textPrimary.withValues(alpha: 0.6),
            ),
          ),
        ),
      );
    }
    return Material(
      key: reliableThumbnailFailureKey,
      color: AppColors.mediaPlaceholder,
      child: InkWell(
        onTap: _retry,
        child: Center(
          child: Icon(
            Icons.refresh,
            color: AppColors.textPrimary.withValues(alpha: 0.7),
            size: 22,
          ),
        ),
      ),
    );
  }
}

class ReliableAssetPickerBuilderDelegate
    extends DefaultAssetPickerBuilderDelegate<DefaultAssetPickerProvider> {
  // ignore: use_super_parameters
  ReliableAssetPickerBuilderDelegate({
    required super.provider,
    required super.initialPermission,
    required Locale? locale,
    PhotoThumbnailPreheater? preheater,
  })  : _preheater = preheater ?? PhotoThumbnailPreheater(),
        super(
          locale: locale,
          textDelegate: assetPickerTextFor(locale),
          pathNameBuilder: assetPathNameFor(locale),
          gridThumbnailSize: const ThumbnailSize.square(200),
        ) {
    provider.addListener(_preheatLoadedAssets);
  }

  final PhotoThumbnailPreheater _preheater;

  void _preheatLoadedAssets() {
    unawaited(
      _preheater.preheat(
        provider.currentAssets,
        size: gridThumbnailSize,
      ),
    );
  }

  @override
  void dispose() {
    provider.removeListener(_preheatLoadedAssets);
    super.dispose();
  }

  @override
  Widget imageAndVideoItemBuilder(
    BuildContext context,
    int index,
    AssetEntity asset,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: ReliableAssetThumbnail(
            key: ValueKey('reliable-thumbnail-${asset.id}'),
            asset: asset,
            size: gridThumbnailSize,
          ),
        ),
        if (enableLivePhoto && asset.isLivePhoto)
          buildLivePhotoIndicator(context, asset),
      ],
    );
  }
}

/// Opens the Apple image picker with bounded requests and PhotoKit preheating.
Future<List<AssetEntity>?> pickReliableImageAssets(
  BuildContext context, {
  int maxAssets = 9,
}) async {
  const permissionOption = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.image,
      mediaLocation: false,
    ),
  );
  final permission = await AssetPicker.permissionCheck(
    requestOption: permissionOption,
  );
  if (!context.mounted) return null;

  final provider = DefaultAssetPickerProvider(
    maxAssets: maxAssets,
    pageSize: 40,
    requestType: RequestType.image,
    filterOptions: _imagePickerFilterOptions(),
  );
  final delegate = ReliableAssetPickerBuilderDelegate(
    provider: provider,
    initialPermission: permission,
    locale: Localizations.maybeLocaleOf(context),
  );
  return AssetPicker.pickAssetsWithDelegate<AssetEntity, AssetPathEntity,
      DefaultAssetPickerProvider, ReliableAssetPickerBuilderDelegate>(
    context,
    delegate: delegate,
    permissionRequestOption: permissionOption,
  );
}

/// Chooses the platform-native thumbnail path for each operating system.
///
/// Android deliberately uses the package's default builder so thumbnails go
/// through [AssetEntityImageProvider] and Glide's memory/disk caches. The
/// bounded byte loader above exists only to work around PhotoKit completion
/// behavior on Apple platforms.
Future<List<AssetEntity>?> pickPlatformImageAssets(
  BuildContext context, {
  int maxAssets = 9,
  TargetPlatform? platform,
}) {
  final backend = photoPickerBackendFor(platform ?? defaultTargetPlatform);
  return switch (backend) {
    PhotoPickerBackend.platformDefault => AssetPicker.pickAssets(
        context,
        pickerConfig: buildPlatformDefaultImagePickerConfig(
          maxAssets: maxAssets,
          locale: Localizations.maybeLocaleOf(context),
        ),
      ),
    PhotoPickerBackend.reliableApple => pickReliableImageAssets(
        context,
        maxAssets: maxAssets,
      ),
  };
}
