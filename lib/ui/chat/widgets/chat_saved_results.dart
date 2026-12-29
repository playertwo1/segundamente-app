import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

typedef SavedResult = ({
  String label,
  IconData icon,
  Color color,
  bool updated,
});

/// Inline receipts. Build previews only while the reader wants the details.
class ChatSavedResults extends StatefulWidget {
  const ChatSavedResults({
    super.key,
    required this.results,
    required this.countLabel,
    required this.details,
    required this.animateEntrance,
  });

  final List<SavedResult> results;
  final String countLabel;
  final WidgetBuilder details;
  final bool animateEntrance;

  @override
  State<ChatSavedResults> createState() => _ChatSavedResultsState();
}

class _ChatSavedResultsState extends State<ChatSavedResults> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    const chevron = Icon(Icons.expand_more_rounded,
        color: AppColors.textSecondary, size: 20);
    final details =
        _expanded ? widget.details(context) : const SizedBox.shrink();
    final results = widget.results;
    final labels = results.map((r) => r.label).toList();
    final summary = results.length > 2 || labels.toSet().length < labels.length
        ? widget.countLabel
        : labels.join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          label: [widget.countLabel, ...labels].join(', '),
          child: InkWell(
            key: const ValueKey('chat_saved_results'),
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(12),
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final result in results.take(2))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: _icon(result, reduced),
                      ),
                    Flexible(
                      child: Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (reduced)
                      RotatedBox(
                          quarterTurns: _expanded ? 2 : 0, child: chevron)
                    else
                      AnimatedRotation(
                        turns: _expanded ? .5 : 0,
                        duration: HorizonteTokens.detailDuration,
                        curve: HorizonteTokens.sheetCurve,
                        child: chevron,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (reduced)
          details
        else
          AnimatedSize(
            alignment: Alignment.topLeft,
            duration: HorizonteTokens.detailDuration,
            curve: HorizonteTokens.sheetCurve,
            child: details,
          ),
      ],
    );
  }

  Widget _icon(SavedResult result, bool reduced) {
    final icon = Icon(result.icon, size: 17, color: result.color);
    if (reduced || !widget.animateEntrance) return icon;
    return TweenAnimationBuilder<double>(
      key: ValueKey(result.label),
      tween: Tween(begin: 0, end: 1),
      duration: HorizonteTokens.actionDuration,
      curve: HorizonteTokens.sheetCurve,
      child: icon,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: result.updated
            ? Transform.translate(offset: Offset(0, (1 - t) * 7), child: child)
            : Transform.scale(scale: .55 + .45 * t, child: child),
      ),
    );
  }
}
