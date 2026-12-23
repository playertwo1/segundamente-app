import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/journal_pdf_export_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/utils/user_storage.dart';

/// Maps a typed [JournalPdfExportProgressStage] emitted by
/// [JournalPdfExportService] to a localized user-facing label.
String localizedPdfExportProgressStage(
  JournalPdfExportProgressStage stage, {
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? UserStorage.l10n;
  return switch (stage) {
    JournalPdfExportProgressStage.scanningEntries =>
      strings.exportPdfProgressScanningEntries,
    JournalPdfExportProgressStage.compilingPdf =>
      strings.exportPdfProgressCompilingPdf,
    JournalPdfExportProgressStage.writingFile =>
      strings.exportPdfProgressWritingFile,
  };
}

/// Maps a typed [JournalMarkdownExportProgressStage] emitted by
/// [JournalMarkdownExportService] to a localized user-facing label.
String localizedMarkdownExportProgressStage(
  JournalMarkdownExportProgressStage stage, {
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? UserStorage.l10n;
  return switch (stage) {
    JournalMarkdownExportProgressStage.scanningEntries =>
      strings.exportMarkdownProgressScanningEntries,
    JournalMarkdownExportProgressStage.scanningKnowledge =>
      strings.exportMarkdownProgressScanningKnowledge,
    JournalMarkdownExportProgressStage.packingArchive =>
      strings.exportMarkdownProgressPackingArchive,
  };
}

/// Maps a typed [BackupProgressStage] emitted by [BackupService] to a
/// localized user-facing label.
String localizedBackupProgressStage(
  BackupProgressStage stage, {
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? UserStorage.l10n;
  return switch (stage) {
    BackupProgressStage.packingWorkspace =>
      strings.backupProgressPackingWorkspace,
    BackupProgressStage.packingSettings =>
      strings.backupProgressPackingSettings,
    BackupProgressStage.packingDatabase =>
      strings.backupProgressPackingDatabase,
    BackupProgressStage.compressing => strings.backupProgressCompressing,
    BackupProgressStage.inspectingBackup =>
      strings.backupProgressInspectingBackup,
    BackupProgressStage.preparingRestore =>
      strings.backupProgressPreparingRestore,
    BackupProgressStage.creatingSafetySnapshot =>
      strings.creatingSafetySnapshot,
    BackupProgressStage.stoppingBackgroundWork =>
      strings.backupProgressStoppingBackgroundWork,
    BackupProgressStage.restoringSettings =>
      strings.backupProgressRestoringSettings,
    BackupProgressStage.restoringDatabase =>
      strings.backupProgressRestoringDatabase,
    BackupProgressStage.restoringWorkspace =>
      strings.backupProgressRestoringWorkspace,
    BackupProgressStage.rebuildingCache =>
      strings.backupProgressRebuildingCache,
  };
}
