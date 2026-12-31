import 'package:flutter/material.dart';
import 'package:memex/domain/models/report_memory.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/ui/revisions/view_models/report_revisions_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

class ReportRevisionsScreen extends StatefulWidget {
  const ReportRevisionsScreen({super.key, required this.viewModel});

  final ReportRevisionsViewModel viewModel;

  @override
  State<ReportRevisionsScreen> createState() => _ReportRevisionsScreenState();
}

class _ReportRevisionsScreenState extends State<ReportRevisionsScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(
              l10n.reportRevisionsTitle,
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
            backgroundColor: AppColors.background,
            surfaceTintColor: AppColors.background,
            elevation: 0,
            leading: const AppBackButton(),
          ),
          body: vm.isLoading && vm.revisions.isEmpty
              ? const Center(child: AgentLogoLoading())
              : RefreshIndicator(
                  onRefresh: vm.load,
                  child: vm.loadFailed && vm.revisions.isEmpty
                      ? EditorialStateView(
                          message: l10n.reportRevisionsLoadFailed,
                          actionLabel: l10n.retry,
                          onAction: vm.load,
                          scrollable: true,
                        )
                      : vm.revisions.isEmpty
                          ? EditorialStateView(
                              message: l10n.reportRevisionsEmpty,
                              messageKey:
                                  const ValueKey('report_revisions_empty'),
                              scrollable: true,
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              itemCount: vm.revisions.length,
                              separatorBuilder: (_, __) => const Divider(
                                color: AppColors.divider,
                                height: 24,
                              ),
                              itemBuilder: (context, index) {
                                final rev = vm.revisions[index];
                                final itemLabel = vm.itemLabels[rev.itemId];
                                return _RevisionTile(
                                  revision: rev,
                                  itemLabel: itemLabel,
                                  index: index,
                                );
                              },
                            ),
                ),
        );
      },
    );
  }
}

class _RevisionTile extends StatelessWidget {
  const _RevisionTile({
    required this.revision,
    required this.itemLabel,
    required this.index,
  });

  final ReportRevision revision;
  final String? itemLabel;
  final int index;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final fieldLabel = switch (revision.field) {
      'text' => l10n.reportRevisionFieldText,
      'status' => l10n.reportRevisionFieldStatus,
      _ => revision.field,
    };

    return Container(
      key: ValueKey('revision_tile_${revision.itemId}_$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Text(
                    fieldLabel,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (revision.at.isNotEmpty)
                  Text(
                    _formatDate(revision.at),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
          if (itemLabel != null && itemLabel!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              itemLabel!,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 104),
            child: BeforeAfterSplit(
              key: ValueKey('revision_split_${revision.itemId}_$index'),
              before: revision.before,
              after: revision.after,
              beforeLabel:
                  l10n.localeName.startsWith('pt') ? 'Antes' : 'Before',
              afterLabel: l10n.localeName.startsWith('pt') ? 'Depois' : 'After',
            ),
          ),
          if (revision.reason.isNotEmpty &&
              revision.reason != 'não informado') ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.reportRevisionReasonLabel}: ',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Expanded(
                  child: Text(
                    revision.reason,
                    key: ValueKey('revision_reason_${revision.itemId}_$index'),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      String pad(int n) => n.toString().padLeft(2, '0');
      return '${pad(dt.day)}/${pad(dt.month)}/${dt.year} ${pad(dt.hour)}:${pad(dt.minute)}';
    } catch (_) {
      return iso;
    }
  }
}
