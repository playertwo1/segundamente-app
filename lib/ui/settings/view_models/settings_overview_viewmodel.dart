import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/l10n/supported_languages.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/permission_utils.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';

/// Current state shown under each settings group.
///
/// Every value is read on its own and stays null when it could not be read,
/// so one failure neither hides the others nor claims something is off.
class SettingsOverviewViewModel extends ChangeNotifier {
  SettingsOverviewViewModel({
    required MemexRouter router,
    Future<JournalReminderSettings> Function()? loadReminder,
  })  : _router = router,
        _loadReminder = loadReminder ??
            (() => JournalReminderService.instance.loadSettings());

  final MemexRouter _router;
  final Future<JournalReminderSettings> Function() _loadReminder;
  final Logger _logger = getLogger('SettingsOverviewViewModel');
  bool _disposed = false;

  String? userId;
  String? userAvatar;

  /// Model used by default; empty when none is ready to use.
  String? modelId;
  int? activePersonas;
  JournalReminderSettings? journalReminder;
  bool? transcribesOnDevice;
  bool? searchesByMeaning;
  bool? autoBackup;
  DateTime? lastBackupAt;
  bool? lumenPaired;
  bool? fitnessGranted;
  String? languageName;

  Future<void> load() => Future.wait([
        _read('user', () async => userId = await UserStorage.getUserId()),
        _read('avatar', loadAvatar),
        _read('model', _loadModel),
        _read('personas', () async {
          (await _router.fetchCharacters()).when(
            onOk: (all) => activePersonas = all.where((c) => c.enabled).length,
            onError: (_, __) => activePersonas = null,
          );
        }),
        _read('reminder', () async => journalReminder = await _loadReminder()),
        _read('transcription', () async {
          transcribesOnDevice = await UserStorage.getUseLocalSpeechToText();
        }),
        _read('search', () async {
          searchesByMeaning = await UserStorage.isSemanticSearchEnabled();
        }),
        _read('backup', _loadBackup),
        _read('lumen', () async {
          (await _router.getLumenPairingStatus()).when(
            onOk: (status) => lumenPaired = status.isPaired,
            onError: (_, __) => lumenPaired = null,
          );
        }),
        _read('permission', () async {
          fitnessGranted = await PermissionUtils.isFitnessPermissionGranted();
        }),
        _read('language', () async {
          final tag = UserStorage.localeTag(
            UserStorage.resolveToSupportedLocale(await UserStorage.getLocale()),
          );
          languageName = supportedLanguageByTag(tag).nativeName;
        }),
      ]);

  Future<void> loadAvatar() async {
    userAvatar = await _router.getUserAvatar();
    if (!_disposed) notifyListeners();
  }

  Future<void> changeAvatar(String avatar) async {
    await _router.updateUserAvatar(avatar);
    await loadAvatar();
  }

  Future<void> _loadModel() async {
    final key = await UserStorage.getDefaultLLMConfigKey();
    final configs = await UserStorage.getLLMConfigs();
    LLMConfig? config;
    for (final candidate in configs) {
      if (candidate.key == key) config = candidate;
    }
    modelId = config != null && config.isValid ? config.modelId : '';
  }

  Future<void> _loadBackup() async {
    final id = await UserStorage.getUserId();
    if (id == null) return;
    autoBackup = await UserStorage.isAutoBackupEnabled(id);
    lastBackupAt = await UserStorage.getLastAutoBackupAt(id);
  }

  Future<void> _read(String name, Future<void> Function() read) async {
    try {
      await read();
    } catch (e) {
      _logger.warning('Settings overview could not read $name: $e');
      return;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
