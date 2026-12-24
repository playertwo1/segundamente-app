import 'package:flutter/material.dart';
import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/ui/connections/connections_l10n.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';

/// Provider row inside the lateral index (08-08).
class ConnectionIndexTile extends StatelessWidget {
  const ConnectionIndexTile({
    super.key,
    required this.connection,
    required this.strings,
    required this.onTap,
  });

  final ExternalConnection connection;
  final ConnectionsStrings strings;
  final VoidCallback onTap;

  IconData _iconFor(ConnectionProvider provider) => switch (provider) {
        ConnectionProvider.outlook => Icons.mail_outline_rounded,
        ConnectionProvider.gmail => Icons.alternate_email_rounded,
        ConnectionProvider.googleDrive => Icons.folder_outlined,
        ConnectionProvider.github => Icons.code_rounded,
        ConnectionProvider.googleCalendar => Icons.calendar_today_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final statusColor = connection.isConnected
        ? HorizonteTokens.copper
        : connection.needsAccessReview
            ? HorizonteTokens.copperSoft
            : HorizonteTokens.muted;

    return Semantics(
      button: true,
      label:
          '${strings.providerName(connection.provider)}. ${strings.statusLabel(connection.status)}.',
      child: Material(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey<String>('conn_tile_${connection.provider.name}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(
                    _iconFor(connection.provider),
                    color: statusColor,
                    size: 22,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          strings.providerName(connection.provider),
                          style: const TextStyle(
                            color: HorizonteTokens.ivory,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.providerSummary(connection.provider),
                          style: const TextStyle(
                            color: HorizonteTokens.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.statusLabel(connection.status),
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (connection.maskedAccount != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          connection.maskedAccount!,
                          style: const TextStyle(
                            color: HorizonteTokens.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: HorizonteTokens.muted,
                    size: 20,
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

/// Banner explaining failure / recovery states without retrying automatically.
class ConnectionFailureBanner extends StatelessWidget {
  const ConnectionFailureBanner({
    super.key,
    required this.kind,
    required this.strings,
    this.onReviewAccess,
  });

  final ConnectionFailureKind kind;
  final ConnectionsStrings strings;
  final VoidCallback? onReviewAccess;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey<String>('conn_failure_${kind.name}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: HorizonteTokens.copper),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: HorizonteTokens.copper,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.failureBanner(kind),
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (onReviewAccess != null &&
              (kind == ConnectionFailureKind.denied ||
                  kind == ConnectionFailureKind.expired ||
                  kind == ConnectionFailureKind.revoked ||
                  kind == ConnectionFailureKind.offline)) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              key: const ValueKey<String>('conn_review_access_btn'),
              onPressed: onReviewAccess,
              style: OutlinedButton.styleFrom(
                foregroundColor: HorizonteTokens.copper,
                side: const BorderSide(color: HorizonteTokens.copper),
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.reviewAccess),
            ),
          ],
        ],
      ),
    );
  }
}

/// 08-01 Conta conectada & 08-02 Revisar acesso (with PrivacyCurtain).
class ConnectedAccountPanel extends StatelessWidget {
  const ConnectedAccountPanel({
    super.key,
    required this.connection,
    required this.strings,
    required this.onRefresh,
    required this.onToggleReadAuthorized,
    required this.onToggleAiExtraction,
    required this.onRequestDisconnect,
  });

  final ExternalConnection connection;
  final ConnectionsStrings strings;
  final VoidCallback onRefresh;
  final ValueChanged<bool> onToggleReadAuthorized;
  final ValueChanged<bool> onToggleAiExtraction;
  final VoidCallback onRequestDisconnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: HorizonteTokens.copper,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.accessGranted,
                  style: HorizonteTokens.displayStyle(fontSize: 20),
                ),
              ),
              if (connection.maskedAccount != null)
                Text(
                  connection.maskedAccount!,
                  style: const TextStyle(
                    color: HorizonteTokens.muted,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            connection.lastCheckedAt != null
                ? strings.lastCheckNow
                : strings.lastCheckPending,
            style: const TextStyle(
              color: HorizonteTokens.muted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          // 08-02 PrivacyCurtain wrapping destination & preview authorization
          PrivacyCurtain(
            obscured: !connection.readAuthorized,
            label: strings.privacyCurtainLabel,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HorizonteTokens.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HorizonteTokens.divider),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.destinationOnDevice,
                    style: const TextStyle(
                      color: HorizonteTokens.ivory,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${strings.selectedItemOnly} • ${connection.aiExtractionEnabled ? strings.aiEnabled : strings.aiDisabled}',
                    style: const TextStyle(
                      color: HorizonteTokens.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('conn_authorize_read_btn'),
                  onPressed: () =>
                      onToggleReadAuthorized(!connection.readAuthorized),
                  style: FilledButton.styleFrom(
                    backgroundColor: connection.readAuthorized
                        ? HorizonteTokens.surface
                        : HorizonteTokens.copper,
                    foregroundColor: connection.readAuthorized
                        ? HorizonteTokens.ivory
                        : HorizonteTokens.inkDark,
                    side: connection.readAuthorized
                        ? const BorderSide(color: HorizonteTokens.divider)
                        : null,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(
                    connection.readAuthorized
                        ? strings.hidePreview
                        : strings.authorizeRead,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey<String>('conn_refresh_items_btn'),
                  onPressed: onRefresh,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HorizonteTokens.ivory,
                    side: const BorderSide(color: HorizonteTokens.divider),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(strings.seeRecentItems),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: Material(
              color: Colors.transparent,
              child: SwitchListTile(
                key: const ValueKey<String>('conn_ai_toggle'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: HorizonteTokens.copper,
                title: Text(
                  connection.aiExtractionEnabled
                      ? strings.aiEnabled
                      : strings.aiDisabled,
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 13,
                  ),
                ),
                value: connection.aiExtractionEnabled,
                onChanged: onToggleAiExtraction,
              ),
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            key: const ValueKey<String>('conn_open_disconnect_btn'),
            onPressed: onRequestDisconnect,
            style: TextButton.styleFrom(
              foregroundColor: HorizonteTokens.muted,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.link_off_rounded, size: 18),
            label: Text(strings.removeConnection),
          ),
        ],
      ),
    );
  }
}

/// 08-05 Gmail & 08-06 Outlook minimal-scope connect card with PrivacyCurtain.
class MinimalScopeConnectCard extends StatelessWidget {
  const MinimalScopeConnectCard({
    super.key,
    required this.connection,
    required this.strings,
    required this.isBusy,
    required this.onConnect,
    required this.onDeny,
  });

  final ExternalConnection connection;
  final ConnectionsStrings strings;
  final bool isBusy;
  final VoidCallback onConnect;
  final VoidCallback onDeny;

  @override
  Widget build(BuildContext context) {
    final scope = connection.scopes.first;
    final connectLabel = switch (connection.provider) {
      ConnectionProvider.gmail => strings.connectGmail,
      ConnectionProvider.outlook => strings.connectOutlook,
      _ => strings.reviewAccess,
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            scope.label(isPt: strings.isPt),
            style: HorizonteTokens.displayStyle(fontSize: 22),
          ),
          const SizedBox(height: 6),
          Text(
            scope.description(isPt: strings.isPt),
            style: const TextStyle(
              color: HorizonteTokens.muted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          PrivacyCurtain(
            obscured: true,
            label: strings.minimalScopeNote,
            child: Container(
              height: 52,
              color: HorizonteTokens.bg,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: ValueKey<String>('conn_connect_${connection.provider.name}'),
            onPressed: isBusy ? null : onConnect,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copper,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(connectLabel),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: ValueKey<String>('conn_deny_${connection.provider.name}'),
            onPressed: isBusy ? null : onDeny,
            style: OutlinedButton.styleFrom(
              foregroundColor: HorizonteTokens.muted,
              side: const BorderSide(color: HorizonteTokens.divider),
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(strings.denyAccess),
          ),
        ],
      ),
    );
  }
}

/// 08-03 Google Drive single-file picker card.
class DrivePickerSection extends StatelessWidget {
  const DrivePickerSection({
    super.key,
    required this.connection,
    required this.availableFiles,
    required this.pickerOpen,
    required this.strings,
    required this.onOpenPicker,
    required this.onPickFile,
    required this.onClosePicker,
  });

  final ExternalConnection connection;
  final List<DriveFileEntry> availableFiles;
  final bool pickerOpen;
  final ConnectionsStrings strings;
  final VoidCallback onOpenPicker;
  final ValueChanged<DriveFileEntry> onPickFile;
  final VoidCallback onClosePicker;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.selectFile,
            style: HorizonteTokens.displayStyle(fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            strings.onlyLinkReference,
            style: const TextStyle(color: HorizonteTokens.muted, fontSize: 13),
          ),
          if (connection.linkedDriveFiles.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              strings.linkedFilesTitle,
              style: const TextStyle(
                color: HorizonteTokens.copper,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            for (final file in connection.linkedDriveFiles)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.insert_drive_file_outlined,
                      size: 16,
                      color: HorizonteTokens.ivory,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        file.name,
                        style: const TextStyle(
                          color: HorizonteTokens.ivory,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          if (pickerOpen) ...[
            Material(
              color: Colors.transparent,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final file in availableFiles)
                    ListTile(
                      key: ValueKey<String>('drive_file_${file.id}'),
                      contentPadding: EdgeInsets.zero,
                      minVerticalPadding: 12,
                      leading: const Icon(
                        Icons.description_outlined,
                        color: HorizonteTokens.copper,
                      ),
                      title: Text(
                        file.name,
                        style: const TextStyle(color: HorizonteTokens.ivory),
                      ),
                      subtitle: Text(
                        file.modifiedLabel,
                        style: const TextStyle(
                          color: HorizonteTokens.muted,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () => onPickFile(file),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: onClosePicker,
              style: TextButton.styleFrom(
                foregroundColor: HorizonteTokens.muted,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(strings.cancel),
            ),
          ] else
            OutlinedButton.icon(
              key: const ValueKey<String>('drive_open_picker_btn'),
              onPressed: onOpenPicker,
              style: OutlinedButton.styleFrom(
                foregroundColor: HorizonteTokens.ivory,
                side: const BorderSide(color: HorizonteTokens.divider),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: Text(strings.openPicker),
            ),
        ],
      ),
    );
  }
}

/// 08-04 GitHub scoped repository selector (using `InkCheckmark`).
class GithubRepoSelectorSection extends StatelessWidget {
  const GithubRepoSelectorSection({
    super.key,
    required this.repositories,
    required this.strings,
    required this.onToggleRepo,
  });

  final List<GithubRepositoryOption> repositories;
  final ConnectionsStrings strings;
  final ValueChanged<String> onToggleRepo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.selectedRepos,
            style: HorizonteTokens.displayStyle(fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            strings.noSourceCode,
            style: const TextStyle(color: HorizonteTokens.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          for (final repo in repositories)
            InkWell(
              key: ValueKey<String>('github_repo_${repo.id}'),
              onTap: () => onToggleRepo(repo.id),
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(
                  children: [
                    InkCheckmark(
                      checked: repo.selected,
                      onTap: () => onToggleRepo(repo.id),
                      size: 24,
                      semanticLabel: repo.fullName,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            repo.fullName,
                            style: const TextStyle(
                              color: HorizonteTokens.ivory,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${repo.openIssuesCount} issues • ${repo.openPrsCount} PRs',
                            style: const TextStyle(
                              color: HorizonteTokens.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 08-10 Google Agenda isolated read-only access switch.
class GoogleCalendarSwitchSection extends StatelessWidget {
  const GoogleCalendarSwitchSection({
    super.key,
    required this.connection,
    required this.strings,
    required this.onToggle,
  });

  final ExternalConnection connection;
  final ConnectionsStrings strings;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.linkedCalendar,
            style: HorizonteTokens.displayStyle(fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            strings.readOnlyLabel,
            style: const TextStyle(color: HorizonteTokens.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: Material(
              color: Colors.transparent,
              child: SwitchListTile(
                key: const ValueKey<String>('calendar_readonly_switch'),
                contentPadding: EdgeInsets.zero,
                activeThumbColor: HorizonteTokens.copper,
                title: Text(
                  strings.calendarSwitchLabel,
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 14,
                  ),
                ),
                value: connection.calendarReadOnlyEnabled,
                onChanged: onToggle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 08-07 Desconectar confirmation panel (*Fecho* using `LockLatch`).
class DisconnectConfirmPanel extends StatelessWidget {
  const DisconnectConfirmPanel({
    super.key,
    required this.connection,
    required this.strings,
    required this.onConfirmDisconnect,
    required this.onCancel,
  });

  final ExternalConnection connection;
  final ConnectionsStrings strings;
  final VoidCallback onConfirmDisconnect;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('conn_disconnect_panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HorizonteTokens.copper),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: LockLatch(
              locked: !connection.isConnected,
              lockedLabel: strings.disconnectedState,
              unlockedLabel: strings.connectedState,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            strings.disconnectTitle(connection.provider),
            textAlign: TextAlign.center,
            style: HorizonteTokens.displayStyle(fontSize: 20),
          ),
          const SizedBox(height: 8),
          Text(
            '• ${strings.clearLocalCache}\n• ${strings.keepConfirmedTasks}',
            style: const TextStyle(
              color: HorizonteTokens.muted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey<String>('conn_confirm_disconnect_btn'),
            onPressed: onConfirmDisconnect,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copper,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(strings.disconnectAction(connection.provider)),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onCancel,
            style: TextButton.styleFrom(
              foregroundColor: HorizonteTokens.muted,
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(strings.cancel),
          ),
        ],
      ),
    );
  }
}

/// 08-09 External item card with PrivacyCurtain and explicit task proposal CTA.
class ExternalItemCard extends StatelessWidget {
  const ExternalItemCard({
    super.key,
    required this.item,
    required this.readAuthorized,
    required this.strings,
    required this.onProposeTask,
  });

  final ExternalItem item;
  final bool readAuthorized;
  final ConnectionsStrings strings;
  final VoidCallback onProposeTask;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey<String>('ext_item_${item.ref.remoteId}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HorizonteTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.isRemoved
              ? HorizonteTokens.copperSoft
              : HorizonteTokens.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.title,
            style: const TextStyle(
              color: HorizonteTokens.ivory,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.subtitle,
            style: const TextStyle(color: HorizonteTokens.muted, fontSize: 12),
          ),
          if (item.privatePreview != null) ...[
            const SizedBox(height: 10),
            PrivacyCurtain(
              obscured: !readAuthorized,
              label: strings.privacyCurtainLabel,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: HorizonteTokens.bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  item.privatePreview!,
                  style: const TextStyle(
                    color: HorizonteTokens.ivory,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
          if (item.isRemoved) ...[
            const SizedBox(height: 8),
            Text(
              strings.itemRemovedBadge,
              style: const TextStyle(
                color: HorizonteTokens.copperSoft,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else if (item.isDuplicate) ...[
            const SizedBox(height: 8),
            Text(
              strings.duplicateBadge,
              style: const TextStyle(
                color: HorizonteTokens.copper,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          OutlinedButton(
            key: ValueKey<String>('ext_item_propose_${item.ref.remoteId}'),
            onPressed: item.isRemoved ? null : onProposeTask,
            style: OutlinedButton.styleFrom(
              foregroundColor: HorizonteTokens.ivory,
              side: const BorderSide(color: HorizonteTokens.divider),
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(strings.proposeTask),
          ),
        ],
      ),
    );
  }
}

/// 08-09 Task proposal review card (*Papel de bolso*).
class TaskProposalReviewCard extends StatelessWidget {
  const TaskProposalReviewCard({
    super.key,
    required this.proposal,
    required this.strings,
    required this.onConfirm,
    required this.onDismiss,
  });

  final ExternalTaskProposal proposal;
  final ConnectionsStrings strings;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('conn_proposal_review'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HorizonteTokens.sheetBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HorizonteTokens.copper),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings.proposalSheetTitle,
            style: HorizonteTokens.displayStyle(fontSize: 20),
          ),
          const SizedBox(height: 6),
          Text(
            proposal.title,
            style: const TextStyle(
              color: HorizonteTokens.ivory,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${proposal.sourceLabel} • ${strings.proposalReviewHint}',
            style: const TextStyle(color: HorizonteTokens.muted, fontSize: 12),
          ),
          if (proposal.isDuplicate) ...[
            const SizedBox(height: 8),
            Text(
              strings.duplicateBadge,
              style: const TextStyle(
                color: HorizonteTokens.copperSoft,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey<String>('conn_proposal_cancel_btn'),
                  onPressed: onDismiss,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: HorizonteTokens.muted,
                    side: const BorderSide(color: HorizonteTokens.divider),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(strings.cancel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const ValueKey<String>('conn_proposal_confirm_btn'),
                  onPressed: proposal.isDuplicate ? null : onConfirm,
                  style: FilledButton.styleFrom(
                    backgroundColor: HorizonteTokens.copper,
                    foregroundColor: HorizonteTokens.inkDark,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(strings.confirmTask),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
