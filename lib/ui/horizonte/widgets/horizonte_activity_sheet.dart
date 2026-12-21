import 'package:flutter/material.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Opens the Horizonte *Atividade atual* modal sheet (`01-02` / `01-02-b`).
///
/// Never shows a fake progress percentage; when [isPaused] is true it shows
/// the recovery state (`Processamento pausado` with `Retomar` / `Fechar`).
Future<void> showHorizonteActivitySheet({
  required BuildContext context,
  bool isActive = false,
  bool isPaused = false,
  String? activityTitle,
  String? sourceMeta,
  double? progress,
  List<double>? audioSamples,
  double? audioProgress,
  VoidCallback? onPause,
  VoidCallback? onStop,
  VoidCallback? onResume,
}) {
  return showHorizonteSuggestionSheet<void>(
    context: context,
    builder: (_) => HorizonteActivitySheet(
      isActive: isActive,
      isPaused: isPaused,
      activityTitle: activityTitle,
      sourceMeta: sourceMeta,
      progress: progress,
      audioSamples: audioSamples,
      audioProgress: audioProgress,
      onPause: onPause,
      onStop: onStop,
      onResume: onResume,
    ),
  );
}

/// *Atividade atual* sheet linked to the Órbita mark (`01-02.png` / `01-02-b.png`).
class HorizonteActivitySheet extends StatelessWidget {
  const HorizonteActivitySheet({
    super.key,
    this.isActive = false,
    this.isPaused = false,
    this.activityTitle,
    this.sourceMeta,
    this.progress,
    this.audioSamples,
    this.audioProgress,
    this.onPause,
    this.onStop,
    this.onResume,
  });

  final bool isActive;
  final bool isPaused;
  final String? activityTitle;
  final String? sourceMeta;

  /// Real measured batch progress in `[0, 1]`, or `null` when indeterminate.
  final double? progress;

  /// Real measured audio amplitude samples in `[0, 1]` for active audio.
  final List<double>? audioSamples;

  /// Playhead/active progress for [audioSamples] in `[0, 1]`.
  final double? audioProgress;
  final VoidCallback? onPause;
  final VoidCallback? onStop;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final hasActivity = isActive ||
        isPaused ||
        (activityTitle != null && activityTitle!.trim().isNotEmpty);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: HorizonteTokens.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (isPaused) ...[
              Text(
                l10n.horizonteActivityPausedTitle,
                style: HorizonteTokens.displayStyle(
                  fontSize: 26,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                sourceMeta ?? l10n.horizonteActivityPausedSubtitle,
                style: const TextStyle(
                  fontSize: 15,
                  color: HorizonteTokens.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),
              if (onResume != null) ...[
                FilledButton(
                  key: const Key('horizonte_activity_resume_button'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onResume!();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: HorizonteTokens.copperSoft,
                    foregroundColor: HorizonteTokens.inkDark,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    l10n.horizonteActivityResume,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (onStop != null) ...[
                TextButton(
                  key: const Key('horizonte_activity_stop_button'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onStop!();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: HorizonteTokens.copper,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(
                    l10n.horizonteActivityStop,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
              TextButton(
                key: const Key('horizonte_activity_close_button'),
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: HorizonteTokens.ivory,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  l10n.close,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ] else ...[
              Semantics(
                header: true,
                child: Text(
                  l10n.horizonteActivityTitle,
                  style: HorizonteTokens.displayStyle(
                    fontSize: 26,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: HorizonteTokens.copper.withValues(alpha: 0.14),
                    border: Border.all(
                      color: HorizonteTokens.divider,
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    hasActivity ? Icons.mic_none_rounded : Icons.check_rounded,
                    color: HorizonteTokens.copper,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                hasActivity
                    ? (activityTitle?.trim().isNotEmpty == true
                        ? activityTitle!.trim()
                        : l10n.horizonteOrbitSyncInProgress)
                    : l10n.horizonteActivityIdleTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: HorizonteTokens.ivory,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 8),
              if (hasActivity &&
                  audioSamples != null &&
                  audioSamples!.isNotEmpty) ...[
                const SizedBox(height: 8),
                VoiceWaveformBar(
                  key: const Key('horizonte_activity_audio_wave'),
                  progress: audioProgress ?? 1.0,
                  samples: audioSamples,
                  barCount: audioSamples!.length,
                  height: 40,
                  semanticLabel: l10n.horizonteActivityTitle,
                ),
                const SizedBox(height: 12),
              ] else if (hasActivity && progress != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    key: const Key('horizonte_activity_linear_progress'),
                    value: progress!.clamp(0.0, 1.0),
                    minHeight: 6,
                    color: HorizonteTokens.copper,
                    backgroundColor: HorizonteTokens.divider,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                sourceMeta?.trim().isNotEmpty == true
                    ? sourceMeta!.trim()
                    : l10n.horizonteActivityIdleSubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: HorizonteTokens.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),
              if (hasActivity && onPause != null) ...[
                FilledButton(
                  key: const Key('horizonte_activity_pause_button'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onPause!();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: HorizonteTokens.surface,
                    foregroundColor: HorizonteTokens.ivory,
                    side: const BorderSide(color: HorizonteTokens.divider),
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    l10n.horizonteActivityPause,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (hasActivity && onStop != null) ...[
                FilledButton(
                  key: const Key('horizonte_activity_stop_button'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onStop!();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: HorizonteTokens.copperSoft,
                    foregroundColor: HorizonteTokens.inkDark,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    l10n.horizonteActivityStop,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextButton(
                key: const Key('horizonte_activity_close_button'),
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: HorizonteTokens.copper,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  l10n.close,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
