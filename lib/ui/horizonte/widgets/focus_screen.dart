import 'package:flutter/material.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/view_models/focus_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

/// One task and the time left, under an eclipse that forms on the way in.
class FocusScreen extends StatefulWidget {
  const FocusScreen({
    super.key,
    required this.title,
    this.onComplete,
    this.viewModel,
  });

  final String title;

  /// Completes the task. Without it the screen only counts the time.
  final Future<void> Function()? onComplete;
  final FocusViewModel? viewModel;

  static Route<void> route({
    required String title,
    Future<void> Function()? onComplete,
  }) =>
      PageRouteBuilder<void>(
        transitionDuration: HorizonteTokens.pageDuration,
        reverseTransitionDuration: HorizonteTokens.pageDuration,
        pageBuilder: (_, __, ___) =>
            FocusScreen(title: title, onComplete: onComplete),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen>
    with SingleTickerProviderStateMixin {
  late final FocusViewModel _viewModel = widget.viewModel ?? FocusViewModel();
  late final AnimationController _eclipse = AnimationController(
    vsync: this,
    duration: HorizonteTokens.eclipseDuration,
  );
  bool _completing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _eclipse.value = 1;
    } else if (_eclipse.isDismissed) {
      _eclipse.forward();
    }
  }

  @override
  void dispose() {
    _eclipse.dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_completing) return;
    setState(() => _completing = true);
    await widget.onComplete!();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: ListenableBuilder(
                  listenable: _viewModel,
                  builder: (context, _) => Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: const ValueKey<String>(
                            'eclipse_exit_focus_button',
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: HorizonteTokens.ivory,
                            minimumSize: const Size(48, 48),
                          ),
                          child: Text(l10n.focusExit),
                        ),
                      ),
                      _buildCenter(l10n),
                      _buildActions(l10n),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenter(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          SizedBox(
            width: 280,
            height: 280,
            child: AnimatedBuilder(
              animation: _eclipse,
              builder: (context, child) => CustomPaint(
                painter: _EclipsePainter(
                  Curves.easeInOutCubic.transform(_eclipse.value),
                ),
                child: child,
              ),
              child: Center(
                child: Semantics(
                  label: l10n.focusRemaining(_viewModel.label),
                  excludeSemantics: true,
                  child: Text(
                    _viewModel.label,
                    key: const ValueKey('focus_time'),
                    // Fits inside the disc at any text size.
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    style: HorizonteTokens.displayStyle(fontSize: 52).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Semantics(
            header: true,
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: HorizonteTokens.displayStyle(fontSize: 28),
            ),
          ),
          if (_viewModel.isOver) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.focusOver,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: HorizonteTokens.muted,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActions(AppLocalizations l10n) {
    final (label, action) = _viewModel.isOver
        ? (l10n.focusMore, () => _viewModel.extend(const Duration(minutes: 5)))
        : _viewModel.isRunning
            ? (l10n.focusPause, _viewModel.pause)
            : (l10n.focusResume, _viewModel.resume);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.onComplete != null)
          FilledButton(
            key: const ValueKey('focus_complete'),
            onPressed: _completing ? null : _complete,
            child: Text(l10n.focusDone),
          ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('focus_toggle'),
          onPressed: action,
          style: TextButton.styleFrom(
            foregroundColor: HorizonteTokens.ivory,
            minimumSize: const Size(48, 48),
          ),
          child: Text(label),
        ),
      ],
    );
  }
}

/// The dark disc comes in from the side and leaves only a rim of light.
class _EclipsePainter extends CustomPainter {
  const _EclipsePainter(this.formed);

  final double formed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * 0.38;
    canvas.drawCircle(
      center,
      size.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            HorizonteTokens.copper.withValues(alpha: 0.42),
            HorizonteTokens.copper.withValues(alpha: 0),
          ],
          stops: const [0.72, 1],
        ).createShader(Rect.fromCircle(center: center, radius: size.width / 2)),
    );
    canvas.drawCircle(
        center, radius, Paint()..color = HorizonteTokens.copperSoft);
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: size.width / 2)),
    );
    canvas.drawCircle(
      center + Offset(1 - formed, formed - 1) * size.width * 0.8,
      radius * 0.985,
      Paint()..color = HorizonteTokens.bg,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EclipsePainter oldDelegate) =>
      oldDelegate.formed != formed;
}
