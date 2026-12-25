import 'dart:async';
import 'package:memex/ui/core/themes/app_colors.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/domain/models/knowledge_insight_card.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/event_trail_indicator.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'insight_detail_page.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/ui/core/cards/native_widget_factory.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/utils/user_storage.dart';

/// Insight screen - global knowledge analytics. Receives [viewModel] from parent (Compass-style).
class InsightScreen extends StatefulWidget {
  final InsightViewModel viewModel;
  final bool isEmbedded;
  final EngineRunRecorder? runRecorder;

  const InsightScreen({
    super.key,
    required this.viewModel,
    this.isEmbedded = false,
    this.runRecorder,
  });

  @override
  State<InsightScreen> createState() => _InsightScreenState();
}

class _InsightScreenState extends State<InsightScreen> {
  Future<void> _onTogglePin(
    InsightViewModel vm,
    KnowledgeInsightCard item,
  ) async {
    try {
      await vm.togglePin(item);
      if (mounted) {
        ToastHelper.showSuccess(
          context,
          item.isPinned
              ? UserStorage.l10n.unpinned
              : UserStorage.l10n.pinnedStyle,
        );
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.operationFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _saveSortOrder(InsightViewModel vm) async {
    try {
      await vm.saveSortOrder();
      if (mounted) {
        ToastHelper.showSuccess(context, UserStorage.l10n.sortUpdated);
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.sortSaveFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _onDeleteCard(
    InsightViewModel vm,
    KnowledgeInsightCard item,
  ) async {
    final l10n = UserStorage.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(l10n.confirmDelete),
        content: Text(l10n.confirmDeleteCardMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('insight_confirm_delete'),
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await vm.deleteCard(item);
      if (mounted) {
        ToastHelper.showSuccess(context, UserStorage.l10n.insightCardDeleted);
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.deleteFailedShort(e.toString()),
        );
      }
    }
  }

  Widget _buildPinButton(InsightViewModel vm, KnowledgeInsightCard item) {
    final isPinning = vm.pinningIds.contains(item.id);
    return IconButton(
      tooltip: item.isPinned
          ? UserStorage.l10n.unpinned
          : UserStorage.l10n.pinnedStyle,
      onPressed: isPinning ? null : () => _onTogglePin(vm, item),
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: isPinning
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor:
                    AlwaysStoppedAnimation<Color>(AppColors.textPrimary),
              ),
            )
          : Icon(
              item.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              size: 20,
              color:
                  item.isPinned ? AppColors.primary : AppColors.textSecondary,
            ),
    );
  }

  Widget _buildActionOverlay(InsightViewModel vm, KnowledgeInsightCard item) {
    return Positioned.fill(
      child: Semantics(
        button: true,
        label: UserStorage.l10n.dismissInsightActions,
        child: GestureDetector(
          key: ValueKey('insight_action_overlay_${item.id}'),
          onTap: () => vm.setActiveCardId(null),
          child: Container(
            color: Colors.black.withValues(alpha: 0.6),
            child: Stack(
              children: [
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 140,
                        child: TextButton.icon(
                          onPressed: () {
                            vm.setActiveCardId(null);
                            vm.setReordering(true);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            minimumSize: const Size(140, 56),
                          ),
                          icon: const Icon(Icons.swap_vert_outlined),
                          label: Text(UserStorage.l10n.reorderInsights),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 140,
                        child: TextButton.icon(
                          onPressed: vm.isDeleting
                              ? null
                              : () => _onDeleteCard(vm, item),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            minimumSize: const Size(140, 56),
                          ),
                          icon: vm.isDeleting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.textPrimary,
                                  ),
                                )
                              : const Icon(Icons.delete_outline),
                          label: Text(UserStorage.l10n.delete),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    tooltip: UserStorage.l10n.cancel,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => vm.setActiveCardId(null),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _insightListHeaderCount(InsightViewModel vm) {
    var count = 0;
    if (widget.isEmbedded) count += 1;
    if (!widget.isEmbedded || vm.isReordering) count += 2;
    return count;
  }

  int _insightListItemCount(InsightViewModel vm) {
    final headerCount = _insightListHeaderCount(vm);
    if (vm.isLoading || vm.errorMessage != null) return headerCount + 1;
    final insights = vm.insights;
    if (insights == null || insights.isEmpty) return headerCount + 1;
    return headerCount + insights.length;
  }

  Widget _buildInsightListItem(
    BuildContext context,
    InsightViewModel vm,
    int index,
  ) {
    final headerCount = _insightListHeaderCount(vm);
    var cursor = 0;
    if (widget.isEmbedded) {
      if (index == cursor) return const SizedBox(height: 16);
      cursor += 1;
    }
    if (!widget.isEmbedded || vm.isReordering) {
      if (index == cursor) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (!widget.isEmbedded)
              Text(
                UserStorage.l10n.knowledgeInsight,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              )
            else if (vm.isReordering)
              const Spacer(),
            if (vm.isReordering)
              TextButton.icon(
                onPressed: () => _saveSortOrder(vm),
                icon: const Icon(Icons.check),
                label: Text(UserStorage.l10n.completeSort),
              ),
          ],
        );
      }
      cursor += 1;
      if (index == cursor) return const SizedBox(height: 16);
      cursor += 1;
    }

    if (vm.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (vm.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              Text(
                vm.errorMessage!,
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textTertiary),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => vm.loadData(),
                child: Text(UserStorage.l10n.reload),
              ),
            ],
          ),
        ),
      );
    }
    final insights = vm.insights;
    if (insights == null || insights.isEmpty) {
      return _buildPreviewCards();
    }
    final item = insights[index - headerCount];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Semantics(
        label: item.title,
        hint: UserStorage.l10n.insightCardLongPressHint,
        onLongPress: () => vm.setActiveCardId(item.id),
        child: GestureDetector(
          key: ValueKey('insight_card_container_${item.id}'),
          onLongPress: () => vm.setActiveCardId(item.id),
          child: Stack(
            children: [
              _buildItemCard(
                vm,
                item,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          InsightDetailPage.insight(insightId: item.id),
                    ),
                  );
                },
              ),
              Positioned(top: 8, right: 8, child: _buildPinButton(vm, item)),
              if (vm.activeCardId == item.id) _buildActionOverlay(vm, item),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItemCard(
    InsightViewModel vm,
    KnowledgeInsightCard item, {
    VoidCallback? onTap,
  }) {
    if (item.widgetType == 'native' && item.widgetTemplate != null) {
      final widget = NativeWidgetFactory.build(
        item.widgetTemplate!,
        item.mergedWidgetData,
      );
      if (widget != null) {
        return Semantics(
          button: onTap != null,
          label: item.title,
          hint: onTap != null ? UserStorage.l10n.insightCardOpenHint : null,
          child: GestureDetector(
            key: ValueKey('insight_card_tap_${item.id}'),
            onTap: onTap,
            child: AbsorbPointer(absorbing: vm.isReordering, child: widget),
          ),
        );
      }
    }
    if (item.widgetType == 'html') {
      if (item.html.isEmpty) {
        if (vm.hasHtmlRenderFailed(item.id)) {
          return SizedBox(
            height: 160,
            child: Center(
              child: TextButton.icon(
                onPressed: () => vm.retryHtmlRendered(item),
                icon: const Icon(Icons.refresh),
                label: Text(UserStorage.l10n.reload),
              ),
            ),
          );
        }
        unawaited(vm.ensureHtmlRendered(item));
        return const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return HtmlWebViewCard(
        html: item.html,
        config: const HtmlWebViewConfig.timeline(),
        onContentTap: onTap,
        title: item.title,
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.runRecorder == null
        ? widget.viewModel
        : Listenable.merge([widget.viewModel, widget.runRecorder!]);
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final vm = widget.viewModel;
        return LayoutBuilder(
          builder: (context, constraints) {
            final content = Column(
              children: [
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: vm.loadData,
                    child: vm.isReordering
                        ? ReorderableListView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 72),
                            onReorderItem: (oldIndex, newIndex) =>
                                vm.moveItem(oldIndex, newIndex),
                            header: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (!widget.isEmbedded)
                                      Text(
                                        UserStorage.l10n.knowledgeInsight,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.textPrimary,
                                        ),
                                      )
                                    else
                                      const SizedBox.shrink(),
                                    TextButton.icon(
                                      onPressed: () => _saveSortOrder(vm),
                                      icon: const Icon(Icons.check),
                                      label:
                                          Text(UserStorage.l10n.completeSort),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                              ],
                            ),
                            children: (vm.insights ?? [])
                                .map(
                                  (item) => Container(
                                    key: ValueKey(item.id),
                                    margin: const EdgeInsets.only(bottom: 16),
                                    child: Stack(
                                      children: [
                                        _buildItemCard(vm, item),
                                        // Maybe drag handle?
                                        // ReorderableListView provides drag handle by default on long press or handle.
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 72),
                            itemCount: _insightListItemCount(vm),
                            itemBuilder: (context, index) =>
                                _buildInsightListItem(context, vm, index),
                          ),
                  ),
                ),
                if (!vm.isReordering &&
                    !vm.isLoading &&
                    vm.errorMessage == null &&
                    (vm.insights?.isNotEmpty ?? false))
                  _buildAnalyzeControl(),
              ],
            );

            // Wrap in Scaffold when not embedded
            final wrappedContent = widget.isEmbedded
                ? content
                : Scaffold(
                    backgroundColor: AppColors.background,
                    body: SafeArea(child: content),
                  );

            return wrappedContent;
          },
        );
      },
    );
  }

  /// The "analyze now" button (or its progress note) and the reason the last
  /// analysis gave; used on the empty state and in the pinned footer.
  Widget _buildAnalyzeControl() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Column(
        children: [
          if (widget.viewModel.analyzing)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  UserStorage.l10n.insightAnalyzing,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            )
          else
            OutlinedButton.icon(
              key: const ValueKey('insight_analyze_now'),
              onPressed: widget.viewModel.analyzeNow,
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: Text(UserStorage.l10n.insightAnalyzeNow),
            ),
          if (_runMessage() case final message?) ...[
            const SizedBox(height: 14),
            if (_runStateBadge(context) case final badge?) ...[
              badge,
              const SizedBox(height: 8),
            ],
            Text(
              message,
              key: const ValueKey('insight_last_run'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (_buildRecorderTrail(context) case final trail?) ...[
            const SizedBox(height: 14),
            trail,
          ],
        ],
      ),
    );
  }

  Widget? _buildRecorderTrail(BuildContext context) {
    final recorder = widget.runRecorder;
    if (recorder == null) return null;
    final run = recorder.latestForSource('insights') ?? recorder.latest;
    if (run == null) return null;
    final isPt = (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
        .toLowerCase()
        .startsWith('pt');
    final stages = isPt
        ? const ['Iniciado', 'Salvo', 'Aceito', 'Lido']
        : const ['Started', 'Saved', 'Accepted', 'Read'];
    final activeIndex = switch (run.stage) {
      EngineRunStage.scheduled => -1,
      EngineRunStage.started => 0,
      EngineRunStage.saved => 1,
      EngineRunStage.attempted ||
      EngineRunStage.blocked ||
      EngineRunStage.accepted ||
      EngineRunStage.opened =>
        2,
      EngineRunStage.read => 3,
    };
    return EventTrailIndicator(
      key: const ValueKey('insight_engine_run_trail'),
      stages: stages,
      activeIndex: activeIndex,
      activeColor: HorizonteTokens.copper,
      inactiveColor: HorizonteTokens.divider,
    );
  }

  /// Explicit status badge distinguishing no sample, awaiting model, outdated,
  /// and error states (never showing zero as unavailable).
  Widget? _runStateBadge(BuildContext context) {
    final run = widget.viewModel.lastRun;
    if (run == null || run.running) return null;
    final isPt = (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
        .toLowerCase()
        .startsWith('pt');

    final isStale = run.at != null &&
        DateTime.now().difference(run.at!) > const Duration(days: 7);

    final (String keyName, String label, Color color) = run.failed
        ? (
            'insight_state_error',
            isPt ? 'Erro na análise' : 'Analysis error',
            AppColors.danger
          )
        : switch (run.outcome) {
            InsightOutcome.tooFewRecords || InsightOutcome.noRecord => (
                'insight_state_no_sample',
                isPt ? 'Sem amostra suficiente' : 'Insufficient sample',
                HorizonteTokens.muted,
              ),
            InsightOutcome.noModel => (
                'insight_state_no_model',
                isPt ? 'Aguardando modelo' : 'Awaiting model',
                HorizonteTokens.copper,
              ),
            InsightOutcome.noPattern => (
                'insight_state_no_pattern',
                isPt ? 'Sem padrão observado' : 'No pattern observed',
                HorizonteTokens.muted,
              ),
            InsightOutcome.saved when isStale => (
                'insight_state_stale',
                isPt ? 'Desatualizado' : 'Outdated',
                HorizonteTokens.copper,
              ),
            _ => ('', '', Colors.transparent),
          };

    if (label.isEmpty) return null;
    return Container(
      key: ValueKey<String>(keyName),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// What the latest analysis decided, in words; null when none ran or one is
  /// still running.
  String? _runMessage() {
    final run = widget.viewModel.lastRun;
    if (run == null || run.running) return null;
    final l10n = UserStorage.l10n;
    final when =
        run.at == null ? '' : DateFormat('dd/MM HH:mm').format(run.at!);
    if (run.failed) return l10n.insightRunFailed(when);
    return switch (run.outcome) {
      InsightOutcome.noPattern => l10n.insightRunNoPattern(when, run.detail),
      InsightOutcome.tooFewRecords =>
        l10n.insightRunTooFew(when, run.detail, minRecordsForInsights),
      InsightOutcome.noModel => l10n.insightRunNoModel(when),
      InsightOutcome.noRecord => l10n.insightRunNoRecord(when),
      InsightOutcome.saved => l10n.insightRunSaved(when),
      null => null,
    };
  }

  /// Preview cards shown when the user has no real insights yet.
  /// Rendered with reduced opacity and a banner hint; non-interactive.
  Widget _buildPreviewCards() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 32, 0, 24),
      child: Column(
        children: [
          const Icon(
            Icons.auto_awesome_outlined,
            size: 24,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            UserStorage.l10n.insightEmptyTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            UserStorage.l10n.insightEmptyBody,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          _buildAnalyzeControl(),
        ],
      ),
    );
  }
}
