import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:share_plus/share_plus.dart';

typedef MarkdownCopyHandler = Future<void> Function(String markdown);
typedef MarkdownShareHandler = Future<void> Function(
  String markdown, {
  String? subject,
});

/// On-device privacy-safe viewer and exporter for [PersonaWeeklyMetricsReport].
class PersonaWeeklyMetricsPage extends StatefulWidget {
  const PersonaWeeklyMetricsPage({
    super.key,
    required this.viewModel,
    this.onCopyMarkdown,
    this.onShareMarkdown,
  });

  final PersonaWeeklyMetricsViewModel viewModel;
  final MarkdownCopyHandler? onCopyMarkdown;
  final MarkdownShareHandler? onShareMarkdown;

  @override
  State<PersonaWeeklyMetricsPage> createState() =>
      _PersonaWeeklyMetricsPageState();
}

class _PersonaWeeklyMetricsPageState extends State<PersonaWeeklyMetricsPage> {
  static final _logger = getLogger('PersonaWeeklyMetricsPage');
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.load();
  }

  Future<void> _copyMarkdown(PersonaWeeklyMetricsReport report) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final markdown = report.toSummaryMarkdown();
      final handler = widget.onCopyMarkdown ?? _defaultCopyMarkdown;
      await handler(markdown);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(UserStorage.l10n.personaWeeklyMetricsCopiedSnackbar),
        ),
      );
    } catch (e, st) {
      _logger.warning('Failed to copy weekly metrics markdown', e, st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(UserStorage.l10n.personaWeeklyMetricsCopyError),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      } else {
        _exporting = false;
      }
    }
  }

  Future<void> _shareMarkdown(PersonaWeeklyMetricsReport report) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final markdown = report.toSummaryMarkdown();
      final subject = UserStorage.l10n.personaWeeklyMetricsTitle;
      final handler = widget.onShareMarkdown ?? _defaultShareMarkdown;
      await handler(markdown, subject: subject);
    } catch (e, st) {
      _logger.warning('Failed to share weekly metrics markdown', e, st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(UserStorage.l10n.personaWeeklyMetricsShareError),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      } else {
        _exporting = false;
      }
    }
  }

  static Future<void> _defaultCopyMarkdown(String markdown) {
    return Clipboard.setData(ClipboardData(text: markdown));
  }

  static Future<void> _defaultShareMarkdown(
    String markdown, {
    String? subject,
  }) async {
    await Share.share(markdown, subject: subject);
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
            title: Text(l10n.personaWeeklyMetricsTitle),
            backgroundColor: AppColors.background,
            surfaceTintColor: AppColors.background,
            actions: [
              IconButton(
                key: const ValueKey('weekly_metrics_refresh'),
                tooltip: l10n.refresh,
                onPressed: vm.isLoading ? null : vm.load,
                icon: vm.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          body: _buildBody(vm, l10n),
        );
      },
    );
  }

  Widget _buildBody(
    PersonaWeeklyMetricsViewModel vm,
    AppLocalizations l10n,
  ) {
    if (vm.isLoading && vm.report == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.loadFailed && vm.report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.personaWeeklyMetricsLoadError,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('weekly_metrics_retry'),
                onPressed: vm.isLoading ? null : vm.load,
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    final report = vm.report;
    if (report == null) {
      return const SizedBox.shrink();
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (vm.loadFailed) ...[
          _buildRefreshErrorBanner(vm, l10n),
          const SizedBox(height: 12),
        ],
        _buildBaselineHeader(report, l10n),
        const SizedBox(height: 12),
        _buildExportActions(report, l10n),
        const SizedBox(height: 16),
        _buildDailyReachSection(report, l10n),
        const SizedBox(height: 12),
        _buildMeaningfulReturnSection(report, l10n),
        const SizedBox(height: 12),
        _buildContextRelevanceSection(report, l10n),
        const SizedBox(height: 12),
        _buildReminderReliabilitySection(report, l10n),
        const SizedBox(height: 12),
        _buildFeedbackAdaptationSection(report, l10n),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildRefreshErrorBanner(
    PersonaWeeklyMetricsViewModel vm,
    AppLocalizations l10n,
  ) {
    return Container(
      key: const ValueKey('weekly_metrics_refresh_error_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warningSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warningBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.personaWeeklyMetricsRefreshError,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const ValueKey('weekly_metrics_refresh_retry'),
            onPressed: vm.isLoading ? null : vm.load,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.warning,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  Widget _buildBaselineHeader(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final baseline = report.baseline;
    final (statusLabel, statusBg, statusBorder, statusText) =
        switch (baseline.status) {
      BaselineStatus.insufficientData => (
          l10n.personaWeeklyMetricsStatusInsufficient,
          AppColors.surface,
          AppColors.divider,
          AppColors.textSecondary,
        ),
      BaselineStatus.establishing => (
          l10n.personaWeeklyMetricsStatusEstablishing,
          AppColors.warningSurface,
          AppColors.warningBorder,
          AppColors.warning,
        ),
      BaselineStatus.established => (
          l10n.personaWeeklyMetricsStatusEstablished,
          AppColors.successSurface,
          AppColors.successBorder,
          AppColors.success,
        ),
    };

    return _SectionCard(
      key: const ValueKey('weekly_metrics_baseline_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.personaWeeklyMetricsPeriod(
                    baseline.windowStartDateKey,
                    baseline.windowEndDateKey,
                    baseline.windowDays,
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: const ValueKey('weekly_metrics_baseline_status'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusBorder),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusText,
                  ),
                ),
              ),
            ],
          ),
          if (baseline.status != BaselineStatus.established) ...[
            const SizedBox(height: 8),
            Text(
              l10n.personaWeeklyMetricsBaselineNote,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            l10n.personaWeeklyMetricsSamplesSummary(
              baseline.totalPersonaDeliveries,
              baseline.contextualNudgeDeliveries,
              baseline.dailyGreetingDeliveries,
              baseline.relevanceSamples,
              baseline.reminderDeliveries,
              baseline.reminderOpens,
              baseline.feedbackEvaluations,
            ),
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.personaWeeklyMetricsPrivacyNote,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textTertiary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExportActions(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('weekly_metrics_copy_markdown'),
            onPressed: _exporting ? null : () => _copyMarkdown(report),
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: Text(l10n.personaWeeklyMetricsCopyMarkdown),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            key: const ValueKey('weekly_metrics_share_markdown'),
            onPressed: _exporting ? null : () => _shareMarkdown(report),
            icon: const Icon(Icons.share_outlined, size: 18),
            label: Text(l10n.personaWeeklyMetricsShareMarkdown),
          ),
        ),
      ],
    );
  }

  Widget _buildDailyReachSection(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final reach = report.dailyReach;
    return _SectionCard(
      key: const ValueKey('weekly_metrics_section_daily_reach'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(l10n.personaWeeklyMetricsSectionDailyReach),
          const SizedBox(height: 10),
          _MetricRow(
            label: l10n.personaWeeklyMetricsAndroidDeliveryDays,
            value:
                '${reach.daysWithAndroidDelivery}/${reach.windowDays} (${_formatRate(reach.dailyReachRate, l10n)})',
          ),
          const SizedBox(height: 6),
          _MetricRow(
            label: l10n.personaWeeklyMetricsBackgroundDeliveryDays,
            value:
                '${reach.daysWithBackgroundDelivery}/${reach.windowDays} (${_formatRate(reach.backgroundReachRate, l10n)})',
          ),
          const SizedBox(height: 8),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 8),
          _MetricRow(
            label: l10n.personaWeeklyMetricsDaysWithContextualNudge,
            value: '${reach.daysWithContextualNudge}',
          ),
          const SizedBox(height: 6),
          _MetricRow(
            label: l10n.personaWeeklyMetricsDaysWithDailyGreeting,
            value: '${reach.daysWithDailyGreeting}',
          ),
        ],
      ),
    );
  }

  Widget _buildMeaningfulReturnSection(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final nudges = report.contextualNudges;
    final greetings = report.dailyGreetings;
    final overall = report.overallPersona;
    return _SectionCard(
      key: const ValueKey('weekly_metrics_section_meaningful_return'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(l10n.personaWeeklyMetricsSectionMeaningfulReturn),
          const SizedBox(height: 2),
          Text(
            l10n.personaWeeklyMetricsExcludesOpenOnly,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: l10n.personaWeeklyMetricsContextualNudge,
            value:
                '${nudges.meaningfulReturnCount}/${nudges.deliveredCount} (${_formatRate(nudges.meaningfulReturnRate, l10n)})',
            subvalue: l10n.personaWeeklyMetricsOpensSummary(
              nudges.notificationOpenedCount,
              _formatRate(nudges.notificationOpenRate, l10n),
            ),
          ),
          const SizedBox(height: 8),
          _MetricRow(
            label: l10n.personaWeeklyMetricsDailyGreeting,
            value:
                '${greetings.meaningfulReturnCount}/${greetings.deliveredCount} (${_formatRate(greetings.meaningfulReturnRate, l10n)})',
            subvalue: l10n.personaWeeklyMetricsOpensSummary(
              greetings.notificationOpenedCount,
              _formatRate(greetings.notificationOpenRate, l10n),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 8),
          _MetricRow(
            label: l10n.personaWeeklyMetricsOverall,
            value:
                '${overall.meaningfulReturnCount}/${overall.deliveredCount} (${_formatRate(overall.meaningfulReturnRate, l10n)})',
          ),
        ],
      ),
    );
  }

  Widget _buildContextRelevanceSection(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final nudges = report.contextualNudges;
    final greetings = report.dailyGreetings;
    return _SectionCard(
      key: const ValueKey('weekly_metrics_section_context_relevance'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(l10n.personaWeeklyMetricsSectionContextRelevance),
          const SizedBox(height: 10),
          _MetricRow(
            label: l10n.personaWeeklyMetricsContextualNudge,
            value:
                '${nudges.contextRelevantCount}/${nudges.relevanceSampleCount} (${_formatRate(nudges.contextRelevanceRate, l10n)})',
            subvalue: nudges.relevanceSampleCount > 0
                ? l10n.personaWeeklyMetricsContextRelevanceBreakdown(
                    nudges.rightTargetCount,
                    nudges.clearWhyNowCount,
                    nudges.relevanceSampleCount,
                  )
                : null,
          ),
          const SizedBox(height: 8),
          _MetricRow(
            label: l10n.personaWeeklyMetricsDailyGreeting,
            value:
                '${greetings.contextRelevantCount}/${greetings.relevanceSampleCount} (${_formatRate(greetings.contextRelevanceRate, l10n)})',
            subvalue: greetings.relevanceSampleCount > 0
                ? l10n.personaWeeklyMetricsContextRelevanceBreakdown(
                    greetings.rightTargetCount,
                    greetings.clearWhyNowCount,
                    greetings.relevanceSampleCount,
                  )
                : null,
          ),
          if (report.baseline.relevanceSamples == 0) ...[
            const SizedBox(height: 8),
            Text(
              l10n.personaWeeklyMetricsNoRelevanceSamples,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReminderReliabilitySection(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final rem = report.reminderReliability;
    return _SectionCard(
      key: const ValueKey('weekly_metrics_section_reminder_reliability'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(l10n.personaWeeklyMetricsSectionReminderReliability),
          const SizedBox(height: 10),
          _MetricRow(
            label: l10n.personaWeeklyMetricsOnTime,
            value:
                '${rem.onTimeCount}/${rem.totalTrackedDeliveries} (${_formatRate(rem.onTimeDeliveryRate, l10n)})',
            subvalue: l10n.personaWeeklyMetricsReminderBreakdown(
              rem.lateCount,
              rem.missedCount,
              rem.duplicateCount,
            ),
          ),
          const SizedBox(height: 8),
          _MetricRow(
            label: l10n.personaWeeklyMetricsCorrectTargetOpen,
            value:
                '${rem.correctTargetOpenCount}/${rem.tappedCount} (${_formatRate(rem.correctTargetOpenRate, l10n)})',
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackAdaptationSection(
    PersonaWeeklyMetricsReport report,
    AppLocalizations l10n,
  ) {
    final feedback = report.feedbackAdaptation;
    return _SectionCard(
      key: const ValueKey('weekly_metrics_section_feedback_adaptation'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(l10n.personaWeeklyMetricsSectionFeedbackAdaptation),
          const SizedBox(height: 10),
          _MetricRow(
            label: l10n.personaWeeklyMetricsOverallHonored,
            value:
                '${feedback.totalHonored}/${feedback.totalEvaluated} (${_formatRate(feedback.adaptationRate, l10n)})',
          ),
          const SizedBox(height: 8),
          const Divider(color: AppColors.divider, height: 1),
          const SizedBox(height: 8),
          for (final type in FeedbackDirectiveType.values) ...[
            _MetricRow(
              label: _directiveLabel(type, l10n),
              value: _directiveValue(feedback.byType[type], l10n),
            ),
            if (type != FeedbackDirectiveType.values.last)
              const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  String _directiveLabel(FeedbackDirectiveType type, AppLocalizations l10n) {
    return switch (type) {
      FeedbackDirectiveType.snooze => l10n.personaWeeklyMetricsDirectiveSnooze,
      FeedbackDirectiveType.dismissal =>
        l10n.personaWeeklyMetricsDirectiveDismissal,
      FeedbackDirectiveType.preferenceChange =>
        l10n.personaWeeklyMetricsDirectivePreferenceChange,
    };
  }

  String _directiveValue(
    FeedbackCategoryMetrics? metrics,
    AppLocalizations l10n,
  ) {
    final honored = metrics?.honoredCount ?? 0;
    final evaluated = metrics?.evaluatedCount ?? 0;
    return '$honored/$evaluated (${_formatRate(metrics?.adaptationRate, l10n)})';
  }

  String _formatRate(double? rate, AppLocalizations l10n) {
    if (rate == null) return l10n.personaWeeklyMetricsNotAvailable;
    return '${(rate * 100).toStringAsFixed(1)}%';
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.subvalue,
  });

  final String label;
  final String value;
  final String? subvalue;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        if (subvalue != null) ...[
          const SizedBox(height: 2),
          Text(
            subvalue!,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ],
    );
  }
}
