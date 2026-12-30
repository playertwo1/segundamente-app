import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// Horizonte entrance of a new chat message ("Resposta à vista"): a short fade
/// and rise that starts next to [alignment]'s side. Plays once per element and
/// is skipped when [animate] is false or the system asks for reduced motion.
class ChatMessageEntrance extends StatefulWidget {
  const ChatMessageEntrance({
    super.key,
    required this.child,
    this.animate = true,
    this.alignment = Alignment.bottomLeft,
    this.duration = const Duration(milliseconds: 160),
  });

  final Widget child;
  final bool animate;
  final Alignment alignment;
  final Duration duration;

  @override
  State<ChatMessageEntrance> createState() => _ChatMessageEntranceState();
}

class _ChatMessageEntranceState extends State<ChatMessageEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
    value: widget.animate ? 0 : 1,
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: HorizonteTokens.sheetCurve,
  );
  late final Animation<Offset> _slide = Tween(
    begin: const Offset(0, 0.12),
    end: Offset.zero,
  ).animate(_curve);
  late final Animation<double> _scale =
      Tween<double>(begin: 0.97, end: 1).animate(_curve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (!_controller.isCompleted && !_controller.isAnimating) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: _slide,
          child: ScaleTransition(
            scale: _scale,
            alignment: widget.alignment,
            child: widget.child,
          ),
        ),
      );
}
