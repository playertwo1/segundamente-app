import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/data/services/journal_pdf_export_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/settings/widgets/backup_progress_l10n.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every JournalPdfExportProgressStage resolves in both pt and en locales',
    () {
      final en = lookupAppLocalizations(const Locale('en'));
      final pt = lookupAppLocalizations(const Locale('pt'));

      for (final stage in JournalPdfExportProgressStage.values) {
        final enLabel = localizedPdfExportProgressStage(stage, l10n: en);
        final ptLabel = localizedPdfExportProgressStage(stage, l10n: pt);

        expect(enLabel, isNotEmpty, reason: 'en label missing for $stage');
        expect(ptLabel, isNotEmpty, reason: 'pt label missing for $stage');
        expect(
          ptLabel,
          isNot(equals(enLabel)),
          reason: 'pt label should be translated for $stage',
        );
      }
    },
  );

  test(
    'every JournalMarkdownExportProgressStage resolves in both pt and en locales',
    () {
      final en = lookupAppLocalizations(const Locale('en'));
      final pt = lookupAppLocalizations(const Locale('pt'));

      for (final stage in JournalMarkdownExportProgressStage.values) {
        final enLabel = localizedMarkdownExportProgressStage(stage, l10n: en);
        final ptLabel = localizedMarkdownExportProgressStage(stage, l10n: pt);

        expect(enLabel, isNotEmpty, reason: 'en label missing for $stage');
        expect(ptLabel, isNotEmpty, reason: 'pt label missing for $stage');
        expect(
          ptLabel,
          isNot(equals(enLabel)),
          reason: 'pt label should be translated for $stage',
        );
      }
    },
  );

  test('every BackupProgressStage resolves in both pt and en locales',
      () async {
    final en = lookupAppLocalizations(const Locale('en'));
    final pt = lookupAppLocalizations(const Locale('pt'));

    for (final stage in BackupProgressStage.values) {
      final enLabel = localizedBackupProgressStage(stage, l10n: en);
      final ptLabel = localizedBackupProgressStage(stage, l10n: pt);

      expect(enLabel, isNotEmpty, reason: 'en label missing for $stage');
      expect(ptLabel, isNotEmpty, reason: 'pt label missing for $stage');
      expect(
        ptLabel,
        isNot(equals(enLabel)),
        reason: 'pt label should be translated for $stage',
      );
    }
  });

  test('defaults to UserStorage.l10n for active Portuguese locale', () async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();

    expect(
      localizedBackupProgressStage(BackupProgressStage.creatingSafetySnapshot),
      UserStorage.l10n.creatingSafetySnapshot,
    );
    expect(
      localizedBackupProgressStage(BackupProgressStage.restoringWorkspace),
      'Restaurando workspace...',
    );
    expect(
      localizedBackupProgressStage(BackupProgressStage.packingSettings),
      'Empacotando configurações...',
    );
  });

  test('restoreRestartHint no longer instructs manual app restart', () {
    final en = lookupAppLocalizations(const Locale('en'));
    final pt = lookupAppLocalizations(const Locale('pt'));

    expect(en.restoreRestartHint.toLowerCase(), isNot(contains('restart')));
    expect(en.restoreRestartHint.toLowerCase(), contains('reload'));
    expect(pt.restoreRestartHint.toLowerCase(), isNot(contains('reinicie')));
    expect(pt.restoreRestartHint.toLowerCase(), contains('recarregado'));
  });
}
