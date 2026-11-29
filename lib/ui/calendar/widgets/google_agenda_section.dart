import 'package:flutter/material.dart';
import 'package:memex/domain/models/google_agenda.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';

class GoogleAgendaSection extends StatelessWidget {
  const GoogleAgendaSection({
    super.key,
    required this.snapshot,
    required this.onConnect,
    required this.onDisconnect,
  });

  final GoogleAgendaSnapshot snapshot;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final link = snapshot.link;
    final message = switch (link) {
      GoogleAgendaLink.notConfigured => l10n.googleAgendaNotConfigured,
      GoogleAgendaLink.notConnected => l10n.googleAgendaNotConnected,
      GoogleAgendaLink.reconnect => l10n.googleAgendaReconnect,
      GoogleAgendaLink.offline => l10n.googleAgendaOffline,
      GoogleAgendaLink.empty => l10n.googleAgendaEmpty,
      GoogleAgendaLink.ready => null,
    };
    final showAccount = snapshot.accountEmail != null &&
        link != GoogleAgendaLink.notConfigured &&
        link != GoogleAgendaLink.notConnected;
    final canDisconnect = snapshot.accountEmail != null;

    return Material(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 1, color: AppColors.divider),
            const SizedBox(height: 12),
            Text(
              l10n.googleAgendaTitle,
              key: const ValueKey('google_agenda_title'),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (showAccount) ...[
              const SizedBox(height: 4),
              Text(
                '${snapshot.accountEmail} · ${l10n.googleAgendaCalendarName}',
                key: const ValueKey('google_agenda_account'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message,
                key: const ValueKey('google_agenda_message'),
                style: const TextStyle(color: AppColors.textTertiary),
              ),
            ],
            if (snapshot.showEvents)
              for (final event in snapshot.events)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    [
                      googleAgendaWhen(event),
                      if (event.title.isNotEmpty) event.title,
                    ].join(' · '),
                    key: ValueKey('google_agenda_event_${event.id}'),
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                ),
            Align(
              alignment: Alignment.centerLeft,
              child: canDisconnect
                  ? TextButton(
                      key: const ValueKey('google_agenda_disconnect'),
                      onPressed: onDisconnect,
                      child: Text(l10n.googleAgendaDisconnect),
                    )
                  : TextButton(
                      key: const ValueKey('google_agenda_connect'),
                      onPressed: onConnect,
                      child: Text(l10n.googleAgendaConnect),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
