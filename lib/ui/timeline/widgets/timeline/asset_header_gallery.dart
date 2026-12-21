import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/core/widgets/local_audio_source.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/widgets/voice_waveform_bar.dart';
import 'package:memex/utils/user_storage.dart';

/// Asset header gallery that supports:
/// 1. Swipeable image gallery
/// 2. Audio playback
/// 3. Pull-to-expand visualization (handled by parent SliverAppBar, this widget fits cover)
class AssetHeaderGallery extends StatefulWidget {
  final List<AssetData> assets;
  final VoidCallback? onTap;
  final bool isExpanded;
  final ValueChanged<bool>? onInteractionStateChanged;
  final ValueChanged<int>? onPageChanged;

  const AssetHeaderGallery({
    super.key,
    required this.assets,
    this.onTap,
    this.isExpanded = false,
    this.onInteractionStateChanged,
    this.onPageChanged,
  });

  @override
  State<AssetHeaderGallery> createState() => _AssetHeaderGalleryState();
}

class _AssetHeaderGalleryState extends State<AssetHeaderGallery> {
  late PageController _pageController;
  late TransformationController _transformationController;

  // Interaction States
  int _pointerCount = 0;
  bool _isZoomed = false;
  bool _isInteractingWithViewer = false;

  bool get _shouldBlockScroll =>
      _isZoomed || _pointerCount > 1 || _isInteractingWithViewer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _transformationController = TransformationController();

    _transformationController.addListener(() {
      // Check if we are zoomed in (scale > 1.0 with a small epsilon for float precision)
      final scale = _transformationController.value.getMaxScaleOnAxis();
      final isZoomed = scale > 1.01;

      if (_isZoomed != isZoomed) {
        setState(() {
          _isZoomed = isZoomed;
        });
        _checkInteractionState();
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _checkInteractionState() {
    // Notify parent about scroll blocking requirement
    widget.onInteractionStateChanged?.call(_shouldBlockScroll);
  }

  void _handlePointerDown(_) {
    setState(() => _pointerCount++);
    _checkInteractionState();
  }

  void _handlePointerUp(_) {
    setState(() => _pointerCount--);
    _checkInteractionState();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.assets.isEmpty) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF475569), AppColors.textPrimary],
          ),
        ),
      );
    }

    // Determine physics locally for PageView
    // Always allow PageView to scroll horizontally, but disable when zoomed or multi-touch
    final ScrollPhysics pageViewPhysics = _shouldBlockScroll
        ? const NeverScrollableScrollPhysics()
        : const PageScrollPhysics(); // Use PageScrollPhysics for better swipe sensitivity

    return Stack(
      children: [
        // Main Gallery
        Listener(
          onPointerDown: _handlePointerDown,
          onPointerUp: _handlePointerUp,
          onPointerCancel: _handlePointerUp, // Treat cancel same as up
          child: PageView.builder(
            physics: pageViewPhysics,
            controller: _pageController,
            itemCount: widget.assets.length,
            onPageChanged: (index) {
              setState(() {
                // Reset zoom when page changes
                _isZoomed = false;
                _isInteractingWithViewer = false;
                _transformationController.value = Matrix4.identity();
              });
              widget.onPageChanged?.call(index);
            },
            itemBuilder: (context, index) {
              final asset = widget.assets[index];
              if (asset.isImage) {
                // When not expanded, use a simpler widget to avoid gesture conflicts
                if (!widget.isExpanded) {
                  return GestureDetector(
                    onTap: widget.onTap,
                    child: LocalImage(
                      url: asset.url,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      alignment: Alignment.center,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(color: AppColors.textPrimary);
                      },
                    ),
                  );
                }

                // When expanded, use InteractiveViewer for zoom/pan
                return GestureDetector(
                  onTap: widget.onTap,
                  child: InteractiveViewer(
                    transformationController: _transformationController,
                    panEnabled: true,
                    scaleEnabled: true,
                    minScale: 1.0,
                    maxScale: 4.0,
                    onInteractionStart: (details) {
                      // Only block scroll if we're actually zooming/panning
                      // For quick swipes, we want PageView to handle it
                      if (details.pointerCount > 1 ||
                          _transformationController.value.getMaxScaleOnAxis() >
                              1.01) {
                        setState(() {
                          _isInteractingWithViewer = true;
                        });
                        _checkInteractionState();
                      }
                    },
                    onInteractionEnd: (details) {
                      // Check if we're still zoomed after interaction ends
                      final scale =
                          _transformationController.value.getMaxScaleOnAxis();
                      setState(() {
                        _isInteractingWithViewer = scale > 1.01;
                      });
                      _checkInteractionState();
                    },
                    onInteractionUpdate: (details) {
                      // Update interaction state during gesture
                      final scale =
                          _transformationController.value.getMaxScaleOnAxis();
                      if (_isInteractingWithViewer != (scale > 1.01)) {
                        setState(() {
                          _isInteractingWithViewer = scale > 1.01;
                        });
                        _checkInteractionState();
                      }
                    },
                    child: LocalImage(
                      url: asset.url,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                      alignment: Alignment.center,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(color: AppColors.textPrimary);
                      },
                    ),
                  ),
                );
              } else if (asset.isAudio) {
                return Container(
                  color:
                      AppColors.textPrimary, // Slate 800 background for audio
                  child: Center(
                    child: AudioPlayerWidget(url: asset.url),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ),
      ],
    );
  }
}

class AudioPlayerWidget extends StatefulWidget {
  final String url;

  const AudioPlayerWidget({
    super.key,
    required this.url,
  });

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  late AudioPlayer _player;
  PlayerState _playerState = PlayerState.stopped;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  bool get _isPlaying => _playerState == PlayerState.playing;

  @override
  void initState() {
    super.initState();
    _player = AudioPlayer();
    _player.setReleaseMode(ReleaseMode.stop);

    // Listen to state changes
    _player.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _playerState = state;
        });
      }
    });

    // Listen to duration changes
    _player.onDurationChanged.listen((newDuration) {
      if (mounted) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    // Listen to position changes
    _player.onPositionChanged.listen((newPosition) {
      if (mounted) {
        setState(() {
          _position = newPosition;
        });
      }
    });

    // Set source immediately to get duration metadata
    _player.setSource(LocalAudioSource.createSource(widget.url));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play(LocalAudioSource.createSource(widget.url));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: VoiceWaveformPlaybackBar(
        position: _position,
        duration: _duration,
        isPlaying: _isPlaying,
        playTooltip: UserStorage.l10n.playAudioTooltip,
        pauseTooltip: UserStorage.l10n.pauseAudioTooltip,
        onTogglePlay: _togglePlay,
        onSeek: (position) async {
          await _player.seek(position);
        },
      ),
    );
  }
}
