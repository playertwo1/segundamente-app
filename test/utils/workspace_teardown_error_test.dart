import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/workspace_teardown_error.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps ActiveTasksTimeoutException to localized PT and EN copy',
      () async {
    const error = ActiveTasksTimeoutException(
      timeout: Duration(seconds: 30),
      activeTaskCount: 2,
    );

    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    final ptMessage = formatWorkspaceTeardownError(error);
    expect(ptMessage, UserStorage.l10n.backgroundTasksStillRunningError);
    expect(ptMessage, isNot(contains('ActiveTasksTimeoutException')));
    expect(ptMessage, isNot(contains('StateError')));

    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    final enMessage = formatWorkspaceTeardownError(error);
    expect(enMessage, UserStorage.l10n.backgroundTasksStillRunningError);
    expect(enMessage, isNot(contains('ActiveTasksTimeoutException')));
  });

  test(
      'maps unexpected errors to localized generic copy without leaking raw text',
      () async {
    final error = StateError('raw internal sqlite failure');

    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    final ptMessage = formatWorkspaceTeardownError(error);
    expect(ptMessage, UserStorage.l10n.workspaceTeardownGenericError);
    expect(ptMessage, isNot(contains('raw internal sqlite failure')));
    expect(ptMessage, isNot(contains('StateError')));

    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    final enMessage = formatWorkspaceTeardownError(error);
    expect(enMessage, UserStorage.l10n.workspaceTeardownGenericError);
    expect(enMessage, isNot(contains('raw internal sqlite failure')));
  });
}
