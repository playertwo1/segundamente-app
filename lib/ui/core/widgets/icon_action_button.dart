import 'package:flutter/material.dart';

/// Accessible icon action with a guaranteed 48x48dp minimum touch target
/// around compact visual glyphs (DESIGN.md).
class AppIconActionButton extends StatelessWidget {
  const AppIconActionButton({
    super.key,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.checked,
    this.selected,
    this.tooltip,
    this.alignment = Alignment.center,
    this.minSize = kMinInteractiveDimension,
  });

  final String semanticLabel;
  final VoidCallback? onTap;
  final Widget child;
  final bool? checked;
  final bool? selected;
  final String? tooltip;
  final AlignmentGeometry alignment;
  final double minSize;

  @override
  Widget build(BuildContext context) {
    final effectiveMinSize =
        minSize < kMinInteractiveDimension ? kMinInteractiveDimension : minSize;

    Widget target = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: effectiveMinSize,
          minHeight: effectiveMinSize,
        ),
        child: Align(
          alignment: alignment,
          widthFactor: 1.0,
          heightFactor: 1.0,
          child: child,
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      target = Tooltip(
        message: tooltip!,
        excludeFromSemantics: true,
        child: target,
      );
    }

    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      checked: checked,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: target,
    );
  }
}
