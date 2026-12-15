import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/db/app_database.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  group('AppDatabase connection options', () {
    test('shares drift connections across isolates', () {
      expect(AppDatabase.nativeOptionsForTesting.shareAcrossIsolates, isTrue);
      expect(AppDatabase.nativeOptionsForTesting.setup, isNotNull);
    });

    test(
      'configures WAL and busy timeout on native SQLite connections',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('memex_db_test_');
        final dbFile = File('${tempDir.path}/connection.sqlite');
        final database = sqlite.sqlite3.open(dbFile.path);

        try {
          AppDatabase.configureSqliteConnectionForTesting(database);

          final journalMode = database
              .select('PRAGMA journal_mode;')
              .first
              .values
              .single
              .toString()
              .toLowerCase();
          final busyTimeout = database
              .select('PRAGMA busy_timeout;')
              .first
              .values
              .single as int;

          expect(journalMode, 'wal');
          expect(busyTimeout, AppDatabase.sqliteBusyTimeoutMilliseconds);
        } finally {
          database.dispose();
          await tempDir.delete(recursive: true);
        }
      },
    );
  });

  group('AppDatabase.closeCurrent', () {
    tearDown(() async {
      await AppDatabase.closeCurrent();
    });

    test('closes the active database and clears the singleton', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(db);
      expect(AppDatabase.isInitialized, isTrue);

      await AppDatabase.closeCurrent();

      expect(AppDatabase.isInitialized, isFalse);
      await expectLater(AppDatabase.checkpointForBackup(), completes);
    });

    test('is a no-op when no database instance is initialized', () async {
      await AppDatabase.closeCurrent();
      expect(AppDatabase.isInitialized, isFalse);

      await expectLater(AppDatabase.closeCurrent(), completes);
      expect(AppDatabase.isInitialized, isFalse);
    });
  });
}
