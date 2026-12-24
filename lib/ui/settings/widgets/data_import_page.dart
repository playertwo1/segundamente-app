import 'package:flutter/material.dart';
import 'package:memex/data/services/file_import_service.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

class DataImportPage extends StatefulWidget {
  const DataImportPage({
    super.key,
    required this.viewModel,
  });

  final DataImportViewModel viewModel;

  @override
  State<DataImportPage> createState() => _DataImportPageState();
}

class _DataImportPageState extends State<DataImportPage> {
  Future<void> _pickAndImport() async {
    final result = await widget.viewModel.pickAndImport();
    if (!mounted) return;

    if (result == null) {
      return;
    }

    ToastHelper.showSuccess(context, UserStorage.l10n.dataImportSuccess);
    final options = await showDialog<ImportProcessingOptions>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ImportProcessingOptionsDialog(result: result),
    );
    if (!mounted || options == null) return;

    if (!options.hasProcessing) {
      ToastHelper.showSuccess(context, UserStorage.l10n.dataImportOnlyStored);
      return;
    }

    final queued =
        await widget.viewModel.startSuperAgentProcessing(result, options);
    if (!mounted) return;
    if (queued) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      ToastHelper.showSuccess(context, UserStorage.l10n.dataImportQueued);
    }
  }

  Future<void> _retryFailedOperation() async {
    if (widget.viewModel.isBusy) return;
    if (widget.viewModel.canRetryProcessing) {
      final queued = await widget.viewModel.retrySuperAgentProcessing();
      if (!mounted) return;
      if (queued) {
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        ToastHelper.showSuccess(context, UserStorage.l10n.dataImportQueued);
      }
      return;
    }
    await _pickAndImport();
  }

  void _showBusyNotice() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ToastHelper.showInfo(
      context,
      UserStorage.l10n.dataImportInProgressNotice,
    );
  }

  void _handleBackPressed() {
    if (widget.viewModel.isBusy) {
      _showBusyNotice();
      return;
    }
    Navigator.of(context).maybePop();
  }

  String _primaryButtonLabel() {
    final l10n = UserStorage.l10n;
    if (widget.viewModel.isQueueingProcessing) {
      return l10n.dataImportQueueing;
    }
    if (widget.viewModel.isImporting) {
      return widget.viewModel.statusText.isEmpty
          ? l10n.dataImportImporting
          : widget.viewModel.statusText;
    }
    return l10n.dataImportSelectFiles;
  }

  Widget _buildErrorBanner(String errorMessage, bool isBusy) {
    final l10n = UserStorage.l10n;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('data-import-error-banner'),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.dangerSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.dangerBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.error_outline,
                    color: AppColors.danger,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.operationFailed(errorMessage),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('data-import-error-dismiss-button'),
                  onPressed: widget.viewModel.clearError,
                  tooltip: l10n.dismissBannerTooltip,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: const Icon(
                    Icons.close,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('data-import-error-retry-button'),
                onPressed: isBusy ? null : _retryFailedOperation,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(l10n.retry),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPopRoute = Navigator.canPop(context);
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final isBusy = widget.viewModel.isBusy;
        final errorMessage = widget.viewModel.errorMessage;
        return PopScope(
          canPop: !isBusy,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && isBusy) {
              _showBusyNotice();
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: Text(
                UserStorage.l10n.dataImportTitle,
                style: HorizonteTokens.displayStyle(fontSize: 22),
              ),
              backgroundColor: AppColors.background,
              surfaceTintColor: AppColors.background,
              leading: canPopRoute
                  ? IconButton(
                      key: const ValueKey('data-import-back-button'),
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: Icon(
                        Icons.arrow_back,
                        color: isBusy ? AppColors.textTertiary : null,
                      ),
                      tooltip:
                          MaterialLocalizations.of(context).backButtonTooltip,
                      onPressed: _handleBackPressed,
                    )
                  : null,
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (errorMessage != null)
                  _buildErrorBanner(errorMessage, isBusy),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.upload_file_outlined,
                            color: AppColors.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  UserStorage.l10n.dataImportTitle,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  UserStorage.l10n.dataImportDescription,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey(
                            'data-import-select-files-button',
                          ),
                          onPressed: isBusy ? null : _pickAndImport,
                          icon: isBusy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add),
                          label: Text(_primaryButtonLabel()),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ImportProcessingOptionsDialog extends StatefulWidget {
  const ImportProcessingOptionsDialog({
    super.key,
    required this.result,
  });

  final FileImportResult result;

  @override
  State<ImportProcessingOptionsDialog> createState() =>
      _ImportProcessingOptionsDialogState();
}

class _ImportProcessingOptionsDialogState
    extends State<ImportProcessingOptionsDialog> {
  ImportProcessingOptions _options = const ImportProcessingOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: Text(l10n.dataImportProcessTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.dataImportProcessPrompt(widget.result.importedFileCount),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _options.processKnowledgeBase,
              onChanged: (value) {
                setState(() {
                  _options = _options.copyWith(
                    processKnowledgeBase: value ?? false,
                  );
                });
              },
              title: Text(l10n.dataImportProcessKnowledgeBase),
              subtitle: Text(l10n.dataImportProcessKnowledgeBaseDesc),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _options.processTimelineCards,
              onChanged: (value) {
                setState(() {
                  _options = _options.copyWith(
                    processTimelineCards: value ?? false,
                  );
                });
              },
              title: Text(l10n.dataImportProcessTimelineCards),
              subtitle: Text(l10n.dataImportProcessTimelineCardsDesc),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                dataImportImpactText(_options),
                key: const ValueKey('data-import-impact-text'),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _options),
          child: Text(
            _options.hasProcessing
                ? l10n.startProcessing
                : l10n.dataImportFinish,
          ),
        ),
      ],
    );
  }
}

String dataImportImpactText(ImportProcessingOptions options) {
  final l10n = UserStorage.l10n;
  if (options.processKnowledgeBase && options.processTimelineCards) {
    return l10n.dataImportImpactBoth;
  }
  if (options.processKnowledgeBase) {
    return l10n.dataImportImpactKnowledgeBase;
  }
  if (options.processTimelineCards) {
    return l10n.dataImportImpactTimelineCards;
  }
  return l10n.dataImportImpactNone;
}
