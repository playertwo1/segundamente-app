import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/data/services/app_action_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/character/widgets/persona_daily_message_settings_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    String? userId,
    int? messageId,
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
    String userId, {
    Set<String> excludedIds = const {},
  }) async =>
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
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  tearDownAll(() async {
    await UserStorage.setLocale(const Locale('en'));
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

    // Disabled by default and shows routine off state.
    final switchWidget = tester.widget<Switch>(
      find.byKey(const ValueKey('persona_daily_enable_switch')),
    );
    expect(switchWidget.value, isFalse);
    expect(
      find.text(UserStorage.l10n.personaDailyStateOffTitle),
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

  testWidgets('distinguishes all five states in PT and EN', (tester) async {
    final lia = CharacterModel(
      id: 'lia',
      name: 'Lia',
      tags: const [],
      persona: 'Persona',
      enabled: true,
      isPrimaryCompanion: true,
    );
    for (final locale in const [Locale('pt'), Locale('en')]) {
      await UserStorage.setLocale(locale);
      final l10n = UserStorage.l10n;
      final prefs = _TestPrefsStore();
      final backend = _TestNotificationBackend();
      final service = PersonaDailyMessageService(
        prefsStore: prefs,
        notificationBackend: backend,
        workScheduler: _NoopScheduler(),
        contentGenerator: _NoopGenerator(),
        historyWriter: _NoopHistoryWriter(),
        characterResolver: _StaticCharacterResolver([lia]),
      );

      // 1. Persona unavailable
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                key: ValueKey('${locale.languageCode}-1'),
                characters: const [],
                service: service,
                userIdLoader: () async => 'u1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.personaDailyStateNoPersonaTitle), findsOneWidget);

      // 2. Routine off + standalone test explanation
      prefs.settings = const PersonaDailyMessageSettings(
        enabled: false,
        characterId: 'lia',
        hour: 9,
        minute: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                key: ValueKey('${locale.languageCode}-2'),
                characters: [lia],
                service: service,
                userIdLoader: () async => 'u1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.personaDailyStateOffTitle), findsOneWidget);
      expect(find.text(l10n.personaDailyStateOffDesc), findsOneWidget);
      expect(find.text(l10n.personaDailyTestHint), findsOneWidget);

      // 3. Permission denied
      prefs.settings = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'lia',
        hour: 9,
        minute: 0,
      );
      backend.notificationsEnabled = false;
      backend.channelEnabled = true;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                key: ValueKey('${locale.languageCode}-3'),
                characters: [lia],
                service: service,
                userIdLoader: () async => 'u1',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.personaDailyStatePermissionDeniedTitle),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('persona_daily_open_settings')),
        findsOneWidget,
      );

      // 4. Channel blocked + saved without notice -> open chat for right persona
      backend.notificationsEnabled = true;
      backend.channelEnabled = false;
      prefs.latest = PersonaDailyDeliveryRecord(
        profileDateKey: 'u1:2026-12-20',
        userId: 'u1',
        localDateKey: '2026-12-20',
        characterId: 'lia',
        episodeId: 'ep-1',
        historySaved: true,
        notificationPosted: false,
        notificationBlocked: true,
        source: PersonaDailyMessageSource.localFallback,
        timezoneOffsetMinutes: 0,
        updatedAt: DateTime.utc(2026, 12, 20, 9, 0),
      );
      String? openedCharacterId;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                key: ValueKey('${locale.languageCode}-4'),
                characters: [lia],
                service: service,
                userIdLoader: () async => 'u1',
                onOpenConversation: (id) => openedCharacterId = id,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.personaDailyStateChannelBlockedTitle),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('persona_daily_view_chat')));
      await tester.pumpAndSettle();
      expect(openedCharacterId, 'lia');

      // 5. Scheduled (today vs tomorrow)
      backend.channelEnabled = true;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                key: ValueKey('${locale.languageCode}-5'),
                characters: [lia],
                service: service,
                userIdLoader: () async => 'u1',
                nowProvider: () => DateTime(2026, 12, 20, 8, 0),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(l10n.personaDailyStateScheduledTodayDesc('Lia')),
        findsOneWidget,
      );
    }
  });

  testWidgets(
      'refreshes status on resumed, preserves choices, and supports reduced motion & narrow 200% scale',
      (tester) async {
    await UserStorage.setLocale(const Locale('pt'));
    final l10n = UserStorage.l10n;
    final longLia = CharacterModel(
      id: 'lia',
      name: 'Lia com nome bem longo para testar corte',
      tags: const [],
      persona: 'Persona',
      enabled: true,
      isPrimaryCompanion: true,
    );
    final prefs = _TestPrefsStore()
      ..settings = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'lia',
        hour: 9,
        minute: 30,
      );
    final backend = _TestNotificationBackend()
      ..notificationsEnabled = true
      ..channelEnabled = false;
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: backend,
      workScheduler: _NoopScheduler(),
      contentGenerator: _NoopGenerator(),
      historyWriter: _NoopHistoryWriter(),
      characterResolver: _StaticCharacterResolver([longLia]),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
          disableAnimations: true,
        ),
        child: MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                characters: [longLia],
                service: service,
                userIdLoader: () async => 'u1',
                nowProvider: () => DateTime(2026, 12, 20, 10, 0),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text(l10n.personaDailyStateChannelBlockedTitle),
      findsOneWidget,
    );

    // Simulate user enabling channel in Android settings and returning to app.
    backend.channelEnabled = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(
      find.text(
        l10n.personaDailyStateScheduledTomorrowDesc(
          'Lia com nome bem longo para testar corte',
        ),
      ),
      findsOneWidget,
    );
    expect(prefs.settings.hour, 9);
    expect(prefs.settings.minute, 30);
    expect(prefs.settings.characterId, 'lia');
  });

  testWidgets(
      'blocked history button opens record.characterId over real GoRouter route even when another persona is selected',
      (tester) async {
    await UserStorage.setLocale(const Locale('pt'));
    final l10n = UserStorage.l10n;
    final aria = CharacterModel(
      id: 'aria',
      name: 'Aria',
      tags: const [],
      persona: 'Persona Aria',
      enabled: true,
      isPrimaryCompanion: true,
    );
    final theo = CharacterModel(
      id: 'theo',
      name: 'Theo',
      tags: const [],
      persona: 'Persona Theo',
      enabled: true,
      isPrimaryCompanion: false,
    );
    final prefs = _TestPrefsStore()
      ..settings = const PersonaDailyMessageSettings(
        enabled: true,
        characterId: 'theo',
        hour: 9,
        minute: 0,
      )
      ..latest = PersonaDailyDeliveryRecord(
        profileDateKey: 'u1:2026-12-20',
        userId: 'u1',
        localDateKey: '2026-12-20',
        characterId: 'aria',
        episodeId: 'ep-aria-1',
        messageId: 42,
        historySaved: true,
        notificationPosted: false,
        notificationBlocked: true,
        source: PersonaDailyMessageSource.localFallback,
        timezoneOffsetMinutes: 0,
        updatedAt: DateTime.utc(2026, 12, 20, 9, 0),
      );
    final backend = _TestNotificationBackend()
      ..notificationsEnabled = true
      ..channelEnabled = false;
    final service = PersonaDailyMessageService(
      prefsStore: prefs,
      notificationBackend: backend,
      workScheduler: _NoopScheduler(),
      contentGenerator: _NoopGenerator(),
      historyWriter: _NoopHistoryWriter(),
      characterResolver: _StaticCharacterResolver([aria, theo]),
    );

    final router = GoRouter(
      initialLocation: '/settings',
      routes: [
        GoRoute(
          path: '/settings',
          builder: (context, state) => Scaffold(
            body: SingleChildScrollView(
              child: PersonaDailyMessageSettingsCard(
                characters: [aria, theo],
                service: service,
                userIdLoader: () async => 'u1',
              ),
            ),
          ),
        ),
        GoRoute(
          path: '${AppRoutes.personaChat}/:characterId',
          builder: (context, state) {
            final characterId = state.pathParameters['characterId'] ?? '';
            final messageId = state.uri.queryParameters['messageId'] ?? '';
            return Scaffold(
              body: Text('chat:$characterId:msg:$messageId'),
            );
          },
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.personaDailyViewChat('Aria')), findsOneWidget);
    expect(find.text(l10n.personaDailyViewChat('Theo')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('persona_daily_view_chat')));
    await tester.pumpAndSettle();

    expect(find.text('chat:aria:msg:42'), findsOneWidget);
  });
}
