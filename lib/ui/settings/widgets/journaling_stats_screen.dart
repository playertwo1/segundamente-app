import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/settings/view_models/journaling_stats_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

/// Calm editorial screen showing personal journaling streaks, active days,
/// writing volume, activity trend, entry format mix, and top tags.
class JournalingStatsScreen extends StatefulWidget {
  const JournalingStatsScreen({
    super.key,
    required this.viewModel,
  });

  final JournalingStatsViewModel viewModel;

  @override
  State<JournalingStatsScreen> createState() => _JournalingStatsScreenState();
}

class _JournalingStatsScreenState extends State<JournalingStatsScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  String _rangeLabel(AppLocalizations l10n, JournalingStatsRange range) {
    switch (range) {
      case JournalingStatsRange.days7:
        return l10n.journalingStatsRange7d;
      case JournalingStatsRange.days30:
        return l10n.journalingStatsRange30d;
      case JournalingStatsRange.days90:
        return l10n.journalingStatsRange90d;
    }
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
            backgroundColor: AppColors.background,
            surfaceTintColor: AppColors.background,
            elevation: 0,
            leading: const AppBackButton(),
            centerTitle: true,
            title: Text(
              l10n.journalingStatsTitle,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [
              IconButton(
                key: const ValueKey('journaling_stats_refresh_button'),
                tooltip: l10n.refresh,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: vm.isLoading ? null : vm.load,
                icon: const Icon(
                  Icons.refresh,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              _buildRangeSelector(l10n, vm),
              if (vm.isLoading && vm.hasSnapshotForSelectedRange)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                  backgroundColor: AppColors.divider,
                )
              else
                const Divider(height: 1, color: AppColors.divider),
              if (vm.hasError && vm.hasSnapshotForSelectedRange)
                _buildRefreshErrorBanner(l10n, vm),
              Expanded(
                child: _buildBody(context, l10n, vm),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRangeSelector(
    AppLocalizations l10n,
    JournalingStatsViewModel vm,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: JournalingStatsRange.values.map((range) {
          final isSelected = vm.selectedRange == range;
          final label = _rangeLabel(l10n, range);
          return Semantics(
            button: true,
            selected: isSelected,
            label: label,
            child: InkWell(
              key: ValueKey('journaling_stats_range_${range.days}d'),
              onTap: () => vm.selectRange(range),
              borderRadius: BorderRadius.circular(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.tagActiveBg
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.controlBorder,
                      width: isSelected ? 1.2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRefreshErrorBanner(
    AppLocalizations l10n,
    JournalingStatsViewModel vm,
  ) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('journaling_stats_refresh_error_banner'),
        margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: AppColors.dangerSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.dangerBorder),
        ),
        child: Row(
          children: [
            const ExcludeSemantics(
              child: Icon(
                Icons.error_outline,
                color: AppColors.danger,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.journalingStatsRefreshError,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('journaling_stats_banner_retry_button'),
              onPressed: vm.isLoading ? null : vm.load,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    JournalingStatsViewModel vm,
  ) {
    if (vm.isLoading && !vm.hasSnapshotForSelectedRange) {
      return const Center(
        key: ValueKey('journaling_stats_loading'),
        child: AgentLogoLoading(),
      );
    }

    if (vm.hasError && !vm.hasSnapshotForSelectedRange) {
      return EditorialStateView(
        messageKey: const ValueKey('journaling_stats_error_message'),
        actionKey: const ValueKey('journaling_stats_retry_button'),
        message: l10n.journalingStatsLoadError,
        actionLabel: l10n.retry,
        onAction: vm.load,
        onRefresh: vm.load,
      );
    }

    final snapshot = vm.snapshot;
    if (snapshot == null || !vm.hasSnapshotForSelectedRange || !vm.hasData) {
      return EditorialStateView(
        messageKey: const ValueKey('journaling_stats_empty_message'),
        message: l10n.journalingStatsEmptyMessage,
        onRefresh: vm.load,
      );
    }

    final locale = l10n.localeName;
    final numberFormat = NumberFormat.decimalPattern(locale);
    final summary = snapshot.summary;
    final isFirstDay =
        summary.activeDays == 1 && summary.currentStreakDays <= 1;

    return RefreshIndicator(
      onRefresh: vm.load,
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          _buildSummarySection(
            l10n: l10n,
            summary: summary,
            numberFormat: numberFormat,
            isFirstDay: isFirstDay,
          ),
          const Divider(height: 36, thickness: 0.5, color: AppColors.divider),
          _buildActivitySection(
            l10n: l10n,
            snapshot: snapshot,
            locale: locale,
          ),
          const Divider(height: 36, thickness: 0.5, color: AppColors.divider),
          _buildSourceBreakdownSection(
            l10n: l10n,
            breakdown: snapshot.sourceBreakdown,
            numberFormat: numberFormat,
          ),
          const Divider(height: 36, thickness: 0.5, color: AppColors.divider),
          _buildTopTagsSection(
            l10n: l10n,
            topTags: snapshot.topTags,
            numberFormat: numberFormat,
          ),
        ],
      ),
    );
  }

  Widget _buildSummarySection({
    required AppLocalizations l10n,
    required UserStatsSummary summary,
    required NumberFormat numberFormat,
    required bool isFirstDay,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _EditorialMetricCell(
                key: const ValueKey('journaling_stats_metric_streak'),
                label: l10n.journalingStatsCurrentStreak,
                value: l10n.journalingStatsDaysCount(summary.currentStreakDays),
                highlight: summary.currentStreakDays > 0,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _EditorialMetricCell(
                key: const ValueKey('journaling_stats_metric_active_days'),
                label: l10n.journalingStatsActiveDays,
                value: l10n.journalingStatsDaysCount(summary.activeDays),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _EditorialMetricCell(
                key: const ValueKey('journaling_stats_metric_inputs'),
                label: l10n.journalingStatsTotalEntries,
                value: numberFormat.format(summary.totalInputs),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _EditorialMetricCell(
                key: const ValueKey('journaling_stats_metric_words'),
                label: l10n.journalingStatsTotalWords,
                value: numberFormat.format(summary.totalWords),
              ),
            ),
          ],
        ),
        if (isFirstDay) ...[
          const SizedBox(height: 16),
          Text(
            l10n.journalingStatsFirstDayNote,
            key: const ValueKey('journaling_stats_first_day_note'),
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActivitySection({
    required AppLocalizations l10n,
    required UserStatsSnapshot snapshot,
    required String locale,
  }) {
    final buckets = snapshot.trendBuckets();
    final isWeekly = snapshot.preferredTrendBucketSizeDays > 1;
    final maxInputs = snapshot.maxTrendValueFor(UserStatsMetric.inputs);
    final dateFmt = DateFormat.MMMd(locale);
    const maxBarHeight = 76.0;
    final String chartSemanticsLabel;
    if (buckets.isEmpty) {
      chartSemanticsLabel = l10n.journalingStatsActivitySection;
    } else {
      final startLabel = dateFmt.format(buckets.first.start);
      final endLabel = dateFmt.format(buckets.last.end);
      final activePeriods = buckets.where((b) => b.inputs > 0).length;
      chartSemanticsLabel = isWeekly
          ? l10n.journalingStatsActivityChartWeeklySemantics(
              startLabel,
              endLabel,
              activePeriods,
              buckets.length,
              maxInputs,
            )
          : l10n.journalingStatsActivityChartDailySemantics(
              startLabel,
              endLabel,
              activePeriods,
              buckets.length,
              maxInputs,
            );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.journalingStatsActivitySection,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                isWeekly
                    ? l10n.journalingStatsActivityWeeklySubtitle
                    : l10n.journalingStatsActivityDailySubtitle,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          key: const ValueKey('journaling_stats_activity_chart'),
          container: true,
          excludeSemantics: true,
          label: chartSemanticsLabel,
          child: SizedBox(
            height: maxBarHeight + 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: buckets.map((bucket) {
                final value = bucket.inputs;
                final ratio =
                    maxInputs > 0 ? (value / maxInputs).clamp(0.0, 1.0) : 0.0;
                final barHeight = value > 0
                    ? (ratio * maxBarHeight).clamp(6.0, maxBarHeight)
                    : 2.0;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: barHeight,
                        decoration: BoxDecoration(
                          color:
                              value > 0 ? AppColors.primary : AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (buckets.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Text(
                  dateFmt.format(buckets.first.start),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    dateFmt.format(buckets.last.end),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSourceBreakdownSection({
    required AppLocalizations l10n,
    required UserStatsSourceBreakdown breakdown,
    required NumberFormat numberFormat,
  }) {
    final total = breakdown.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.journalingStatsSourcesSection,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        _SourceBreakdownRow(
          key: const ValueKey('journaling_stats_source_text'),
          icon: Icons.notes_outlined,
          label: l10n.journalingStatsSourceText,
          countLabel: numberFormat.format(breakdown.textInputs),
          fraction: total > 0 ? (breakdown.textInputs / total) : 0.0,
        ),
        const SizedBox(height: 12),
        _SourceBreakdownRow(
          key: const ValueKey('journaling_stats_source_images'),
          icon: Icons.photo_outlined,
          label: l10n.journalingStatsSourceImages,
          countLabel: numberFormat.format(breakdown.imageInputs),
          fraction: total > 0 ? (breakdown.imageInputs / total) : 0.0,
        ),
        const SizedBox(height: 12),
        _SourceBreakdownRow(
          key: const ValueKey('journaling_stats_source_audio'),
          icon: Icons.mic_none_outlined,
          label: l10n.journalingStatsSourceAudio,
          countLabel: numberFormat.format(breakdown.audioInputs),
          fraction: total > 0 ? (breakdown.audioInputs / total) : 0.0,
        ),
      ],
    );
  }

  Widget _buildTopTagsSection({
    required AppLocalizations l10n,
    required List<UserStatsTopTag> topTags,
    required NumberFormat numberFormat,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.journalingStatsTopTagsSection,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        if (topTags.isEmpty)
          Text(
            l10n.journalingStatsNoTags,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textTertiary,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: topTags.map((tag) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Text(
                  '${tag.label} · ${numberFormat.format(tag.count)}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _EditorialMetricCell extends StatelessWidget {
  const _EditorialMetricCell({
    super.key,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: highlight ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _SourceBreakdownRow extends StatelessWidget {
  const _SourceBreakdownRow({
    super.key,
    required this.icon,
    required this.label,
    required this.countLabel,
    required this.fraction,
  });

  final IconData icon;
  final String label;
  final String countLabel;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final safeFraction =
        fraction.isFinite ? fraction.clamp(0.0, 1.0).toDouble() : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              countLabel,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            height: 4,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: AppColors.divider),
                ),
                FractionallySizedBox(
                  widthFactor: safeFraction,
                  heightFactor: 1,
                  child: const ColoredBox(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
