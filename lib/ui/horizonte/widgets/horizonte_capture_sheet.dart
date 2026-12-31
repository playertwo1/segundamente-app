import 'package:flutter/material.dart';

import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Intent choices exposed by [HorizonteCaptureSheet] (`01-03.png`).
enum HorizonteCaptureAction {
  writeNote,
  recordAudio,
  createTask,
  talk,
  openShortcuts,
}

/// Opens the Horizonte *Capturar* sheet (`01-03.png`).
Future<HorizonteCaptureAction?> showHorizonteCaptureSheet({
  required BuildContext context,
}) {
  return showHorizonteSuggestionSheet<HorizonteCaptureAction>(
    context: context,
    builder: (_) => const HorizonteCaptureSheet(),
  );
}

/// *Capturar* sheet matching `01-03.png`: intent first (`Escrever uma nota`,
/// `Gravar áudio`, dominant copper pill `Criar tarefa`, `Cancelar`).
class HorizonteCaptureSheet extends StatelessWidget {
  const HorizonteCaptureSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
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
            Semantics(
              header: true,
              child: Text(
                l10n.horizonteCaptureTitle,
                style: HorizonteTokens.displayStyle(
                  fontSize: 26,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _CaptureRow(
              key: const Key('horizonte_capture_write_note'),
              icon: Icons.edit_note_outlined,
              label: l10n.horizonteCaptureWriteNote,
              onTap: () =>
                  Navigator.of(context).pop(HorizonteCaptureAction.writeNote),
            ),
            const Divider(
              color: HorizonteTokens.divider,
              height: 1,
              thickness: 1,
            ),
            _CaptureRow(
              key: const Key('horizonte_capture_record_audio'),
              icon: Icons.mic_none_rounded,
              label: l10n.horizonteCaptureRecordAudio,
              onTap: () =>
                  Navigator.of(context).pop(HorizonteCaptureAction.recordAudio),
            ),
            const Divider(
              color: HorizonteTokens.divider,
              height: 1,
              thickness: 1,
            ),
            _CaptureRow(
              key: const Key('horizonte_capture_talk'),
              icon: Icons.chat_bubble_outline_rounded,
              label: l10n.captureTalk,
              onTap: () =>
                  Navigator.of(context).pop(HorizonteCaptureAction.talk),
            ),
            const Divider(
              color: HorizonteTokens.divider,
              height: 1,
              thickness: 1,
            ),
            _CaptureRow(
              key: const Key('horizonte_capture_open_shortcuts'),
              icon: Icons.format_list_bulleted_rounded,
              label: l10n.horizonteShortcutsListTitle,
              onTap: () => Navigator.of(context)
                  .pop(HorizonteCaptureAction.openShortcuts),
            ),
            const Divider(
              color: HorizonteTokens.divider,
              height: 1,
              thickness: 1,
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('horizonte_capture_create_task'),
              onPressed: () =>
                  Navigator.of(context).pop(HorizonteCaptureAction.createTask),
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copperSoft,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              child: Text(
                l10n.horizonteCaptureCreateTask,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('horizonte_capture_cancel'),
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                foregroundColor: HorizonteTokens.copper,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                l10n.cancel,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable recovery sheet matching `01-01-b.png` / `01-03-b.png` / `01-04-b.png`
/// (`Rascunho preservado` with `Retomar` / `Fechar`).
Future<bool?> showHorizonteRecoverySheet({
  required BuildContext context,
  String? title,
  String? subtitle,
  String? primaryLabel,
  String? secondaryLabel,
}) {
  final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
  return showHorizonteSuggestionSheet<bool>(
    context: context,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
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
            Text(
              title ?? l10n.horizonteCaptureDraftPreserved,
              style: HorizonteTokens.displayStyle(
                fontSize: 26,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle ?? l10n.horizonteCaptureDraftSubtitle,
              style: const TextStyle(
                fontSize: 15,
                color: HorizonteTokens.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              key: const Key('horizonte_recovery_primary'),
              onPressed: () => Navigator.of(sheetContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copperSoft,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              child: Text(
                primaryLabel ?? l10n.horizonteActivityResume,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('horizonte_recovery_secondary'),
              onPressed: () => Navigator.of(sheetContext).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: HorizonteTokens.ivory,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                secondaryLabel ?? l10n.close,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CaptureRow extends StatelessWidget {
  const _CaptureRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      splashColor: HorizonteTokens.copper.withValues(alpha: 0.12),
      highlightColor: HorizonteTokens.copper.withValues(alpha: 0.06),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: HorizonteTokens.copper, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: HorizonteTokens.muted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
