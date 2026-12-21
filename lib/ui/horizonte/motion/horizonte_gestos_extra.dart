import 'package:flutter/material.dart';

import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';

/// Real, externally driven state of a *Travessia* between Celular and Notebook.
enum TraversalState { idle, sending, queued, accepted, failed }

/// *Revelação*.
///
/// Reveals [child] symmetrically from the central horizontal line using a
/// [ClipRect] with a custom clipper over `300 ms` when [revealed] is `true`.
///
/// Respects [MediaQuery.disableAnimationsOf] by jumping directly to the target
/// state with no intermediate animation.
class HorizonReveal extends StatefulWidget {
  const HorizonReveal({
    super.key,
    required this.child,
    required this.revealed,
    this.duration = const Duration(milliseconds: 300),
    this.curve = Curves.easeOutCubic,
    this.showHorizonLine = true,
    this.lineColor = HorizonteGestosColors.copper,
    this.semanticsLabel,
  });

  /// Content revealed from the central horizontal axis.
  final Widget child;

  /// Whether [child] is currently revealed.
  final bool revealed;

  /// Reveal/hide animation duration (defaults to `300 ms`).
  final Duration duration;

  /// Interpolation curve for the reveal progress.
  final Curve curve;

  /// Whether to draw a thin horizontal accent line while revealing.
  final bool showHorizonLine;

  /// Color of the central horizon hairline.
  final Color lineColor;

  /// Optional custom accessibility summary.
  final String? semanticsLabel;

  @override
  State<HorizonReveal> createState() => _HorizonRevealState();
}

class _HorizonRevealState extends State<HorizonReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late CurvedAnimation _curvedAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.revealed ? 1.0 : 0.0,
    );
    _curvedAnimation = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
      reverseCurve: widget.curve.flipped,
    );
  }

  @override
  void didUpdateWidget(covariant HorizonReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }
    if (widget.curve != oldWidget.curve) {
      _curvedAnimation.dispose();
      _curvedAnimation = CurvedAnimation(
        parent: _controller,
        curve: widget.curve,
        reverseCurve: widget.curve.flipped,
      );
    }
    if (widget.revealed == oldWidget.revealed) return;

    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || widget.duration == Duration.zero) {
      _controller.value = widget.revealed ? 1.0 : 0.0;
    } else if (widget.revealed) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _curvedAnimation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final double immediateProgress = widget.revealed ? 1.0 : 0.0;

    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      child: AnimatedBuilder(
        animation: _curvedAnimation,
        builder: (context, child) {
          final double progress = disableAnimations
              ? immediateProgress
              : _curvedAnimation.value;

          return Stack(
            alignment: Alignment.center,
            children: [
              IgnorePointer(
                ignoring: !widget.revealed,
                child: ExcludeSemantics(
                  excluding: !widget.revealed,
                  child: ClipRect(
                    key: const ValueKey<String>('horizon_reveal_clip'),
                    clipper: _HorizonRevealClipper(progress: progress),
                    child: child,
                  ),
                ),
              ),
              if (widget.showHorizonLine && progress > 0.0 && progress < 1.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        height: 1.5,
                        color: widget.lineColor.withValues(
                          alpha: 1.0 - progress,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}

class _HorizonRevealClipper extends CustomClipper<Rect> {
  const _HorizonRevealClipper({required this.progress});

  final double progress;

  @override
  Rect getClip(Size size) {
    final double clamped = progress.clamp(0.0, 1.0);
    final double midY = size.height / 2;
    final double halfHeight = midY * clamped;
    return Rect.fromLTRB(0, midY - halfHeight, size.width, midY + halfHeight);
  }

  @override
  bool shouldReclip(covariant _HorizonRevealClipper oldClipper) {
    return oldClipper.progress != progress;
  }
}

/// *Margem viva*.
///
/// Displays a quoted excerpt connected by a copper line to a proposal card
/// with explicit confirm ([onConfirm]) and dismiss ([onDismiss]) buttons.
///
/// Never executes any action automatically when mounted or opened.
class LivingMarginProposal extends StatelessWidget {
  const LivingMarginProposal({
    super.key,
    required this.quote,
    required this.proposalTitle,
    required this.onConfirm,
    required this.onDismiss,
    this.quoteLabel = 'Você escreveu',
    this.proposalSubtitle,
    this.confirmLabel = 'Confirmar',
    this.dismissLabel = 'Dispensar',
    this.accentColor = HorizonteGestosColors.copper,
  });

  /// Quoted source text that originated the proposal.
  final String quote;

  /// Short label displayed above [quote].
  final String quoteLabel;

  /// Headline of the proposed action.
  final String proposalTitle;

  /// Optional supporting detail inside the proposal card.
  final String? proposalSubtitle;

  /// Explicit user confirmation callback. Never called on open.
  final VoidCallback onConfirm;

  /// Explicit user dismissal callback. Never called on open.
  final VoidCallback onDismiss;

  /// Label for the confirmation button.
  final String confirmLabel;

  /// Label for the dismiss button.
  final String dismissLabel;

  /// Accent color for the copper margin line and primary action.
  final Color accentColor;

  static const Color _proposalCardBackground = Color(0xFF2B221B);

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: 'Proposta vinculada a: $quote',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            quoteLabel,
            style: textTheme.labelSmall?.copyWith(
              color: HorizonteGestosColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            quote,
            style: textTheme.titleMedium?.copyWith(
              color: HorizonteGestosColors.ivory,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            key: const ValueKey<String>('living_margin_underline'),
            height: 2,
            color: accentColor,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Container(
                  key: const ValueKey<String>('living_margin_connector'),
                  width: 2,
                  height: 20,
                  color: accentColor,
                ),
              ),
            ],
          ),
          Container(
            key: const ValueKey<String>('living_margin_card'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _proposalCardBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  proposalTitle,
                  style: textTheme.titleSmall?.copyWith(
                    color: HorizonteGestosColors.ivory,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (proposalSubtitle != null &&
                    proposalSubtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    proposalSubtitle!,
                    style: textTheme.bodySmall?.copyWith(
                      color: accentColor,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: const ValueKey<String>(
                        'living_margin_dismiss_button',
                      ),
                      onPressed: onDismiss,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: HorizonteGestosColors.muted,
                      ),
                      child: Text(dismissLabel),
                    ),
                    FilledButton(
                      key: const ValueKey<String>(
                        'living_margin_confirm_button',
                      ),
                      onPressed: onConfirm,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        backgroundColor: accentColor,
                        foregroundColor: HorizonteGestosColors.inkOnCopper,
                      ),
                      child: Text(confirmLabel),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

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
      focusedIndex != null && focusedIndex! >= 0 && focusedIndex! < items.length;

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Duration effectiveDuration = disableAnimations
        ? Duration.zero
        : duration;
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

/// *Travessia*.
///
/// Displays the real, externally reported [state] of a transfer between
/// [sourceLabel] (`Celular`) and [targetLabel] (`Notebook`).
///
/// This widget contains no timers and never advances state automatically.
class TraversalBridge extends StatelessWidget {
  const TraversalBridge({
    super.key,
    required this.state,
    this.sourceLabel = 'Celular',
    this.targetLabel = 'Notebook',
    this.statusDetail,
    this.semanticsLabel,
  });

  /// Real observed state of the bridge transfer.
  final TraversalState state;

  /// Label for the origin device.
  final String sourceLabel;

  /// Label for the destination device.
  final String targetLabel;

  /// Optional extra factual detail shown beneath the status label.
  final String? statusDetail;

  /// Optional custom accessibility summary.
  final String? semanticsLabel;

  static const Color _acceptedColor = Color(0xFFC2F1DF);
  static const Color _failedColor = Color(0xFFE57373);

  Color _accentForState() {
    switch (state) {
      case TraversalState.idle:
        return HorizonteGestosColors.inactiveTrack;
      case TraversalState.sending:
      case TraversalState.queued:
        return HorizonteGestosColors.copper;
      case TraversalState.accepted:
        return _acceptedColor;
      case TraversalState.failed:
        return _failedColor;
    }
  }

  String _labelForState() {
    switch (state) {
      case TraversalState.idle:
        return 'Aguardando envio';
      case TraversalState.sending:
        return 'Enviando';
      case TraversalState.queued:
        return 'Na fila · Aguardando o notebook';
      case TraversalState.accepted:
        return 'Aceito pelo notebook';
      case TraversalState.failed:
        return 'Falha no envio';
    }
  }

  IconData _iconForState() {
    switch (state) {
      case TraversalState.idle:
        return Icons.horizontal_rule_rounded;
      case TraversalState.sending:
        return Icons.arrow_forward_rounded;
      case TraversalState.queued:
        return Icons.schedule_rounded;
      case TraversalState.accepted:
        return Icons.check_circle_outline_rounded;
      case TraversalState.failed:
        return Icons.error_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = _accentForState();
    final String statusText = _labelForState();
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String a11yLabel =
        semanticsLabel ?? '$sourceLabel para $targetLabel: $statusText';

    return Semantics(
      container: true,
      liveRegion: true,
      label: a11yLabel,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: HorizonteGestosColors.curtainMask,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: state == TraversalState.idle
                  ? HorizonteGestosColors.inactiveTrack
                  : accent.withValues(alpha: 0.45),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _DeviceEndpoint(
                    icon: Icons.smartphone_rounded,
                    label: sourceLabel,
                    accentColor: state == TraversalState.idle
                        ? HorizonteGestosColors.muted
                        : accent,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              key: const ValueKey<String>(
                                'traversal_bridge_connector',
                              ),
                              height: 2,
                              color: accent,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              _iconForState(),
                              size: 18,
                              color: accent == HorizonteGestosColors.inactiveTrack
                                  ? HorizonteGestosColors.muted
                                  : accent,
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 2,
                              color: state == TraversalState.accepted ||
                                      state == TraversalState.failed
                                  ? accent
                                  : HorizonteGestosColors.inactiveTrack,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _DeviceEndpoint(
                    icon: Icons.laptop_rounded,
                    label: targetLabel,
                    accentColor: state == TraversalState.accepted
                        ? _acceptedColor
                        : state == TraversalState.failed
                        ? _failedColor
                        : HorizonteGestosColors.muted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                statusText,
                key: const ValueKey<String>('traversal_bridge_status'),
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: state == TraversalState.idle
                      ? HorizonteGestosColors.muted
                      : accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (statusDetail != null && statusDetail!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  statusDetail!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: HorizonteGestosColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceEndpoint extends StatelessWidget {
  const _DeviceEndpoint({
    required this.icon,
    required this.label,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: HorizonteGestosColors.inactiveTrack,
            border: Border.all(color: accentColor.withValues(alpha: 0.6)),
          ),
          child: Icon(icon, size: 20, color: HorizonteGestosColors.ivory),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: HorizonteGestosColors.ivory,
          ),
        ),
      ],
    );
  }
}
