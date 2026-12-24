import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/horizonte_palette.dart';

/// Shared color tokens for Horizonte gesture components.
abstract final class HorizonteGestosColors {
  /// Active copper accent (`#E99A3D`).
  static const Color copper = HorizontePalette.copper;

  /// Inactive track / connector color (`#33312E`).
  static const Color inactiveTrack = HorizontePalette.divider;

  /// Privacy curtain mask fill (`#141312`).
  static const Color curtainMask = HorizontePalette.surface;

  /// Primary light ink on dark surfaces (`#F3EEE6`).
  static const Color ivory = HorizontePalette.ivory;

  /// Secondary muted ink (`#BDB4A9`).
  static const Color muted = HorizontePalette.mutedWarm;

  /// Dark ink used on top of copper fills (`#191816`).
  static const Color inkOnCopper = HorizontePalette.inkOnCopper;
}

/// *Rastro do evento* / *Travessia*.
///
/// Displays strictly observable workflow [stages] connected with copper
/// (`#E99A3D`) and muted (`#33312E`) segments based on [activeIndex].
///
/// This widget never uses timers or simulated progress: advancement only
/// happens when the caller provides a new observable [activeIndex].
class EventTrailIndicator extends StatelessWidget {
  const EventTrailIndicator({
    super.key,
    required this.stages,
    required this.activeIndex,
    this.semanticsLabel,
    this.activeColor = HorizonteGestosColors.copper,
    this.inactiveColor = HorizonteGestosColors.inactiveTrack,
  });

  /// Ordered observable stage labels.
  final List<String> stages;

  /// Zero-based index of the current active stage.
  ///
  /// Values `< 0` indicate no stage has started yet.
  /// Values `>= stages.length` indicate all stages are completed.
  final int activeIndex;

  /// Optional custom accessibility summary.
  final String? semanticsLabel;

  /// Color for completed/active nodes and connectors.
  final Color activeColor;

  /// Color for pending nodes and connectors.
  final Color inactiveColor;

  String _buildSemanticsLabel() {
    if (semanticsLabel != null) return semanticsLabel!;
    if (stages.isEmpty) return '';
    if (activeIndex < 0) {
      return 'Nenhuma etapa iniciada de ${stages.length}: ${stages.first}';
    }
    if (activeIndex >= stages.length) {
      return 'Concluído: ${stages.length} de ${stages.length} etapas (${stages.last})';
    }
    return 'Etapa ${activeIndex + 1} de ${stages.length}: ${stages[activeIndex]}';
  }

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) {
      return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      liveRegion: true,
      label: _buildSemanticsLabel(),
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (var i = 0; i < stages.length; i++) ...[
                  _StageNode(
                    index: i,
                    isCompleted: i < activeIndex,
                    isActive: i == activeIndex,
                    activeColor: activeColor,
                    inactiveColor: inactiveColor,
                  ),
                  if (i < stages.length - 1)
                    Expanded(
                      child: Container(
                        key: ValueKey<String>('event_trail_connector_$i'),
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        color: i < activeIndex ? activeColor : inactiveColor,
                      ),
                    ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < stages.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        stages[i],
                        textAlign: i == 0
                            ? TextAlign.left
                            : i == stages.length - 1
                                ? TextAlign.right
                                : TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: i <= activeIndex
                                  ? HorizonteGestosColors.ivory
                                  : HorizonteGestosColors.muted,
                              fontWeight: i == activeIndex
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StageNode extends StatelessWidget {
  const _StageNode({
    required this.index,
    required this.isCompleted,
    required this.isActive,
    required this.activeColor,
    required this.inactiveColor,
  });

  final int index;
  final bool isCompleted;
  final bool isActive;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    final bool lit = isCompleted || isActive;
    return Container(
      key: ValueKey<String>('event_trail_node_$index'),
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? activeColor : inactiveColor,
        border: isActive
            ? Border.all(color: HorizonteGestosColors.ivory, width: 2)
            : null,
      ),
      child: ExcludeSemantics(
        child: isCompleted
            ? const Icon(
                Icons.check_rounded,
                size: 14,
                color: HorizonteGestosColors.inkOnCopper,
              )
            : Text(
                '${index + 1}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: lit
                      ? HorizonteGestosColors.inkOnCopper
                      : HorizonteGestosColors.ivory,
                ),
              ),
      ),
    );
  }
}

/// *Cortina de privacidade*.
///
/// Covers [child] with a dark mask (`#141312`) and accessible label when
/// [obscured] is `true`, revealing it with an [AnimatedOpacity] over `210 ms`
/// (or instantaneously when [MediaQuery.disableAnimationsOf] is `true`).
class PrivacyCurtain extends StatelessWidget {
  const PrivacyCurtain({
    super.key,
    required this.child,
    required this.obscured,
    this.label = 'Conteúdo oculto por privacidade',
    this.maskColor = HorizonteGestosColors.curtainMask,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.duration = const Duration(milliseconds: 210),
  });

  /// Protected content rendered beneath the curtain.
  final Widget child;

  /// Whether the privacy mask is currently covering [child].
  final bool obscured;

  /// Accessible label displayed and announced while obscured.
  final String label;

  /// Mask background color (defaults to `#141312`).
  final Color maskColor;

  /// Corner radius for the curtain overlay.
  final BorderRadius borderRadius;

  /// Reveal/hide fade duration (defaults to `210 ms`).
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Duration effectiveDuration =
        disableAnimations ? Duration.zero : duration;

    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(excluding: obscured, child: child),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !obscured,
            child: AnimatedOpacity(
              key: const ValueKey<String>('privacy_curtain_opacity'),
              opacity: obscured ? 1.0 : 0.0,
              duration: effectiveDuration,
              curve: Curves.easeOut,
              child: ExcludeSemantics(
                excluding: !obscured,
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  label: label,
                  child: DecoratedBox(
                    key: const ValueKey<String>('privacy_curtain_mask'),
                    decoration: BoxDecoration(
                      color: maskColor,
                      borderRadius: borderRadius,
                      border: Border.all(
                        color: HorizonteGestosColors.inactiveTrack,
                      ),
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.visibility_off_outlined,
                              size: 16,
                              color: HorizonteGestosColors.copper,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: HorizonteGestosColors.ivory,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// *Constelação*.
///
/// Renders a [CustomPainter] inside a [RepaintBoundary] linking each source
/// node in [labels] to [centerLabel] using copper (`#E99A3D`) lines, accompanied
/// by an accessible textual list of the linked sources.
class ConstellationLinks extends StatelessWidget {
  const ConstellationLinks({
    super.key,
    required this.centerLabel,
    required this.labels,
    this.linkColor = HorizonteGestosColors.copper,
    this.height = 220,
    this.semanticsLabel,
  });

  /// Central shared theme label.
  final String centerLabel;

  /// Source node labels linked to [centerLabel].
  final List<String> labels;

  /// Color of the linking lines and central/node markers (defaults to `#E99A3D`).
  final Color linkColor;

  /// Height of the constellation canvas.
  final double height;

  /// Optional custom accessibility summary.
  final String? semanticsLabel;

  String _buildSemanticsLabel() {
    if (semanticsLabel != null) return semanticsLabel!;
    if (labels.isEmpty) {
      return 'Tema central: $centerLabel';
    }
    return 'Tema central: $centerLabel. Fontes ligadas: ${labels.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          image: true,
          label: _buildSemanticsLabel(),
          child: SizedBox(
            height: height,
            child: RepaintBoundary(
              key: const ValueKey<String>('constellation_repaint_boundary'),
              child: CustomPaint(
                key: const ValueKey<String>('constellation_custom_paint'),
                painter: _ConstellationLinksPainter(
                  centerLabel: centerLabel,
                  labels: labels,
                  linkColor: linkColor,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          container: true,
          label: 'Lista textual de fontes ligadas a $centerLabel',
          child: Wrap(
            key: const ValueKey<String>('constellation_text_list'),
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _ConstellationChip(
                label: centerLabel,
                isCenter: true,
                accentColor: linkColor,
              ),
              for (final label in labels)
                _ConstellationChip(
                  label: label,
                  isCenter: false,
                  accentColor: linkColor,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConstellationChip extends StatelessWidget {
  const _ConstellationChip({
    required this.label,
    required this.isCenter,
    required this.accentColor,
  });

  final String label;
  final bool isCenter;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isCenter ? accentColor : HorizonteGestosColors.inactiveTrack,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: isCenter
                  ? HorizonteGestosColors.inkOnCopper
                  : HorizonteGestosColors.ivory,
              fontWeight: isCenter ? FontWeight.w600 : FontWeight.w400,
            ),
      ),
    );
  }
}

class _ConstellationLinksPainter extends CustomPainter {
  _ConstellationLinksPainter({
    required this.centerLabel,
    required this.labels,
    required this.linkColor,
  });

  final String centerLabel;
  final List<String> labels;
  final Color linkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double rx = math.max(36.0, size.width * 0.36);
    final double ry = math.max(32.0, size.height * 0.36);

    final Paint linkPaint = Paint()
      ..color = linkColor
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final Paint haloPaint = Paint()
      ..color = linkColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    final Paint nodePaint = Paint()
      ..color = linkColor
      ..style = PaintingStyle.fill;

    for (var i = 0; i < labels.length; i++) {
      final double angle =
          -math.pi / 2 + (2 * math.pi * i / math.max(1, labels.length));
      final Offset nodePos = Offset(
        center.dx + rx * math.cos(angle),
        center.dy + ry * math.sin(angle),
      );

      canvas.drawLine(nodePos, center, linkPaint);
      canvas.drawCircle(nodePos, 16, haloPaint);
      canvas.drawCircle(nodePos, 4, nodePaint);
    }

    canvas.drawCircle(center, 34, nodePaint);

    final TextPainter centerText = TextPainter(
      text: TextSpan(
        text: centerLabel,
        style: const TextStyle(
          color: HorizonteGestosColors.inkOnCopper,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      textAlign: TextAlign.center,
      maxLines: 2,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 60);

    centerText.paint(
      canvas,
      Offset(
        center.dx - centerText.width / 2,
        center.dy - centerText.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _ConstellationLinksPainter oldDelegate) {
    if (oldDelegate.centerLabel != centerLabel) return true;
    if (oldDelegate.linkColor != linkColor) return true;
    if (oldDelegate.labels.length != labels.length) return true;
    for (var i = 0; i < labels.length; i++) {
      if (oldDelegate.labels[i] != labels[i]) return true;
    }
    return false;
  }
}
