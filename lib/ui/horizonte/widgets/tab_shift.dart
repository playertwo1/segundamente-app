import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// Moves the content a short way toward the chosen tab when [index] changes.
/// [child] keeps its state; nothing moves at rest.
class TabShift extends StatefulWidget {
  const TabShift({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<TabShift> createState() => _TabShiftState();
}

class _TabShiftState extends State<TabShift>
    with SingleTickerProviderStateMixin {
  static const _distance = 24.0;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HorizonteTokens.actionDuration,
    value: 1,
  );
  double _direction = 1;

  @override
  void didUpdateWidget(TabShift oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;
    _direction = widget.index > oldWidget.index ? 1 : -1;
    if (!MediaQuery.disableAnimationsOf(context)) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_controller.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(_direction * _distance * (1 - t), 0),
              child: child,
            ),
          );
        },
        child: widget.child,
      );
}
