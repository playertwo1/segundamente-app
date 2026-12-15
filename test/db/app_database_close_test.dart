import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/db/app_database.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../helpers/workspace_test_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('close returns only after SQLite folded and removed the WAL', () async {
    final root = await Directory.systemTemp.createTemp('database-close');
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = WorkspaceTestPaths(root.path);
    addTearDown(() => PathProviderPlatform.instance = previousPaths);
    final wal = File('${root.path}/memex_local_ana.sqlite-wal');

    for (var round = 0; round < 30; round++) {
      await AppDatabase.init('ana');
      await AppDatabase.instance.customStatement(
        "INSERT OR REPLACE INTO kv_store (key, value) VALUES ('r', '$round')",
      );
      expect(await wal.exists(), isTrue);

      await AppDatabase.instance.close();

      expect(await wal.exists(), isFalse, reason: 'round $round');
    }
  });
}
