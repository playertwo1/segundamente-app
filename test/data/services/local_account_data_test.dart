import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_account_data.dart';
import 'package:memex/utils/user_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/workspace_test_paths.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PathProviderPlatform previousPaths;
  late FileSystemService files;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('account-data');
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = WorkspaceTestPaths(root.path);
    files = FileSystemService.detached(dataRoot: root.path);
  });

  tearDown(() async {
    PathProviderPlatform.instance = previousPaths;
    await root.delete(recursive: true);
  });

  Future<File> create(String name) async {
    final file = File('${root.path}/$name');
    await file.create(recursive: true);
    return file;
  }

  test('deletes only the exact account and can run twice', () async {
    final removed = [
      await create('workspace/_ana/Facts/dia.md'),
      for (final suffix in ['', '-wal', '-shm', '-journal'])
        await create('memex_local_ana.sqlite$suffix'),
    ];
    final kept = [
      await create('workspace/_ana-2/Facts/dia.md'),
      await create('memex_local_ana-2.sqlite'),
      await create('Backups/memex_auto.memex'),
      await create('outro.txt'),
    ];

    await deleteLocalAccountFiles(files, 'ana');
    await deleteLocalAccountFiles(files, 'ana');

    for (final file in removed) {
      expect(await file.exists(), isFalse, reason: file.path);
    }
    for (final file in kept) {
      expect(await file.exists(), isTrue, reason: file.path);
    }
  });

  test('refuses names that could leave the workspace', () async {
    final kept = await create('workspace/_ana/Facts/dia.md');
    for (final name in ['', ' ', 'x/../_ana', r'x\..\_ana']) {
      await expectLater(
        deleteLocalAccountFiles(files, name),
        throwsArgumentError,
      );
    }
    expect(await kept.exists(), isTrue);
  });

  test('resets settings but keeps where other accounts store their data',
      () async {
    SharedPreferences.setMockInitialValues({
      'user_id': 'ana',
      'language': 'pt',
      'memex_custom_data_root_path_ana': '/a',
      'memex_custom_data_root_path_bia': '/b',
    });

    await UserStorage.clearAllData(userId: 'ana');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'memex_custom_data_root_path_bia'});
  });
}
