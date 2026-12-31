import 'package:flutter/material.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/utils/user_storage.dart';

class BackupRestoreConfirmDialog extends StatelessWidget {
  const BackupRestoreConfirmDialog({
    super.key,
    required this.backupInfo,
    this.isFreshInstall = false,
  });

  final BackupFileInfo backupInfo;
  final bool isFreshInstall;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final isPt = l10n.localeName.startsWith('pt');
    final manifest = backupInfo.manifest;
    final createdAt = manifest?.createdAt.toLocal();
    final backupSummary = manifest == null
        ? (isPt ? 'Cópia antiga' : 'Legacy copy')
        : (isPt
            ? 'Cópia v${manifest.appVersion}'
            : 'Backup v${manifest.appVersion}');
    final currentSummary = isFreshInstall
        ? (isPt ? 'Instalação vazia' : 'Fresh install')
        : (isPt ? 'Dados atuais neste aparelho' : 'Current data on device');

    return AlertDialog(
      title: Text(
        l10n.confirmRestore,
        style: HorizonteTokens.displayStyle(fontSize: 20),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isFreshInstall
                  ? l10n.confirmRestoreFreshInstallMessage
                  : l10n.confirmRestoreMessage,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: 280,
              // A dialog needs a set height here; it follows the text size.
              height: MediaQuery.textScalerOf(context).scale(128),
              child: BeforeAfterSplit(
                key: const ValueKey('backup_restore_before_after'),
                before: currentSummary,
                after: backupSummary,
                beforeLabel: isPt ? 'Atual' : 'Current',
                afterLabel: isPt ? 'Cópia' : 'Backup',
              ),
            ),
            const SizedBox(height: 16),
            if (manifest == null)
              _BackupInfoRow(
                label: l10n.backupImportSourceVersion,
                value: l10n.backupLegacyFormat,
              )
            else ...[
              if (createdAt != null)
                _BackupInfoRow(
                  label: l10n.backupImportCreatedAt,
                  value: _formatBackupDate(context, createdAt),
                ),
              _BackupInfoRow(
                label: l10n.backupImportSourceVersion,
                value: '${manifest.appVersion}+${manifest.buildNumber}',
              ),
              _BackupInfoRow(
                label: l10n.backupImportFlavor,
                value: manifest.flavor,
              ),
            ],
            _BackupInfoRow(
              label: l10n.estimatedSize,
              value: _formatBytes(backupInfo.sizeBytes),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor:
                isFreshInstall ? HorizonteTokens.copper : AppColors.danger,
          ),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }

  String _formatBackupDate(BuildContext context, DateTime dateTime) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(dateTime);
    final time = TimeOfDay.fromDateTime(dateTime).format(context);
    return '$date $time';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

class _BackupInfoRow extends StatelessWidget {
  const _BackupInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: HorizonteTokens.ivory,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
