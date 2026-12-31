import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/horizonte_palette.dart';

/// Shared Horizonte design and motion tokens from `docs/v3/movimento.html`
/// and `docs/v3/HORIZONTE.md`.
abstract final class HorizonteTokens {
  static const Color bg = HorizontePalette.bg;
  static const Color surface = HorizontePalette.surface;

  /// Fields, persona bubbles and secondary buttons.
  static const Color surfaceRaised = HorizontePalette.surfaceRaised;
  static const Color ivory = HorizontePalette.ivory;
  static const Color muted = HorizontePalette.muted;
  static const Color copper = HorizontePalette.copper;
  static const Color copperSoft = HorizontePalette.copperSoft;
  static const Color divider = HorizontePalette.divider;

  /// Surface color for the suggestion bottom sheet (`#22211F` in `movimento.html`).
  static const Color sheetBackground = HorizontePalette.sheetBackground;

  /// Inactive bar color for `VoiceWaveformBar` (`#77736E` in `movimento.html`).
  static const Color waveInactive = HorizontePalette.waveInactive;

  /// Checkmark ink stroke drawn over `copperSoft` (`#17120C` in `movimento.html`).
  static const Color inkDark = HorizontePalette.inkDark;

  /// Modal sheet curve `cubic-bezier(0.22, 0.8, 0.25, 1.0)`.
  static const Curve sheetCurve = Cubic(0.22, 0.8, 0.25, 1.0);

  /// Single editorial display typography token across all Horizonte surfaces.
  ///
  /// Uses bundled OFL serif [Gelasio] (metrics-compatible with Georgia)
  /// declared in `pubspec.yaml` and stored under `google_fonts/`.
  static const String displayFontFamily = 'Gelasio';
  static const List<String> displayFontFamilyFallback = <String>['serif'];

  static TextStyle displayStyle({
    double fontSize = 28,
    FontWeight fontWeight = FontWeight.w400,
    Color color = ivory,
    double letterSpacing = -0.3,
    double height = 1.2,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontFamilyFallback: displayFontFamilyFallback,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static const Duration tabDuration = Duration(milliseconds: 180);
  static const Duration detailDuration = Duration(milliseconds: 210);
  static const Duration actionDuration = Duration(milliseconds: 320);
  static const Duration revealDuration = Duration(milliseconds: 340);
  static const Duration pageDuration = Duration(milliseconds: 420);
  static const Duration growDuration = Duration(milliseconds: 500);
  static const Duration swayDuration = Duration(milliseconds: 1500);
  static const Duration eclipseDuration = Duration(milliseconds: 900);
}

/// *Visto em tinta* — circle and checkmark stroke drawn via [CustomPainter]
/// over [HorizonteTokens.actionDuration] (320 ms) when [checked] toggles.
///
/// Respects `MediaQuery.disableAnimationsOf(context)` by jumping straight to
/// the target state. Interactive instances (`onTap != null`) enforce a
/// minimum 48×48 dp touch target.
class InkCheckmark extends StatefulWidget {
  const InkCheckmark({
    super.key,
    required this.checked,
    this.onTap,
    this.size = 28,
    this.semanticLabel,
  });

  final bool checked;
  final VoidCallback? onTap;
  final double size;
  final String? semanticLabel;

  @override
  State<InkCheckmark> createState() => _InkCheckmarkState();
}

class _InkCheckmarkState extends State<InkCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: HorizonteTokens.actionDuration,
      value: widget.checked ? 1.0 : 0.0,
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant InkCheckmark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.checked == oldWidget.checked) return;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = widget.checked ? 1.0 : 0.0;
    } else if (widget.checked) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paint = SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, _) {
          return CustomPaint(
            painter: _InkCheckmarkPainter(progress: _progress.value),
          );
        },
      ),
    );

    final content = widget.onTap == null
        ? paint
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(child: paint),
            ),
          );

    return Semantics(
      checked: widget.checked,
      button: widget.onTap != null,
      enabled: widget.onTap != null,
      label: widget.semanticLabel,
      child: content,
    );
  }
}

class _InkCheckmarkPainter extends CustomPainter {
  const _InkCheckmarkPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 1.5;

    final outlinePaint = Paint()
      ..color = HorizonteTokens.muted.withValues(alpha: 1.0 - progress)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    if (progress < 1.0) {
      canvas.drawCircle(center, radius, outlinePaint);
    }

    if (progress <= 0.0) return;

    final fillPaint = Paint()
      ..color = HorizonteTokens.copperSoft.withValues(alpha: progress)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius + 0.5, fillPaint);

    // Checkmark geometry scaled from movimento.html (`M27 377l5 5 9-11` on r=15).
    final unit = size.shortestSide;
    final fullPath = Path()
      ..moveTo(center.dx - unit * (7 / 30), center.dy)
      ..lineTo(center.dx - unit * (2 / 30), center.dy + unit * (5 / 30))
      ..lineTo(center.dx + unit * (7 / 30), center.dy - unit * (6 / 30));

    final strokePaint = Paint()
      ..color = HorizonteTokens.inkDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, unit * (2.6 / 30))
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final metric in fullPath.computeMetrics()) {
      final partial = metric.extractPath(0, metric.length * progress);
      canvas.drawPath(partial, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _InkCheckmarkPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

/// *Fôlego / Diário* — static-layout waveform progress bar isolated inside a
/// [RepaintBoundary] so playback updates never rebuild the surrounding screen.
///
/// Bars up to [progress] render in [HorizonteTokens.copperSoft], remaining bars
/// render in [HorizonteTokens.waveInactive], and an ivory dot marks the exact
/// playback position.
class VoiceWaveformBar extends StatelessWidget {
  const VoiceWaveformBar({
    super.key,
    required this.progress,
    this.samples,
    this.barCount = 58,
    this.height = 44,
    this.semanticLabel,
  });

  final double progress;
  final List<double>? samples;
  final int barCount;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel ?? 'Onda de áudio',
      value: '${(clamped * 100).round()}%',
      child: RepaintBoundary(
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: CustomPaint(
            painter: _VoiceWaveformPainter(
              progress: clamped,
              samples: samples,
              barCount: barCount,
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceWaveformPainter extends CustomPainter {
  const _VoiceWaveformPainter({
    required this.progress,
    required this.samples,
    required this.barCount,
  });

  final double progress;
  final List<double>? samples;
  final int barCount;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final count = samples != null && samples!.isNotEmpty
        ? samples!.length
        : math.max(1, barCount);
    final midY = size.height / 2;
    final maxHalfHeight = math.max(2.0, midY - 4.0);
    final step = count > 1 ? size.width / (count - 1) : size.width;
    final barWidth = math.min(2.4, math.max(1.2, step * 0.48));
    final progressX = size.width * progress;

    final activePaint = Paint()
      ..color = HorizonteTokens.copperSoft
      ..style = PaintingStyle.fill;
    final inactivePaint = Paint()
      ..color = HorizonteTokens.waveInactive
      ..style = PaintingStyle.fill;

    for (var i = 0; i < count; i++) {
      final normalized = samples != null && samples!.isNotEmpty
          ? samples![i].clamp(0.0, 1.0)
          : _syntheticAmplitude(i);
      final halfHeight = math.max(3.0, normalized * maxHalfHeight);
      final centerX = count > 1 ? i * step : size.width / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(centerX, midY),
          width: barWidth,
          height: halfHeight * 2,
        ),
        const Radius.circular(1),
      );
      canvas.drawRRect(
        rect,
        centerX <= progressX ? activePaint : inactivePaint,
      );
    }

    final dotPaint = Paint()
      ..color = HorizonteTokens.ivory
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(progressX, midY), 3.0, dotPaint);
  }

  /// Mirrors the deterministic waveform envelope in `docs/v3/movimento.html`.
  double _syntheticAmplitude(int index) {
    final raw =
        3 + ((1 + math.sin(index * 0.32)) * 10 * math.cos(index * 2.1).abs());
    return (raw / 23.0).clamp(0.0, 1.0);
  }

  @override
  bool shouldRepaint(covariant _VoiceWaveformPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.barCount != barCount ||
        oldDelegate.samples != samples;
  }
}

/// Opens a Horizonte suggestion modal bottom sheet with background `#22211F`,
/// top corner radius `28`, and curve `Cubic(0.22, 0.8, 0.25, 1.0)` over `320 ms`.
///
/// Honors `MediaQuery.disableAnimationsOf(context)`.
Future<T?> showHorizonteSuggestionSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? barrierColor,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: HorizonteTokens.sheetBackground,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    barrierColor: barrierColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    sheetAnimationStyle: disableAnimations
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: HorizonteTokens.actionDuration,
            reverseDuration: HorizonteTokens.actionDuration,
            curve: HorizonteTokens.sheetCurve,
            reverseCurve: HorizonteTokens.sheetCurve,
          ),
    builder: builder,
  );
}
