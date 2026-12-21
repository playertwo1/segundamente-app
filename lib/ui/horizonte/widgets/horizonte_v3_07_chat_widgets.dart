import 'package:flutter/material.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

bool _isPt() {
  try {
    return UserStorage.l10n.localeName.toLowerCase().startsWith('pt');
  } catch (_) {
    return true;
  }
}

/// Mode options for 07-10 · Abrir assistente (*Marca de seleção*).
enum HorizonteAssistantMode { quickQueryReadOnly, assistantWithReview }

/// 07-10 · Abrir assistente (*Marca de seleção*).
///
/// Switches the selection indicator between read-only Quick Query and full
/// assistant with review without shifting list items.
class HorizonteAssistantModeSelector extends StatelessWidget {
  const HorizonteAssistantModeSelector({
    super.key,
    required this.selectedMode,
    required this.onSelect,
  });

  final HorizonteAssistantMode selectedMode;
  final ValueChanged<HorizonteAssistantMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration =
        disableAnimations ? Duration.zero : HorizonteTokens.tabDuration;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          pt ? 'Escolha o contexto' : 'Choose context',
          style: HorizonteTokens.displayStyle(fontSize: 20),
        ),
        const SizedBox(height: 12),
        _ModeOptionTile(
          key: const ValueKey<String>('v3_07_mode_quick_query'),
          title: pt ? 'Consulta • Só leitura' : 'Quick query • Read-only',
          subtitle: pt
              ? 'Responde sem alterar tarefas ou notas.'
              : 'Answers without modifying tasks or notes.',
          selected: selectedMode == HorizonteAssistantMode.quickQueryReadOnly,
          duration: duration,
          onTap: () => onSelect(HorizonteAssistantMode.quickQueryReadOnly),
        ),
        const SizedBox(height: 8),
        _ModeOptionTile(
          key: const ValueKey<String>('v3_07_mode_assistant_review'),
          title: pt ? 'Assistente • Com revisão' : 'Assistant • With review',
          subtitle: pt
              ? 'Propõe alterações e aguarda sua confirmação.'
              : 'Proposes changes and waits for confirmation.',
          selected: selectedMode == HorizonteAssistantMode.assistantWithReview,
          duration: duration,
          onTap: () => onSelect(HorizonteAssistantMode.assistantWithReview),
        ),
      ],
    );
  }
}

class _ModeOptionTile extends StatelessWidget {
  const _ModeOptionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      child: ExcludeSemantics(
        child: Material(
          color: HorizonteTokens.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? HorizonteTokens.copper
                      : HorizonteTokens.divider,
                  width: selected ? 1.8 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: Center(
                      child: AnimatedContainer(
                        duration: duration,
                        width: selected ? 12 : 8,
                        height: selected ? 12 : 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? HorizonteTokens.copper
                              : Colors.transparent,
                          border: Border.all(
                            color: selected
                                ? HorizonteTokens.copper
                                : HorizonteTokens.muted,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: HorizonteTokens.ivory,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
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
            ),
          ),
        ),
      ),
    );
  }
}

/// 07-06 · Conversa & 07-09 · Conversa rápida (*Resposta à vista*).
///
/// Surfaces the active local engine label and a "new messages" pill that never
/// forces scrolling while the user is reading history.
class HorizonteChatEngineBanner extends StatelessWidget {
  const HorizonteChatEngineBanner({
    super.key,
    required this.engineLabel,
    this.hasNewMessages = false,
    this.onJumpToLatest,
  });

  final String engineLabel;
  final bool hasNewMessages;
  final VoidCallback? onJumpToLatest;

  @override
  Widget build(BuildContext context) {
    final pt = _isPt();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            engineLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: HorizonteTokens.muted,
            ),
          ),
        ),
        if (hasNewMessages && onJumpToLatest != null)
          AnimatedOpacity(
            opacity: hasNewMessages ? 1.0 : 0.0,
            duration: disableAnimations
                ? Duration.zero
                : HorizonteTokens.tabDuration,
            child: TextButton.icon(
              key: const ValueKey<String>('v3_07_new_messages_button'),
              onPressed: onJumpToLatest,
              style: TextButton.styleFrom(
                foregroundColor: HorizonteTokens.copper,
                minimumSize: const Size(48, 36),
              ),
              icon: const Icon(Icons.arrow_downward_rounded, size: 16),
              label: Text(pt ? 'Novas mensagens' : 'New messages'),
            ),
          ),
      ],
    );
  }
}
