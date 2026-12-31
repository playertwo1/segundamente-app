import 'package:flutter/material.dart';
import 'package:memex/ui/agent_activity/view_models/agent_activity_viewmodel.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/memex_brand_title.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// "Atividade em segundo plano" (reference 18, Horizonte 09-01): what the
/// agents are doing and what failed, as an open AMOLED list with thin dividers,
/// Gelasio display title, copper accents and observable [EventTrailIndicator].
class AgentActivityScreen extends StatefulWidget {
  const AgentActivityScreen({
    super.key,
    required this.viewModel,
    this.onBackToTimeline,
  });

  final AgentActivityViewModel viewModel;

  /// Action of the empty state; defaults to popping the screen.
  final VoidCallback? onBackToTimeline;

  @override
  State<AgentActivityScreen> createState() => _AgentActivityScreenState();
}

class _AgentActivityScreenState extends State<AgentActivityScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final empty = !vm.loading && vm.isEmpty && !vm.loadFailed;
        final title = empty ? l10n.activityMenu : l10n.activityHeading;
        final subtitle =
            empty || vm.updatedAt == null ? null : l10n.activityUpdatedNow;

        return Scaffold(
          backgroundColor: HorizonteTokens.bg,
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          tooltip: l10n.lockBack,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: const Icon(
                            Icons.arrow_back,
                            size: 24,
                            color: HorizonteTokens.ivory,
                          ),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 56),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: MemexBrandTitle(),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: HorizonteTokens.displayStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w400,
                            color: HorizonteTokens.ivory,
                            height: 1.15,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 15,
                              color: HorizonteTokens.muted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: vm.loading
                      ? Center(
                          child: CircularProgressIndicator(
                            value: disableAnimations ? 0.75 : null,
                            color: HorizonteTokens.copper,
                          ),
                        )
                      : RefreshIndicator(
                          color: HorizonteTokens.copper,
                          backgroundColor: HorizonteTokens.surface,
                          onRefresh: vm.load,
                          child: _content(vm, disableAnimations),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content(AgentActivityViewModel vm, bool disableAnimations) {
    final l10n = UserStorage.l10n;
    if (vm.loadFailed) {
      return ListView(
        children: [
          const SizedBox(height: 48),
          Center(
            child: Text(
              l10n.activityLoadFailed,
              style: const TextStyle(color: HorizonteTokens.muted),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: HorizonteTokens.copper,
              ),
              onPressed: vm.load,
              child: Text(
                l10n.retry,
                style: const TextStyle(
                  color: HorizonteTokens.copper,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (vm.isEmpty) return _empty();
    final now = vm.now;
    return ListView(
      children: [
        const Divider(height: 1, color: HorizonteTokens.divider),
        for (final item in vm.running)
          _ActivityRow(
            item: item,
            now: now,
            disableAnimations: disableAnimations,
          ),
        for (final item in vm.failed)
          _ActivityRow(
            item: item,
            now: now,
            disableAnimations: disableAnimations,
          ),
      ],
    );
  }

  Widget _empty() {
    final l10n = UserStorage.l10n;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const Divider(height: 1, color: HorizonteTokens.divider),
        const SizedBox(height: 56),
        const Icon(
          Icons.inbox_outlined,
          size: 72,
          color: HorizonteTokens.ivory,
        ),
        const SizedBox(height: 24),
        Text(
          l10n.activityEmptyTitle,
          textAlign: TextAlign.center,
          style: HorizonteTokens.displayStyle(
            fontSize: 24,
            fontWeight: FontWeight.w400,
            color: HorizonteTokens.ivory,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.activityEmptyBody,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            height: 1.4,
            color: HorizonteTokens.muted,
          ),
        ),
        const SizedBox(height: 32),
        const Divider(height: 1, color: HorizonteTokens.divider),
        EditorialRow(
          title: l10n.activityBackToTimeline,
          titleColor: HorizonteTokens.ivory,
          trailing: const Icon(
            Icons.chevron_right,
            color: HorizonteTokens.copper,
          ),
          onTap:
              widget.onBackToTimeline ?? () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.item,
    required this.now,
    required this.disableAnimations,
  });

  final ActivityItem item;
  final DateTime now;
  final bool disableAnimations;

  static String _title(String type) {
    final l10n = UserStorage.l10n;
    if (type == 'add_task') return l10n.activityTaskAddRecord;
    if (type == 'super_agent_chat_turn_task') return l10n.activityTaskChat;
    if (type == 'comment_agent_task' || type == 'reprocess_comments_task') {
      return l10n.activityTaskComment;
    }
    if (type.startsWith('character_')) return l10n.activityTaskCharacter;
    return l10n.activityTaskOther;
  }

  static String _elapsed(Duration d) {
    if (d.inSeconds < 60) return '${d.inSeconds < 0 ? 0 : d.inSeconds} s';
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    return '${d.inHours} h';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final isPt = l10n.localeName.toLowerCase().startsWith('pt');
    final failed = item.kind == ActivityKind.failed;
    final elapsed = item.elapsed(now);
    final detail = failed
        ? l10n.activityFailedBody
        : [
            if (item.retryCount > 0)
              l10n.activityRetryProgress(item.retryCount, item.maxRetries),
            if (elapsed != null) l10n.activityStartedAgo(_elapsed(elapsed)),
          ].join(' · ');
    final trailStages = failed
        ? (isPt
            ? const ['Na fila', 'Executando', 'Falhou']
            : const ['Queued', 'Running', 'Failed'])
        : (isPt
            ? const ['Na fila', 'Executando', 'Concluída']
            : const ['Queued', 'Running', 'Done']);
    final trailIndex = failed ? 2 : 1;

    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: HorizonteTokens.divider)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 32,
            height: 32,
            child: failed
                ? const Icon(
                    Icons.warning_amber_rounded,
                    color: HorizonteTokens.copper,
                    size: 28,
                  )
                : Padding(
                    padding: const EdgeInsets.all(4),
                    child: CircularProgressIndicator(
                      value: disableAnimations ? 0.65 : null,
                      strokeWidth: 2,
                      color: HorizonteTokens.copper,
                    ),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (failed
                          ? l10n.activitySectionFailed
                          : l10n.activitySectionRunning)
                      .toUpperCase(),
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 1,
                    color:
                        failed ? HorizonteTokens.copper : HorizonteTokens.muted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _title(item.type),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: HorizonteTokens.ivory,
                  ),
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 14,
                      color: HorizonteTokens.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                EventTrailIndicator(
                  stages: trailStages,
                  activeIndex: trailIndex,
                  activeColor: HorizonteTokens.copper,
                  inactiveColor: HorizonteTokens.divider,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
