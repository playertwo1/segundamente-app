import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos_extra.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

bool _isPt() {
  try {
    return UserStorage.l10n.localeName.toLowerCase().startsWith('pt');
  } catch (_) {
    return true;
  }
}

/// 07-01 · Histórico do PC (*Correspondência*).
///
/// Displays an archived PC conversation strictly in read-only mode so opening
/// it never re-executes any action on the desktop.
class HorizontePcHistoryCard extends StatelessWidget {
  const HorizontePcHistoryCard({
    super.key,
    required this.title,
    required this.summary,
    required this.onViewMessages,
  });

  final String title;
  final String summary;
  final VoidCallback onViewMessages;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final readOnlyLabel =
        pt ? 'Leitura • Sem execução' : 'Read-only • No execution';

    return Semantics(
      container: true,
      label: '$title. $readOnlyLabel.',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HorizonteTokens.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.archive_outlined,
                  size: 18,
                  color: HorizonteTokens.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: HorizonteTokens.displayStyle(fontSize: 18),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              summary,
              style: const TextStyle(
                fontSize: 14,
                color: HorizonteTokens.ivory,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              readOnlyLabel,
              key: const ValueKey<String>('v3_07_pc_history_readonly'),
              style: const TextStyle(
                fontSize: 12,
                color: HorizonteTokens.copper,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                key: const ValueKey<String>('v3_07_pc_history_open'),
                onPressed: onViewMessages,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HorizonteTokens.ivory,
                  side: const BorderSide(color: HorizonteTokens.divider),
                  minimumSize: const Size(48, 48),
                ),
                child: Text(pt ? 'Ver mensagens' : 'View messages'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 07-02 · Lumen no PC (*Eco entre aparelhos*).
///
/// Shows a live PC conversation state with an explicit stop/cancel control.
/// When disconnected, offers read-only access to history without retrying.
class HorizontePcLiveSessionCard extends StatelessWidget {
  const HorizontePcLiveSessionCard({
    super.key,
    required this.deviceName,
    required this.promptPreview,
    required this.statusText,
    required this.bridgeState,
    required this.isStreaming,
    this.disconnected = false,
    required this.onInterrupt,
    required this.onOpenHistory,
  });

  final String deviceName;
  final String promptPreview;
  final String statusText;
  final TraversalState bridgeState;
  final bool isStreaming;
  final bool disconnected;
  final VoidCallback onInterrupt;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: disconnected
              ? HorizonteTokens.divider
              : HorizonteTokens.copper.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            disconnected
                ? (pt ? 'Conexão interrompida' : 'Connection interrupted')
                : '$deviceName • ${pt ? 'Ao vivo' : 'Live'}',
            style: HorizonteTokens.displayStyle(fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            promptPreview,
            style: const TextStyle(
              fontSize: 14,
              color: HorizonteTokens.ivory,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            statusText,
            style: const TextStyle(
              fontSize: 13,
              color: HorizonteTokens.muted,
            ),
          ),
          const SizedBox(height: 12),
          TraversalBridge(
            state: bridgeState,
            sourceLabel: pt ? 'Celular' : 'Phone',
            targetLabel: deviceName,
          ),
          const SizedBox(height: 12),
          if (disconnected)
            OutlinedButton(
              key: const ValueKey<String>('v3_07_pc_live_history'),
              onPressed: onOpenHistory,
              style: OutlinedButton.styleFrom(
                foregroundColor: HorizonteTokens.ivory,
                side: const BorderSide(color: HorizonteTokens.divider),
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(pt ? 'Ver histórico' : 'View history'),
            )
          else if (isStreaming)
            FilledButton.icon(
              key: const ValueKey<String>('v3_07_pc_live_interrupt'),
              onPressed: onInterrupt,
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copper,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.stop_circle_outlined),
              label: Text(pt ? 'Interromper' : 'Stop'),
            ),
        ],
      ),
    );
  }
}

/// 07-03 · Missão (*Rastro do evento*).
///
/// Clearly separates observable mission stages: receipt, acceptance, and
/// result using [EventTrailIndicator]. Never advances stages with timers.
class HorizonteMissionTrackerCard extends StatelessWidget {
  const HorizonteMissionTrackerCard({
    super.key,
    required this.title,
    required this.statusLabel,
    required this.expiryLabel,
    required this.activeStageIndex,
    required this.onRequestCancel,
  });

  final String title;
  final String statusLabel;
  final String expiryLabel;

  /// `0` = Recibo, `1` = Aceite, `2` = Resultado.
  final int activeStageIndex;
  final VoidCallback onRequestCancel;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final stages = pt
        ? const <String>['Recibo', 'Aceite', 'Resultado']
        : const <String>['Receipt', 'Accepted', 'Result'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: HorizonteTokens.displayStyle(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            statusLabel,
            style: const TextStyle(
              fontSize: 13,
              color: HorizonteTokens.ivory,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            expiryLabel,
            style: const TextStyle(
              fontSize: 12,
              color: HorizonteTokens.muted,
            ),
          ),
          const SizedBox(height: 14),
          EventTrailIndicator(
            key: const ValueKey<String>('v3_07_mission_trail'),
            stages: stages,
            activeIndex: activeStageIndex,
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            key: const ValueKey<String>('v3_07_mission_cancel'),
            onPressed: onRequestCancel,
            style: OutlinedButton.styleFrom(
              foregroundColor: HorizonteTokens.copper,
              side: const BorderSide(color: HorizonteTokens.copper),
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(pt ? 'Solicitar cancelamento' : 'Request cancellation'),
          ),
        ],
      ),
    );
  }
}

/// 07-04 · Resultado da missão (*Virada de página*).
///
/// Presents a completed mission result with explicit source count and a review
/// action. Uses [AnimatedOpacity] respecting `disableAnimations`.
class HorizonteMissionResultCard extends StatelessWidget {
  const HorizonteMissionResultCard({
    super.key,
    required this.title,
    required this.statusLabel,
    required this.sourceCount,
    required this.visible,
    required this.onReviewResult,
  });

  final String title;
  final String statusLabel;
  final int sourceCount;
  final bool visible;
  final VoidCallback onReviewResult;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final sourcesText = sourceCount == 1
        ? (pt ? '1 fonte compartilhada' : '1 shared source')
        : (pt
            ? '$sourceCount fontes compartilhadas'
            : '$sourceCount shared sources');

    return AnimatedOpacity(
      opacity: visible ? 1.0 : 0.0,
      duration:
          disableAnimations ? Duration.zero : HorizonteTokens.detailDuration,
      curve: Curves.easeOutCubic,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HorizonteTokens.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: HorizonteTokens.displayStyle(fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text(
              statusLabel,
              style: const TextStyle(
                fontSize: 13,
                color: HorizonteTokens.ivory,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sourcesText,
              key: const ValueKey<String>('v3_07_mission_result_sources'),
              style: const TextStyle(
                fontSize: 12,
                color: HorizonteTokens.muted,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const ValueKey<String>('v3_07_mission_review_result'),
              onPressed: onReviewResult,
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copper,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(pt ? 'Revisar resultado' : 'Review result'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 07-05 · Revisão (*Visto em tinta*).
///
/// Explicit local confirmation before writing a task proposed from a PC
/// conversation. Keeps undo accessible once confirmed.
class HorizonteLocalTaskReviewCard extends StatelessWidget {
  const HorizonteLocalTaskReviewCard({
    super.key,
    required this.taskTitle,
    required this.originLabel,
    required this.confirmed,
    required this.onConfirm,
    this.onUndo,
  });

  final String taskTitle;
  final String originLabel;
  final bool confirmed;
  final VoidCallback onConfirm;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: confirmed
              ? HorizonteTokens.copper
              : HorizonteTokens.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              InkCheckmark(
                key: const ValueKey<String>('v3_07_review_ink_check'),
                checked: confirmed,
                onTap: confirmed ? onUndo : onConfirm,
                semanticLabel: taskTitle,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pt ? 'Criar tarefa local?' : 'Create local task?',
                      style: HorizonteTokens.displayStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      taskTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        color: HorizonteTokens.ivory,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      originLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        color: HorizonteTokens.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (confirmed && onUndo != null)
            TextButton(
              key: const ValueKey<String>('v3_07_review_undo'),
              onPressed: onUndo,
              style: TextButton.styleFrom(
                foregroundColor: HorizonteTokens.copper,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(pt ? 'Desfazer' : 'Undo'),
            )
          else
            FilledButton(
              key: const ValueKey<String>('v3_07_review_confirm'),
              onPressed: onConfirm,
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copper,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(pt ? 'Confirmar criação' : 'Confirm creation'),
            ),
        ],
      ),
    );
  }
}
