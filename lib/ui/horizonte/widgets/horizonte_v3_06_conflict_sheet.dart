import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/utils/user_storage.dart';

bool _isPt() {
  try {
    return UserStorage.l10n.localeName.toLowerCase().startsWith('pt');
  } catch (_) {
    return true;
  }
}

/// 06-01 · Conflito (*Antes e depois*).
///
/// Compares two concurrent versions (local vs remote) side by side using
/// [BeforeAfterSplit]. Comparison never applies changes silently; the user
/// must explicitly choose which version to keep while preserving history.
class HorizonteConflictReviewSheet extends StatelessWidget {
  const HorizonteConflictReviewSheet({
    super.key,
    required this.title,
    required this.localVersion,
    required this.remoteVersion,
    this.localLabel,
    this.remoteLabel,
    this.outdated = false,
    required this.onKeepLocal,
    required this.onKeepRemote,
    this.onRecompare,
  });

  final String title;
  final String localVersion;
  final String remoteVersion;
  final String? localLabel;
  final String? remoteLabel;
  final bool outdated;
  final VoidCallback onKeepLocal;
  final VoidCallback onKeepRemote;
  final VoidCallback? onRecompare;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final beforeLabel = localLabel ?? (pt ? 'Celular' : 'Phone');
    final afterLabel = remoteLabel ?? (pt ? 'Notebook' : 'Laptop');
    final historyNote = pt
        ? 'Ambas as versões ficam preservadas no histórico.'
        : 'Both versions stay preserved in history.';

    return Semantics(
      container: true,
      label: title,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
            const SizedBox(height: 6),
            Text(
              historyNote,
              style: const TextStyle(
                fontSize: 13,
                color: HorizonteTokens.muted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 140,
              child: BeforeAfterSplit(
                key: const ValueKey<String>('v3_06_conflict_split'),
                before: localVersion,
                after: remoteVersion,
                beforeLabel: beforeLabel,
                afterLabel: afterLabel,
              ),
            ),
            if (outdated && onRecompare != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey<String>('v3_06_conflict_recompare'),
                onPressed: onRecompare,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HorizonteTokens.copper,
                  side: const BorderSide(color: HorizonteTokens.copper),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.compare_arrows_rounded),
                label: Text(pt ? 'Recomparar' : 'Compare again'),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey<String>('v3_06_conflict_keep_local'),
                    onPressed: onKeepLocal,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: HorizonteTokens.ivory,
                      side: const BorderSide(color: HorizonteTokens.divider),
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      pt ? 'Manter $beforeLabel' : 'Keep $beforeLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey<String>('v3_06_conflict_keep_remote'),
                    onPressed: onKeepRemote,
                    style: FilledButton.styleFrom(
                      backgroundColor: HorizonteTokens.copper,
                      foregroundColor: HorizonteTokens.inkDark,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(
                      pt ? 'Manter $afterLabel' : 'Keep $afterLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Convenience helper to open [HorizonteConflictReviewSheet] honoring
/// `MediaQuery.disableAnimationsOf(context)`.
Future<void> showHorizonteConflictReviewSheet({
  required BuildContext context,
  required String title,
  required String localVersion,
  required String remoteVersion,
  String? localLabel,
  String? remoteLabel,
  bool outdated = false,
  required VoidCallback onKeepLocal,
  required VoidCallback onKeepRemote,
  VoidCallback? onRecompare,
}) {
  return showHorizonteSuggestionSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: HorizonteConflictReviewSheet(
        title: title,
        localVersion: localVersion,
        remoteVersion: remoteVersion,
        localLabel: localLabel,
        remoteLabel: remoteLabel,
        outdated: outdated,
        onKeepLocal: () {
          Navigator.of(sheetContext).pop();
          onKeepLocal();
        },
        onKeepRemote: () {
          Navigator.of(sheetContext).pop();
          onKeepRemote();
        },
        onRecompare: onRecompare == null
            ? null
            : () {
                Navigator.of(sheetContext).pop();
                onRecompare();
              },
      ),
    ),
  );
}
