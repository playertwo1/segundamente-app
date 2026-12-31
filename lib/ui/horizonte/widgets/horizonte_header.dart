import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Shared Horizonte top bar matching the V3 reference screens (`01-01`, `02-11`, `03-20`, `04-02`).
///
/// Displays menu icon (left), the static horizon-sun signature / animated Órbita
/// indicator (center), and search icon (right).
class HorizonteHeader extends StatelessWidget {
  const HorizonteHeader({
    super.key,
    this.onMenuTap,
    this.onSearchTap,
    this.onOrbitTap,
    this.isOrbitActive = false,
    this.backgroundColor = HorizonteTokens.bg,
  });

  /// Transparent when it sits over the landscape.
  final Color backgroundColor;
  final VoidCallback? onMenuTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;

  static const Color ivory = HorizonteTokens.ivory;
  static const Color copper = HorizonteTokens.copper;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final topPadding = MediaQuery.paddingOf(context).top;
    return Container(
      color: backgroundColor,
      padding: EdgeInsets.fromLTRB(8, topPadding + 4, 8, 4),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            IconButton(
              onPressed: onMenuTap,
              icon: const Icon(Icons.menu_rounded, color: ivory, size: 24),
              tooltip: l10n.navMenu,
              splashColor: copper.withValues(alpha: 0.14),
              highlightColor: copper.withValues(alpha: 0.08),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
            Expanded(
              child: Center(
                child: Semantics(
                  label: isOrbitActive
                      ? l10n.horizonteOrbitSyncInProgress
                      : 'Horizonte',
                  button: onOrbitTap != null,
                  child: InkWell(
                    onTap: onOrbitTap,
                    borderRadius: BorderRadius.circular(24),
                    splashColor: copper.withValues(alpha: 0.14),
                    highlightColor: copper.withValues(alpha: 0.08),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      child: Center(
                        child: HorizonteOrbitMark(isActive: isOrbitActive),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onSearchTap,
              icon: const Icon(Icons.search_rounded, color: ivory, size: 24),
              tooltip: l10n.globalSearchOpen,
              splashColor: copper.withValues(alpha: 0.14),
              highlightColor: copper.withValues(alpha: 0.08),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ),
      ),
    );
  }
}

/// The signature Horizonte sun-arc mark with 3 horizontal reflection lines.
///
/// Static by default; the ivory dot sways along the arc only when
/// [isActive] is true and animations are enabled.
class HorizonteOrbitMark extends StatefulWidget {
  const HorizonteOrbitMark({super.key, this.isActive = false});

  final bool isActive;

  @override
  State<HorizonteOrbitMark> createState() => _HorizonteOrbitMarkState();
}

class _HorizonteOrbitMarkState extends State<HorizonteOrbitMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: HorizonteTokens.swayDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant HorizonteOrbitMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate =
        widget.isActive && !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.72;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final progress = (!widget.isActive || disableAnimations)
              ? 0.72
              : 0.2 + 0.6 * Curves.easeInOut.transform(_controller.value);
          return CustomPaint(
            size: const Size(64, 24),
            painter: _OrbitMarkPainter(progress: progress),
          );
        },
      ),
    );
  }
}

class _OrbitMarkPainter extends CustomPainter {
  const _OrbitMarkPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    const horizonY = 14.0;
    const radius = 19.0;

    final arcPaint = Paint()
      ..color = HorizonteHeader.copper
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final arcRect = Rect.fromCircle(
      center: Offset(centerX, horizonY + 1),
      radius: radius,
    );
    canvas.drawArc(arcRect, math.pi * 1.08, math.pi * 0.84, false, arcPaint);

    // Horizon base line + two subtle reflection lines below.
    final linePaint = Paint()
      ..color = HorizonteHeader.ivory.withValues(alpha: 0.9)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centerX - 24, horizonY),
      Offset(centerX + 24, horizonY),
      linePaint,
    );

    final refPaint1 = Paint()
      ..color = HorizonteHeader.copper.withValues(alpha: 0.75)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centerX - 15, horizonY + 4),
      Offset(centerX + 15, horizonY + 4),
      refPaint1,
    );

    final refPaint2 = Paint()
      ..color = HorizonteHeader.copper.withValues(alpha: 0.45)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(centerX - 8, horizonY + 8),
      Offset(centerX + 8, horizonY + 8),
      refPaint2,
    );

    // Orbit dot along the arc.
    final angle = math.pi * (1.08 + 0.84 * progress.clamp(0.0, 1.0));
    final dotX = centerX + math.cos(angle) * radius;
    final dotY = (horizonY + 1) + math.sin(angle) * radius;
    canvas.drawCircle(
      Offset(dotX, dotY),
      3.0,
      Paint()..color = HorizonteHeader.ivory,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitMarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
