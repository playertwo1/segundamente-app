import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/horizonte_palette.dart';

/// Custom-painted Horizonte landscape banner linked to the local hour
/// (*Primeira luz* / *Última luz*).
///
/// Mirrors the serene lake, hills, pine silhouettes, sun, birds, and water
/// reflections from reference screens `01-01.png` and `03-20.png`, smoothly
/// transitioning light and sun position across the day while respecting
/// `MediaQuery.disableAnimationsOf(context)`.
class HorizonteLandscapeBanner extends StatefulWidget {
  const HorizonteLandscapeBanner({
    super.key,
    this.height = 176,
    this.warm = false,
    this.borderRadius = 20,
    this.followsFinger = false,
    DateTime? dateTime,
  }) : _dateTime = dateTime;

  final double height;
  final bool warm;
  final double borderRadius;

  /// Goes straight to each new hour, while a finger is moving the sun.
  final bool followsFinger;
  final DateTime? _dateTime;

  @override
  State<HorizonteLandscapeBanner> createState() =>
      _HorizonteLandscapeBannerState();
}

class _HorizonteLandscapeBannerState extends State<HorizonteLandscapeBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late double _fromHourFactor;
  late double _toHourFactor;
  late double _fromWarmFactor;
  late double _toWarmFactor;
  late double _fromNightFactor;
  late double _toNightFactor;
  Timer? _clockTimer;
  AppLifecycleListener? _lifecycleListener;

  static double _computeHourFactor(DateTime now) {
    final fractionalHour = now.hour + now.minute / 60.0;
    return ((fractionalHour - 6.0) / 14.0).clamp(0.0, 1.0);
  }

  static double _computeWarmFactor(DateTime now, bool warm) {
    if (warm) return 1.0;
    final fractionalHour = now.hour + now.minute / 60.0;
    if (fractionalHour >= 16.0) {
      final rise = ((fractionalHour - 15.5) / 1.5).clamp(0.0, 1.0);
      final fall = ((21.0 - fractionalHour) / 1.5).clamp(0.0, 1.0);
      return math.min(rise, fall);
    }
    if (fractionalHour >= 6.0 && fractionalHour <= 7.5) {
      return (1.0 - (fractionalHour - 6.0) / 1.5).clamp(0.0, 1.0) * 0.65;
    }
    return 0.0;
  }

  /// 0 by day, 1 once it is dark, with a slow change at dawn and dusk.
  static double _computeNightFactor(DateTime now) {
    final hour = now.hour + now.minute / 60.0;
    final evening = ((hour - 18.8) / 1.7).clamp(0.0, 1.0);
    final dawn = ((6.5 - hour) / 1.5).clamp(0.0, 1.0);
    return math.max(evening, dawn);
  }

  @override
  void initState() {
    super.initState();
    final now = widget._dateTime ?? DateTime.now();
    _fromHourFactor = _computeHourFactor(now);
    _toHourFactor = _fromHourFactor;
    _fromWarmFactor = _computeWarmFactor(now, widget.warm);
    _toWarmFactor = _fromWarmFactor;
    _fromNightFactor = _computeNightFactor(now);
    _toNightFactor = _fromNightFactor;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
      value: 1.0,
    );
    _syncLiveClockObserver();
  }

  void _syncLiveClockObserver() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
    if (widget._dateTime != null) return;
    _lifecycleListener =
        AppLifecycleListener(onResume: _refreshFromSystemClock);
    _clockTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshFromSystemClock(),
    );
  }

  void _refreshFromSystemClock() {
    if (!mounted || widget._dateTime != null) return;
    _applyTargetTime(DateTime.now(), widget.warm);
  }

  void _applyTargetTime(DateTime now, bool warm) {
    final nextHourFactor = _computeHourFactor(now);
    final nextWarmFactor = _computeWarmFactor(now, warm);
    final nextNightFactor = _computeNightFactor(now);

    if (nextHourFactor == _toHourFactor &&
        nextWarmFactor == _toWarmFactor &&
        nextNightFactor == _toNightFactor) {
      return;
    }

    final t = Curves.easeInOut.transform(_controller.value);
    _fromHourFactor = _fromHourFactor + (_toHourFactor - _fromHourFactor) * t;
    _fromWarmFactor = _fromWarmFactor + (_toWarmFactor - _fromWarmFactor) * t;
    _toHourFactor = nextHourFactor;
    _toWarmFactor = nextWarmFactor;
    _fromNightFactor =
        _fromNightFactor + (_toNightFactor - _fromNightFactor) * t;
    _toNightFactor = nextNightFactor;

    if (widget.followsFinger || MediaQuery.disableAnimationsOf(context)) {
      _fromHourFactor = _toHourFactor;
      _fromWarmFactor = _toWarmFactor;
      _fromNightFactor = _toNightFactor;
      _controller.value = 1.0;
    } else {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant HorizonteLandscapeBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget._dateTime == null) != (widget._dateTime == null)) {
      _syncLiveClockObserver();
    }
    final now = widget._dateTime ?? DateTime.now();
    _applyTargetTime(now, widget.warm);
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _lifecycleListener?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: RepaintBoundary(
        child: SizedBox(
          width: double.infinity,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = Curves.easeInOut.transform(_controller.value);
              final hourFactor =
                  _fromHourFactor + (_toHourFactor - _fromHourFactor) * t;
              final warmFactor =
                  _fromWarmFactor + (_toWarmFactor - _fromWarmFactor) * t;
              return CustomPaint(
                painter: _LandscapePainter(
                  warmFactor: warmFactor,
                  hourFactor: hourFactor,
                  nightFactor: _fromNightFactor +
                      (_toNightFactor - _fromNightFactor) * t,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  const _LandscapePainter({
    required this.warmFactor,
    required this.hourFactor,
    required this.nightFactor,
  });

  final double warmFactor;
  final double hourFactor;
  final double nightFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final waterY = h * 0.62;

    // Sky gradient.
    final skyColors = [
      Color.lerp(HorizontePalette.skyTopCool, HorizontePalette.skyTopWarm,
          warmFactor)!,
      Color.lerp(HorizontePalette.skyBottomCool, HorizontePalette.skyBottomWarm,
          warmFactor)!,
    ];
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: skyColors,
      ).createShader(Rect.fromLTWH(0, 0, w, waterY));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, waterY + 2), skyPaint);

    // Sun positioned gently according to local hour.
    final sunX = w * (0.24 + 0.50 * hourFactor);
    final arc = math.sin(hourFactor * math.pi);
    final sunY = h * (0.38 - 0.14 * arc);
    const sunR = 26.0;
    final sunColor = Color.lerp(
      HorizontePalette.sunCool,
      HorizontePalette.sunWarm,
      warmFactor,
    )!;
    // The sun goes down behind the hills as it gets dark.
    final setting = nightFactor * h * 0.42;
    final daylight = 1 - nightFactor;
    canvas.drawCircle(
      Offset(sunX, sunY + setting),
      sunR,
      Paint()..color = sunColor.withValues(alpha: daylight),
    );

    // Tiny birds in the sky.
    final birdPaint = Paint()
      ..color = HorizontePalette.bird.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    void drawBird(double bx, double by, double s) {
      final path = Path()
        ..moveTo(bx - s, by)
        ..quadraticBezierTo(bx - s * 0.4, by - s * 0.6, bx, by)
        ..quadraticBezierTo(bx + s * 0.4, by - s * 0.6, bx + s, by);
      canvas.drawPath(path, birdPaint);
    }

    drawBird(w * 0.42, h * 0.22, 5.5);
    drawBird(w * 0.47, h * 0.29, 4.5);
    drawBird(w * 0.54, h * 0.20, 4.0);

    // Distant mountain ridge.
    final farHillColor = Color.lerp(
      HorizontePalette.farHillCool,
      HorizontePalette.farHillWarm,
      warmFactor,
    )!;
    final farHill = Path()
      ..moveTo(0, waterY)
      ..lineTo(0, h * 0.50)
      ..quadraticBezierTo(w * 0.26, h * 0.31, w * 0.55, h * 0.44)
      ..quadraticBezierTo(w * 0.78, h * 0.54, w, h * 0.40)
      ..lineTo(w, waterY)
      ..close();
    canvas.drawPath(farHill, Paint()..color = farHillColor);

    // Nearer hill ridge.
    final nearHillColor = Color.lerp(
      HorizontePalette.nearHillCool,
      HorizontePalette.nearHillWarm,
      warmFactor,
    )!;
    final nearHill = Path()
      ..moveTo(0, waterY)
      ..lineTo(0, h * 0.56)
      ..quadraticBezierTo(w * 0.32, h * 0.44, w * 0.62, h * 0.58)
      ..quadraticBezierTo(w * 0.85, h * 0.48, w, h * 0.53)
      ..lineTo(w, waterY)
      ..close();
    canvas.drawPath(nearHill, Paint()..color = nearHillColor);

    // Lake water surface.
    final waterColors = [
      Color.lerp(HorizontePalette.waterTopCool, HorizontePalette.waterTopWarm,
          warmFactor)!,
      Color.lerp(HorizontePalette.waterBottomCool,
          HorizontePalette.waterBottomWarm, warmFactor)!,
    ];
    final waterPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: waterColors,
      ).createShader(Rect.fromLTWH(0, waterY, w, h - waterY));
    canvas.drawRect(Rect.fromLTWH(0, waterY, w, h - waterY), waterPaint);

    // Horizontal water ripples.
    final ripplePaint = Paint()
      ..color = HorizontePalette.ripple.withValues(alpha: 0.14)
      ..strokeWidth = 1.1;
    final rng = math.Random(42);
    for (var i = 0; i < 24; i++) {
      final ry = waterY + 6 + rng.nextDouble() * (h - waterY - 10);
      final rx = rng.nextDouble() * w * 0.85;
      final rw = 10 + rng.nextDouble() * 34;
      canvas.drawLine(Offset(rx, ry), Offset(rx + rw, ry), ripplePaint);
    }

    // Sun reflections on water.
    final refPaint = Paint()
      ..color = sunColor.withValues(alpha: 0.78 * daylight)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final t = i / 13.0;
      final ry = waterY + 4 + t * (h - waterY - 10);
      final spread = 16 * (1 - t * 0.45) + (i.isEven ? 6 : -3);
      refPaint.strokeWidth = 2.0 + t * 1.4;
      final dx = (i.isEven ? 1 : -1) * (i % 3) * 1.8;
      canvas.drawLine(
        Offset(sunX - spread + dx, ry),
        Offset(sunX + spread + dx, ry),
        refPaint,
      );
    }

    // Foreground pine silhouettes on left & right banks.
    final pinePaint = Paint()
      ..color = Color.lerp(
        HorizontePalette.pineCool,
        HorizontePalette.pineWarm,
        warmFactor,
      )!;
    void drawPine(double px, double baseY, double heightP, double halfW) {
      final p = Path()
        ..moveTo(px, baseY - heightP)
        ..lineTo(px + halfW, baseY)
        ..lineTo(px - halfW, baseY)
        ..close();
      canvas.drawPath(p, pinePaint);
    }

    // Distant tiny pines on the horizon.
    for (final fx in [0.18, 0.42, 0.56, 0.64, 0.76]) {
      drawPine(w * fx, waterY + 1, 14 + (fx * 10) % 8, 5);
    }
    // Left bank cluster.
    for (var i = 0; i < 7; i++) {
      final px = i * (w * 0.032) - 2;
      drawPine(px, h + 2, 56 + (i.isEven ? 18 : 6) - i * 4, 11);
    }
    // Right bank cluster.
    for (var i = 0; i < 6; i++) {
      final px = w - i * (w * 0.034) + 2;
      drawPine(px, h + 2, 52 + (i.isOdd ? 16 : 8) - i * 3, 11);
    }

    if (nightFactor <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = HorizontePalette.night.withValues(alpha: 0.78 * nightFactor),
    );
    final starPaint = Paint()
      ..color = HorizontePalette.star.withValues(alpha: 0.8 * nightFactor);
    final stars = math.Random(7);
    for (var i = 0; i < 36; i++) {
      canvas.drawCircle(
        Offset(stars.nextDouble() * w, stars.nextDouble() * h * 0.36),
        0.5 + stars.nextDouble() * 0.6,
        starPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LandscapePainter oldDelegate) =>
      oldDelegate.warmFactor != warmFactor ||
      oldDelegate.hourFactor != hourFactor ||
      oldDelegate.nightFactor != nightFactor;
}
