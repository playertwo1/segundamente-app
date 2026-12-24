import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:logging/logging.dart';
import 'package:share_plus/share_plus.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/journal_pdf_export_service.dart';
import 'package:memex/main.dart' show rootShellKey;
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/settings/widgets/backup_progress_l10n.dart';
import 'package:memex/ui/settings/widgets/backup_restore_confirm_dialog.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/workspace_teardown_error.dart';

typedef AutoBackupCreator = Future<BackupSnapshot?> Function({
  String trigger,
  bool force,
  BackupProgressCallback? onProgress,
});

typedef StoredBackupDeleter = Future<void> Function(BackupSnapshot snapshot);

typedef StoredBackupRestorer = Future<bool> Function(
  BackupSnapshot snapshot, {
  BackupProgressCallback? onProgress,
});

typedef BackupFileRestorer = Future<bool> Function(
  String backupFilePath, {
  BackupProgressCallback? onProgress,
});

typedef MarkdownArchiveExporter = Future<JournalMarkdownExportResult> Function({
  JournalMarkdownExportProgressCallback? onProgress,
});

typedef PdfBookExporter = Future<JournalPdfExportResult> Function({
  JournalPdfExportOptions options,
  JournalPdfExportProgressCallback? onProgress,
});

typedef ExportedFileSharer = Future<void> Function(
  String filePath, {
  required String mimeType,
});

class BackupRestorePage extends StatefulWidget {
  final bool? isAndroidOverride;
  final Future<int> Function()? estimateBackupSize;
  final Future<BackupLocationInfo> Function()? currentBackupLocationInfo;
  final Future<String> Function()? currentBackupLocationLabel;
  final Future<List<BackupSnapshot>> Function()? listStoredBackups;
  final AutoBackupCreator? createAutoBackup;
  final StoredBackupDeleter? deleteStoredBackup;
  final BackupFileRestorer? restoreBackup;
  final StoredBackupRestorer? restoreStoredBackup;
  final MarkdownArchiveExporter? exportMarkdownArchive;
  final PdfBookExporter? exportPdfBook;
  final ExportedFileSharer? shareExportedFile;
  final DateTime Function()? now;
  final VoidCallback? onResetRootShell;
  final Future<void> Function()? pruneAutoBackups;
  final Future<void> Function()? useDefaultBackupDirectory;
  final Future<AndroidBackupDirectory?> Function()? pickAndroidBackupDirectory;

  const BackupRestorePage({
    super.key,
    this.isAndroidOverride,
    this.estimateBackupSize,
    this.currentBackupLocationInfo,
    this.currentBackupLocationLabel,
    this.listStoredBackups,
    this.createAutoBackup,
    this.deleteStoredBackup,
    this.restoreBackup,
    this.restoreStoredBackup,
    this.exportMarkdownArchive,
    this.exportPdfBook,
    this.shareExportedFile,
    this.now,
    this.onResetRootShell,
    this.pruneAutoBackups,
    this.useDefaultBackupDirectory,
    this.pickAndroidBackupDirectory,
  });

  bool get isAndroid => isAndroidOverride ?? Platform.isAndroid;

  @override
  State<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends State<BackupRestorePage> {
  final Logger _logger = getLogger('BackupRestorePage');
  int _loadGeneration = 0;
  bool _isLoadingPageData = false;
  bool _isLoadingEstimatedSize = false;
  bool _isLoadingStoredBackups = false;
  String? _estimatedSizeError;
  String? _storedBackupsError;
  String? _locationError;
  bool _isBackingUp = false;
  bool _isExportingMarkdown = false;
  bool _isExportingPdf = false;
  bool _isRestoring = false;
  bool _isCreatingSnapshot = false;
  bool _isPickingLocation = false;
  bool _isUpdatingRetention = false;
  String? _deletingBackupId;
  bool _autoBackupEnabled = false;
  String _statusText = '';
  String _estimatedSize = '';
  BackupLocationInfo? _backupLocationInfo;
  DateTime? _lastAutoBackupAt;
  int? _autoBackupRetentionDays = UserStorage.defaultAutoBackupRetentionDays;
  int _autoBackupMaxBytes = UserStorage.defaultAutoBackupMaxBytes;
  List<BackupSnapshot> _storedBackups = const [];

  @override
  void initState() {
    super.initState();
    EventBusService.instance.addHandler(
      EventBusMessageType.backupSnapshotsChanged,
      _handleBackupDataChanged,
    );
    EventBusService.instance.addHandler(
      EventBusMessageType.backupRestored,
      _handleBackupDataChanged,
    );
    _loadPageData();
  }

  @override
  void dispose() {
    EventBusService.instance.removeHandler(
      EventBusMessageType.backupSnapshotsChanged,
      _handleBackupDataChanged,
    );
    EventBusService.instance.removeHandler(
      EventBusMessageType.backupRestored,
      _handleBackupDataChanged,
    );
    super.dispose();
  }

  bool get _isBusy =>
      _isBackingUp ||
      _isExportingMarkdown ||
      _isExportingPdf ||
      _isRestoring ||
      _isCreatingSnapshot ||
      _isPickingLocation ||
      _isUpdatingRetention ||
      _deletingBackupId != null;

  void _handleBackupDataChanged(EventBusMessage message) {
    if (!mounted || _isBusy) return;
    unawaited(_loadPageData(includeEstimatedSize: false));
  }

  /// Never throws: a backup or restore that worked must not be reported as
  /// failed because the list could not be read afterwards.
  Future<void> _loadPageData({bool includeEstimatedSize = true}) async {
    final generation = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _isLoadingPageData = true;
        _isLoadingStoredBackups = true;
        _storedBackupsError = null;
        _locationError = null;
        if (includeEstimatedSize) {
          _isLoadingEstimatedSize = true;
          _estimatedSizeError = null;
        }
      });
    }

    String? userId;
    try {
      userId = await UserStorage.getUserId();
    } catch (e, st) {
      _logger.warning('Failed to read userId for backup page', e, st);
    }

    int? size;
    String? estimatedSizeError;
    if (includeEstimatedSize) {
      try {
        size = await (widget.estimateBackupSize ??
            BackupService.estimateBackupSize)();
      } catch (e, st) {
        _logger.warning('Failed to estimate backup size', e, st);
        estimatedSizeError = UserStorage.l10n.estimatedSizeLoadError;
      }
    }

    BackupLocationInfo? location;
    String? locationError;
    try {
      location = await _resolveBackupLocationInfo();
    } catch (e, st) {
      _logger.warning('Failed to resolve backup location', e, st);
      locationError = UserStorage.l10n.backupLocationLoadError;
    }

    List<BackupSnapshot>? snapshots;
    String? storedBackupsError;
    try {
      snapshots =
          await (widget.listStoredBackups ?? BackupService.listStoredBackups)();
    } catch (e, st) {
      _logger.warning('Failed to list stored backups', e, st);
      storedBackupsError = UserStorage.l10n.storedBackupsLoadError;
    }

    var autoEnabled = _autoBackupEnabled;
    DateTime? lastAutoBackupAt = _lastAutoBackupAt;
    int? retentionDays = _autoBackupRetentionDays;
    var maxBytes = _autoBackupMaxBytes;
    if (userId != null && userId.isNotEmpty) {
      try {
        autoEnabled = await UserStorage.isAutoBackupEnabled(userId);
        lastAutoBackupAt = await UserStorage.getLastAutoBackupAt(userId);
        retentionDays = await UserStorage.getAutoBackupRetentionDays(userId);
        maxBytes = await UserStorage.getAutoBackupMaxBytes(userId);
      } catch (e, st) {
        _logger.warning('Failed to read auto-backup preferences', e, st);
      }
    } else {
      autoEnabled = false;
      lastAutoBackupAt = null;
      retentionDays = UserStorage.defaultAutoBackupRetentionDays;
      maxBytes = UserStorage.defaultAutoBackupMaxBytes;
    }

    if (!mounted || generation != _loadGeneration) return;
    setState(() {
      _isLoadingPageData = false;
      _isLoadingStoredBackups = false;
      if (includeEstimatedSize) {
        _isLoadingEstimatedSize = false;
        _estimatedSizeError = estimatedSizeError;
        if (size != null) {
          _estimatedSize = _formatBytes(size);
        }
      }
      _locationError = locationError;
      if (location != null) {
        _backupLocationInfo = location;
      }
      _storedBackupsError = storedBackupsError;
      if (snapshots != null) {
        _storedBackups = snapshots;
      }
      _autoBackupEnabled = autoEnabled;
      _lastAutoBackupAt = lastAutoBackupAt;
      _autoBackupRetentionDays = retentionDays;
      _autoBackupMaxBytes = maxBytes;
    });
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat.yMd(UserStorage.l10n.localeName)
        .add_Hm()
        .format(dateTime);
  }

  int get _autoBackupRetentionMenuValue =>
      _autoBackupRetentionDays ?? UserStorage.autoBackupRetentionForever;

  String _formatAutoBackupRetention(int? days) {
    return days == null
        ? UserStorage.l10n.autoBackupRetentionForever
        : UserStorage.l10n.autoBackupRetentionDays(days);
  }

  String _backupTypeText(BackupSnapshot snapshot) {
    if (snapshot.isSafetySnapshot) {
      return UserStorage.l10n.backupTypeSafetySnapshot;
    }
    if (snapshot.isAutoSnapshot) {
      return UserStorage.l10n.backupTypeAutoSnapshot;
    }
    return UserStorage.l10n.backupTypeManualBackup;
  }

  Future<BackupLocationInfo> _resolveBackupLocationInfo() async {
    if (widget.currentBackupLocationInfo != null) {
      return widget.currentBackupLocationInfo!();
    }

    if (widget.currentBackupLocationLabel != null) {
      final label = await widget.currentBackupLocationLabel!();
      return BackupLocationInfo(
        kind: BackupLocationKind.fileSystem,
        label: label,
        detail: label,
      );
    }

    return BackupService.currentBackupLocationInfo();
  }

  Future<void> _createBackup() async {
    if (_isBackingUp) return;
    setState(() {
      _isBackingUp = true;
      _statusText = '';
    });

    try {
      final backupPath = await BackupService.createBackup(
        onProgress: (stage) {
          if (mounted) {
            setState(() => _statusText = localizedBackupProgressStage(stage));
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isBackingUp = false;
        _statusText = UserStorage.l10n.backupComplete;
      });

      // Share the file so user can save it anywhere
      final xFile = XFile(backupPath, mimeType: BackupService.backupMimeType);
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [xFile],
        sharePositionOrigin: box != null
            ? box.localToGlobal(Offset.zero) & box.size
            : const Rect.fromLTWH(0, 0, 100, 100),
      );
    } catch (e, stack) {
      _logger.severe('Backup failed: $e', e, stack);
      if (mounted) {
        setState(() {
          _isBackingUp = false;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _exportMarkdown() async {
    if (_isExportingMarkdown) return;
    setState(() {
      _isExportingMarkdown = true;
      _statusText = localizedMarkdownExportProgressStage(
        JournalMarkdownExportProgressStage.scanningEntries,
      );
    });

    try {
      final exporter = widget.exportMarkdownArchive ??
          JournalMarkdownExportService.exportArchive;
      final result = await exporter(
        onProgress: (stage) {
          if (mounted) {
            setState(
              () => _statusText = localizedMarkdownExportProgressStage(stage),
            );
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isExportingMarkdown = false;
        _statusText = UserStorage.l10n.exportMarkdownComplete;
      });

      if (widget.shareExportedFile != null) {
        await widget.shareExportedFile!(
          result.archivePath,
          mimeType: JournalMarkdownExportService.zipMimeType,
        );
      } else {
        final xFile = XFile(
          result.archivePath,
          mimeType: JournalMarkdownExportService.zipMimeType,
        );
        final box = context.findRenderObject() as RenderBox?;
        await Share.shareXFiles(
          [xFile],
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(0, 0, 100, 100),
        );
      }
    } on EmptyJournalExportException {
      if (mounted) {
        setState(() {
          _isExportingMarkdown = false;
          _statusText = '';
        });
        ToastHelper.showInfo(context, UserStorage.l10n.exportMarkdownEmpty);
      }
    } catch (e, stack) {
      _logger.severe('Markdown export failed: $e', e, stack);
      if (mounted) {
        setState(() {
          _isExportingMarkdown = false;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.exportMarkdownFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _startPdfExport() async {
    if (_isExportingPdf || _isBusy) return;
    final options = await _showPdfExportRangeDialog();
    if (options == null || !mounted) return;
    await _exportPdf(options);
  }

  Future<JournalPdfExportOptions?> _showPdfExportRangeDialog() {
    final now = (widget.now ?? DateTime.now)();
    final today = DateTime(now.year, now.month, now.day);
    var selectedPreset = JournalPdfDateRangePreset.all;
    var customStart = today.subtract(const Duration(days: 29));
    var customEnd = today;

    String formatDate(DateTime date) {
      return DateFormat.yMd(UserStorage.l10n.localeName).format(date);
    }

    return showDialog<JournalPdfExportOptions>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final l10n = UserStorage.l10n;

            Future<void> pickStartDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: customStart,
                firstDate: DateTime(2000),
                lastDate: today,
              );
              if (picked == null) return;
              setDialogState(() {
                customStart = DateTime(picked.year, picked.month, picked.day);
                if (customStart.isAfter(customEnd)) {
                  customEnd = customStart;
                }
              });
            }

            Future<void> pickEndDate() async {
              final picked = await showDatePicker(
                context: context,
                initialDate: customEnd,
                firstDate: DateTime(2000),
                lastDate: today,
              );
              if (picked == null) return;
              setDialogState(() {
                customEnd = DateTime(picked.year, picked.month, picked.day);
                if (customEnd.isBefore(customStart)) {
                  customStart = customEnd;
                }
              });
            }

            Widget presetTile({
              required Key key,
              required JournalPdfDateRangePreset preset,
              required String title,
            }) {
              final selected = selectedPreset == preset;
              return Semantics(
                inMutuallyExclusiveGroup: true,
                selected: selected,
                button: true,
                label: title,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: InkWell(
                    key: key,
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setDialogState(() => selectedPreset = preset),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 20,
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                ),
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

            Widget customDateButton({
              required Key key,
              required String label,
              required DateTime date,
              required VoidCallback onPressed,
            }) {
              final formatted = formatDate(date);
              return Semantics(
                button: true,
                label: '$label: $formatted',
                child: OutlinedButton(
                  key: key,
                  onPressed: onPressed,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    side: const BorderSide(
                      color: AppColors.divider,
                    ),
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            final useVerticalDateButtons =
                MediaQuery.textScalerOf(dialogContext).scale(1) >= 1.3;

            JournalPdfExportOptions buildOptions() {
              return switch (selectedPreset) {
                JournalPdfDateRangePreset.all =>
                  const JournalPdfExportOptions(),
                JournalPdfDateRangePreset.last30Days => JournalPdfExportOptions(
                    startDate: today.subtract(const Duration(days: 29)),
                    endDate: today,
                  ),
                JournalPdfDateRangePreset.thisYear => JournalPdfExportOptions(
                    startDate: DateTime(today.year, 1, 1),
                    endDate: today,
                  ),
                JournalPdfDateRangePreset.custom => JournalPdfExportOptions(
                    startDate: customStart,
                    endDate: customEnd,
                  ),
              };
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.divider),
              ),
              title: Text(
                l10n.exportPdfDialogTitle,
                style: const TextStyle(color: AppColors.textPrimary),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    presetTile(
                      key: const ValueKey('export-pdf-range-all'),
                      preset: JournalPdfDateRangePreset.all,
                      title: l10n.exportPdfRangeAll,
                    ),
                    presetTile(
                      key: const ValueKey('export-pdf-range-30d'),
                      preset: JournalPdfDateRangePreset.last30Days,
                      title: l10n.exportPdfRangeLast30Days,
                    ),
                    presetTile(
                      key: const ValueKey('export-pdf-range-year'),
                      preset: JournalPdfDateRangePreset.thisYear,
                      title: l10n.exportPdfRangeThisYear,
                    ),
                    presetTile(
                      key: const ValueKey('export-pdf-range-custom'),
                      preset: JournalPdfDateRangePreset.custom,
                      title: l10n.exportPdfRangeCustom,
                    ),
                    if (selectedPreset == JournalPdfDateRangePreset.custom) ...[
                      const SizedBox(height: 8),
                      if (useVerticalDateButtons)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            customDateButton(
                              key: const ValueKey('export-pdf-custom-start'),
                              label: l10n.exportPdfStartDate,
                              date: customStart,
                              onPressed: pickStartDate,
                            ),
                            const SizedBox(height: 8),
                            customDateButton(
                              key: const ValueKey('export-pdf-custom-end'),
                              label: l10n.exportPdfEndDate,
                              date: customEnd,
                              onPressed: pickEndDate,
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: customDateButton(
                                key: const ValueKey('export-pdf-custom-start'),
                                label: l10n.exportPdfStartDate,
                                date: customStart,
                                onPressed: pickStartDate,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: customDateButton(
                                key: const ValueKey('export-pdf-custom-end'),
                                label: l10n.exportPdfEndDate,
                                date: customEnd,
                                onPressed: pickEndDate,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  key: const ValueKey('export-pdf-confirm'),
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(buildOptions()),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                  ),
                  child: Text(l10n.exportPdfAction),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _exportPdf(JournalPdfExportOptions options) async {
    if (_isExportingPdf) return;
    setState(() {
      _isExportingPdf = true;
      _statusText = localizedPdfExportProgressStage(
        JournalPdfExportProgressStage.scanningEntries,
      );
    });

    try {
      final exporter =
          widget.exportPdfBook ?? JournalPdfExportService.exportPdf;
      final result = await exporter(
        options: options,
        onProgress: (stage) {
          if (mounted) {
            setState(
              () => _statusText = localizedPdfExportProgressStage(stage),
            );
          }
        },
      );

      if (!mounted) return;
      setState(() {
        _isExportingPdf = false;
        _statusText = UserStorage.l10n.exportPdfComplete;
      });

      if (widget.shareExportedFile != null) {
        await widget.shareExportedFile!(
          result.pdfPath,
          mimeType: JournalPdfExportService.pdfMimeType,
        );
      } else {
        final xFile = XFile(
          result.pdfPath,
          mimeType: JournalPdfExportService.pdfMimeType,
        );
        final box = context.findRenderObject() as RenderBox?;
        await Share.shareXFiles(
          [xFile],
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(0, 0, 100, 100),
        );
      }
    } on EmptyJournalExportException {
      if (mounted) {
        setState(() {
          _isExportingPdf = false;
          _statusText = '';
        });
        ToastHelper.showInfo(context, UserStorage.l10n.exportPdfEmpty);
      }
    } catch (e, stack) {
      _logger.severe('PDF export failed: $e', e, stack);
      if (mounted) {
        setState(() {
          _isExportingPdf = false;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.exportPdfFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _createSnapshotNow() async {
    if (_isCreatingSnapshot) return;
    setState(() {
      _isCreatingSnapshot = true;
      _statusText = '';
    });

    try {
      final createAutoBackup =
          widget.createAutoBackup ?? BackupService.maybeCreateAutoBackup;
      final snapshot = await createAutoBackup(
        trigger: 'manual',
        force: true,
        onProgress: (stage) {
          if (mounted) {
            setState(() => _statusText = localizedBackupProgressStage(stage));
          }
        },
      );
      await _loadPageData(includeEstimatedSize: false);

      if (!mounted) return;
      setState(() {
        _isCreatingSnapshot = false;
        _statusText = snapshot == null
            ? ''
            : UserStorage.l10n.autoBackupCreated(snapshot.name);
      });
    } catch (e, stack) {
      _logger.severe('Auto backup failed: $e', e, stack);
      if (mounted) {
        setState(() {
          _isCreatingSnapshot = false;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _toggleAutoBackup(bool enabled) async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return;
    await UserStorage.setAutoBackupEnabled(userId, enabled);
    if (mounted) {
      setState(() => _autoBackupEnabled = enabled);
    }
  }

  Future<void> _setAutoBackupRetentionValue(int value) async {
    if (_isUpdatingRetention) return;
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return;

    final days = value == UserStorage.autoBackupRetentionForever ? null : value;
    setState(() => _isUpdatingRetention = true);

    try {
      await UserStorage.setAutoBackupRetentionDays(userId, days);
      await (widget.pruneAutoBackups ?? BackupService.pruneAutoBackups)();
      await _loadPageData(includeEstimatedSize: false);
    } catch (e, stack) {
      _logger.warning('Failed to update auto backup retention: $e', e, stack);
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupFailed(e.toString()),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingRetention = false);
      }
    }
  }

  Future<void> _setAutoBackupMaxBytesValue(int bytes) async {
    if (_isUpdatingRetention) return;
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return;

    setState(() => _isUpdatingRetention = true);

    try {
      await UserStorage.setAutoBackupMaxBytes(userId, bytes);
      await (widget.pruneAutoBackups ?? BackupService.pruneAutoBackups)();
      await _loadPageData(includeEstimatedSize: false);
    } catch (e, stack) {
      _logger.warning('Failed to update auto backup max size: $e', e, stack);
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupFailed(e.toString()),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingRetention = false);
      }
    }
  }

  Future<void> _showBackupLocationMenu() async {
    if (!widget.isAndroid) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_special_outlined),
              title: Text(UserStorage.l10n.defaultBackupLocation),
              subtitle: Text(UserStorage.l10n.defaultBackupLocationAndroidDesc),
              onTap: () async {
                Navigator.pop(context);
                await (widget.useDefaultBackupDirectory ??
                    BackupService.useDefaultBackupDirectory)();
                await _loadPageData();
              },
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: Text(UserStorage.l10n.chooseBackupLocation),
              subtitle: Text(UserStorage.l10n.chooseBackupLocationAndroidDesc),
              onTap: () async {
                Navigator.pop(context);
                await _pickAndroidBackupLocation();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBackupLocationDetails() async {
    final info = _backupLocationInfo;
    if (info == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final bottomPadding = MediaQuery.viewInsetsOf(sheetContext).bottom;
        final detailLabel = info.kind == BackupLocationKind.androidTree
            ? UserStorage.l10n.backupLocationUri
            : UserStorage.l10n.backupLocationFullPath;

        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + bottomPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        UserStorage.l10n.backupLocationDetails,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: UserStorage.l10n.close,
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _detailLabel(UserStorage.l10n.backupLocationSummary),
                const SizedBox(height: 6),
                Text(
                  _formatBackupLocationSummary(info),
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                _detailLabel(detailLabel),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.textSecondary.withValues(alpha: 0.12),
                    ),
                  ),
                  child: SelectableText(
                    info.detail,
                    key: const ValueKey('backup-location-detail-value'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _copyBackupLocation(info.detail),
                        icon: const Icon(Icons.copy_outlined, size: 18),
                        label: Text(UserStorage.l10n.copyBackupLocationPath),
                      ),
                    ),
                    if (widget.isAndroid) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            _showBackupLocationMenu();
                          },
                          icon: const Icon(
                            Icons.folder_open_outlined,
                            size: 18,
                          ),
                          label: Text(UserStorage.l10n.backupLocationMenu),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
    );
  }

  Future<void> _copyBackupLocation(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ToastHelper.showSuccess(context, UserStorage.l10n.backupLocationCopied);
  }

  Future<void> _pickAndroidBackupLocation() async {
    if (_isPickingLocation) return;
    setState(() => _isPickingLocation = true);

    try {
      await (widget.pickAndroidBackupDirectory ??
          BackupService.pickAndroidBackupDirectory)();
      await _loadPageData();
    } catch (e, stack) {
      _logger.warning('Failed to pick backup location: $e', e, stack);
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupLocationFailed(e.toString()),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingLocation = false);
      }
    }
  }

  Future<void> _restoreBackup() async {
    if (_isRestoring) return;

    // Pick file
    final result = await FilePicker.platform.pickFiles(type: FileType.any);
    if (result == null || result.files.isEmpty) return;

    final filePath = result.files.single.path;
    if (filePath == null) return;

    // Validate extension
    if (!BackupService.isSelectableBackupFile(filePath)) {
      if (mounted) {
        ToastHelper.showError(context, UserStorage.l10n.invalidBackupFile);
      }
      return;
    }

    BackupFileInfo backupInfo;
    try {
      backupInfo = await BackupService.inspectBackup(filePath);
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, UserStorage.l10n.restoreFailed(e));
      }
      return;
    }
    if (!mounted) return;

    final confirmed = await _confirmRestore(backupInfo: backupInfo);
    if (confirmed != true) return;

    final restoreBackup = widget.restoreBackup ?? MemexRouter().restoreBackup;
    await _performRestore(
      (onProgress) => restoreBackup(filePath, onProgress: onProgress),
    );
  }

  Future<void> _restoreStoredBackup(BackupSnapshot snapshot) async {
    if (_isRestoring) return;

    final confirmed = await _confirmRestore();
    if (confirmed != true) return;

    final restoreStoredBackup =
        widget.restoreStoredBackup ?? MemexRouter().restoreStoredBackup;
    await _performRestore(
      (onProgress) => restoreStoredBackup(snapshot, onProgress: onProgress),
    );
  }

  Future<void> _deleteStoredBackup(BackupSnapshot snapshot) async {
    if (_deletingBackupId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(UserStorage.l10n.confirmDeleteBackup),
        content: Text(
          UserStorage.l10n.confirmDeleteBackupMessage(snapshot.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(UserStorage.l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _deletingBackupId = snapshot.id;
      _statusText = '';
    });

    try {
      await (widget.deleteStoredBackup ?? BackupService.deleteStoredBackup)(
        snapshot,
      );
      await _loadPageData(includeEstimatedSize: false);
      if (!mounted) return;
      setState(() {
        _deletingBackupId = null;
        _statusText = UserStorage.l10n.backupDeleted(snapshot.name);
      });
    } catch (e, stack) {
      _logger.warning('Failed to delete backup ${snapshot.name}: $e', e, stack);
      if (mounted) {
        setState(() {
          _deletingBackupId = null;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.backupDeleteFailed(e.toString()),
        );
      }
    }
  }

  Future<bool?> _confirmRestore({BackupFileInfo? backupInfo}) {
    return showDialog<bool>(
      context: context,
      builder: (context) => backupInfo == null
          ? AlertDialog(
              backgroundColor: AppColors.cardBackground,
              title: Text(UserStorage.l10n.confirmRestore),
              content: Text(UserStorage.l10n.confirmRestoreMessage),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(UserStorage.l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  style:
                      TextButton.styleFrom(foregroundColor: AppColors.danger),
                  child: Text(UserStorage.l10n.confirm),
                ),
              ],
            )
          : BackupRestoreConfirmDialog(backupInfo: backupInfo),
    );
  }

  Future<void> _performRestore(
    Future<bool> Function(BackupProgressCallback onProgress) restore,
  ) async {
    setState(() {
      _isRestoring = true;
      _statusText = UserStorage.l10n.restoreInProgress;
    });

    try {
      await restore((stage) {
        if (mounted) {
          setState(() => _statusText = localizedBackupProgressStage(stage));
        }
      });
      await _loadPageData(includeEstimatedSize: false);

      if (!mounted) return;
      setState(() {
        _isRestoring = false;
        _statusText = UserStorage.l10n.restoreComplete;
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(UserStorage.l10n.restoreComplete),
          content: Text(UserStorage.l10n.restoreRestartHint),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(UserStorage.l10n.ok),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      (widget.onResetRootShell ??
          () => rootShellKey.currentState?.resetAndRecheck())();
    } catch (e, stack) {
      _logger.severe('Restore failed: $e', e, stack);
      if (mounted) {
        setState(() {
          _isRestoring = false;
          _statusText = '';
        });
        ToastHelper.showError(
          context,
          formatWorkspaceTeardownError(e),
          action: SnackBarAction(
            label: UserStorage.l10n.retry,
            textColor: AppColors.primary,
            onPressed: () {
              if (!mounted || _isRestoring) return;
              unawaited(_performRestore(restore));
            },
          ),
        );
      }
    }
  }

  void _showBusyNotice() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ToastHelper.showInfo(
      context,
      UserStorage.l10n.backupOperationInProgressNotice,
    );
  }

  void _handleBackPressed() {
    if (_isBusy) {
      _showBusyNotice();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _isBusy;

    return PopScope(
      canPop: !isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isBusy) {
          _showBusyNotice();
        }
      },
      child: EditorialScaffold(
        title: UserStorage.l10n.backupAndRestore,
        titleStyle: HorizonteTokens.displayStyle(fontSize: 24),
        onBack: _handleBackPressed,
        body: Column(
          children: [
            if (_statusText.isNotEmpty) _buildStatusBanner(isBusy),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  ..._buildAutoBackupSection(isBusy),
                  ..._buildManualSection(isBusy),
                  ..._buildStoredBackupsSection(isBusy),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBanner(bool isBusy) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey('backup-status-banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(
            top: BorderSide(color: AppColors.divider, width: 1),
            bottom: BorderSide(color: AppColors.divider, width: 1),
          ),
        ),
        child: Row(
          children: [
            if (isBusy)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              )
            else
              const Icon(
                Icons.check_circle_outline,
                size: 18,
                color: AppColors.success,
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                _statusText,
                style: TextStyle(
                  fontSize: 15,
                  color: isBusy ? AppColors.textPrimary : AppColors.success,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildAutoBackupSection(bool isBusy) {
    final lastBackupText = _lastAutoBackupAt == null
        ? UserStorage.l10n.noAutoBackupYet
        : UserStorage.l10n.lastBackupAt(_formatDateTime(_lastAutoBackupAt!));

    return [
      EditorialSectionLabel(UserStorage.l10n.automaticBackup),
      const Divider(height: 1, color: AppColors.divider),
      EditorialRow(
        leading: const Icon(
          Icons.cloud_sync_outlined,
          color: AppColors.textSecondary,
        ),
        title: UserStorage.l10n.automaticBackup,
        trailing: Switch(
          value: _autoBackupEnabled,
          onChanged: isBusy ? null : _toggleAutoBackup,
        ),
      ),
      _backupLocationRow(),
      EditorialRow(
        title: UserStorage.l10n.autoBackupStatus,
        subtitle: lastBackupText,
      ),
      if (_estimatedSizeError != null)
        EditorialRow(
          key: const ValueKey('estimated-size-error'),
          title: UserStorage.l10n.estimatedSize,
          subtitle: _estimatedSizeError,
          trailing: TextButton(
            key: const ValueKey('estimated-size-retry'),
            onPressed: (isBusy || _isLoadingPageData)
                ? null
                : () => _loadPageData(includeEstimatedSize: true),
            child: Text(UserStorage.l10n.retry),
          ),
        )
      else if (_isLoadingEstimatedSize && _estimatedSize.isEmpty)
        EditorialRow(
          key: const ValueKey('estimated-size-loading'),
          title: UserStorage.l10n.estimatedSize,
          trailing: const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        )
      else if (_estimatedSize.isNotEmpty)
        EditorialRow(
          title: UserStorage.l10n.estimatedSize,
          subtitle: _estimatedSize,
        ),
      _retentionRow(isBusy),
      _maxSizeRow(isBusy),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.divider, width: 1),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: isBusy ? null : _createSnapshotNow,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  side: const BorderSide(color: AppColors.divider),
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: _isCreatingSnapshot
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_outlined, size: 18),
                label: Text(UserStorage.l10n.createSnapshotNow),
              ),
            ),
            if (widget.isAndroid) ...[
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isBusy ? null : _showBackupLocationMenu,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    side: const BorderSide(color: AppColors.divider),
                    foregroundColor: AppColors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: _isPickingLocation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open_outlined, size: 18),
                  label: Text(UserStorage.l10n.backupLocationMenu),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildManualSection(bool isBusy) {
    return [
      EditorialSectionLabel(UserStorage.l10n.manualBackupAndRestore),
      const Divider(height: 1, color: AppColors.divider),
      EditorialRow(
        leading: const Icon(
          Icons.backup_outlined,
          color: AppColors.textSecondary,
        ),
        title: UserStorage.l10n.createBackup,
        subtitle: _estimatedSize.isNotEmpty
            ? '${UserStorage.l10n.estimatedSize}: $_estimatedSize'
            : UserStorage.l10n.backupDescription,
        trailing: _isBackingUp
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textSecondary,
              ),
        onTap: isBusy ? null : _createBackup,
      ),
      EditorialRow(
        leading: const Icon(
          Icons.restore_outlined,
          color: AppColors.textSecondary,
        ),
        title: UserStorage.l10n.restoreBackup,
        subtitle: UserStorage.l10n.selectBackupFile,
        trailing: _isRestoring
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textSecondary,
              ),
        onTap: isBusy ? null : _restoreBackup,
      ),
      EditorialRow(
        key: const ValueKey('export-markdown-row'),
        leading: const Icon(
          Icons.description_outlined,
          color: AppColors.textSecondary,
        ),
        title: UserStorage.l10n.exportAsMarkdown,
        subtitle: UserStorage.l10n.exportAsMarkdownDescription,
        trailing: _isExportingMarkdown
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textSecondary,
              ),
        onTap: isBusy ? null : _exportMarkdown,
      ),
      EditorialRow(
        key: const ValueKey('export-pdf-row'),
        leading: const Icon(
          Icons.picture_as_pdf_outlined,
          color: AppColors.textSecondary,
        ),
        title: UserStorage.l10n.exportAsPdf,
        subtitle: UserStorage.l10n.exportAsPdfDescription,
        trailing: _isExportingPdf
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textSecondary,
              ),
        onTap: isBusy ? null : _startPdfExport,
      ),
    ];
  }

  Widget _retentionRow(bool isBusy) {
    return PopupMenuButton<int>(
      key: const ValueKey('auto-backup-retention-menu'),
      enabled: !isBusy,
      tooltip: UserStorage.l10n.autoBackupRetention,
      initialValue: _autoBackupRetentionMenuValue,
      onSelected: _setAutoBackupRetentionValue,
      itemBuilder: (context) => [
        for (final days in UserStorage.autoBackupRetentionDayOptions)
          PopupMenuItem<int>(
            value: days,
            child: Text(UserStorage.l10n.autoBackupRetentionDays(days)),
          ),
        PopupMenuItem<int>(
          value: UserStorage.autoBackupRetentionForever,
          child: Text(UserStorage.l10n.autoBackupRetentionForever),
        ),
      ],
      child: EditorialRow(
        title: UserStorage.l10n.autoBackupRetention,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 12),
            Text(
              _formatAutoBackupRetention(_autoBackupRetentionDays),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            _isUpdatingRetention
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
          ],
        ),
      ),
    );
  }

  Widget _maxSizeRow(bool isBusy) {
    return PopupMenuButton<int>(
      key: const ValueKey('auto-backup-max-size-menu'),
      enabled: !isBusy,
      tooltip: UserStorage.l10n.autoBackupMaxSize,
      initialValue: _autoBackupMaxBytes,
      onSelected: _setAutoBackupMaxBytesValue,
      itemBuilder: (context) => [
        for (final bytes in UserStorage.autoBackupMaxBytesOptions)
          PopupMenuItem<int>(value: bytes, child: Text(_formatBytes(bytes))),
      ],
      child: EditorialRow(
        title: UserStorage.l10n.autoBackupMaxSize,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 12),
            Text(
              _formatBytes(_autoBackupMaxBytes),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
            _isUpdatingRetention
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildStoredBackupsSection(bool isBusy) {
    return [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: EditorialSectionLabel(UserStorage.l10n.storedBackups),
            ),
            IconButton(
              key: const ValueKey('stored-backups-refresh'),
              tooltip: UserStorage.l10n.refresh,
              onPressed: (isBusy || _isLoadingPageData) ? null : _loadPageData,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: _isLoadingStoredBackups
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.refresh,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
            ),
          ],
        ),
      ),
      const Divider(height: 1, color: AppColors.divider),
      if (_isLoadingStoredBackups && _storedBackups.isEmpty)
        Padding(
          key: const ValueKey('stored-backups-loading'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  UserStorage.l10n.loadingStoredBackups,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        )
      else if (_storedBackupsError != null)
        Padding(
          key: const ValueKey('stored-backups-error'),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Container(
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
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _storedBackupsError!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const ValueKey('stored-backups-retry'),
                  onPressed:
                      (isBusy || _isLoadingPageData) ? null : _loadPageData,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    side: const BorderSide(color: AppColors.dangerBorder),
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: Text(UserStorage.l10n.retry),
                ),
              ],
            ),
          ),
        )
      else if (_storedBackups.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Text(
            UserStorage.l10n.noStoredBackups,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        )
      else
        ..._storedBackups.map(
          (snapshot) => _StoredBackupTile(
            snapshot: snapshot,
            typeText: _backupTypeText(snapshot),
            dateText: _formatDateTime(snapshot.createdAt),
            sizeText: _formatBytes(snapshot.sizeBytes),
            isDeleting: _deletingBackupId == snapshot.id,
            onRestore: isBusy ? null : () => _restoreStoredBackup(snapshot),
            onDelete: isBusy ? null : () => _deleteStoredBackup(snapshot),
          ),
        ),
    ];
  }

  Widget _backupLocationRow() {
    final info = _backupLocationInfo;
    final summary = info == null
        ? (_locationError ?? '')
        : _formatBackupLocationSummary(info);

    return EditorialRow(
      key: const ValueKey('backup-location-row'),
      title: UserStorage.l10n.backupLocation,
      subtitle: summary.isNotEmpty ? summary : null,
      trailing: info != null
          ? const Icon(
              Icons.info_outline,
              size: 20,
              color: AppColors.textSecondary,
            )
          : (_locationError != null
              ? TextButton(
                  onPressed: _isLoadingPageData ? null : _loadPageData,
                  child: Text(UserStorage.l10n.retry),
                )
              : null),
      onTap: info == null ? null : _showBackupLocationDetails,
    );
  }

  String _formatBackupLocationSummary(BackupLocationInfo info) {
    switch (info.kind) {
      case BackupLocationKind.androidTree:
        return UserStorage.l10n.androidBackupLocationSelected(info.label);
      case BackupLocationKind.iosICloud:
        return UserStorage.l10n.iosICloudBackupLocation;
      case BackupLocationKind.iosAppDocuments:
        return UserStorage.l10n.iosAppDocumentsBackupLocation;
      case BackupLocationKind.fileSystem:
        return info.label;
    }
  }
}

class _StoredBackupTile extends StatelessWidget {
  final BackupSnapshot snapshot;
  final String typeText;
  final String dateText;
  final String sizeText;
  final bool isDeleting;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;

  const _StoredBackupTile({
    required this.snapshot,
    required this.typeText,
    required this.dateText,
    required this.sizeText,
    required this.isDeleting,
    required this.onRestore,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$typeText - $dateText - $sizeText',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: ValueKey('backup-restore-${snapshot.id}'),
            tooltip: l10n.restoreThisBackup,
            onPressed: onRestore,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(
              Icons.restore_outlined,
              color: AppColors.textSecondary,
            ),
          ),
          IconButton(
            key: ValueKey('backup-delete-${snapshot.id}'),
            tooltip: l10n.deleteThisBackup,
            onPressed: onDelete,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            color: AppColors.danger,
            icon: isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
