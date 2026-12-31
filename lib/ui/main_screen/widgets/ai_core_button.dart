import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AICoreButton extends StatefulWidget {
  static const double size = 72;

  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Function(LongPressMoveUpdateDetails)? onLongPressMoveUpdate;
  final Function(LongPressEndDetails)? onLongPressEnd;

  const AICoreButton({
    super.key,
    required this.onTap,
    required this.onLongPress,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
  });

  @override
  State<AICoreButton> createState() => _AICoreButtonState();
}

class _AICoreButtonState extends State<AICoreButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _scaleController;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      lowerBound: 0.9,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onTap();
      return;
    }
    await _scaleController.animateTo(0.9, curve: Curves.easeOut);
    if (!mounted) return;
    unawaited(_scaleController.animateTo(1.0, curve: Curves.easeOut));
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      onLongPressStart: (details) => widget.onLongPress(),
      onLongPressMoveUpdate: widget.onLongPressMoveUpdate,
      onLongPressEnd: widget.onLongPressEnd,
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(
        scale: _scaleController,
        child: SizedBox(
          width: AICoreButton.size,
          height: AICoreButton.size,
          // SVG is drawn as a 68/88 circle with padding on each side
          child: SvgPicture.asset(
            'assets/icons/nav_add_button.svg',
            width: AICoreButton.size,
            height: AICoreButton.size,
          ),
        ),
      ),
    );
  }
}
