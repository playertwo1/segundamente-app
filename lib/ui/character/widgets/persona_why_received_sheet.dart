import 'package:flutter/material.dart';

import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/constellation_links.dart';

/// Opens the Horizonte *Por que recebi?* bottom sheet (`05-02`).
///
/// Uses *Ramos de memória* ([ConstellationLinks]) to connect the suggestion
/// [reason] to its observable [sourceRefs] plus an accessible textual list.
/// No state changes occur unless the user explicitly taps an action button.
Future<bool?> showPersonaWhyReceivedSheet({
  required BuildContext context,
  required String personaName,
  required String reason,
  required List<String> sourceRefs,
  VoidCallback? onMarkUseful,
  VoidCallback? onDoNotSuggestAgain,
}) {
  return showHorizonteSuggestionSheet<bool>(
    context: context,
    builder: (ctx) => PersonaWhyReceivedSheet(
      personaName: personaName,
      reason: reason,
      sourceRefs: sourceRefs,
      onMarkUseful: () {
        onMarkUseful?.call();
        Navigator.of(ctx).pop(true);
      },
      onDoNotSuggestAgain: () {
        onDoNotSuggestAgain?.call();
        Navigator.of(ctx).pop(false);
      },
    ),
  );
}

/// Content widget for the *Por que recebi?* sheet (`05-02`).
class PersonaWhyReceivedSheet extends StatelessWidget {
  const PersonaWhyReceivedSheet({
    super.key,
    required this.personaName,
    required this.reason,
    required this.sourceRefs,
    this.onMarkUseful,
    this.onDoNotSuggestAgain,
  });

  final String personaName;
  final String reason;
  final List<String> sourceRefs;
  final VoidCallback? onMarkUseful;
  final VoidCallback? onDoNotSuggestAgain;

  @override
  Widget build(BuildContext context) {
    final isPt = (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
        .toLowerCase()
        .startsWith('pt');

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: SingleChildScrollView(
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
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(
                  isPt ? 'Por que recebi?' : 'Why did I receive this?',
                  style: HorizonteTokens.displayStyle(fontSize: 26),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$personaName · $reason',
                style: const TextStyle(
                  color: HorizonteTokens.ivory,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              if (sourceRefs.isNotEmpty)
                ConstellationLinks(
                  key: const ValueKey('persona_why_received_branches'),
                  centerLabel: reason,
                  labels: sourceRefs,
                  height: 180,
                )
              else
                Container(
                  key: const ValueKey('persona_why_received_no_sources'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: HorizonteTokens.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: HorizonteTokens.divider),
                  ),
                  child: Text(
                    isPt
                        ? 'Sem fontes registradas para esta sugestão.'
                        : 'No recorded sources for this suggestion.',
                    style: const TextStyle(
                      color: HorizonteTokens.muted,
                      fontSize: 14,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('persona_why_received_useful'),
                onPressed: onMarkUseful,
                style: FilledButton.styleFrom(
                  backgroundColor: HorizonteTokens.copper,
                  foregroundColor: HorizonteTokens.inkDark,
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: Text(isPt ? 'Marcar como útil' : 'Mark as useful'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('persona_why_received_mute'),
                onPressed: onDoNotSuggestAgain,
                style: OutlinedButton.styleFrom(
                  foregroundColor: HorizonteTokens.ivory,
                  side: const BorderSide(color: HorizonteTokens.divider),
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: Text(
                  isPt ? 'Não sugerir de novo' : 'Do not suggest again',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
