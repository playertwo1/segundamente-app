import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:memex/ui/core/themes/horizonte_palette.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// *Antes e depois* (`dupla` in `docs/v3/palco.html`).
///
/// Compares [before] and [after] versions side by side with a draggable copper
/// divider (`HorizonteTokens.copper`, `#E99A3D`).
///
/// This widget is strictly for visual comparison and never applies changes
/// automatically.
class BeforeAfterSplit extends StatefulWidget {
  const BeforeAfterSplit({
    super.key,
    required this.before,
    required this.after,
    this.beforeLabel = 'Antes',
    this.afterLabel = 'Depois',
    this.initialSplit = 0.5,
    this.semanticLabel,
  });

  /// Original text or version shown on the left side.
  final String before;

  /// Proposed or updated text or version shown on the right side.
  final String after;

  /// Short caption for the [before] pane.
  final String beforeLabel;

  /// Short caption for the [after] pane.
  final String afterLabel;

  /// Initial horizontal position of the divider (`0.15` to `0.85`).
  final double initialSplit;

  /// Optional accessibility label for the comparison container.
  final String? semanticLabel;

  @override
  State<BeforeAfterSplit> createState() => _BeforeAfterSplitState();
}

class _BeforeAfterSplitState extends State<BeforeAfterSplit> {
  static const double _minSplit = 0.2;
  static const double _maxSplit = 0.8;
  static const double _dividerHitWidth = 28.0;

  late double _split;

  @override
  void initState() {
    super.initState();
    _split = widget.initialSplit.clamp(_minSplit, _maxSplit);
  }

  @override
  void didUpdateWidget(covariant BeforeAfterSplit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSplit != widget.initialSplit) {
      _split = widget.initialSplit.clamp(_minSplit, _maxSplit);
    }
  }

  void _updateSplit(double deltaX, double maxWidth) {
    if (maxWidth <= 0) return;
    final next = (_split + deltaX / maxWidth).clamp(_minSplit, _maxSplit);
    if (next == _split) return;
    setState(() {
      _split = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: widget.semanticLabel ??
          '${widget.beforeLabel}: ${widget.before}. '
              '${widget.afterLabel}: ${widget.after}',
      child: Container(
        decoration: BoxDecoration(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HorizonteTokens.divider),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth =
                constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
            final leftWidth = (totalWidth * _split).clamp(
              totalWidth * _minSplit,
              totalWidth * _maxSplit,
            );
            final rightWidth = math.max(0.0, totalWidth - leftWidth);

            // Takes the height of the longer text, so neither side is cut.
            return IntrinsicHeight(
                child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      key: const ValueKey<String>('before_after_before_pane'),
                      width: leftWidth,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.beforeLabel,
                              style: textTheme.labelSmall?.copyWith(
                                color: HorizonteTokens.muted,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.before,
                              style: textTheme.bodyMedium?.copyWith(
                                color: HorizonteTokens.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      key: const ValueKey<String>('before_after_after_pane'),
                      width: rightWidth,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.afterLabel,
                              style: textTheme.labelSmall?.copyWith(
                                color: HorizonteTokens.copper,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.after,
                              style: textTheme.bodyMedium?.copyWith(
                                color: HorizonteTokens.ivory,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: (leftWidth - _dividerHitWidth / 2).clamp(
                    0.0,
                    math.max(0.0, totalWidth - _dividerHitWidth),
                  ),
                  top: 0,
                  bottom: 0,
                  width: _dividerHitWidth,
                  child: GestureDetector(
                    key: const ValueKey<String>('before_after_divider'),
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (details) =>
                        _updateSplit(details.delta.dx, totalWidth),
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            key: const ValueKey<String>(
                              'before_after_divider_line',
                            ),
                            width: 2,
                            color: HorizonteTokens.copper,
                          ),
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: HorizonteTokens.ivory,
                              border: Border.all(
                                color: HorizonteTokens.copper,
                                width: 2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ));
          },
        ),
      ),
    );
  }
}

/// *Roda de personas* (`rostos` in `docs/v3/palco.html`).
///
/// Horizontal circular selector of personas with copper highlight and
/// minimum 48×48 dp touch targets. Selection stays local until the caller
/// confirms it.
class PersonaWheel extends StatelessWidget {
  const PersonaWheel({
    super.key,
    required this.names,
    required this.selectedIndex,
    required this.onSelect,
    this.semanticLabel,
    this.portraitBuilder,
  });

  /// Draws the portrait of a persona; without it the initial is shown.
  final Widget Function(int index, double size)? portraitBuilder;

  /// Display names of the available personas.
  final List<String> names;

  /// Currently highlighted persona index.
  final int selectedIndex;

  /// Invoked when the user taps a persona item.
  final ValueChanged<int> onSelect;

  /// Optional accessibility label for the selector group.
  final String? semanticLabel;

  String _initialFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    if (names.isEmpty) return const SizedBox.shrink();

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration =
        disableAnimations ? Duration.zero : HorizonteTokens.tabDuration;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: semanticLabel ?? 'Roda de personas',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < names.length; i++) ...[
              _PersonaWheelItem(
                key: ValueKey<String>('persona_wheel_item_$i'),
                name: names[i],
                initial: _initialFor(names[i]),
                portrait: portraitBuilder == null
                    ? null
                    : (size) => portraitBuilder!(i, size),
                selected: i == selectedIndex,
                duration: duration,
                textTheme: textTheme,
                onTap: () => onSelect(i),
              ),
              if (i < names.length - 1) const SizedBox(width: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _PersonaWheelItem extends StatelessWidget {
  const _PersonaWheelItem({
    super.key,
    required this.name,
    required this.initial,
    this.portrait,
    required this.selected,
    required this.duration,
    required this.textTheme,
    required this.onTap,
  });

  final String name;
  final String initial;
  final Widget Function(double size)? portrait;
  final bool selected;
  final Duration duration;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double circleSize = selected ? 56.0 : 48.0;

    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? HorizonteTokens.copper.withValues(alpha: 0.16)
                          : HorizonteTokens.surface,
                      border: Border.all(
                        color: selected
                            ? HorizonteTokens.copper
                            : HorizonteTokens.divider,
                        width: selected ? 2.5 : 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: portrait?.call(circleSize - 5) ??
                        Text(
                          initial,
                          style: textTheme.titleMedium?.copyWith(
                            color: selected
                                ? HorizonteTokens.copperSoft
                                : HorizonteTokens.ivory,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: selected
                          ? HorizonteTokens.copper
                          : HorizonteTokens.muted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// *Janela de conexão* (`radar` in `docs/v3/palco.html`).
///
/// Renders concentric radar waves inside a [RepaintBoundary] only while
/// [scanning] is `true`. Respects [MediaQuery.disableAnimationsOf] by
/// stopping continuous wave animation when reduced motion is enabled.
class ConnectionRadar extends StatefulWidget {
  const ConnectionRadar({
    super.key,
    required this.scanning,
    this.size = 160,
    this.semanticLabel,
  });

  /// Whether the radar is actively scanning for a nearby device.
  final bool scanning;

  /// Diameter of the square radar canvas.
  final double size;

  /// Optional accessibility label.
  final String? semanticLabel;

  @override
  State<ConnectionRadar> createState() => _ConnectionRadarState();
}

class _ConnectionRadarState extends State<ConnectionRadar>
    with SingleTickerProviderStateMixin {
  static const Duration _cycleDuration = Duration(milliseconds: 1220);

  late final AnimationController _controller;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _cycleDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant ConnectionRadar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scanning != widget.scanning) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.scanning && !_disableAnimations) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.semanticLabel ??
        (widget.scanning ? 'Procurando dispositivo' : 'Radar inativo');

    return Semantics(
      container: true,
      liveRegion: widget.scanning,
      label: label,
      child: RepaintBoundary(
        key: const ValueKey<String>('connection_radar_boundary'),
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                key: const ValueKey<String>('connection_radar_paint'),
                painter: _ConnectionRadarPainter(
                  progress: _controller.value,
                  scanning: widget.scanning,
                  reducedMotion: _disableAnimations,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ConnectionRadarPainter extends CustomPainter {
  const _ConnectionRadarPainter({
    required this.progress,
    required this.scanning,
    required this.reducedMotion,
  });

  final double progress;
  final bool scanning;
  final bool reducedMotion;

  static const Color _mintCenter = HorizontePalette.mint;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.max(0.0, size.shortestSide / 2 - 4);

    if (scanning) {
      if (reducedMotion) {
        final staticRing = Paint()
          ..color = HorizonteTokens.ivory.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawCircle(center, maxRadius * 0.55, staticRing);
      } else {
        for (var i = 0; i < 3; i++) {
          final q = (progress + i / 3) % 1.0;
          final ringPaint = Paint()
            ..color = HorizonteTokens.ivory.withValues(
              alpha: (1.0 - q).clamp(0.0, 1.0),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
          canvas.drawCircle(center, q * maxRadius, ringPaint);
        }
      }
    }

    final dotPaint = Paint()
      ..color = scanning ? _mintCenter : HorizonteTokens.muted
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 9.0, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _ConnectionRadarPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.scanning != scanning ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}

/// *Fecho* (`trava` in `docs/v3/palco.html`).
///
/// Displays a locked or unlocked padlock indicator transitioning over
/// `180 ms` (`HorizonteTokens.tabDuration`), respecting
/// [MediaQuery.disableAnimationsOf]. Never accepts or reveals private content.
class LockLatch extends StatefulWidget {
  const LockLatch({
    super.key,
    required this.locked,
    this.size = 64,
    this.lockedLabel = 'Bloqueado',
    this.unlockedLabel = 'Desbloqueado',
    this.semanticLabel,
  });

  /// Whether the latch is currently closed/locked.
  final bool locked;

  /// Width and height of the padlock glyph.
  final double size;

  /// Short state text shown while [locked] is `true`.
  final String lockedLabel;

  /// Short state text shown while [locked] is `false`.
  final String unlockedLabel;

  /// Optional custom accessibility summary.
  final String? semanticLabel;

  @override
  State<LockLatch> createState() => _LockLatchState();
}

class _LockLatchState extends State<LockLatch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _progress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: HorizonteTokens.tabDuration,
      value: widget.locked ? 1.0 : 0.0,
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant LockLatch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locked == oldWidget.locked) return;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = widget.locked ? 1.0 : 0.0;
    } else if (widget.locked) {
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
    final statusText =
        widget.locked ? widget.lockedLabel : widget.unlockedLabel;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: widget.semanticLabel ?? statusText,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) {
                    return CustomPaint(
                      key: const ValueKey<String>('lock_latch_paint'),
                      painter: _LockLatchPainter(lockProgress: _progress.value),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              statusText,
              key: const ValueKey<String>('lock_latch_label'),
              style: textTheme.labelMedium?.copyWith(
                color: widget.locked
                    ? HorizonteTokens.copper
                    : HorizonteTokens.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LockLatchPainter extends CustomPainter {
  const _LockLatchPainter({required this.lockProgress});

  /// `1.0` = locked/closed shackle, `0.0` = unlocked/raised shackle.
  final double lockProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = lockProgress.clamp(0.0, 1.0);

    final bodyColor = Color.lerp(
      HorizonteTokens.divider,
      HorizonteTokens.copper,
      t,
    )!;
    final shackleColor = Color.lerp(
      HorizonteTokens.muted,
      HorizonteTokens.copper,
      t,
    )!;

    // Shackle lifts upward when unlocked (t == 0) and seats firmly when locked (t == 1).
    final shackleLift = (1.0 - t) * (h * 0.14);
    final shackleLeft = w * 0.28;
    final shackleRight = w * 0.72;
    final shackleRadius = (shackleRight - shackleLeft) / 2;
    final shackleTopY = h * 0.28 - shackleLift;
    final shackleBaseY = h * 0.48;

    final shacklePath = Path()
      ..moveTo(shackleLeft, shackleBaseY)
      ..lineTo(shackleLeft, shackleTopY)
      ..arcToPoint(
        Offset(shackleRight, shackleTopY),
        radius: Radius.circular(shackleRadius),
        clockwise: true,
      )
      ..lineTo(
          shackleRight,
          shackleTopY +
              (h * 0.08) +
              t * (shackleBaseY - shackleTopY - h * 0.08));

    final shacklePaint = Paint()
      ..color = shackleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(3.5, w * 0.09)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(shacklePath, shacklePaint);

    // Padlock body.
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.16, h * 0.44, w * 0.68, h * 0.46),
      Radius.circular(w * 0.12),
    );
    final bodyPaint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(bodyRect, bodyPaint);

    // Keyhole.
    final keyholePaint = Paint()
      ..color = HorizonteTokens.inkDark
      ..style = PaintingStyle.fill;
    final keyholeCenter = Offset(w * 0.5, h * 0.63);
    canvas.drawCircle(keyholeCenter, math.max(2.5, w * 0.07), keyholePaint);

    final slotPaint = Paint()
      ..color = HorizonteTokens.inkDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.5, w * 0.065)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      keyholeCenter,
      Offset(w * 0.5, h * 0.77),
      slotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _LockLatchPainter oldDelegate) {
    return oldDelegate.lockProgress != lockProgress;
  }
}
