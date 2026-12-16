import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/local_task_executor.dart'
    show ActiveTasksTimeoutException;
import 'package:memex/data/services/sandbox_user_clone_service.dart';
import 'package:memex/domain/models/reprocess_cards_options.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/settings/widgets/debug_settings_page.dart';
import 'package:memex/ui/settings/widgets/debug_settings_screen.dart';
import 'package:memex/ui/settings/widgets/reprocess_cards_dialog.dart';
import 'package:memex/ui/settings/widgets/settings_search_screen.dart';
import 'package:memex/ui/settings/view_models/debug_settings_viewmodel.dart';
import 'package:memex/ui/settings/view_models/settings_search_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('clears failed agent contexts from debugging page', (
    tester,
  ) async {
    var clearCount = 0;

    await _pumpDebugPage(
      tester,
      onClearFailedAgentContexts: () async {
        clearCount += 1;
      },
    );

    final clearButton = find.text(UserStorage.l10n.clearFailedAgentContexts);
    await tester.scrollUntilVisible(
      clearButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(clearButton, findsOneWidget);

    await tester.tap(clearButton);
    await tester.pump();

    expect(clearCount, 1);
  });

  testWidgets('disables clear failed contexts while loading', (tester) async {
    var clearCount = 0;

    await _pumpDebugPage(
      tester,
      isClearingFailedAgentContexts: true,
      onClearFailedAgentContexts: () async {
        clearCount += 1;
      },
    );

    final clearButton = find.text(UserStorage.l10n.clearFailedAgentContexts);
    await tester.scrollUntilVisible(
      clearButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(clearButton);
    await tester.pump();

    expect(clearCount, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets(
    'search result Debug reprocess cards opens dialog and creates task',
    (tester) async {
      final dataController = _RecordingDebugSettingsDataController();
      await UserStorage.saveUser('debug-search-user');

      await tester.pumpWidget(
        MaterialApp(
          home: DebugSettingsActionScope(
            dataController: dataController,
            child: SettingsSearchScreen(
              viewModel: SettingsSearchViewModel.forTesting(),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'debug');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Debug').first);
      await tester.pumpAndSettle();

      expect(find.text('Debugging'), findsOneWidget);

      final reprocessCards = find.text(UserStorage.l10n.reprocessCards);
      await tester.scrollUntilVisible(
        reprocessCards,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(reprocessCards);
      await tester.pumpAndSettle();

      expect(find.byType(ReprocessCardsDialog), findsOneWidget);

      await tester.tap(find.text(UserStorage.l10n.startProcessing));
      await tester.pumpAndSettle();

      expect(dataController.enqueuedTasks, isEmpty);
      expect(dataController.superAgentReprocesses, hasLength(1));
      expect(
        dataController.superAgentReprocesses.single.scope,
        ReprocessCardsScope.cardsOnly,
      );
      expect(
        find.text(UserStorage.l10n.reprocessCardsTaskCreated),
        findsOneWidget,
      );
    },
  );

  testWidgets('reprocess cards dialog defaults to card-only mode', (
    tester,
  ) async {
    ReprocessCardsDebugOptions? submitted;

    await _pumpReprocessCardsLauncher(
      tester,
      onSubmitted: (options) {
        submitted = options;
      },
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.reprocessCardsCardOnly), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.reprocessCardsRerunDownstream),
      findsOneWidget,
    );

    await tester.tap(find.text(UserStorage.l10n.startProcessing));
    await tester.pumpAndSettle();

    expect(submitted, isNotNull);
    expect(submitted!.scope, ReprocessCardsScope.cardsOnly);
    expect(
      submitted!.toTaskPayload(),
      containsPair(
        ReprocessCardsPayloadKeys.scope,
        ReprocessCardsScope.cardsOnly.payloadValue,
      ),
    );
  });

  testWidgets('reprocess cards dialog submits related follow-up scope', (
    tester,
  ) async {
    ReprocessCardsDebugOptions? submitted;

    await _pumpReprocessCardsLauncher(
      tester,
      onSubmitted: (options) {
        submitted = options;
      },
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('reprocess_cards_limit_field')),
      '3',
    );
    await tester.tap(
      find.byKey(const Key('reprocess_cards_reanalyze_assets_switch')),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('reprocess_cards_mode_related_follow_ups')),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(
      find.byKey(const Key('reprocess_cards_mode_related_follow_ups')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(UserStorage.l10n.startProcessing));
    await tester.pumpAndSettle();

    final payload = submitted!.toTaskPayload();
    expect(
      payload[ReprocessCardsPayloadKeys.scope],
      ReprocessCardsScope.cardsAndRelatedFollowUps.payloadValue,
    );
    expect(payload['limit'], 3);
    expect(payload['reanalyze_assets'], isTrue);
  });

  testWidgets('inherits high-contrast AppBar foreground under AMOLED theme', (
    tester,
  ) async {
    await _pumpDebugPage(tester);

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.foregroundColor, isNull);

    final titleElement = tester.element(find.text(UserStorage.l10n.debugging));
    final titleColor = DefaultTextStyle.of(titleElement).style.color!;
    final appBarTheme = Theme.of(titleElement).appBarTheme;
    final bgColor = appBarTheme.backgroundColor!;

    expect(bgColor, AppColors.background);
    expect(titleColor, AppColors.textPrimary);
    expect(_contrastRatio(titleColor, bgColor), greaterThanOrEqualTo(4.5));

    final iconColor = appBarTheme.iconTheme!.color!;
    expect(iconColor, AppColors.textPrimary);
    expect(_contrastRatio(iconColor, bgColor), greaterThanOrEqualTo(4.5));
  });

  testWidgets('disables clear local token and blocks back nav while clearing',
      (tester) async {
    var clearTokenCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DebugSettingsPage(
                    onClearToken: () async {
                      clearTokenCalls += 1;
                    },
                    onClearData: () async {},
                    onClearFailedAgentContexts: () async {},
                    onCloneToTestUser: () async {},
                    onReprocessCards: () async {},
                    onReprocessComments: () async {},
                    onRebuildSearchIndex: () async {},
                    isClearingToken: true,
                    isClearingData: false,
                    isClearingFailedAgentContexts: false,
                    isCloningTestUser: false,
                    isReprocessingCards: false,
                    isReprocessingComments: false,
                    isRebuildingSearchIndex: false,
                  ),
                ),
              );
            },
            child: const Text('Open Debug'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Debug'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final clearTokenRow = find.text(UserStorage.l10n.clearLocalToken);
    await tester.scrollUntilVisible(
      clearTokenRow,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.tap(clearTokenRow);
    await tester.pump();
    expect(clearTokenCalls, 0);

    final popScope = tester.widget<PopScope>(find.byType(PopScope));
    expect(popScope.canPop, isFalse);

    await Navigator.of(
      tester.element(find.byType(DebugSettingsPage)),
    ).maybePop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(DebugSettingsPage), findsOneWidget);
  });

  testWidgets('disables clearLocalToken tile and shows spinner while loading', (
    tester,
  ) async {
    var clearTokenCount = 0;

    await _pumpDebugPage(
      tester,
      isClearingToken: true,
      onClearToken: () async {
        clearTokenCount += 1;
      },
    );

    final clearTokenTile = find.text(UserStorage.l10n.clearLocalToken);
    await tester.scrollUntilVisible(
      clearTokenTile,
      250,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(clearTokenTile);
    await tester.pump();

    expect(clearTokenCount, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets(
    'DebugSettingsScreen clear token dialog shows progress, timeout error, and retries to setup',
    (tester) async {
      final firstAttemptGate = Completer<void>();
      var attempts = 0;
      final dataController = _RecordingDebugSettingsDataController(
        onChangeLocalUser: (userId) async {
          expect(userId, isNull);
          attempts += 1;
          if (attempts == 1) {
            await firstAttemptGate.future;
            throw const ActiveTasksTimeoutException(
              timeout: Duration(seconds: 30),
              activeTaskCount: 1,
            );
          }
        },
      );

      final router = GoRouter(
        initialLocation: '/debug',
        routes: [
          GoRoute(
            path: '/debug',
            builder: (_, __) => DebugSettingsScreen(
              dataController: dataController,
            ),
          ),
          GoRoute(
            path: AppRoutes.userSetup,
            builder: (_, __) => const Scaffold(body: Text('user-setup-screen')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.amoledTheme,
          routerConfig: router,
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pump();

      final clearTokenTile = find.text(UserStorage.l10n.clearLocalToken);
      await tester.scrollUntilVisible(
        clearTokenTile,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(clearTokenTile);
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(UserStorage.l10n.confirm),
        ),
      );
      await tester.pump();

      expect(attempts, 1);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.clearTokenInProgress),
        findsOneWidget,
      );

      firstAttemptGate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(UserStorage.l10n.backgroundTasksStillRunningError),
        findsOneWidget,
      );
      expect(
        find.text(UserStorage.l10n.clearTokenNotClearedHint),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(UserStorage.l10n.retry),
        ),
      );
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('user-setup-screen'), findsOneWidget);
    },
  );
}

class _QueuedDebugTask {
  const _QueuedDebugTask({
    required this.taskType,
    required this.payload,
    this.bizId,
  });

  final String taskType;
  final Map<String, dynamic> payload;
  final String? bizId;
}

class _RecordingDebugSettingsDataController
    implements DebugSettingsDataController {
  _RecordingDebugSettingsDataController({this.onChangeLocalUser});

  final Future<void> Function(String? userId)? onChangeLocalUser;
  final enqueuedTasks = <_QueuedDebugTask>[];
  final superAgentReprocesses = <ReprocessCardsDebugOptions>[];

  @override
  Future<void> enqueueTask({
    required String taskType,
    required Map<String, dynamic> payload,
    String? bizId,
  }) async {
    enqueuedTasks.add(
      _QueuedDebugTask(
        taskType: taskType,
        payload: Map<String, dynamic>.from(payload),
        bizId: bizId,
      ),
    );
  }

  @override
  Future<void> startSuperAgentReprocess({
    required ReprocessCardsDebugOptions options,
  }) async {
    superAgentReprocesses.add(options);
  }

  @override
  Future<void> clearData() async {}

  @override
  Future<int> clearFailedAgentConversationContexts() async => 0;

  @override
  Future<SandboxUserCloneResult> cloneToTestUser({
    required String targetUserId,
    required bool overwriteTarget,
  }) async {
    return SandboxUserCloneResult(
      sourceUserId: 'debug-widget-user',
      targetUserId: targetUserId,
      sourceWorkspacePath: '/source',
      targetWorkspacePath: '/target',
      copiedFiles: 0,
      copiedDirectories: 0,
      skippedPaths: const [],
    );
  }

  @override
  Future<void> rebuildAllFtsIndexes() async {}

  @override
  Future<void> changeLocalUser(String? userId) async {
    if (onChangeLocalUser != null) {
      await onChangeLocalUser!(userId);
    }
  }
}

Future<void> _pumpDebugPage(
  WidgetTester tester, {
  Future<void> Function()? onClearToken,
  Future<void> Function()? onClearFailedAgentContexts,
  bool isClearingToken = false,
  bool isClearingFailedAgentContexts = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.amoledTheme,
      home: DebugSettingsPage(
        onClearToken: onClearToken ?? () async {},
        onClearData: () async {},
        onClearFailedAgentContexts: onClearFailedAgentContexts ?? () async {},
        onCloneToTestUser: () async {},
        onReprocessCards: () async {},
        onReprocessComments: () async {},
        onRebuildSearchIndex: () async {},
        isClearingToken: isClearingToken,
        isClearingData: false,
        isClearingFailedAgentContexts: isClearingFailedAgentContexts,
        isCloningTestUser: false,
        isReprocessingCards: false,
        isReprocessingComments: false,
        isRebuildingSearchIndex: false,
      ),
    ),
  );
  await tester.runAsync(() => GoogleFonts.pendingFonts());
  await tester.pump();
}

Future<void> _pumpReprocessCardsLauncher(
  WidgetTester tester, {
  required void Function(ReprocessCardsDebugOptions options) onSubmitted,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            final options = await showReprocessCardsDialog(context);
            if (options != null) onSubmitted(options);
          },
          child: const Text('Open'),
        ),
      ),
    ),
  );
}
