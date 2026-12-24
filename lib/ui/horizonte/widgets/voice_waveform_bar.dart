import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

export 'package:memex/ui/horizonte/motion/horizonte_motion.dart'
    show VoiceWaveformBar;

/// *Fôlego* audio playback card wrapping [VoiceWaveformBar] in a
/// [RepaintBoundary] driven by real playback [position], [duration], and
/// [isPlaying] state.
///
/// Respects [MediaQuery.disableAnimationsOf] by avoiding any transition or
/// decorative animation, updating strictly on playback position changes.
class VoiceWaveformPlaybackBar extends StatelessWidget {
  const VoiceWaveformPlaybackBar({
    super.key,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.onTogglePlay,
    this.onSeek,
    this.samples,
    this.playTooltip,
    this.pauseTooltip,
    this.semanticLabel,
  });

  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration>? onSeek;
  final List<double>? samples;
  final String? playTooltip;
  final String? pauseTooltip;
  final String? semanticLabel;

  double get _progress {
    if (duration <= Duration.zero) return 0.0;
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  String _formatDuration(Duration value) {
    final safe = value < Duration.zero ? Duration.zero : value;
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final posLabel = _formatDuration(position);
    final durLabel = _formatDuration(duration);
    final maxMs =
        duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 1.0;
    final clampedMs = position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Semantics(
      container: true,
      label: semanticLabel ?? '$posLabel / $durLabel',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: HorizonteTokens.divider),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('voice_waveform_play_button'),
                  tooltip: isPlaying
                      ? (pauseTooltip ?? 'Pause audio')
                      : (playTooltip ?? 'Play audio'),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: HorizonteTokens.copper.withValues(
                      alpha: 0.16,
                    ),
                    foregroundColor: HorizonteTokens.copper,
                  ),
                  iconSize: 28,
                  icon: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: HorizonteTokens.copper,
                  ),
                  onPressed: onTogglePlay,
                ),
                const SizedBox(width: 12),
                Expanded(
                  // Builder: the tap is measured on the wave, not on the card.
                  child: Builder(
                    builder: (context) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: onSeek == null || duration <= Duration.zero
                          ? null
                          : (details) {
                              final box =
                                  context.findRenderObject() as RenderBox?;
                              final width = box?.size.width ?? 0;
                              if (width <= 0) return;
                              final ratio = (details.localPosition.dx / width)
                                  .clamp(0.0, 1.0);
                              onSeek!(
                                Duration(
                                  milliseconds:
                                      (duration.inMilliseconds * ratio).round(),
                                ),
                              );
                            },
                      child: VoiceWaveformBar(
                        key: const ValueKey('voice_waveform_bar'),
                        progress: progress,
                        samples: samples,
                        semanticLabel:
                            semanticLabel ?? (isPlaying ? 'Playing' : 'Paused'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (onSeek != null) ...[
              const SizedBox(height: 4),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 16,
                  ),
                  activeTrackColor: HorizonteTokens.copper,
                  inactiveTrackColor: HorizonteTokens.divider,
                  thumbColor: HorizonteTokens.ivory,
                  overlayColor: HorizonteTokens.copper.withValues(alpha: 0.18),
                  showValueIndicator: disableAnimations
                      ? ShowValueIndicator.never
                      : ShowValueIndicator.onDrag,
                ),
                child: Slider(
                  key: const ValueKey('voice_waveform_slider'),
                  value: clampedMs,
                  max: maxMs,
                  semanticFormatterCallback: (v) =>
                      _formatDuration(Duration(milliseconds: v.round())),
                  onChanged: duration <= Duration.zero
                      ? null
                      : (value) =>
                          onSeek!(Duration(milliseconds: value.round())),
                ),
              ),
            ] else
              const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    posLabel,
                    style: const TextStyle(
                      color: HorizonteTokens.ivory,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    durLabel,
                    style: const TextStyle(
                      color: HorizonteTokens.muted,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
