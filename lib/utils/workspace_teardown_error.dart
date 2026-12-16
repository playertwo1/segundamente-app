import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/utils/user_storage.dart';

/// Maps workspace teardown failures to localized plain-language messages.
///
/// Never exposes raw exception class names, stack traces, or untranslated
/// error text to end users.
String formatWorkspaceTeardownError(
  Object error, {
  AppLocalizations? l10n,
}) {
  final strings = l10n ?? UserStorage.l10n;
  if (error is ActiveTasksTimeoutException) {
    return strings.backgroundTasksStillRunningError;
  }
  return strings.workspaceTeardownGenericError;
}
