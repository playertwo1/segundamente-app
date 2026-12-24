import 'package:flutter/material.dart';

import 'package:memex/domain/models/shortcut_item.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Quick action selected from [HorizonteShortcutsSheet] (`01-10`).
sealed class HorizonteShortcutSelection {
  const HorizonteShortcutSelection();
}

final class ShortcutItemSelection extends HorizonteShortcutSelection {
  const ShortcutItemSelection(this.item);
  final ShortcutItem item;
}

final class QuickVoiceSelection extends HorizonteShortcutSelection {
  const QuickVoiceSelection();
}

final class QuickNoteSelection extends HorizonteShortcutSelection {
  const QuickNoteSelection();
}

final class QuickTaskSelection extends HorizonteShortcutSelection {
  const QuickTaskSelection();
}

/// Accessible list alternative to the radial shortcut gesture (`01-10`).
Future<HorizonteShortcutSelection?> showHorizonteShortcutsSheet({
  required BuildContext context,
  required List<ShortcutItem> items,
}) {
  return showHorizonteSuggestionSheet<HorizonteShortcutSelection>(
    context: context,
    builder: (_) => HorizonteShortcutsSheet(items: items),
  );
}

class HorizonteShortcutsSheet extends StatelessWidget {
  const HorizonteShortcutsSheet({super.key, required this.items});

  final List<ShortcutItem> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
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
            Semantics(
              header: true,
              child: Text(
                l10n.horizonteShortcutsListTitle,
                style: HorizonteTokens.displayStyle(
                  fontSize: 26,
                  height: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ShortcutRow(
              key: const Key('horizonte_shortcut_quick_voice'),
              icon: Icons.mic_none_rounded,
              label: l10n.horizonteCaptureRecordAudio,
              onTap: () => Navigator.of(context)
                  .pop(const QuickVoiceSelection()),
            ),
            const Divider(color: HorizonteTokens.divider, height: 1),
            _ShortcutRow(
              key: const Key('horizonte_shortcut_quick_note'),
              icon: Icons.edit_note_outlined,
              label: l10n.horizonteCaptureWriteNote,
              onTap: () => Navigator.of(context)
                  .pop(const QuickNoteSelection()),
            ),
            const Divider(color: HorizonteTokens.divider, height: 1),
            _ShortcutRow(
              key: const Key('horizonte_shortcut_quick_task'),
              icon: Icons.check_box_outlined,
              label: l10n.horizonteCaptureCreateTask,
              onTap: () => Navigator.of(context)
                  .pop(const QuickTaskSelection()),
            ),
            if (items.isNotEmpty) ...[
              const Divider(color: HorizonteTokens.divider, height: 1),
              for (var i = 0; i < items.length; i++) ...[
                _ShortcutRow(
                  key: ValueKey<String>('horizonte_shortcut_item_$i'),
                  icon: Icons.bolt_outlined,
                  label: items[i].content,
                  onTap: () => Navigator.of(context)
                      .pop(ShortcutItemSelection(items[i])),
                ),
                if (i < items.length - 1)
                  const Divider(color: HorizonteTokens.divider, height: 1),
              ],
            ],
            const SizedBox(height: 16),
            TextButton(
              key: const Key('horizonte_shortcuts_close'),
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
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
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
              Icon(icon, color: HorizonteTokens.copper, size: 22),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 16,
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
