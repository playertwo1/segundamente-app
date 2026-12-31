import 'dart:async';
import 'package:memex/ui/core/themes/app_colors.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/domain/models/knowledge_insight_card.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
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

  /// Returns whether the insight was removed.
  Future<bool> _onDeleteCard(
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
    if (confirmed != true) return false;
    try {
      await vm.deleteCard(item);
      if (mounted) {
        ToastHelper.showSuccess(context, UserStorage.l10n.insightCardDeleted);
      }
      return true;
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.deleteFailedShort(e.toString()),
        );
      }
      return false;
    }
  }

  Future<void> _openDetail(InsightViewModel vm, KnowledgeInsightCard item) {
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => InsightDetailPage(
          id: item.id,
          pinned: item.isPinned,
          onTogglePin: () async {
            final current =
                vm.insights?.where((card) => card.id == item.id).firstOrNull;
            if (current == null) return item.isPinned;
            await vm.togglePin(current);
            return vm.insights
                    ?.where((card) => card.id == item.id)
                    .firstOrNull
                    ?.isPinned ??
                current.isPinned;
          },
          onDelete: () => _onDeleteCard(vm, item),
        ),
      ),
    );
  }

  /// What the insight rests on, always in words. The sample size is left out
  /// when it is unknown: zero would read as "no evidence".
  String _basis(KnowledgeInsightCard item) => [
        if (item.relatedFactIds.isNotEmpty)
          UserStorage.l10n.insightBasedOn(item.relatedFactIds.length),
        if (item.createdAt > 0)
          DateFormat('dd/MM').format(
            DateTime.fromMillisecondsSinceEpoch(item.createdAt * 1000),
          ),
      ].join(', ');

  String _titleOf(KnowledgeInsightCard item) {
    final title = item.title?.trim() ?? '';
    return title.isEmpty ? UserStorage.l10n.knowledgeInsight : title;
  }

  /// The first insight, whole, with its chart.
  Widget _buildLead(InsightViewModel vm, KnowledgeInsightCard item) {
    final basis = _basis(item);
    // The summary card already prints the text itself.
    final insight = item.widgetTemplate?.startsWith('summary_card') ?? false
        ? ''
        : item.insight?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildItemCard(vm, item, onTap: () => _openDetail(vm, item)),
        // Charts draw the numbers; the conclusion is told in words.
        if (insight.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              insight,
              style: const TextStyle(
                fontSize: 16,
                height: 1.45,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        Row(
          children: [
            Expanded(child: _buildBasis(item, basis)),
            _buildMoreButton(vm, item),
          ],
        ),
        _buildActions(vm, item),
      ],
    );
  }

  /// Every other insight is an open line: the conclusion, a bit of the text
  /// and the sample behind it.
  Widget _buildRow(InsightViewModel vm, KnowledgeInsightCard item) {
    final insight = item.insight?.trim() ?? '';
    final basis = _basis(item);
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  child: InkWell(
                    key: ValueKey('insight_card_tap_${item.id}'),
                    onTap: () => _openDetail(vm, item),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 72),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      alignment: AlignmentDirectional.centerStart,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _titleOf(item),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (insight.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              insight,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                          if (basis.isNotEmpty || item.isPinned) ...[
                            const SizedBox(height: 4),
                            _buildBasis(item, basis),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _buildMoreButton(vm, item),
            ],
          ),
          _buildActions(vm, item),
        ],
      ),
    );
  }

  Widget _buildBasis(KnowledgeInsightCard item, String basis) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.isPinned) ...[
          Icon(
            Icons.push_pin,
            size: 14,
            color: AppColors.primary,
            semanticLabel: UserStorage.l10n.pinnedStyle,
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            basis,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMoreButton(InsightViewModel vm, KnowledgeInsightCard item) {
    final open = vm.activeCardId == item.id;
    return Semantics(
      expanded: open,
      child: IconButton(
        key: ValueKey('insight_more_${item.id}'),
        tooltip: UserStorage.l10n.moreActions,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.more_horiz, color: AppColors.textSecondary),
        onPressed: () => vm.setActiveCardId(open ? null : item.id),
      ),
    );
  }

  Widget _buildActions(InsightViewModel vm, KnowledgeInsightCard item) {
    final l10n = UserStorage.l10n;
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.textPrimary,
      minimumSize: const Size(48, 48),
    );
    return EditorialReveal(
      open: vm.activeCardId == item.id,
      child: Wrap(
        children: [
          TextButton(
            style: style,
            onPressed: vm.pinningIds.contains(item.id)
                ? null
                : () => _onTogglePin(vm, item),
            child: Text(item.isPinned ? l10n.insightUnpin : l10n.insightPin),
          ),
          TextButton(
            style: style,
            onPressed: () {
              vm.setActiveCardId(null);
              vm.setReordering(true);
            },
            child: Text(l10n.reorderInsights),
          ),
          TextButton(
            style: style,
            onPressed: vm.isDeleting ? null : () => _onDeleteCard(vm, item),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
  }

  Widget _buildListItem(InsightViewModel vm, int index) {
    if (vm.isLoading && (vm.insights?.isEmpty ?? true)) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (vm.errorMessage case final message?) {
      return EditorialStateView(
        message: message,
        actionLabel: UserStorage.l10n.reload,
        onAction: vm.loadData,
      );
    }
    final insights = vm.insights;
    if (insights == null || insights.isEmpty) return _buildEmpty();
    final item = insights[index];
    return GestureDetector(
      key: ValueKey('insight_card_actions_${item.id}'),
      // A shortcut only: "More actions" does the same with a tap.
      excludeFromSemantics: true,
      onLongPress: () => vm.setActiveCardId(item.id),
      child: Padding(
        padding: EdgeInsets.only(bottom: index == 0 ? 12 : 0),
        child: index == 0 ? _buildLead(vm, item) : _buildRow(vm, item),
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
        final trimmedTitle = item.title?.trim() ?? '';
        final cardLabel = trimmedTitle.isNotEmpty
            ? trimmedTitle
            : UserStorage.l10n.knowledgeInsight;
        return Semantics(
          button: onTap != null,
          label: cardLabel,
          child: GestureDetector(
            key: ValueKey('insight_card_tap_${item.id}'),
            onTap: onTap,
            child: widget,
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
        final hasInsights = vm.insights?.isNotEmpty ?? false;
        final content = Column(
          children: [
            Expanded(
              child: vm.isReordering
                  ? _buildReorderList(vm)
                  : RefreshIndicator(
                      onRefresh: vm.loadData,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: vm.errorMessage == null && hasInsights
                            ? vm.insights!.length
                            : 1,
                        itemBuilder: (context, index) =>
                            _buildListItem(vm, index),
                      ),
                    ),
            ),
            if (!vm.isReordering &&
                !vm.isLoading &&
                vm.errorMessage == null &&
                hasInsights)
              Container(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.divider)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                child: _buildAnalyzeLine(),
              ),
          ],
        );
        if (widget.isEmbedded) return content;
        return EditorialScaffold(
          title: UserStorage.l10n.insightsTitle,
          body: content,
        );
      },
    );
  }

  Widget _buildReorderList(InsightViewModel vm) {
    return ReorderableListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      onReorderItem: vm.moveItem,
      header: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: TextButton.icon(
          onPressed: () => _saveSortOrder(vm),
          icon: const Icon(Icons.check),
          label: Text(UserStorage.l10n.completeSort),
        ),
      ),
      children: [
        for (final item in vm.insights ?? const <KnowledgeInsightCard>[])
          ListTile(
            key: ValueKey(item.id),
            contentPadding: EdgeInsets.zero,
            minTileHeight: 60,
            title: Text(
              _titleOf(item),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(
              Icons.drag_handle,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _buildAnalyzing() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        HorizonteOrbitMark(isActive: widget.viewModel.analyzing),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            UserStorage.l10n.insightAnalyzing,
            style: const TextStyle(
              fontSize: 15,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// One line at the end of the screen: how the last analysis went and the way
  /// to ask for another.
  Widget _buildAnalyzeLine() {
    if (widget.viewModel.analyzing) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: _buildAnalyzing(),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: _runLines(TextAlign.start),
          ),
        ),
        _buildAnalyzeButton(),
      ],
    );
  }

  Widget _buildAnalyzeButton() => TextButton(
        key: const ValueKey('insight_analyze_now'),
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: widget.viewModel.analyzeNow,
        child: Text(UserStorage.l10n.insightAnalyzeNow),
      );

  List<Widget> _runLines(TextAlign align) => [
        if (_runMessage() case final message?) ...[
          if (_runStateLabel(context) case final label?) label,
          Text(
            message,
            key: const ValueKey('insight_last_run'),
            textAlign: align,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (_buildRecorderTrail(context) case final trail?) ...[
          const SizedBox(height: 8),
          trail,
        ],
      ];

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

  /// Explicit status distinguishing no sample, awaiting model, outdated,
  /// and error states (never showing zero as unavailable).
  Widget? _runStateLabel(BuildContext context) {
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
    return Text(
      label,
      key: ValueKey<String>(keyName),
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: color,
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

  Widget _buildEmpty() {
    final l10n = UserStorage.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.insightEmptyTitle,
            style: HorizonteTokens.displayStyle(fontSize: 25, height: 1.2),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.insightEmptyBody,
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          ..._runLines(TextAlign.start),
          const SizedBox(height: 8),
          if (widget.viewModel.analyzing)
            _buildAnalyzing()
          else
            // Pulls the label back to the text margin.
            Transform.translate(
              offset: const Offset(-12, 0),
              child: _buildAnalyzeButton(),
            ),
        ],
      ),
    );
  }
}
