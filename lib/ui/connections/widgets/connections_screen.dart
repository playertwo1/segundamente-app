import 'package:flutter/material.dart';
import 'package:memex/domain/models/external_connection.dart';
import 'package:memex/ui/connections/connections_l10n.dart';
import 'package:memex/ui/connections/view_models/connections_viewmodel.dart';
import 'package:memex/ui/connections/widgets/connection_cards.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// V3-08 Progressive External Connections screen (08-01 through 08-10).
///
/// Renders the lateral index (08-08) and transitions smoothly into each
/// provider detail view, respecting `MediaQuery.disableAnimationsOf(context)`.
class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({
    super.key,
    required this.viewModel,
    this.strings,
  });

  final ConnectionsViewModel viewModel;
  final ConnectionsStrings? strings;

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  ConnectionsStrings get _strings =>
      widget.strings ?? ConnectionsStrings.current();

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final switchDuration =
        disableAnimations ? Duration.zero : HorizonteTokens.tabDuration;

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final selected = widget.viewModel.selectedConnection;
        final strings = _strings;

        return Scaffold(
          backgroundColor: HorizonteTokens.bg,
          appBar: AppBar(
            backgroundColor: HorizonteTokens.bg,
            foregroundColor: HorizonteTokens.ivory,
            elevation: 0,
            leading: selected != null
                ? IconButton(
                    key: const ValueKey<String>('conn_back_btn'),
                    tooltip: strings.backToIndex,
                    icon: const Icon(Icons.arrow_back_rounded),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: widget.viewModel.clearSelection,
                  )
                : null,
            title: Text(
              selected != null
                  ? strings.providerName(selected.provider)
                  : strings.screenTitle,
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
          ),
          body: SafeArea(
            child: AnimatedSwitcher(
              duration: switchDuration,
              child: selected == null
                  ? _buildIndexView(strings)
                  : _buildDetailView(selected, strings),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIndexView(ConnectionsStrings strings) {
    final all = widget.viewModel.connections;
    final mail = all.where(
      (c) =>
          c.provider == ConnectionProvider.outlook ||
          c.provider == ConnectionProvider.gmail,
    );
    final filesCode = all.where(
      (c) =>
          c.provider == ConnectionProvider.googleDrive ||
          c.provider == ConnectionProvider.github,
    );
    final calendar = all.where(
      (c) => c.provider == ConnectionProvider.googleCalendar,
    );

    return ListView(
      key: const ValueKey<String>('conn_index_view'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _SectionLabel(label: strings.groupMail),
        const SizedBox(height: 8),
        for (final conn in mail) ...[
          ConnectionIndexTile(
            connection: conn,
            strings: strings,
            onTap: () => widget.viewModel.selectProvider(conn.provider),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        _SectionLabel(label: strings.groupFilesCode),
        const SizedBox(height: 8),
        for (final conn in filesCode) ...[
          ConnectionIndexTile(
            connection: conn,
            strings: strings,
            onTap: () => widget.viewModel.selectProvider(conn.provider),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        _SectionLabel(label: strings.groupCalendar),
        const SizedBox(height: 8),
        for (final conn in calendar) ...[
          ConnectionIndexTile(
            connection: conn,
            strings: strings,
            onTap: () => widget.viewModel.selectProvider(conn.provider),
          ),
          const SizedBox(height: 10),
        ],
        if (widget.viewModel.confirmedTasks.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: HorizonteTokens.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: HorizonteTokens.divider),
            ),
            child: Text(
              strings.preservedTasksCount(
                widget.viewModel.confirmedTasks.length,
              ),
              key: const ValueKey<String>('conn_preserved_tasks_banner'),
              style: const TextStyle(
                color: HorizonteTokens.copper,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailView(
    ExternalConnection conn,
    ConnectionsStrings strings,
  ) {
    final failureKind = widget.viewModel.lastFailureKind ?? conn.lastFailure;
    final proposal = widget.viewModel.pendingProposal;
    final isBusy = widget.viewModel.busyProvider == conn.provider;

    return ListView(
      key: ValueKey<String>('conn_detail_${conn.provider.name}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (failureKind != null) ...[
          ConnectionFailureBanner(
            kind: failureKind,
            strings: strings,
            onReviewAccess: () =>
                widget.viewModel.connect(conn.provider, grantConsent: true),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.viewModel.disconnectConfirmOpen) ...[
          DisconnectConfirmPanel(
            connection: conn,
            strings: strings,
            onConfirmDisconnect: () =>
                widget.viewModel.disconnect(conn.provider),
            onCancel: widget.viewModel.closeDisconnectConfirm,
          ),
          const SizedBox(height: 12),
        ] else if (conn.isConnected) ...[
          ConnectedAccountPanel(
            connection: conn,
            strings: strings,
            onRefresh: () => widget.viewModel.refreshItems(conn.provider),
            onToggleReadAuthorized: (enabled) => widget.viewModel
                .setReadAuthorized(conn.provider, enabled: enabled),
            onToggleAiExtraction: (enabled) => widget.viewModel
                .setAiExtractionEnabled(conn.provider, enabled: enabled),
            onRequestDisconnect: widget.viewModel.openDisconnectConfirm,
          ),
          const SizedBox(height: 12),
        ] else ...[
          MinimalScopeConnectCard(
            connection: conn,
            strings: strings,
            isBusy: isBusy,
            onConnect: () =>
                widget.viewModel.connect(conn.provider, grantConsent: true),
            onDeny: () =>
                widget.viewModel.connect(conn.provider, grantConsent: false),
          ),
          const SizedBox(height: 12),
        ],
        if (conn.provider == ConnectionProvider.googleDrive &&
            conn.isConnected) ...[
          DrivePickerSection(
            connection: conn,
            availableFiles: widget.viewModel.availableDriveFiles,
            pickerOpen: widget.viewModel.drivePickerOpen,
            strings: strings,
            onOpenPicker: widget.viewModel.openDrivePicker,
            onPickFile: widget.viewModel.linkDriveFile,
            onClosePicker: widget.viewModel.closeDrivePicker,
          ),
          const SizedBox(height: 12),
        ],
        if (conn.provider == ConnectionProvider.github && conn.isConnected) ...[
          GithubRepoSelectorSection(
            repositories: conn.githubRepositories,
            strings: strings,
            onToggleRepo: widget.viewModel.toggleGithubRepository,
          ),
          const SizedBox(height: 12),
        ],
        if (conn.provider == ConnectionProvider.googleCalendar) ...[
          GoogleCalendarSwitchSection(
            connection: conn,
            strings: strings,
            onToggle: widget.viewModel.toggleCalendarReadOnly,
          ),
          const SizedBox(height: 12),
        ],
        if (proposal != null) ...[
          TaskProposalReviewCard(
            proposal: proposal,
            strings: strings,
            onConfirm: widget.viewModel.confirmPendingProposal,
            onDismiss: widget.viewModel.dismissProposal,
          ),
          const SizedBox(height: 12),
        ],
        if (conn.isConnected && conn.recentItems.isNotEmpty) ...[
          for (final item in conn.recentItems) ...[
            ExternalItemCard(
              item: item,
              readAuthorized: conn.readAuthorized,
              strings: strings,
              onProposeTask: () => widget.viewModel.proposeTask(item),
            ),
            const SizedBox(height: 10),
          ],
        ],
        if (conn.localTasksPreserved > 0 && !conn.isConnected) ...[
          Container(
            key: const ValueKey<String>('conn_local_preserved_note'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: HorizonteTokens.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: HorizonteTokens.divider),
            ),
            child: Text(
              strings.preservedTasksCount(conn.localTasksPreserved),
              style: const TextStyle(
                color: HorizonteTokens.copper,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: HorizonteTokens.muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
    );
  }
}
