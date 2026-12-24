import 'package:flutter/material.dart';

import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';

/// *Eclipse*.
///
/// Highlights [focusedIndex] inside [items], dimming all other items with
/// [AnimatedOpacity] over `210 ms` (or instantaneously when
/// [MediaQuery.disableAnimationsOf] is `true`), and exposes an explicit button
/// to exit focus and restore all items.
class EclipseFocusView extends StatelessWidget {
  const EclipseFocusView({
    super.key,
    required this.items,
    required this.focusedIndex,
    required this.onExitFocus,
    this.dimmedOpacity = 0.28,
    this.duration = const Duration(milliseconds: 210),
    this.exitFocusLabel = 'Sair do foco',
    this.focusBadgeLabel = 'FOCO',
    this.itemSpacing = 10,
  });

  /// Ordered list of items rendered by the focus view.
  final List<Widget> items;

  /// Index of the isolated item, or `null` when all items are equally visible.
  final int? focusedIndex;

  /// Callback invoked when the user taps the exit-focus button.
  final VoidCallback onExitFocus;

  /// Opacity applied to non-focused items while focus mode is active.
  final double dimmedOpacity;

  /// Fade duration for dimming/restoring items (defaults to `210 ms`).
  final Duration duration;

  /// Label for the exit-focus button.
  final String exitFocusLabel;

  /// Short label displayed above the focused item.
  final String focusBadgeLabel;

  /// Vertical spacing between items.
  final double itemSpacing;

  bool get _hasValidFocus =>
      focusedIndex != null &&
      focusedIndex! >= 0 &&
      focusedIndex! < items.length;

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Duration effectiveDuration =
        disableAnimations ? Duration.zero : duration;
    final bool hasFocus = _hasValidFocus;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasFocus) ...[
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: HorizonteGestosColors.copper,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                focusBadgeLabel,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: HorizonteGestosColors.copper,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const Spacer(),
              TextButton.icon(
                key: const ValueKey<String>('eclipse_exit_focus_button'),
                onPressed: onExitFocus,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: HorizonteGestosColors.ivory,
                ),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(exitFocusLabel),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        for (var i = 0; i < items.length; i++) ...[
          IgnorePointer(
            ignoring: hasFocus && i != focusedIndex,
            child: ExcludeSemantics(
              excluding: hasFocus && i != focusedIndex,
              child: AnimatedOpacity(
                key: ValueKey<String>('eclipse_item_opacity_$i'),
                opacity: !hasFocus || i == focusedIndex ? 1.0 : dimmedOpacity,
                duration: effectiveDuration,
                curve: Curves.easeOut,
                child: items[i],
              ),
            ),
          ),
          if (i < items.length - 1) SizedBox(height: itemSpacing),
        ],
      ],
    );
  }
}
