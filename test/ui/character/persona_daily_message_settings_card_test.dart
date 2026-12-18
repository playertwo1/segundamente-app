import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/app_action_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/character/widgets/persona_daily_message_settings_card.dart';
import 'package:memex/utils/user_storage.dart';

class _TestPrefsStore implements PersonaDailyPrefsStore {
  PersonaDailyMessageSettings settings = const PersonaDailyMessageSettings();
  PersonaDailyDeliveryRecord? latest;
  bool asked = false;

  @override
  Future<PersonaDailyDeliveryRecord?> loadDeliveryRecord(
    String profileDateKey,
  ) async =>
      latest?.profileDateKey == profileDateKey ? latest : null;

  @override
  Future<int?> loadLastTimezoneOffsetMinutes(String userId) async => 0;

  @override
  Future<PersonaDailyDeliveryRecord?> loadLatestDeliveryRecord(
    String userId,
  ) async =>
      latest;

  @override
  Future<PersonaDailyMessageSettings> loadSettings(String userId) async =>
      settings;

  @override
  Future<void> markPermissionAsked() async {
    asked = true;
  }

  @override
  Future<void> saveDeliveryRecord(PersonaDailyDeliveryRecord record) async {
    latest = record;
  }

  @override
  Future<void> saveLastTimezoneOffsetMinutes(
    String userId,
    int offsetMinutes,
  ) async {}

  @override
  Future<void> saveSettings(
    String userId,
    PersonaDailyMessageSettings settings,
  ) async {
    this.settings = settings;
  }

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<List<PersonaDailyNudgedEntry>> loadRecentNudgedEntries(
    String userId,
  ) async =>
      const [];

  @override
  Future<void> saveRecentNudgedEntries(
    String userId,
    List<PersonaDailyNudgedEntry> entries,
  ) async {}
}

class _TestNotificationBackend implements PersonaDailyNotificationBackend {
  bool notificationsEnabled = true;
  bool channelEnabled = true;
  int requestPermissionCalls = 0;
  int openSettingsCalls = 0;
  int showCalls = 0;

  @override
  Future<bool?> openAppNotificationSettings() async {
    openSettingsCalls++;
    return true;
  }

  @override
  Future<PersonaDailyNotificationStatus> readStatus() async =>
      PersonaDailyNotificationStatus(
        notificationsEnabled: notificationsEnabled,
        channelEnabled: channelEnabled,
      );

  @override
  Future<bool?> requestPermission() async {
    requestPermissionCalls++;
    notificationsEnabled = true;
    return true;
  }

  @override
  Future<bool> showDailyNotification({
    required int id,
    required String characterId,
    required String characterName,
    String? avatarPath,
    required String title,
    required String neutralBody,
    required String payload,
    required String channelName,
    required DateTime timestamp,
  }) async {
    showCalls++;
    return notificationsEnabled && channelEnabled;
  }
}

class _NoopScheduler implements PersonaDailyWorkScheduler {
  @override
  Future<void> cancelScheduledRun() async {}

  @override
  Future<void> scheduleNextRun(Duration delay) async {}
}

class _NoopGenerator implements PersonaDailyContentGenerator {
  @override
  Future<String?> generateFromContext({
    required String userId,
    required CharacterModel character,
    required PersonaDailyContextCandidate candidate,
    required String languageCode,
  }) async =>
      null;

  @override
  Future<PersonaDailyContextCandidate?> loadEligibleContext(
    String userId,
  ) async =>
      null;
}

class _NoopHistoryWriter implements PersonaDailyHistoryWriter {
  @override
  Future<int> saveDailyMessage({
    required String userId,
    required String characterId,
    required String content,
    required String episodeId,
    required DateTime timestamp,
    String? factId,
  }) async =>
      1;
}

class _StaticCharacterResolver implements PersonaDailyCharacterResolver {
  _StaticCharacterResolver(this.characters);
  final List<CharacterModel> characters;

  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) async =>
      characters;

  @override
  Future<CharacterModel?> getCharacter(
    String userId,
    String characterId,
  ) async =>
      characters.where((c) => c.id == characterId).firstOrNull;

  @override
  Future<CharacterModel?> getPrimaryCompanion(String userId) async =>
      characters.firstOrNull;
}

void main() {
  setUpAll(() async {
    await UserStorage.initL10n();
  });

  final characters = [
    CharacterModel(
      id: 'aria',
      name: 'Aria',
      tags: const [],
      persona: 'Persona',
      enabled: true,
      isPrimaryCompanion: true,
    ),
  ];

  testWidgets(
      'PersonaDailyMessageSettingsCard shows disabled default, contextual permission, blocked banner, and test button',
      (tester) async {
    final prefs = _TestPrefsStore();
    final backend = _TestNotificationBackend()..notificationsEnabled = false;
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: backend,
      workScheduler: _NoopScheduler(),
      contentGenerator: _NoopGenerator(),
      historyWriter: _NoopHistoryWriter(),
      characterResolver: _StaticCharacterResolver(characters),
    );

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: PersonaDailyMessageSettingsCard(
              characters: characters,
              service: service,
              userIdLoader: () async => 'u1',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Disabled by default and shows blocked banner.
    final switchWidget = tester.widget<Switch>(
      find.byKey(const ValueKey('persona_daily_enable_switch')),
    );
    expect(switchWidget.value, isFalse);
    expect(
      find.byKey(const ValueKey('persona_daily_blocked_banner')),
      findsOneWidget,
    );

    // Tapping enable shows contextual permission dialog (no exact alarm ask).
    await tester.tap(find.byKey(const ValueKey('persona_daily_enable_switch')));
    await tester.pumpAndSettle();
    expect(
      find.text(UserStorage.l10n.personaDailyPermissionExplanationTitle),
      findsOneWidget,
    );
    await tester.tap(find.text(UserStorage.l10n.personaDailyPermissionAllow));
    await tester.pumpAndSettle();

    expect(backend.requestPermissionCalls, 1);
    expect(prefs.settings.enabled, isTrue);

    // Tapping Test notice posts test notification without touching daily record.
    await tester.tap(find.byKey(const ValueKey('persona_daily_test_button')));
    await tester.pumpAndSettle();
    expect(backend.showCalls, 1);
    expect(prefs.latest, isNull);
  });

  test(
      'persona notification routing stays isolated from todo_notification_route',
      () {
    expect(
      parseTodoNotificationIntent(payload: 'persona:aria:100'),
      isNull,
    );
    final actionService = AppActionService.test();
    actionService.handleAction(
      '${AppActionService.openPersonaChatPrefix}aria:100',
      source: 'persona_notification',
    );
    expect(
      actionService.consumeIfPending(),
      '${AppActionService.openPersonaChatPrefix}aria:100',
    );
  });
}
