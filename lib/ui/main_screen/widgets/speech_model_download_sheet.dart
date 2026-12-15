import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

typedef SpeechModelDownloader = Future<void> Function({
  required ValueChanged<double> onProgress,
  required WhisperDownloadCancelToken cancelToken,
});

/// Maps a Whisper model download or extraction error to a plain-language
/// localized explanation without exposing raw exception text or stack traces.
@visibleForTesting
String mapSpeechModelDownloadError(Object error, AppLocalizations l10n) {
  if (error is SocketException ||
      error is http.ClientException ||
      error is TimeoutException ||
      error is HttpException) {
    return l10n.speechModelDownloadNetworkError;
  }
  if (error is FormatException) {
    return l10n.speechModelDownloadCorruptError;
  }
  return l10n.speechModelDownloadGenericError;
}

/// Presents [SpeechModelDownloadSheet] as a modal bottom sheet using the
/// AMOLED v3 pure-black backdrop and raised quiet surface contract.
Future<bool?> showSpeechModelDownloadSheet(
  BuildContext context, {
  SpeechModelDownloader? downloadModel,
  VoidCallback? onOpenSettings,
  double totalSizeMB = WhisperService.modelSizeMB,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.background.withValues(alpha: 0.78),
    builder: (sheetContext) => SpeechModelDownloadSheet(
      downloadModel: downloadModel,
      onOpenSettings: onOpenSettings,
      totalSizeMB: totalSizeMB,
    ),
  );
}

enum _DownloadSheetPhase { downloading, error }

/// Cancellable bottom sheet for downloading and extracting the local Whisper
/// speech model, with inline error recovery (Retry, Settings, Close).
class SpeechModelDownloadSheet extends StatefulWidget {
  const SpeechModelDownloadSheet({
    super.key,
    this.downloadModel,
    this.onOpenSettings,
    this.totalSizeMB = WhisperService.modelSizeMB,
  });

  final SpeechModelDownloader? downloadModel;
  final VoidCallback? onOpenSettings;
  final double totalSizeMB;

  @override
  State<SpeechModelDownloadSheet> createState() =>
      _SpeechModelDownloadSheetState();
}

class _SpeechModelDownloadSheetState extends State<SpeechModelDownloadSheet> {
  final Logger _logger = getLogger('SpeechModelDownloadSheet');

  _DownloadSheetPhase _phase = _DownloadSheetPhase.downloading;
  double _progress = 0.0;
  String? _errorMessage;
  WhisperDownloadCancelToken? _cancelToken;
  bool _isClosed = false;

  @override
  void initState() {
    super.initState();
    _startDownload();
  }

  @override
  void dispose() {
    _isClosed = true;
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _startDownload() async {
    final token = WhisperDownloadCancelToken();
    _cancelToken = token;

    if (mounted) {
      setState(() {
        _phase = _DownloadSheetPhase.downloading;
        _progress = 0.0;
        _errorMessage = null;
      });
    }

    final downloader = widget.downloadModel ??
        ({
          required ValueChanged<double> onProgress,
          required WhisperDownloadCancelToken cancelToken,
        }) =>
            WhisperService.instance.downloadModel(
              onProgress: onProgress,
              cancelToken: cancelToken,
            );

    try {
      await downloader(
        onProgress: (p) {
          if (!mounted || _isClosed || token.isCancelled) return;
          setState(() {
            _progress = p.clamp(0.0, 1.0);
          });
        },
        cancelToken: token,
      );

      if (!mounted || _isClosed || token.isCancelled) return;
      _closeSheet(true);
    } on WhisperDownloadCancelledException {
      _logger.info('Speech model download cancelled by user');
      if (mounted && !_isClosed) {
        _closeSheet(false);
      }
    } catch (e, stackTrace) {
      if (token.isCancelled) {
        if (mounted && !_isClosed) {
          _closeSheet(false);
        }
        return;
      }
      _logger.severe('Speech model download failed: $e', e, stackTrace);
      if (!mounted || _isClosed) return;
      setState(() {
        _phase = _DownloadSheetPhase.error;
        _errorMessage = mapSpeechModelDownloadError(e, UserStorage.l10n);
      });
    }
  }

  void _handleCancel() {
    _cancelToken?.cancel();
    _closeSheet(false);
  }

  void _handleOpenSettings() {
    _closeSheet(false);
    widget.onOpenSettings?.call();
  }

  void _closeSheet(bool result) {
    if (_isClosed || !mounted) return;
    _isClosed = true;
    Navigator.of(context).pop(result);
  }

  int _downloadedMbForProgress(double progress, int totalMB) {
    if (progress <= 0) return 0;
    if (progress >= 0.9) return totalMB;
    return ((progress / 0.9).clamp(0.0, 1.0) * totalMB).round();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final totalMB = widget.totalSizeMB.round();
    final isExtracting = _progress >= 0.9;
    final downloadedMB = _downloadedMbForProgress(_progress, totalMB);
    final percent = (_progress * 100).round().clamp(0, 100);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_phase == _DownloadSheetPhase.downloading) {
          _handleCancel();
        } else {
          _closeSheet(false);
        }
      },
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(
            top: BorderSide(color: AppColors.divider, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: _phase == _DownloadSheetPhase.downloading
                ? _buildDownloadingContent(
                    l10n: l10n,
                    isExtracting: isExtracting,
                    percent: percent,
                    downloadedMB: downloadedMB,
                    totalMB: totalMB,
                  )
                : _buildErrorContent(l10n),
          ),
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Center(
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.divider,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildDownloadingContent({
    required AppLocalizations l10n,
    required bool isExtracting,
    required int percent,
    required int downloadedMB,
    required int totalMB,
  }) {
    final title =
        isExtracting ? l10n.speechModelExtracting : l10n.speechModelDownloading;
    final statusLabel = _progress <= 0
        ? l10n.speechModelConnecting
        : isExtracting
            ? '${l10n.speechModelExtracting} ($percent%)'
            : '$percent%';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHandle(),
        const SizedBox(height: 18),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _progress > 0 ? _progress : null,
            minHeight: 6,
            backgroundColor: AppColors.divider,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                statusLabel,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              l10n.speechModelDownloadProgressMb(downloadedMB, totalMB),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Divider(height: 1, color: AppColors.divider),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _handleCancel,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.divider),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.cancel),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorContent(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHandle(),
        const SizedBox(height: 18),
        Row(
          children: [
            const Icon(
              Icons.error_outline,
              color: AppColors.danger,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.speechModelDownloadErrorTitle,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _errorMessage ?? l10n.speechModelDownloadGenericError,
          style: const TextStyle(
            fontSize: 14,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        const Divider(height: 1, color: AppColors.divider),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _startDownload,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              elevation: 0,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.retry),
          ),
        ),
        if (widget.onOpenSettings != null) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _handleOpenSettings,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.divider),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(l10n.goToModelConfig),
            ),
          ),
        ],
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => _closeSheet(false),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(l10n.close),
          ),
        ),
      ],
    );
  }
}
