import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// Where [context] is on the screen, for a page that grows out of it.
Rect? growOriginOf(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize || !box.attached) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Opens [child] out of the touched item; going back undoes the path.
///
/// Without an [origin] the page only fades in. With reduced motion it is shown
/// at once.
class GrowTransition extends StatelessWidget {
  const GrowTransition({
    super.key,
    required this.animation,
    required this.child,
    this.origin,
  });

  final Animation<double> animation;
  final Rect? origin;
  final Widget child;

  /// For a page route or a general dialog.
  static RouteTransitionsBuilder builder(Rect? origin) =>
      (_, animation, __, child) =>
          GrowTransition(animation: animation, origin: origin, child: child);

  /// A page that grows out of [context], or a plain page where the system has
  /// its own gesture to go back.
  static Route<T> route<T>(BuildContext context, WidgetBuilder builder) {
    final platform = Theme.of(context).platform;
    if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
      return MaterialPageRoute<T>(builder: builder);
    }
    return PageRouteBuilder<T>(
      transitionDuration: HorizonteTokens.growDuration,
      reverseTransitionDuration: HorizonteTokens.pageDuration,
      pageBuilder: (context, _, __) => builder(context),
      transitionsBuilder: GrowTransition.builder(growOriginOf(context)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        // The same tree at rest, so the page keeps its state.
        final t = HorizonteTokens.sheetCurve.transform(animation.value);
        return ClipPath(
          clipper: _GrowClipper(origin, t),
          clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
          child: Opacity(
            // The page shows up while its opening is still small.
            opacity: (animation.value / 0.3).clamp(0, 1),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _GrowClipper extends CustomClipper<Path> {
  const _GrowClipper(this.origin, this.t);

  final Rect? origin;
  final double t;

  @override
  Path getClip(Size size) {
    final full = Offset.zero & size;
    final rect = origin == null ? full : Rect.lerp(origin, full, t)!;
    final radius = Radius.circular(ui.lerpDouble(20, 0, t)!);
    return Path()..addRRect(RRect.fromRectAndRadius(rect, radius));
  }

  @override
  bool shouldReclip(_GrowClipper oldClipper) =>
      oldClipper.t != t || oldClipper.origin != origin;
}
