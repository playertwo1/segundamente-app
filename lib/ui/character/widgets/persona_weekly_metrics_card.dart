import 'package:flutter/material.dart';

import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/constellation_links.dart';

/// Horizonte summary card for *Semana da persona* (`05-07`).
///
/// Uses *Linha de evidência* ([ConstellationLinks]) with explicit accessible
/// values and distinguishes *sem amostra* from zero counts so volume is never
/// confused with usefulness.
class PersonaWeeklyMetricsCard extends StatelessWidget {
  const PersonaWeeklyMetricsCard({
    super.key,
    required this.personaName,
    this.sentCount,
    this.usefulCount,
    this.dismissedCount,
    this.onAdjustFrequency,
  });

  final String personaName;

  /// Null indicates *no sample available* (never rendered as `0`).
  final int? sentCount;
  final int? usefulCount;
  final int? dismissedCount;
  final VoidCallback? onAdjustFrequency;

  bool get _hasSample =>
      sentCount != null && usefulCount != null && dismissedCount != null;

  @override
  Widget build(BuildContext context) {
    final isPt = (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
        .toLowerCase()
        .startsWith('pt');

    return Container(
      key: const ValueKey('persona_weekly_metrics_card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              isPt ? 'Semana de $personaName' : '$personaName\'s week',
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
          ),
          const SizedBox(height: 12),
          if (!_hasSample)
            Text(
              key: const ValueKey('persona_weekly_no_sample'),
              isPt
                  ? 'Sem amostra nesta semana. Nenhuma interação registrada ainda.'
                  : 'No sample this week. No interactions recorded yet.',
              style: const TextStyle(
                color: HorizonteTokens.muted,
                fontSize: 14,
                height: 1.4,
              ),
            )
          else ...[
            ConstellationLinks(
              key: const ValueKey('persona_weekly_evidence_links'),
              centerLabel:
                  isPt ? '$sentCount mensagens' : '$sentCount messages',
              labels: isPt
                  ? [
                      '$usefulCount úteis',
                      '$dismissedCount dispensadas',
                    ]
                  : [
                      '$usefulCount useful',
                      '$dismissedCount dismissed',
                    ],
              height: 150,
            ),
            const SizedBox(height: 12),
            Text(
              isPt
                  ? 'Volume não mede valor: use os sinais acima para ajustar a frequência.'
                  : 'Volume does not measure value: use the signals above to adjust frequency.',
              style: const TextStyle(
                color: HorizonteTokens.muted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
          if (onAdjustFrequency != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              key: const ValueKey('persona_weekly_adjust_frequency'),
              onPressed: onAdjustFrequency,
              style: OutlinedButton.styleFrom(
                foregroundColor: HorizonteTokens.copper,
                side: const BorderSide(color: HorizonteTokens.copper),
                minimumSize: const Size(double.infinity, 48),
              ),
              child: Text(isPt ? 'Ajustar frequência' : 'Adjust frequency'),
            ),
          ],
        ],
      ),
    );
  }
}
