import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/workspace_test_paths.dart';

void main() {
  // Seen on the S25: the Todo tab loads with the first frame, before the
  // workspace is open, and kept an error on every cold start. Keep this test
  // alone in its file: the workspace must still be closed when it runs.
  test('the Todo list waits for the workspace on a cold start', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppFlavor.init('global');
    final root = await Directory.systemTemp.createTemp('todo_cold_start_');
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = WorkspaceTestPaths(root.path);
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('ana');
    addTearDown(() async {
      await LocalTaskExecutor.instance.stop();
      await LocalAssetServer.stopServer();
      PathProviderPlatform.instance = previousPaths;
    });

    final viewModel = TodoViewModel(
      router: MemexRouter(),
      autoSyncOnLoad: false,
    );
    addTearDown(viewModel.dispose);
    await viewModel.load();

    expect(viewModel.errorMessage, isNull);
    expect(viewModel.loading, isFalse);
  });
}
