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
                      _buildCenter(
                        l10n,
                        compactHeight: constraints.maxHeight < 680,
                      ),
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

  static const Duration _adjustStep = Duration(minutes: 5);

  Widget _buildCenter(AppLocalizations l10n, {bool compactHeight = false}) {
    final discSize = compactHeight ? 220.0 : 280.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compactHeight ? 8 : 20),
      child: Column(
        children: [
          SizedBox(
            width: discSize,
            height: discSize,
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
                    style: HorizonteTokens.displayStyle(
                      fontSize: compactHeight ? 44 : 52,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: compactHeight ? 8 : 16),
          _buildDurationControls(l10n),
          SizedBox(height: compactHeight ? 12 : 24),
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

  Widget _buildDurationControls(AppLocalizations l10n) {
    final canDecrease = _viewModel.remaining > _adjustStep;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in FocusViewModel.presetDurations)
              _buildPresetChip(l10n, preset),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildAdjustButton(
              key: const ValueKey<String>('focus_adjust_minus_5'),
              label: l10n.focusSubtractFive,
              tooltip: l10n.focusSubtractFiveTooltip,
              onPressed:
                  canDecrease ? () => _viewModel.adjust(-_adjustStep) : null,
            ),
            _buildAdjustButton(
              key: const ValueKey<String>('focus_adjust_plus_5'),
              label: l10n.focusAddFive,
              tooltip: l10n.focusAddFiveTooltip,
              onPressed: () => _viewModel.adjust(_adjustStep),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPresetChip(AppLocalizations l10n, Duration preset) {
    final minutes = preset.inMinutes;
    final selected = _viewModel.total == preset;
    return ChoiceChip(
      key: ValueKey<String>('focus_preset_$minutes'),
      label: Text(l10n.focusPresetMinutes(minutes)),
      tooltip: l10n.focusPresetTooltip(minutes),
      selected: selected,
      onSelected: (_) => _viewModel.setDuration(preset),
      backgroundColor: HorizonteTokens.surface,
      selectedColor: HorizonteTokens.copper,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      side: BorderSide(
        color: selected ? HorizonteTokens.copper : HorizonteTokens.divider,
      ),
      labelStyle: TextStyle(
        color: selected ? HorizonteTokens.bg : HorizonteTokens.ivory,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        fontSize: 14,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }

  Widget _buildAdjustButton({
    required Key key,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: HorizonteTokens.ivory,
          disabledForegroundColor:
              HorizonteTokens.muted.withValues(alpha: 0.45),
          backgroundColor: HorizonteTokens.surface,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const StadiumBorder(),
          side: BorderSide(
            color: onPressed != null
                ? HorizonteTokens.divider
                : HorizonteTokens.divider.withValues(alpha: 0.4),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        child: Text(label),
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
