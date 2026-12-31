import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:memex/config/dependencies.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/data/services/lumen_sync_bootstrap.dart';
import 'package:memex/data/services/floating_chat_service.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/floating_chat_mode.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/insight/widgets/insight_screen.dart';
import 'package:memex/ui/knowledge/view_models/knowledge_base_viewmodel.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/timeline_screen.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_base_screen.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_add_button.dart';
import 'package:memex/ui/todo/widgets/todo_screen.dart';
import 'package:memex/ui/horizonte/widgets/tab_shift.dart';
import 'package:memex/ui/horizonte/widgets/today_tab_screen.dart';
import 'package:memex/ui/horizonte/widgets/inbox_tab_screen.dart';
import 'package:memex/ui/horizonte/view_models/inbox_viewmodel.dart';
import 'package:memex/ui/card_attachments/card_attachment_factory.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/data/services/card_attachment_service.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_bottom_nav_bar.dart';
import 'package:intl/intl.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_activity_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_capture_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_shortcuts_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_voice_capture_sheet.dart';
import 'package:memex/data/services/agent_foreground_task_tracker.dart';
import 'package:memex/ui/floating_chat/view_models/floating_capture_viewmodel.dart';
import 'package:memex/ui/floating_chat/widgets/floating_capture_screen.dart';
import 'package:memex/ui/user_setup/widgets/user_setup_screen.dart';
import 'package:memex/ui/app_lock/widgets/lock_screen_page.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';

import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:memex/ui/main_screen/quick_recording_transcript.dart';
import 'package:memex/ui/main_screen/quick_voice_capture_helper.dart';
import 'package:memex/ui/main_screen/widgets/radial_menu.dart';
import 'package:memex/ui/main_screen/widgets/speech_model_download_sheet.dart';
import 'package:memex/domain/models/shortcut_item.dart' as app_shortcut;
import 'package:record/record.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:memex/ui/settings/widgets/ai_service_setup_page.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_import_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/agent_background_task_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/data/services/health_service.dart';
import 'package:memex/data/services/health_strategies.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/data/services/streaming_transcriber.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:workmanager/workmanager.dart';
import 'package:health/health.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/ui/agent_activity/widgets/agent_activity_widget.dart';
import 'package:memex/ui/main_screen/widgets/ai_core_button.dart';
import 'package:memex/ui/main_screen/widgets/main_menu_drawer.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/data/services/local_server_service.dart';
import 'package:memex/data/services/app_update_service.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/routing/router.dart';
import 'package:memex/data/services/onboarding_service.dart';
import 'package:memex/data/services/demo_service.dart';
import 'package:memex/ui/core/widgets/demo_overlay.dart';
import 'package:memex/ui/main_screen/widgets/backup_intent_handler.dart';
import 'package:memex/ui/main_screen/widgets/share_intent_handler.dart';
import 'package:memex/ui/settings/widgets/backup_progress_l10n.dart';
import 'package:memex/ui/settings/widgets/backup_restore_confirm_dialog.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/ui/settings/widgets/data_import_page.dart';
import 'package:memex/domain/models/transcript_import.dart';
import 'package:memex/data/services/transcript_import_service.dart';
import 'package:memex/ui/chat/widgets/send_confirmation_view.dart';
import 'package:memex/ui/chat/widgets/open_super_agent_dialog.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:memex/data/services/app_action_link_service.dart';
import 'package:memex/data/services/app_action_service.dart';
import 'package:memex/data/services/active_assistant_notifier.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/todo_alarm_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/use_cases/complete_todo_task.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/data/services/character_initiative_notification_recovery.dart';
import 'package:memex/data/services/removed_board_cleanup.dart';
import 'package:memex/data/services/speech_transcription_service.dart';
import 'package:memex/data/services/task_handlers/llm_error_utils.dart';
import 'package:memex/utils/wakelock_manager.dart';
import 'package:memex/utils/workspace_teardown_error.dart';
import 'package:memex/data/services/clipboard_preview_service.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/ui/main_screen/widgets/clipboard_preview_card.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/app_startup.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<RootShellState> rootShellKey = GlobalKey<RootShellState>();

Future<void> _handleTodoAlarmResponse(NotificationResponse response) async {
  final payload = response.payload;
  // Daily journaling reminder taps open the new journal entry composer.
  if (payload == JournalReminderService.payloadNewEntry) {
    AppActionService.instance.handleAction(
      AppActionService.quickNoteAction,
      source: 'journal_reminder',
    );
    return;
  }
  // Persona messages share the plugin, so their taps arrive here too.
  if (payload != null && payload.startsWith('persona:')) {
    final target = payload.substring('persona:'.length);
    final parts = target.split(':');
    final characterId = parts.first;
    if (characterId.isEmpty) return;
    // Track notification open separately; never counted as a meaningful return.
    unawaited(
      PersonaMetricsService.instance.recordNotificationOpened(
        characterId: characterId,
      ),
    );
    AppActionService.instance.handleAction(
      '${AppActionService.openPersonaChatPrefix}$target',
      source: 'persona_notification',
    );
    return;
  }
  final intent = parseTodoNotificationIntent(
    payload: payload,
    actionId: response.actionId,
  );
  if (intent == null) return;
  TodoNotificationLaunch.enqueue(intent);
}

@visibleForTesting
Future<void> handleNotificationResponseForTesting(
  NotificationResponse response,
) =>
    _handleTodoAlarmResponse(response);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureBundledGoogleFonts();

  // Initialize flavor from platform (set by --flavor flag)
  AppFlavor.init(appFlavor);

  await setupLogger();

  // Before anything reads preferences, the workspace or the database.
  try {
    await BackupService.recoverInterruptedRestore();
  } catch (error, stackTrace) {
    // MemexRouter tries again and blocks the workspace if it still fails.
    getLogger('BackupService')
        .severe('Could not undo interrupted restore', error, stackTrace);
  }

  // Not awaited: a slow keystore must not delay the app. It never throws.
  unawaited(cleanRemovedBoardData());

  if (kDebugMode || AppFlavor.isDev) {
    await WakelockManager.acquire('debug_session');
  }

  await initializeStartupServices(
    initL10n: UserStorage.initL10n,
    initWorkmanager: () => Workmanager().initialize(callbackDispatcher),
    initAgentBridge: AgentBackgroundTaskService.instance.initializeNativeBridge,
    startLocalServer: LocalServerService.start,
  );
  NotificationResponse? alarmLaunchResponse;
  try {
    alarmLaunchResponse = await TodoAlarmService.instance.initialize(
      onAction: _handleTodoAlarmResponse,
    );
  } catch (error, stackTrace) {
    getLogger('TodoAlarmService')
        .warning('Todo notifications are unavailable', error, stackTrace);
  }

  // Cancel legacy pedometer background tasks on iOS without wiping newer
  // background registrations such as agent queue processing.
  if (Platform.isIOS) {
    await Workmanager().cancelByUniqueName('workmanager.background.task');
    await Workmanager().cancelByUniqueName('dailyStepSnapshotTask');
  }
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await Workmanager().registerPeriodicTask(
        lumenTodoPeriodicSyncUniqueName,
        lumenTodoPeriodicSyncTask,
        frequency: const Duration(hours: 1),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
      await Workmanager().registerPeriodicTask(
        activeAssistantNoticeTask,
        activeAssistantNoticeTask,
        frequency: const Duration(hours: 1),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.notRequired),
      );
    } catch (error, stackTrace) {
      getLogger('TodoSyncService')
          .warning('Todo periodic sync unavailable', error, stackTrace);
    }
    await ActiveAssistantService.instance.scheduleNextBriefing();
    try {
      await Workmanager().registerPeriodicTask(
        personaDailyMessagePeriodicUniqueName,
        personaDailyMessagePeriodicTask,
        frequency: const Duration(hours: 6),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.notRequired),
      );
    } catch (error, stackTrace) {
      getLogger('PersonaDailyMessageService').warning(
        'Periodic daily persona safety-net unavailable',
        error,
        stackTrace,
      );
    }
  }

  // Set status bar style & enable edge-to-edge
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  // A floating launch (F15-02 chat, F15-04 capture) starts on its sheet, not the home screen.
  FloatingChatService.instance.initialize();
  final floatingLaunch = await FloatingChatService.instance.takePendingLaunch();
  // A cold floating launch can complete or add a Todo right away; storage must be ready first.
  if (floatingLaunch != null) await MemexRouter().ensureInitialized();
  final appRouter = createAppRouter(
    rootNavigatorKey,
    () => RootShell(key: rootShellKey),
    initialLocation: floatingLaunch == null
        ? AppRoutes.home
        : AppRoutes.floatingLocationForLaunch(floatingLaunch),
  );

  // Initialize quick actions (app icon long-press shortcuts).
  const QuickActions quickActions = QuickActions();
  quickActions.initialize((String shortcutType) {
    AppActionService.instance.handleAction(
      shortcutType,
      source: 'quick_action',
    );
  });
  unawaited(AppActionLinkService.instance.initialize());

  runApp(
    MultiProvider(
      providers: dependencyProviders,
      child: MemexApp(router: appRouter),
    ),
  );
  if (alarmLaunchResponse != null) {
    unawaited(_handleTodoAlarmResponse(alarmLaunchResponse));
  }
}

/// Root route content: user check then loading / UserSetupScreen / MainScreen (Compass-style).
class RootShell extends StatefulWidget {
  const RootShell({
    super.key,
    this.inspectBackup,
    this.restoreBackup,
    this.backupIntentHandlerBuilder,
    this.mainScreenBuilder,
  });

  final Future<BackupFileInfo> Function(String path)? inspectBackup;
  final Future<bool> Function(
    String path, {
    BackupProgressCallback? onProgress,
  })? restoreBackup;
  final BackupIntentHandler Function(
    Future<void> Function(String backupFilePath) onBackupFileShared,
  )? backupIntentHandlerBuilder;
  final WidgetBuilder? mainScreenBuilder;

  @override
  State<RootShell> createState() => RootShellState();
}

class RootShellState extends State<RootShell> {
  final Logger _logger = getLogger('RootShell');
  late final BackupIntentHandler _backupIntentHandler;
  bool _hasUser = false;
  bool _onboardingComplete = false;
  bool _isChecking = true;
  bool _isLoadingFromICloud = false;
  bool _isRestoringExternalBackup = false;
  String? _pendingExternalBackupPath;
  int _mainScreenEpoch =
      0; // incremented to force full rebuild on storage switch

  @override
  void initState() {
    super.initState();
    _backupIntentHandler =
        widget.backupIntentHandlerBuilder?.call(_handleExternalBackupFile) ??
            BackupIntentHandler(
              logger: _logger,
              scaffoldMessengerKey: rootScaffoldMessengerKey,
              onBackupFileShared: _handleExternalBackupFile,
            );
    _backupIntentHandler.init();
    _checkUser();
  }

  @override
  void dispose() {
    _backupIntentHandler.dispose();
    super.dispose();
  }

  Future<void> _checkUser() async {
    final hasUser = await UserStorage.hasUser();
    var onboardingDone = await OnboardingService.isOnboardingComplete();

    // Migration: existing users who set up before the onboarding flag was added
    // should be treated as onboarding-complete.
    if (hasUser && !onboardingDone) {
      final configs = await UserStorage.getLLMConfigs();
      final hasValidConfig = configs.any((c) => c.isValid);
      if (hasValidConfig) {
        await OnboardingService.markOnboardingComplete();
        onboardingDone = true;
      }
    }

    if (hasUser) {
      LumenSyncBootstrap.ensureInitialized();
      unawaited(
        TodoSyncService.instance
            .syncNow(reason: 'lifecycle')
            .then((_) {}, onError: (_) {}),
      );
      unawaited(
        PersonaDailyMessageService.instance.reconcileOnAppOpen().then<void>(
              (_) {},
              onError: (_) {},
            ),
      );
    }

    if (mounted) {
      setState(() {
        _hasUser = hasUser;
        _onboardingComplete = onboardingDone;
        _isChecking = false;
      });
      _schedulePendingExternalBackupConsumption();
    }
  }

  void _schedulePendingExternalBackupConsumption() {
    if (_pendingExternalBackupPath == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isChecking) return;
      final pendingPath = _pendingExternalBackupPath;
      if (pendingPath == null) return;
      _pendingExternalBackupPath = null;
      unawaited(_handleExternalBackupFile(pendingPath));
    });
  }

  Future<void> _handleExternalBackupFile(String backupFilePath) async {
    if (_isChecking) {
      _pendingExternalBackupPath = backupFilePath;
      return;
    }
    if (_isRestoringExternalBackup) return;
    _isRestoringExternalBackup = true;

    try {
      final inspect = widget.inspectBackup ?? BackupService.inspectBackup;
      final backupInfo = await inspect(backupFilePath);
      if (!mounted) return;

      final isFreshInstall = !(await UserStorage.hasUser());
      if (!mounted) return;

      final confirmed = await _confirmExternalBackupRestore(
        backupInfo,
        isFreshInstall: isFreshInstall,
      );
      if (confirmed != true || !mounted) return;

      await _restoreExternalBackup(backupInfo.path);
    } catch (e) {
      if (mounted) {
        final errorMessage = e is ActiveTasksTimeoutException
            ? formatWorkspaceTeardownError(e)
            : UserStorage.l10n.restoreFailed(e);
        final messenger = rootScaffoldMessengerKey.currentState;
        if (messenger != null) {
          ToastHelper.showErrorWithKey(
            rootScaffoldMessengerKey,
            errorMessage,
          );
        } else {
          ToastHelper.showError(context, errorMessage);
        }
      }
    } finally {
      _isRestoringExternalBackup = false;
    }
  }

  Future<bool?> _confirmExternalBackupRestore(
    BackupFileInfo backupInfo, {
    required bool isFreshInstall,
  }) {
    final dialogContext = rootNavigatorKey.currentContext ?? context;

    return showDialog<bool>(
      context: dialogContext,
      builder: (_) => BackupRestoreConfirmDialog(
        backupInfo: backupInfo,
        isFreshInstall: isFreshInstall,
      ),
    );
  }

  Future<void> _restoreExternalBackup(String backupFilePath) async {
    final dialogContext = rootNavigatorKey.currentContext ?? context;
    final restore = widget.restoreBackup ?? MemexRouter().restoreBackup;
    await runExternalBackupRestoreFlow(
      dialogContext: dialogContext,
      isMounted: () => mounted,
      restoreBackup: (onProgress) async {
        final ok = await restore(backupFilePath, onProgress: onProgress);
        if (ok) {
          await OnboardingService.markOnboardingComplete();
        }
        return ok;
      },
      resetRootShell: resetAndRecheck,
    );
  }

  void _onUserCreated() async {
    // Check iCloud BEFORE any other awaits to avoid timing issues
    final userId = await UserStorage.getUserId();
    bool isICloud = false;
    if (userId != null) {
      final loc = await UserStorage.getWorkspaceStorageLocation(userId);
      isICloud = loc == StorageLocation.icloud;
    }

    await OnboardingService.markOnboardingComplete();
    // Wires persona edits to the Lumen sync already in this first session.
    LumenSyncBootstrap.ensureInitialized();

    if (isICloud && mounted) {
      setState(() => _isLoadingFromICloud = true);
      // Wait for the loading UI to actually render before starting heavy work
      await Future.delayed(const Duration(milliseconds: 100));
      await MemexRouter().applyWorkspaceStorageChange();
      if (mounted) {
        setState(() {
          _isLoadingFromICloud = false;
          _hasUser = true;
          _onboardingComplete = true;
        });
      }
    } else if (mounted) {
      setState(() {
        _hasUser = true;
        _onboardingComplete = true;
      });
    }
  }

  /// Reset state and re-check user. Called after account deletion, storage
  /// switch, or backup restore.
  void resetAndRecheck() {
    setState(() {
      _hasUser = false;
      _onboardingComplete = false;
      _isChecking = true;
      _mainScreenEpoch++;
    });
    _checkUser();
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: AgentLogoLoading()));
    }
    if (_isLoadingFromICloud) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AgentLogoLoading(),
              const SizedBox(height: 16),
              Text(
                UserStorage.l10n.loadingFromICloud,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!_hasUser || !_onboardingComplete) {
      return UserSetupScreen(
        onUserCreated: _onUserCreated,
        onRestoreBackupFile: _handleExternalBackupFile,
      );
    }
    if (widget.mainScreenBuilder != null) {
      return KeyedSubtree(
        key: ValueKey(_mainScreenEpoch),
        child: widget.mainScreenBuilder!(context),
      );
    }
    return MultiProvider(
      key: ValueKey(_mainScreenEpoch),
      providers: [
        ChangeNotifierProvider<TimelineViewModel>(
          create: (c) =>
              TimelineViewModel(router: c.read<MemexRouter>())..init(),
        ),
        ChangeNotifierProvider<InsightViewModel>(
          create: (c) => InsightViewModel(router: c.read<MemexRouter>()),
        ),
        ChangeNotifierProvider<KnowledgeBaseViewModel>(
          create: (c) => KnowledgeBaseViewModel(router: c.read<MemexRouter>()),
        ),
        ChangeNotifierProvider<TodoViewModel>(
          create: (c) => TodoViewModel(router: c.read<MemexRouter>()),
        ),
        ChangeNotifierProvider<PersonaAvatarViewModel>(
          create: (c) => PersonaAvatarViewModel(router: c.read<MemexRouter>()),
        ),
        ChangeNotifierProvider<InboxViewModel>(
          create: (c) => InboxViewModel(router: c.read<MemexRouter>()),
        ),
      ],
      child: const MainScreen(),
    );
  }
}

class MemexApp extends StatefulWidget {
  const MemexApp({super.key, required this.router});

  final GoRouter router;

  @override
  State<MemexApp> createState() => _MemexAppState();
}

class _MemexAppState extends State<MemexApp> with WidgetsBindingObserver {
  bool _hasUser = false;
  bool _isLocked = true; // Default to locked on start
  bool _requiresAuth = true; // Whether actual authentication is required
  DateTime? _lastPausedTime; // Track when app was paused
  StreamSubscription<FloatingLaunch>? _floatingChatSubscription;
  StreamSubscription<void>? _mainOpenedSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _floatingChatSubscription =
        FloatingChatService.instance.openRequests.listen((launch) {
      final location = AppRoutes.floatingLocationForLaunch(launch);
      final matches = widget.router.routerDelegate.currentConfiguration;
      final top = matches.matches.lastOrNull;
      final current =
          top is ImperativeRouteMatch ? top.matches.uri : matches.uri;
      if (launch.mode == FloatingChatMode.bubble &&
          current.toString() == location) {
        return;
      }
      unawaited(widget.router.push(location));
    });
    _mainOpenedSubscription = FloatingChatService.instance.mainOpened.listen((
      _,
    ) {
      final matches = widget.router.routerDelegate.currentConfiguration;
      final top = matches.matches.lastOrNull;
      final uri = top is ImperativeRouteMatch ? top.matches.uri : matches.uri;
      if (const {
        AppRoutes.floatingChat,
        AppRoutes.floatingCapture,
        AppRoutes.floatingTodoAdd,
        AppRoutes.floatingTodoComplete,
      }.contains(uri.path)) {
        widget.router.go(AppRoutes.home);
      }
    });
    _checkUser();
    _checkLockSettings();
  }

  Future<void> _checkLockSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final isLockEnabled = prefs.getBool('app_lock_enabled') ?? false;
    if (mounted) {
      setState(() {
        // If lock is strictly required only when enabled, we update _isLocked.
        // Default _isLocked is true. If disabled, we unlock immediately.
        if (!isLockEnabled) {
          _isLocked = false;
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _floatingChatSubscription?.cancel();
    _mainOpenedSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(
        LocalTaskExecutor.instance.recordGracefulShutdown(
          reason: 'app_lifecycle_paused',
        ),
      );
      unawaited(AgentBackgroundTaskService.instance.onAppPaused());
      _lastPausedTime = DateTime.now();
      _checkLockSettingsBeforeLocking();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(LocalTaskExecutor.instance.clearGracefulShutdownMarker());
      unawaited(AgentBackgroundTaskService.instance.onAppResumed());
      unawaited(PersonaDailyMessageService.instance.reconcileOnAppOpen());
      unawaited(
        TodoSyncService.instance
            .syncNow(reason: 'lifecycle')
            .then((_) {}, onError: (_) {}),
      );
      MemexRouter().scheduleAutoBackupCheck(trigger: 'foreground');
      _checkGracePeriod();
    } else if (state == AppLifecycleState.detached) {
      unawaited(
        LocalTaskExecutor.instance.recordGracefulShutdown(
          reason: 'app_lifecycle_detached',
        ),
      );
    }
  }

  Future<void> _checkLockSettingsBeforeLocking() async {
    final prefs = await SharedPreferences.getInstance();
    final isLockEnabled = prefs.getBool('app_lock_enabled') ?? false;
    if (isLockEnabled && mounted) {
      setState(() {
        _isLocked = true;
        _requiresAuth = false; // Just show privacy screen initially
      });
    }
  }

  Future<void> _checkGracePeriod() async {
    if (!_isLocked) return;

    if (_lastPausedTime != null) {
      final difference = DateTime.now().difference(_lastPausedTime!);
      // If less than 5 minutes, unlock automatically
      if (difference.inMinutes < 5) {
        if (mounted) {
          setState(() {
            _isLocked = false;
          });
        }
      } else {
        // More than 5 minutes, require auth
        if (mounted) {
          setState(() {
            _requiresAuth = true;
          });
        }
      }
    } else {
      // No pause time recorded (e.g. cold start), require auth
      if (mounted) {
        setState(() {
          _requiresAuth = true;
        });
      }
    }
  }

  Future<void> _checkUser() async {
    final hasUser = await UserStorage.hasUser();
    if (mounted) {
      setState(() {
        _hasUser = hasUser;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: UserStorage.localeNotifier,
      builder: (context, locale, _) {
        return MaterialApp.router(
          title: 'Segunda Mente',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          theme: AppTheme.amoledTheme,
          locale: locale,
          routerConfig: widget.router,
          builder: (context, child) {
            return AppActionReadiness(
              canHandleActions: !_isLocked,
              child: Stack(
                children: [
                  if (child != null) child,
                  const DemoOverlay(),
                  if (_isLocked && _hasUser)
                    _requiresAuth
                        ? LockScreen(
                            onUnlock: () {
                              setState(() {
                                _isLocked = false;
                              });
                            },
                          )
                        : const PrivacyScreen(),
                ],
              ),
            );
          },
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
        );
      },
    );
  }
}

class AppActionReadiness extends InheritedWidget {
  const AppActionReadiness({
    super.key,
    required this.canHandleActions,
    required super.child,
  });

  final bool canHandleActions;

  static bool of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<AppActionReadiness>()
            ?.canHandleActions ??
        true;
  }

  @override
  bool updateShouldNotify(AppActionReadiness oldWidget) {
    return canHandleActions != oldWidget.canHandleActions;
  }
}

/// Drains [TodoNotificationLaunch] intents only when [AppActionReadiness] allows
/// handling actions (i.e. after the app lock overlay is unlocked).
class TodoNotificationGate extends StatefulWidget {
  const TodoNotificationGate({
    super.key,
    required this.router,
    required this.scaffoldMessengerKey,
    required this.onOpenTodoScreen,
    this.cancelNotice,
    this.recordNotificationTapped,
    this.ensureInitialized = true,
    required this.child,
  });

  final MemexRouter router;
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;
  final VoidCallback onOpenTodoScreen;
  final Future<void> Function(String taskId)? cancelNotice;
  final Future<void> Function({required String taskId})?
      recordNotificationTapped;
  final bool ensureInitialized;
  final Widget child;

  @override
  State<TodoNotificationGate> createState() => _TodoNotificationGateState();
}

class _TodoNotificationGateState extends State<TodoNotificationGate>
    with WidgetsBindingObserver {
  final Logger _logger = getLogger('TodoNotificationGate');
  bool _canHandleActions = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TodoNotificationLaunch.pendingRevision.addListener(_consumeIfReady);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _canHandleActions = AppActionReadiness.of(context);
    if (_canHandleActions) {
      _consumeIfReady();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _canHandleActions &&
        TodoNotificationLaunch.hasPending) {
      _consumeIfReady();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TodoNotificationLaunch.pendingRevision.removeListener(_consumeIfReady);
    super.dispose();
  }

  void _consumeIfReady() {
    if (!mounted || !_canHandleActions || _isProcessing) return;
    if (!TodoNotificationLaunch.hasPending) return;
    _isProcessing = true;
    unawaited(_drain());
  }

  Future<void> _drain() async {
    try {
      while (mounted && _canHandleActions) {
        final intent = TodoNotificationLaunch.takeNext();
        if (intent == null) break;
        await _handleIntent(intent);
      }
    } finally {
      _isProcessing = false;
      if (mounted && _canHandleActions && TodoNotificationLaunch.hasPending) {
        _consumeIfReady();
      }
    }
  }

  Future<void> _recordAlarmTapIfApplicable(
    TodoNotificationIntent intent,
  ) async {
    final taskId = intent.taskId?.trim();
    if (intent.source != TodoNotificationSource.alarm ||
        taskId == null ||
        taskId.isEmpty) {
      return;
    }
    try {
      final recordTap = widget.recordNotificationTapped ??
          TodoAlarmService.instance.recordNotificationTapped;
      await recordTap(taskId: taskId);
    } catch (error, stackTrace) {
      _logger.warning(
        'Could not record Todo alarm tap telemetry (${intent.kind.name})',
        error,
        stackTrace,
      );
    }
  }

  Future<void> _handleIntent(TodoNotificationIntent intent) async {
    switch (intent.kind) {
      case TodoNotificationActionKind.openTask:
      case TodoNotificationActionKind.editTask:
      case TodoNotificationActionKind.openAssistant:
        TodoNotificationLaunch.askScreenTarget(intent);
        widget.onOpenTodoScreen();
        return;
      case TodoNotificationActionKind.completeTask:
        await _recordAlarmTapIfApplicable(intent);
        if (widget.ensureInitialized) {
          await widget.router.ensureInitialized();
        }
        final result = await CompleteTodoTask(
          router: widget.router,
          cancelNotice: widget.cancelNotice ??
              ActiveAssistantNotifier.instance.cancelTaskNotice,
        ).completeById(intent.taskId ?? '');
        if (!mounted) return;
        final l10n = UserStorage.l10n;
        switch (result.status) {
          case CompleteTodoStatus.completed:
            TodoNotificationLaunch.notifyMutation();
            ToastHelper.showSuccessWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationCompleted,
            );
          case CompleteTodoStatus.alreadyCompleted:
            ToastHelper.showInfoWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationAlreadyCompleted,
            );
          case CompleteTodoStatus.missing:
            ToastHelper.showInfoWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationUnavailable,
            );
          case CompleteTodoStatus.loadFailed:
            _logger.warning(
              'Could not load Todo before notification completion (${intent.source.name})',
              result.error,
            );
            ToastHelper.showErrorWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoLoadFailed,
            );
          case CompleteTodoStatus.writeFailed:
            _logger.warning(
              'Could not complete Todo from notification (${intent.source.name})',
              result.error,
            );
            ToastHelper.showErrorWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationCompleteFailed,
            );
        }
        return;
      case TodoNotificationActionKind.snoozeAlarm:
        await _recordAlarmTapIfApplicable(intent);
        if (widget.ensureInitialized) {
          await widget.router.ensureInitialized();
        }
        final result = await widget.router.snoozeTodo(intent.taskId ?? '');
        if (!mounted) return;
        final l10n = UserStorage.l10n;
        result.when(
          onOk: (_) {
            TodoNotificationLaunch.notifyMutation();
            ToastHelper.showInfoWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationSnoozed,
            );
          },
          onError: (error, stackTrace) {
            _logger.warning(
              'Could not snooze Todo alarm from notification',
              error,
              stackTrace,
            );
            ToastHelper.showErrorWithKey(
              widget.scaffoldMessengerKey,
              l10n.todoNotificationSnoozeFailed,
            );
          },
        );
        return;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _currentTab = HorizonteBottomNavBar.journalIndex;
  final GlobalKey<TodoScreenState> _todoScreenKey =
      GlobalKey<TodoScreenState>();
  final GlobalKey<TimelineScreenState> _timelineKey =
      GlobalKey<TimelineScreenState>();
  final GlobalKey<KnowledgeBaseScreenState> _knowledgeBaseKey =
      GlobalKey<KnowledgeBaseScreenState>();
  final MemexRouter _memexRouter = MemexRouter();
  final EventBusService _eventBus = EventBusService.instance;
  final ClipboardPreviewService _clipboardPreviewService =
      ClipboardPreviewService.instance;
  Timer? _memoryButtonTapTimer;
  int _memoryButtonTapCount = 0;
  bool _isImportingSharedFiles = false;
  final Logger _logger = getLogger('MainScreen');

  // Radial Menu & Recording State
  bool _isRadialMenuOpen = false;
  final List<app_shortcut.ShortcutItem> _shortcuts = [];
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _recordingPath;
  StreamingTranscriber? _quickTranscriber;
  StreamSubscription<Uint8List>? _quickAudioSub;
  final BytesBuilder _quickPcmBuffer = BytesBuilder();

  /// Ten minutes of 16 kHz mono PCM; past it the recording ends by itself and
  /// what was said is transcribed.
  static const int _maxQuickPcmBytes = 10 * 60 * 16000 * 2;
  String _quickTranscribedText = '';
  Object? _quickTranscriptionError;
  bool _isQuickCalibrating = false;
  bool _isQuickRecordingPaused = false;
  bool _isRadialMenuVoiceActive = false;
  Offset _centerButtonCenter = Offset.zero;
  final GlobalKey<RadialMenuState> _radialMenuKey =
      GlobalKey<RadialMenuState>();
  final GlobalKey _aiButtonKey = GlobalKey();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _mainStackKey = GlobalKey();
  bool _isInvalidConfigDialogShowing = false;
  bool _isErrorNotificationDialogShowing = false;
  bool _earlyUpdateCheckStarted = false;
  late final ShareIntentHandler _shareIntentHandler;
  ClipboardPreviewCandidate? _homeClipboardCandidate;
  bool _isCheckingHomeClipboard = false;
  StreamSubscription<String>? _appActionSubscription;
  bool _canHandleAppActions = false;
  bool _hasRequestedInitialAppActionCheck = false;
  bool _isAppActionCheckScheduled = false;
  StreamSubscription<TaskActivitySnapshot>? _taskActivitySubscription;
  StreamSubscription<AgentForegroundTaskSnapshot>? _foregroundTaskSubscription;
  TaskActivitySnapshot _taskActivitySnapshot =
      const TaskActivitySnapshot.empty();
  AgentForegroundTaskSnapshot _foregroundTaskSnapshot =
      const AgentForegroundTaskSnapshot.empty();
  final Set<String> _queueBatchIds = <String>{};
  int _activeBackgroundTasks = 0;
  final List<double> _quickAudioSamples = <double>[];

  // Agent Button Position - REMOVED (Moved to Main App)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DemoService.instance.addListener(_onDemoChanged);
    if (AppDatabase.isInitialized) {
      _subscribeTaskActivityStream();
      _subscribeForegroundTaskTracker();
    }
    // Init event bus connection and local DB (delay to ensure token is loaded)
    Future.delayed(const Duration(seconds: 1), () async {
      final userId = await UserStorage.getUserId();
      if (userId != null && !AppDatabase.isInitialized) {
        await AppDatabase.init(userId);
      }
      if (mounted && AppDatabase.isInitialized) {
        _subscribeTaskActivityStream();
        _subscribeForegroundTaskTracker();
        unawaited(context.read<InboxViewModel>().ensureLoaded());
      }
      _eventBus.connect();

      // Start onboarding demo on first launch
      if (userId != null) {
        DemoService.instance.start(userId);
      }
      unawaited(_recoverBlockedPersonaNotifications());
    });

    // Health reads compete with Timeline first paint. Wait until the
    // home shell has had a chance to load cards.
    Future.delayed(const Duration(seconds: 5), () {
      if (!mounted) return;
      _logger.info('initState: Starting comprehensive health check...');
      _checkAndReportHealthData().catchError((error, stackTrace) {
        _logger.severe(
          '❌ Error in _checkAndReportHealthData: $error',
          error,
          stackTrace,
        );
      });
    });

    // Start auto input collection and quantity check
    _logger.info('initState: Starting Auto Input collection check...');

    _eventBus.addHandler(
      EventBusMessageType.invalidModelConfig,
      _handleInvalidModelConfig,
    );
    _eventBus.addHandler(
      EventBusMessageType.errorNotification,
      _handleErrorNotification,
    );

    _shareIntentHandler = ShareIntentHandler(
      logger: _logger,
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      onSharedDraft: (data) {
        if (!mounted) return;
        setState(() => _homeClipboardCandidate = null);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _openSuperAgentDialog(
            initialDraftText: data.text,
            initialImages: data.images,
            initialImageOriginalFilenames: _originalFilenamesFromImages(
              data.images,
            ),
          );
        });
      },
      onImportFilesShared: _handleSharedImportFiles,
    )..init();

    AppActionService.instance.attach();
    _appActionSubscription = AppActionService.instance.actionStream.listen((_) {
      _consumeAppActionIfReady(waitForLateAction: false);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_checkHomeClipboardPreview());
    });
    _scheduleEarlyUpdateCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final canHandleActions = AppActionReadiness.of(context);
    _canHandleAppActions = canHandleActions;

    if (!_canHandleAppActions) return;
    if (!_hasRequestedInitialAppActionCheck) {
      _hasRequestedInitialAppActionCheck = true;
      _consumeAppActionIfReady(waitForLateAction: true);
      return;
    }
    if (AppActionService.instance.hasPendingAction) {
      _consumeAppActionIfReady(waitForLateAction: false);
    }
  }

  void _scheduleEarlyUpdateCheck() {
    final service = AppUpdateService.instance;
    if (!service.isSupported || _earlyUpdateCheckStarted) return;
    _earlyUpdateCheckStarted = true;
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      unawaited(_checkEarlyUpdateInBackground());
    });
  }

  Future<void> _checkEarlyUpdateInBackground() async {
    final service = AppUpdateService.instance;
    try {
      if (!await service.shouldRunAutoCheck()) return;
      final settings = await service.loadSettings();
      final result = await service.checkForUpdate(manual: false);
      if (!mounted || result.status != AppUpdateCheckStatus.updateAvailable) {
        return;
      }

      final update = result.update!;
      if (settings.autoDownloadAndInstall) {
        await _downloadAndInstallEarlyUpdate(update);
      } else {
        _showEarlyUpdateDialog(update);
      }
    } catch (e, st) {
      _logger.warning('Early update check failed: $e', e, st);
    }
  }

  void _showEarlyUpdateDialog(AppUpdateInfo update) {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    showDialog<void>(
      context: context,
      builder: (context) {
        final notes = update.releaseNotes.trim();
        return AlertDialog(
          title: Text(UserStorage.l10n.earlyUpdateDialogTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(UserStorage.l10n.earlyUpdateFound(update.versionName)),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    UserStorage.l10n.earlyUpdateReleaseNotes,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(notes, maxLines: 8, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(UserStorage.l10n.cancel),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                unawaited(_downloadAndInstallEarlyUpdate(update));
              },
              icon: const Icon(Icons.download, size: 18),
              label: Text(UserStorage.l10n.earlyUpdateDownloadAndInstall),
            ),
          ],
        );
      },
    );
  }

  Future<void> _downloadAndInstallEarlyUpdate(AppUpdateInfo update) async {
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      ToastHelper.showInfo(
        context,
        UserStorage.l10n.earlyUpdateDownloadingPercent(0),
      );
    }

    try {
      final download = await AppUpdateService.instance.downloadUpdate(update);
      final install = await AppUpdateService.instance.installUpdate(
        download.apkPath,
      );
      switch (install.status) {
        case AppUpdateInstallStatus.started:
          ToastHelper.showSuccessWithKey(
            rootScaffoldMessengerKey,
            UserStorage.l10n.earlyUpdateInstallStarted,
          );
        case AppUpdateInstallStatus.permissionRequired:
          ToastHelper.showInfoWithKey(
            rootScaffoldMessengerKey,
            UserStorage.l10n.earlyUpdateInstallPermissionRequired,
          );
        case AppUpdateInstallStatus.unsupported:
          break;
      }
    } catch (e) {
      if (e is AppUpdateWifiRequiredException) {
        ToastHelper.showInfoWithKey(
          rootScaffoldMessengerKey,
          UserStorage.l10n.earlyUpdateSkippedMobile,
        );
      } else {
        ToastHelper.showErrorWithKey(rootScaffoldMessengerKey, e);
      }
    }
  }

  void _handleInvalidModelConfig(EventBusMessage message) {
    if (!mounted) return;
    if (message is! InvalidModelConfigMessage) return;

    if (shouldSuppressInvalidModelDialog(message)) {
      return;
    }

    // Check if dialog is already showing to prevent stacking
    if (_isInvalidConfigDialogShowing) return;

    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    setState(() => _isInvalidConfigDialogShowing = true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.warning),
        content: Text(
          UserStorage.l10n.invalidModelConfigDetailed(
            message.agentId,
            message.configKey,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (mounted) {
                setState(() => _isInvalidConfigDialogShowing = false);
              }
            },
            child: Text(UserStorage.l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (mounted) {
                setState(() => _isInvalidConfigDialogShowing = false);
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AiServiceSetupPage(),
                ),
              );
            },
            child: Text(UserStorage.l10n.modelConfig),
          ),
        ],
      ),
    ).then((_) {
      if (mounted) {
        setState(() => _isInvalidConfigDialogShowing = false);
      }
    });
  }

  void _handleErrorNotification(EventBusMessage message) {
    if (!mounted) return;
    if (message is! ErrorNotificationMessage) return;
    if (_isErrorNotificationDialogShowing) return;

    final context = rootNavigatorKey.currentContext;
    if (context == null) return;

    setState(() => _isErrorNotificationDialogShowing = true);

    final isAuthError = message.errorCategory == 'authenticationError';

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.llmErrorDialogTitle),
        content: Text(message.errorMessage),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (mounted) {
                setState(() => _isErrorNotificationDialogShowing = false);
              }
            },
            child: Text(UserStorage.l10n.cancel),
          ),
          if (isAuthError)
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                if (mounted) {
                  setState(() => _isErrorNotificationDialogShowing = false);
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AiServiceSetupPage(),
                  ),
                );
              },
              child: Text(UserStorage.l10n.goToModelConfig),
            ),
        ],
      ),
    ).then((_) {
      if (mounted) setState(() => _isErrorNotificationDialogShowing = false);
    });
  }

  void _onDemoChanged() {
    if (!mounted) return;
    final demo = DemoService.instance;

    // When demo advances to tapKnowledgeTab, refresh the knowledge base
    // so the demo-written guide file appears.
    if (demo.currentStep == DemoStep.tapKnowledgeTab) {
      _knowledgeBaseKey.currentState?.scrollToTopAndRefresh();
    }

    setState(() {});
  }

  Future<void> _handleAICoreButtonTap() async {
    if (!mounted) return;

    if (DemoService.instance.currentStep == DemoStep.tapSend) {
      setState(() => _homeClipboardCandidate = null);
      _openSuperAgentDialog(initialDraftText: DemoService.instance.prefillText);
      return;
    }

    if (_homeClipboardCandidate != null) {
      setState(() => _homeClipboardCandidate = null);
    }

    await _openHorizonteCaptureMenu();
  }

  void _openSuperAgentDialog({
    String? initialDraftText,
    List<XFile> initialImages = const [],
    Map<String, String> initialImageOriginalFilenames = const {},
    List<Map<String, String>> initialFiles = const [],
  }) {
    openSuperAgentDialog(
      context,
      initialDraftText: initialDraftText,
      initialImages: initialImages,
      initialImageOriginalFilenames: initialImageOriginalFilenames,
      initialFiles: initialFiles,
    );
  }

  Map<String, String> _originalFilenamesFromImages(List<XFile> images) {
    return {
      for (final image in images)
        if (image.name.trim().isNotEmpty) image.path: image.name,
    };
  }

  Offset _resolveCenterButtonCenter() {
    final RenderBox? buttonBox =
        _aiButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final RenderBox? stackBox =
        _mainStackKey.currentContext?.findRenderObject() as RenderBox?;

    if (buttonBox != null && stackBox != null) {
      final buttonSize = buttonBox.size;
      final buttonPosition = stackBox.globalToLocal(
        buttonBox.localToGlobal(Offset.zero),
      );
      return buttonPosition +
          Offset(buttonSize.width / 2, buttonSize.height / 2);
    }
    final size = MediaQuery.of(context).size;
    return Offset(size.width / 2, size.height - 24 - 32);
  }

  void _openRadialMenuWithoutRecording() {
    _centerButtonCenter = _resolveCenterButtonCenter();
    setState(() {
      _isRadialMenuOpen = true;
      _isRadialMenuVoiceActive = false;
    });
  }

  void _handleAICoreButtonLongPressStart() {
    _centerButtonCenter = _resolveCenterButtonCenter();

    setState(() {
      _isRadialMenuOpen = true;
      _isRadialMenuVoiceActive = true;
    });
    unawaited(_startRecording());
    HapticFeedback.mediumImpact();
  }

  void _handleAICoreButtonLongPressMoveUpdate(
    LongPressMoveUpdateDetails details,
  ) {
    if (_isRadialMenuOpen) {
      // coordinates in 'details' are local to the AICoreButton.
      // We need to transform them to be relative to the same space as _centerButtonCenter (the Stack).
      final touchPosInStack = _centerButtonCenter +
          (details.localPosition -
              const Offset(AICoreButton.size / 2, AICoreButton.size / 2));
      _radialMenuKey.currentState?.handleUpdate(touchPosInStack);
    }
  }

  void _handleAICoreButtonLongPressEnd(LongPressEndDetails details) {
    if (_isRadialMenuOpen) {
      _radialMenuKey.currentState?.handleRelease();
    }
  }

  /// Check and report health data
  ///
  /// Flow:
  /// 1. Iterate all supported health data types
  /// 2. Check if report conditions are met (e.g. 30/60 min interval, permission, new data)
  /// 3. If met, aggregate data into dailySummary
  /// 4. If any new data, call API to report aggregated data
  /// 5. On success, update last report date for each type
  Future<void> _checkAndReportHealthData() async {
    try {
      _logger.info('=== Starting comprehensive health check ===');

      // Detect if previous pedometer access crashed the app — skip this launch only
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('pedometer_attempting') == true) {
        _logger.warning(
          'Pedometer crash detected from previous launch, skipping this session',
        );
        await prefs.remove('pedometer_attempting');
        // Set in-memory flag only — will retry on next app launch
        PedometerFetcher.skipThisSession = true;
      }

      final healthService = HealthService();
      Map<String, Map<String, dynamic>> dailySummary = {};

      // Use only the types registered in HealthService (Android: STEPS only,
      // iOS: all types). This respects the platform-specific strategy config.
      final typesToCheck = healthService.registeredTypes;

      // Skip health data collection if fitness permission is not granted
      // (permissions are now requested via System Authorization page)
      final fitnessStatus = Platform.isIOS
          ? await Permission.sensors.status
          : await Permission.activityRecognition.status;
      _logger.info('Fitness permission status: $fitnessStatus');
      if (!fitnessStatus.isGranted && !fitnessStatus.isLimited) {
        _logger.info(
          'Fitness permission not granted, skipping health data collection',
        );
        return;
      }

      _logger.info(
        'Types to check: ${typesToCheck.map((t) => t.name).toList()}',
      );
      Map<HealthDataType, dynamic> newlyFetchedData = {};

      for (var type in typesToCheck) {
        _logger.info('Checking and preparing $type...');
        final data = await healthService.checkAndPrepareData(type);
        if (data != null) {
          if (data is Map && data.isNotEmpty) {
            newlyFetchedData[type] = data;

            // Merge into dailySummary
            data.forEach((dateStr, val) {
              if (!dailySummary.containsKey(dateStr)) {
                dailySummary[dateStr] = {};
              }

              // Custom merging logic depends on the shape of data
              final typeName = type.name;
              if (val is Map) {
                // If it's already a map (like heart rate min/max), merge directly or nest
                if (type == HealthDataType.HEART_RATE ||
                    type == HealthDataType.RESTING_HEART_RATE) {
                  dailySummary[dateStr]![typeName.toLowerCase()] = val;
                } else if (type == HealthDataType.BLOOD_OXYGEN) {
                  dailySummary[dateStr]!['blood_oxygen'] = val;
                } else if (type == HealthDataType.SLEEP_ASLEEP) {
                  dailySummary[dateStr]!['sleep'] = val;
                } else {
                  dailySummary[dateStr]![typeName.toLowerCase()] = val;
                }
              } else if (val is List) {
                if (type == HealthDataType.BLOOD_PRESSURE_SYSTOLIC ||
                    type == HealthDataType.BLOOD_PRESSURE_DIASTOLIC) {
                  // Merge systolic and diastolic into a single 'blood_pressure' array based on the 'time' key
                  dailySummary[dateStr]!['blood_pressure'] ??= [];
                  List existing = dailySummary[dateStr]!['blood_pressure'];
                  for (var item in val) {
                    var found = existing.where(
                      (e) => e['time'] == item['time'],
                    );
                    if (found.isNotEmpty) {
                      found.first.addAll(item);
                    } else {
                      existing.add(Map<String, dynamic>.from(item));
                    }
                  }
                } else if (type == HealthDataType.WORKOUT) {
                  dailySummary[dateStr]!['workout'] = val;
                } else {
                  dailySummary[dateStr]![typeName.toLowerCase()] = val;
                }
              } else {
                // primitive like int/double
                dailySummary[dateStr]![typeName.toLowerCase()] = val;
              }
            });
          }
        }
      }

      if (dailySummary.isEmpty) {
        _logger.info('No new health data to report');
        return;
      }

      _logger.info(
        'Reporting health summary to server for ${dailySummary.length} days...',
      );
      final success = await _memexRouter.reportDailyHealthSummary(dailySummary);

      if (success) {
        _logger.info('✅ Successfully reported health summary.');
        // Mark success for all types that were fetched
        for (var entry in newlyFetchedData.entries) {
          await healthService.markReportSuccess(entry.key, entry.value);
        }
      } else {
        _logger.warning(
          '❌ Failed to report health summary to server, will retry next time',
        );
      }
    } catch (e, stackTrace) {
      _logger.severe(
        '❌ Failed to check and report health data: $e',
        e,
        stackTrace,
      );
    }
  }

  @override
  void dispose() {
    DemoService.instance.removeListener(_onDemoChanged);
    WidgetsBinding.instance.removeObserver(this);
    _memoryButtonTapTimer?.cancel();
    unawaited(_quickAudioSub?.cancel());
    _quickTranscriber?.dispose();
    unawaited(_audioRecorder.dispose());
    _appActionSubscription?.cancel();
    _taskActivitySubscription?.cancel();
    _foregroundTaskSubscription?.cancel();
    AppActionService.instance.detach();
    _shareIntentHandler.dispose();
    _eventBus.removeHandler(
      EventBusMessageType.invalidModelConfig,
      _handleInvalidModelConfig,
    );
    _eventBus.removeHandler(
      EventBusMessageType.errorNotification,
      _handleErrorNotification,
    );
    // Note: do not disconnect event bus here; other screens may still use it
    super.dispose();
  }

  void _resetQuickRecordingState({bool closeRadialMenu = false}) {
    unawaited(_quickAudioSub?.cancel());
    _quickAudioSub = null;
    _quickTranscriber?.dispose();
    _quickTranscriber = null;
    _quickPcmBuffer.clear();
    _quickAudioSamples.clear();
    _quickTranscribedText = '';
    _quickTranscriptionError = null;
    _recordingPath = null;
    _isQuickRecordingPaused = false;
    if (closeRadialMenu && mounted) {
      setState(() {
        _isRadialMenuOpen = false;
        _isQuickCalibrating = false;
      });
    } else if (closeRadialMenu) {
      _isRadialMenuOpen = false;
      _isQuickCalibrating = false;
    }
  }

  Future<void> _startRecording() async {
    final speechService = SpeechTranscriptionService.instance;
    _logger.info('Starting quick recording');

    final result = await startQuickVoiceCapture(
      requiresLocalModelDownload: speechService.requiresLocalModelDownload,
      requestMicrophonePermission: () => Permission.microphone.request(),
      supportsStreamingTranscription:
          speechService.supportsStreamingTranscription,
      initTranscriber: () async {
        _quickTranscribedText = '';
        _quickPcmBuffer.clear();
        _logger.info('Initializing streaming transcriber for quick recording');
        _quickTranscriber = StreamingTranscriber(
          onTextChanged: (fullText) {
            _quickTranscribedText = fullText;
            if (mounted) setState(() {});
          },
        );
        await _quickTranscriber!.init();
        _logger.info('Streaming transcriber initialized for quick recording');
      },
      startAudioStream: () {
        _quickTranscribedText = '';
        _quickPcmBuffer.clear();
        _logger.info('Starting PCM audio stream for quick recording');
        return _audioRecorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1,
          ),
        );
      },
      isStillActive: () => mounted && _isRadialMenuOpen,
      cleanupPartialState: () =>
          _resetQuickRecordingState(closeRadialMenu: true),
    );

    if (!mounted) return;

    switch (result.status) {
      case QuickVoiceStartStatus.requiresModelDownload:
        _showSpeechModelDownloadDialog();
      case QuickVoiceStartStatus.permissionDenied:
      case QuickVoiceStartStatus.permissionPermanentlyDenied:
        presentQuickVoiceStartFeedback(context, result);
      case QuickVoiceStartStatus.failed:
        _logger.severe(
          'Error starting quick recording',
          result.error,
          result.stackTrace,
        );
        presentQuickVoiceStartFeedback(context, result);
      case QuickVoiceStartStatus.abortedBeforeStart:
        break;
      case QuickVoiceStartStatus.started:
        _quickAudioSub = result.audioStream!.listen((chunk) {
          _quickPcmBuffer.add(chunk);
          if (_quickPcmBuffer.length >= _maxQuickPcmBytes) {
            _handleShortcutSelect(null);
            return;
          }
          _quickTranscriber?.addAudioChunk(chunk);
          _recordQuickAudioLevel(chunk);
        });
        _recordingPath = 'streaming'; // marker that recording is active
    }
  }

  void _recordQuickAudioLevel(Uint8List chunk) {
    if (chunk.length < 2) return;
    var peak = 0;
    for (var i = 0; i + 1 < chunk.length; i += 2) {
      final raw = chunk[i] | (chunk[i + 1] << 8);
      final signed = raw >= 0x8000 ? raw - 0x10000 : raw;
      final absSample = signed < 0 ? -signed : signed;
      if (absSample > peak) peak = absSample;
    }
    final normalized = (peak / 32768.0).clamp(0.0, 1.0);
    _quickAudioSamples.add(normalized);
    if (_quickAudioSamples.length > 48) {
      _quickAudioSamples.removeAt(0);
    }
  }

  void _showSpeechModelDownloadDialog() {
    final sizeMB = WhisperService.modelSizeMB.toInt();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(UserStorage.l10n.speechModelDownloadTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(UserStorage.l10n.speechModelDownloadDesc(sizeMB)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _downloadSpeechModel(autoStart: true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(UserStorage.l10n.speechModelStartDownload),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(UserStorage.l10n.cancel),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadSpeechModel({bool autoStart = false}) async {
    await showSpeechModelDownloadSheet(
      context,
      autoStart: autoStart,
      onOpenSettings: () {
        if (!mounted) return;
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SettingsPage()));
      },
    );
  }

  Future<void> _stopRecording({bool cancel = false}) async {
    try {
      await _quickAudioSub?.cancel();
      _quickAudioSub = null;
      await _audioRecorder.stop();

      _quickTranscriber?.dispose();
      _quickTranscriber = null;

      if (cancel) {
        _quickPcmBuffer.clear();
        _quickTranscribedText = '';
        _quickTranscriptionError = null;
        _recordingPath = null;
        _isQuickRecordingPaused = false;
        return;
      }

      // Final transcription from accumulated PCM (local or cloud via service).
      // Use samples — not a temp WAV named with epoch ms — so AssetSafetyService
      // never misreads the filename suffix as duration seconds.
      final result = await finalizeQuickRecordingTranscript(
        pcmBytes: _quickPcmBuffer.toBytes(),
        existingText: _quickTranscribedText,
        transcribeSamples:
            SpeechTranscriptionService.instance.transcribeSamples,
      );
      _quickTranscribedText = result.text;
      _quickTranscriptionError = result.error;
      if (result.hasError) {
        _logger.severe(
          'Quick recording transcription failed: ${result.error}',
          result.error,
        );
      }
      _quickPcmBuffer.clear();
    } catch (e) {
      _logger.severe('Error stopping recording: $e', e);
    }
  }

  void _handleShortcutSelect(app_shortcut.ShortcutItem? item) async {
    final hasRecording = _recordingPath != null;

    if (item != null) {
      if (mounted) setState(() => _isRadialMenuOpen = false);
      _openSuperAgentDialog(initialDraftText: item.content);
    } else if (hasRecording) {
      // Show calibrating state — keep menu open
      if (mounted) setState(() => _isQuickCalibrating = true);

      await _stopRecording(cancel: false);
      if (!mounted) return;

      // Now dismiss and submit
      setState(() {
        _isRadialMenuOpen = false;
        _isQuickCalibrating = false;
      });
      if (_quickTranscribedText.isNotEmpty) {
        _openSuperAgentDialog(initialDraftText: _quickTranscribedText);
      } else if (_quickTranscriptionError != null) {
        final error = _quickTranscriptionError!;
        ToastHelper.showError(
          context,
          getLocalizedErrorMessage(classifyError(error), error),
        );
      } else {
        ToastHelper.showInfo(context, UserStorage.l10n.speechNoResult);
      }
      _quickTranscribedText = '';
      _quickTranscriptionError = null;
      _recordingPath = null;
    } else {
      if (mounted) setState(() => _isRadialMenuOpen = false);
    }
  }

  void _handleRadialCancel() async {
    await _stopRecording(cancel: true);
    if (mounted) {
      setState(() => _isRadialMenuOpen = false);
    }
  }

  /// Consume a pending app action (quick action or deep link) once the main UI
  /// is ready and the app-lock overlay is not active.
  void _consumeAppActionIfReady({required bool waitForLateAction}) {
    if (!_canHandleAppActions || _isAppActionCheckScheduled) return;
    _isAppActionCheckScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_canHandleAppActions) {
        _isAppActionCheckScheduled = false;
        return;
      }

      final action = waitForLateAction
          ? await AppActionService.instance.consumePendingAction()
          : AppActionService.instance.consumeIfPending();
      _isAppActionCheckScheduled = false;

      if (!mounted || !_canHandleAppActions) return;
      _handleAppAction(action);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _openTodoRouteIfNeeded() {
    final router = GoRouter.of(context);
    final matches = router.routerDelegate.currentConfiguration;
    final top = matches.matches.lastOrNull;
    final current = top is ImperativeRouteMatch ? top.matches.uri : matches.uri;
    if (current.path != AppRoutes.todo) {
      unawaited(context.push(AppRoutes.todo));
    }
  }

  void _handleAppAction(String? action) {
    if (action == null) return;
    if (action == AppActionService.openTodoAction) {
      _openTodoRouteIfNeeded();
      return;
    }
    if (action.startsWith(AppActionService.openPersonaChatPrefix)) {
      final target = action.substring(
        AppActionService.openPersonaChatPrefix.length,
      );
      final parts = target.split(':');
      final characterId = parts.first;
      final messageId = parts.length > 1 ? int.tryParse(parts[1]) : null;
      final route = messageId == null
          ? '${AppRoutes.personaChat}/$characterId'
          : '${AppRoutes.personaChat}/$characterId?messageId=$messageId';
      context.push(route);
      return;
    }
    if (action == AppActionService.openTimelineAction) {
      setState(() => _currentTab = HorizonteBottomNavBar.journalIndex);
      context.go(AppRoutes.home);
      return;
    }
    if (action != AppActionService.quickNoteAction) {
      _logger.info('Ignoring unsupported app action: $action');
      return;
    }

    _logger.info('Quick note app action: opening Super Agent');
    setState(() => _homeClipboardCandidate = null);
    _openSuperAgentDialog();
  }

  Future<void> _handleSharedImportFiles(List<String> filePaths) async {
    if (_isImportingSharedFiles) return;

    final importPaths = filePaths
        .where((path) => path.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (importPaths.isEmpty) return;

    _isImportingSharedFiles = true;
    try {
      if (!mounted) return;
      if (sharedPathsArePlainText(importPaths)) {
        await _confirmAndStorePlainText(importPaths);
        return;
      }
      final attachments = chatAttachmentsFromPaths(importPaths);
      if (attachments != null) {
        _openSuperAgentDialog(initialFiles: attachments);
        return;
      }
      final confirmed = await _confirmSharedFileImport();
      if (confirmed != true || !mounted) return;

      await _importSharedFiles(importPaths);
    } catch (e, stackTrace) {
      _logger.severe('Error importing shared files: $e', e, stackTrace);
      if (mounted) {
        ToastHelper.showError(context, UserStorage.l10n.operationFailed(e));
      }
    } finally {
      _isImportingSharedFiles = false;
    }
  }

  Future<bool?> _confirmSharedFileImport() {
    final dialogContext = rootNavigatorKey.currentContext ?? context;

    return showDialog<bool>(
      context: dialogContext,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(UserStorage.l10n.dataImportTitle),
        content: Text(UserStorage.l10n.dataImportDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(UserStorage.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(UserStorage.l10n.confirmImport),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndStorePlainText(List<String> paths) async {
    final sources = <TranscriptImport>[];
    for (final path in paths) {
      sources.add(TranscriptImport.parse(await File(path).readAsBytes()));
    }
    final accepted = await _askSendConfirmation(TranscriptBatch(sources));
    if (!accepted || !mounted) return;
    final saved = await _storeConfirmedImport(
      sources: sources,
      sessionPrefix: 'txt',
    );
    if (!mounted || !saved) return;
    ToastHelper.showSuccess(context, UserStorage.l10n.dataImportSuccess);
    // O texto já foi confirmado; abre o chat com ele pronto para enviar.
    _openSuperAgentDialog(
      initialDraftText: TranscriptBatch(sources).outgoingText,
    );
  }

  Future<bool> _askSendConfirmation(TranscriptBatch batch) {
    final dialogContext = rootNavigatorKey.currentContext ?? context;
    return showSendConfirmationDialog(
      context: dialogContext,
      outgoingText: batch.outgoingText,
      timestampsFound: batch.timestampsFound,
      pdfUnsupported: batch.pdfUnsupported,
    );
  }

  Future<bool> _storeConfirmedImport({
    required List<TranscriptImport> sources,
    required String sessionPrefix,
  }) async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) {
      throw StateError('user missing');
    }
    return TranscriptImportService().saveIfConfirmed(
      userId: userId,
      sessionId: '${sessionPrefix}_${DateTime.now().millisecondsSinceEpoch}',
      sources: sources,
      confirmed: true,
    );
  }

  Future<void> _importSharedFiles(List<String> filePaths) async {
    final dialogContext = rootNavigatorKey.currentContext ?? context;
    final rootNavigator = Navigator.of(dialogContext, rootNavigator: true);
    var statusText = UserStorage.l10n.dataImportImporting;
    StateSetter? setProgressState;
    var progressDialogOpen = false;

    showDialog<void>(
      context: dialogContext,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          setProgressState = setState;
          return AlertDialog(
            backgroundColor: AppColors.surface,
            content: Row(
              children: [
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(statusText)),
              ],
            ),
          );
        },
      ),
    );
    progressDialogOpen = true;

    try {
      final result = await _memexRouter.importFilesToUserSettingsImported(
        filePaths,
        onProgress: (status) {
          setProgressState?.call(() {
            statusText = status;
          });
        },
      );

      if (!mounted || !rootNavigator.mounted) return;
      if (progressDialogOpen) {
        rootNavigator.pop();
        progressDialogOpen = false;
      }

      await result.when<Future<void>>(
        onOk: (importResult) async {
          ToastHelper.showSuccess(context, UserStorage.l10n.dataImportSuccess);
          await _chooseSharedImportProcessing(importResult);
        },
        onError: (error, _) async {
          ToastHelper.showError(
            context,
            UserStorage.l10n.operationFailed(error),
          );
        },
      );
    } catch (_) {
      if (mounted && rootNavigator.mounted && progressDialogOpen) {
        rootNavigator.pop();
      }
      rethrow;
    }
  }

  Future<void> _chooseSharedImportProcessing(FileImportResult result) async {
    final dialogContext = rootNavigatorKey.currentContext ?? context;
    final options = await showDialog<ImportProcessingOptions>(
      context: dialogContext,
      builder: (context) => ImportProcessingOptionsDialog(result: result),
    );

    if (!mounted || options == null) return;

    if (!options.hasProcessing) {
      ToastHelper.showSuccess(context, UserStorage.l10n.dataImportOnlyStored);
      return;
    }

    final viewModel = DataImportViewModel(router: _memexRouter);
    final queued = await viewModel.startSuperAgentProcessing(result, options);
    if (!mounted) return;

    if (queued) {
      ToastHelper.showSuccess(context, UserStorage.l10n.dataImportQueued);
    } else {
      ToastHelper.showError(
        context,
        UserStorage.l10n.operationFailed(
          viewModel.errorMessage ?? UserStorage.l10n.unknownError,
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Reset consumed-action dedup so the same shortcut can be triggered
      // on the next foreground session.
      AppActionService.instance.resetConsumed();
      // Re-evaluate blocked persona notifications when leaving foreground so
      // markers preserved during resumed can be posted once.
      unawaited(_recoverBlockedPersonaNotifications());
    }
    // when app enters foreground, ensure event bus is connected
    if (state == AppLifecycleState.resumed) {
      if (!_eventBus.isConnected) {
        _eventBus.connect();
      }
      // Consume any app action that arrived while in background. Use a
      // synchronous check because platform callbacks normally fire before
      // resumed; foreground link events are handled by actionStream.
      if (_canHandleAppActions && AppActionService.instance.hasPendingAction) {
        _consumeAppActionIfReady(waitForLateAction: false);
      } else {
        unawaited(_checkHomeClipboardPreview());
      }
      unawaited(_recoverBlockedPersonaNotifications());
    }
  }

  Future<void> _recoverBlockedPersonaNotifications() async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) return;
    await CharacterInitiativeNotificationRecovery.instance.recoverForUser(
      userId,
    );
  }

  Future<void> _checkHomeClipboardPreview() async {
    if (_isCheckingHomeClipboard || DemoService.instance.isActive) {
      _logger.info(
        'Home clipboard preview check skipped: '
        'checking=$_isCheckingHomeClipboard, demo=${DemoService.instance.isActive}',
      );
      return;
    }

    _logger.info('Home clipboard preview check started');
    _isCheckingHomeClipboard = true;
    final candidate = await _clipboardPreviewService.fetchUnhandledCandidate();
    _isCheckingHomeClipboard = false;

    if (!mounted) return;
    _logger.info(
      'Home clipboard preview check result: '
      '${_describeHomeClipboardCandidate(candidate)}',
    );
    setState(() => _homeClipboardCandidate = candidate);
  }

  String _describeHomeClipboardCandidate(ClipboardPreviewCandidate? candidate) {
    if (candidate == null) return '<none>';
    if (candidate.isImage) {
      return 'image mime=${candidate.mimeType}, fileName=${candidate.fileName}, '
          'uri=${candidate.imageUri}';
    }
    return 'text len=${candidate.text?.runes.length ?? 0}';
  }

  Future<void> _openHomeClipboardInSuperAgent() async {
    final candidate = _homeClipboardCandidate;
    if (candidate == null) return;

    if (candidate.isImage) {
      final image = await _clipboardPreviewService.materializeImage(candidate);
      if (image == null) {
        ToastHelper.showInfoWithKey(
          rootScaffoldMessengerKey,
          UserStorage.l10n.clipboardPreviewImageFailed,
        );
        return;
      }
      await _clipboardPreviewService.markHandled(candidate);
      if (!mounted) return;
      setState(() => _homeClipboardCandidate = null);
      final originalFileName = candidate.fileName;
      _openSuperAgentDialog(
        initialImages: [image],
        initialImageOriginalFilenames:
            originalFileName == null || originalFileName.trim().isEmpty
                ? const {}
                : {image.path: originalFileName},
      );
      return;
    }

    final text = candidate.text;
    if (text == null || text.isEmpty) return;

    final source = TranscriptImport.fromText(text);
    final accepted = await _askSendConfirmation(TranscriptBatch([source]));
    if (!accepted || !mounted) return;

    try {
      await _storeConfirmedImport(sources: [source], sessionPrefix: 'paste');
    } catch (e, stackTrace) {
      _logger.severe('Pasted transcript was not stored: $e', e, stackTrace);
      if (mounted) {
        ToastHelper.showError(context, UserStorage.l10n.operationFailed(e));
      }
      // Not handled: the preview stays so the text can be tried again.
      return;
    }
    if (!mounted) return;

    await _clipboardPreviewService.markHandled(candidate);
    if (!mounted) return;
    setState(() => _homeClipboardCandidate = null);
    _openSuperAgentDialog(initialDraftText: text);
  }

  Future<void> _dismissHomeClipboardPreview() async {
    final candidate = _homeClipboardCandidate;
    if (candidate == null) return;

    await _clipboardPreviewService.markHandled(candidate);
    if (!mounted) return;
    setState(() => _homeClipboardCandidate = null);
  }

  @override
  Widget build(BuildContext context) {
    return TodoNotificationGate(
      router: _memexRouter,
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      onOpenTodoScreen: _openTodoRouteIfNeeded,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: Brightness.light,
          systemNavigationBarContrastEnforced: false,
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          key: _scaffoldKey,
          drawer: MainMenuDrawer(
            currentTab:
                _currentTab == HorizonteBottomNavBar.journalIndex ? 0 : -1,
            isTodoSelected: _currentTab == HorizonteBottomNavBar.tasksIndex,
            onSelectTab: (tab) =>
                tab == 0 ? _handleTimelineTabTap() : _handleLibraryTabTap(),
            onOpenChat: _openSuperAgentDialog,
            // Past sessions, where each one opens its report.
            onOpenChatHistory: () => context.push(
              AppRoutes.chatHistory,
              extra: {'agentName': 'memex_agent'},
            ),
            onOpenTodo: () => _handleHorizonteTabTap(
              HorizonteBottomNavBar.tasksIndex,
            ),
            onOpenCalendar: () =>
                context.push(AppRoutes.calendar, extra: DateTime.now()),
            onOpenMap: () => context.push(AppRoutes.journalMap),
            onOpenTags: _openTagTree,
            onOpenTopics: () => context.push(AppRoutes.topics),
            onOpenSavedViews: _openSavedViews,
            onOpenGlossary: () => context.push(AppRoutes.glossary),
            onOpenMemory: () => context.push(AppRoutes.memory),
            onOpenInsights: () {
              final viewModel = context.read<InsightViewModel>();
              unawaited(viewModel.ensureLoaded());
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => InsightScreen(viewModel: viewModel),
                ),
              );
            },
            onOpenPersonas: () => context.push(AppRoutes.characterConfig),
            onOpenMediaLibrary: () => context.push(AppRoutes.mediaLibrary),
            onOpenActivity: () => context.push(AppRoutes.activity),
            onOpenProfile: () => context.push(AppRoutes.personalCenter),
          ),
          extendBody: false,
          resizeToAvoidBottomInset: false,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Stack(
            key: _mainStackKey,
            children: [
              Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        // Main content wrapped in SafeArea
                        SafeArea(
                          bottom: false,
                          child: Column(
                            children: [
                              Expanded(
                                child: ListenableBuilder(
                                  listenable: Listenable.merge([
                                    context.read<TodoViewModel>(),
                                    context.read<TimelineViewModel>(),
                                  ]),
                                  builder: (context, _) {
                                    final todoViewModel =
                                        context.read<TodoViewModel>();
                                    final timelineViewModel =
                                        context.read<TimelineViewModel>();
                                    final todayOrOverdueTasks = <TodoItem>[
                                      for (final group
                                          in todoViewModel.todaySections)
                                        if (group.key !=
                                            TodoTodaySectionKey.undated)
                                          ...group.items,
                                    ];
                                    final orbitActive = _recordingPath !=
                                            null ||
                                        _isQuickCalibrating ||
                                        _activeBackgroundTasks > 0 ||
                                        _foregroundTaskSnapshot.hasActiveTasks;
                                    return TabShift(
                                      index: _currentTab,
                                      child: IndexedStack(
                                        index: _currentTab,
                                        children: [
                                          TodayTabScreen(
                                            onMenuTap: _handleMenuTap,
                                            onOpenSearch: () =>
                                                context.push(AppRoutes.search),
                                            onOrbitTap: _openHorizonteActivity,
                                            isOrbitActive: orbitActive,
                                            onOpenChat: _openSuperAgentDialog,
                                            onOpenJournal: () =>
                                                _handleHorizonteTabTap(
                                              HorizonteBottomNavBar
                                                  .journalIndex,
                                            ),
                                            onOpenTasks: () =>
                                                _handleHorizonteTabTap(
                                              HorizonteBottomNavBar.tasksIndex,
                                            ),
                                            onOpenCalendar: () => context.push(
                                              AppRoutes.calendar,
                                              extra: DateTime.now(),
                                            ),
                                            tasks: [
                                              for (final item
                                                  in todayOrOverdueTasks)
                                                _todayTask(todoViewModel, item),
                                            ],
                                            overdueCount:
                                                todoViewModel.overdueCount,
                                            entries: [
                                              for (final card
                                                  in timelineViewModel.cards
                                                      .take(3))
                                                _todayEntry(card),
                                            ],
                                            entriesToday: timelineViewModel
                                                .cards
                                                .where((card) =>
                                                    DateUtils.isSameDay(
                                                        card.timestamp
                                                            .toLocal(),
                                                        DateTime.now()))
                                                .length,
                                          ),
                                          TodoScreen(
                                            key: _todoScreenKey,
                                            viewModel: todoViewModel,
                                            showAddButton: false,
                                            onMenuTap: _handleMenuTap,
                                            onOrbitTap: _openHorizonteActivity,
                                            isOrbitActive: orbitActive,
                                          ),
                                          TimelineScreen(
                                            key: _timelineKey,
                                            viewModel: timelineViewModel,
                                            insightViewModel: context
                                                .read<InsightViewModel>(),
                                            personaAvatarViewModel: context
                                                .read<PersonaAvatarViewModel>(),
                                            onMenuTap: _handleMenuTap,
                                            menuButtonKey: DemoService
                                                .instance.knowledgeTabKey,
                                            onOrbitTap: _openHorizonteActivity,
                                            isOrbitActive: orbitActive,
                                          ),
                                          ListenableBuilder(
                                            listenable:
                                                context.read<InboxViewModel>(),
                                            builder: (context, _) =>
                                                InboxTabScreen(
                                              items: _inboxItems(
                                                  context
                                                      .read<InboxViewModel>(),
                                                  todayOrOverdueTasks),
                                              onMenuTap: _handleMenuTap,
                                              onOpenSearch: () => context
                                                  .push(AppRoutes.search),
                                              onOrbitTap:
                                                  _openHorizonteActivity,
                                              isOrbitActive: orbitActive,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (_homeClipboardCandidate != null)
                          _buildHomeClipboardPreview(),

                        const Positioned(
                          bottom: 12,
                          left: 0,
                          right: 0,
                          child: Center(child: AgentActivityWidget()),
                        ),
                      ],
                    ),
                  ),
                  HorizonteBottomNavBar(
                    currentIndex: _currentTab,
                    onTap: _handleHorizonteTabTap,
                    // On the tasks tab the same place adds a task.
                    trailing: _currentTab == HorizonteBottomNavBar.tasksIndex
                        ? _buildAddTaskButton()
                        : _buildCaptureButton(),
                  ),
                ],
              ),
              if (_isRadialMenuOpen)
                RadialMenu(
                  key: _radialMenuKey,
                  items: _shortcuts,
                  center: _centerButtonCenter,
                  visible: _isRadialMenuOpen,
                  onItemSelected: _handleShortcutSelect,
                  onCancel: _handleRadialCancel,
                  onViewAsList: _openHorizonteShortcutsList,
                  transcriptText: _quickTranscribedText.isNotEmpty
                      ? _quickTranscribedText
                      : null,
                  isCalibrating: _isQuickCalibrating,
                  isVoiceActive: _isRadialMenuVoiceActive,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeClipboardPreview() {
    final candidate = _homeClipboardCandidate;
    if (candidate == null) return const SizedBox.shrink();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 12,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 8),
        child: ClipboardPreviewCard(
          candidate: candidate,
          onPaste: _openHomeClipboardInSuperAgent,
          onDismiss: _dismissHomeClipboardPreview,
        ),
      ),
    );
  }

  TodayTask _todayTask(TodoViewModel viewModel, TodoItem item) {
    final time = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(item.dueTime ?? '');
    return TodayTask(
      title: item.text,
      meta: _formatTodoMeta(item),
      hour: time == null
          ? null
          : int.parse(time.group(1)!) + int.parse(time.group(2)!) / 60,
      onComplete: () => viewModel.toggleDone(item),
    );
  }

  TodayEntry _todayEntry(TimelineCardModel card) {
    final title = card.title?.trim() ?? '';
    final text = card.rawText?.trim().split('\n').first ?? '';
    final date = DateFormat('dd/MM · HH:mm').format(card.timestamp.toLocal());
    return TodayEntry(
      // Without a title or text the date is the only name it has.
      title: title.isNotEmpty ? title : (text.isNotEmpty ? text : date),
      meta: date,
      onOpen: (origin) => context.push(
        AppRoutes.timelineCardDetailFor(card.id),
        extra: origin,
      ),
    );
  }

  /// What needs a decision or an answer, each with its origin written.
  List<HorizonteInboxItem> _inboxItems(
    InboxViewModel inbox,
    List<TodoItem> tasks,
  ) {
    final l10n = UserStorage.l10n;
    final now = DateTime.now();
    final today = DateFormat('yyyy-MM-dd').format(now);
    return [
      for (final item in inbox.pending)
        HorizonteInboxItem(
          id: item.id,
          title: '',
          subtitle: switch (item.type) {
            CardAttachmentType.clarificationRequest => l10n.inboxOriginQuestion,
            CardAttachmentType.systemAction => l10n.inboxOriginProposal,
            _ => l10n.inboxOriginComment,
          },
          category: InboxFilter.unread,
          content: CardAttachmentFactory.build(item, inSheet: false),
        ),
      for (final thread in inbox.personas)
        HorizonteInboxItem(
          id: 'persona_${thread.character.id}',
          title: thread.character.name,
          subtitle: thread.lastMessage ?? l10n.inboxPhotoOrAction,
          category: InboxFilter.personas,
          time: switch (thread.lastMessageAt?.toLocal()) {
            null => null,
            final at when DateUtils.isSameDay(at, now) =>
              DateFormat('HH:mm').format(at),
            final at => DateFormat('dd/MM').format(at),
          },
          leading: CharacterAvatar(
            avatar: thread.character.avatar,
            name: thread.character.name,
            size: 44,
          ),
          // It leaves once the conversation is read.
          dismissible: false,
          onTap: () => context.push(
            '${AppRoutes.personaChat}/${thread.character.id}',
          ),
        ),
      for (final item in tasks)
        if (item.dueDate case final date? when date.compareTo(today) < 0)
          HorizonteInboxItem(
            id: item.id,
            title: item.text,
            subtitle: l10n.inboxOverdueTask(
              DateFormat('dd/MM').format(DateTime.parse(date)),
            ),
            category: InboxFilter.unread,
            onTap: () {
              _handleHorizonteTabTap(HorizonteBottomNavBar.tasksIndex);
              unawaited(_todoScreenKey.currentState?.openTask(item));
            },
          ),
    ];
  }

  String? _formatTodoMeta(TodoItem item) {
    final parts = <String>[
      if (item.dueDate != null && item.dueDate!.trim().isNotEmpty)
        item.dueDate!.trim(),
      if (item.dueTime != null && item.dueTime!.trim().isNotEmpty)
        item.dueTime!.trim(),
    ];
    if (parts.isNotEmpty) return parts.join(' · ');
    final due = item.due.trim();
    return due.isNotEmpty ? due : null;
  }

  Widget _buildAddTaskButton() => Semantics(
        button: true,
        label: UserStorage.l10n.todoAdd,
        child: TodoAddButton(
          key: const ValueKey('todo_add'),
          onTap: () => _todoScreenKey.currentState?.addTask(),
        ),
      );

  /// Capture button beside the persistent Horizonte bar.
  Widget _buildCaptureButton() {
    return Semantics(
      button: true,
      label: UserStorage.l10n.captureButtonLabel,
      customSemanticsActions: {
        CustomSemanticsAction(
          label: UserStorage.l10n.horizonteShortcutsListTitle,
        ): _openRadialMenuWithoutRecording,
      },
      child: AICoreButton(
        key: DemoService.instance.isActive
            ? DemoService.instance.addButtonKey
            : _aiButtonKey,
        onTap: () {
          // Advance first so _handleAICoreButtonTap sees tapSend step for prefill
          DemoService.instance.tryAdvance(DemoStep.tapAddButton);
          _handleAICoreButtonTap();
        },
        onLongPress: _handleAICoreButtonLongPressStart,
        onLongPressMoveUpdate: _handleAICoreButtonLongPressMoveUpdate,
        onLongPressEnd: _handleAICoreButtonLongPressEnd,
      ),
    );
  }

  void _handleMenuTap() {
    // The demo's "open Knowledge" step targets the menu button; go straight there.
    if (DemoService.instance.currentStep == DemoStep.tapKnowledgeTab) {
      _handleLibraryTabTap();
      DemoService.instance.tryAdvance(DemoStep.tapKnowledgeTab);
      return;
    }
    _scaffoldKey.currentState?.openDrawer();
  }

  /// Opens the tag tree and, when a tag is chosen, shows it on the timeline.
  Future<void> _openTagTree() async {
    final tag = await context.push<String>(AppRoutes.tags);
    if (tag == null || !mounted) return;
    setState(() => _currentTab = HorizonteBottomNavBar.journalIndex);
    final timeline = context.read<TimelineViewModel>();
    timeline.setViewMode(TimelineViewMode.timeline);
    timeline.setActiveFilter(tag);
    timeline.loadCards(refresh: true);
  }

  /// Opens the saved views and shows the chosen one on the timeline.
  Future<void> _openSavedViews() async {
    final tags = await context.push<List<String>>(AppRoutes.savedViews);
    if (tags == null || !mounted) return;
    setState(() => _currentTab = HorizonteBottomNavBar.journalIndex);
    final timeline = context.read<TimelineViewModel>();
    timeline.setViewMode(TimelineViewMode.timeline);
    timeline.setTagFilters(tags);
    timeline.loadCards(refresh: true);
  }

  Future<void> _openHorizonteCaptureMenu() async {
    final action = await showHorizonteCaptureSheet(context: context);
    if (!mounted || action == null) return;
    switch (action) {
      case HorizonteCaptureAction.writeNote:
        await _openQuickNoteCapture();
        break;
      case HorizonteCaptureAction.talk:
        _openSuperAgentDialog();
        break;
      case HorizonteCaptureAction.recordAudio:
        await _openVoiceCaptureWithReview();
        break;
      case HorizonteCaptureAction.createTask:
        await _openNewTaskEditor();
        break;
      case HorizonteCaptureAction.openShortcuts:
        await _openHorizonteShortcutsList();
        break;
    }
  }

  Future<void> _openVoiceCaptureWithReview() async {
    final reviewedText = await showHorizonteVoiceCaptureSheet(
      context: context,
      onDownloadModel: () {
        if (mounted) unawaited(_downloadSpeechModel(autoStart: true));
      },
    );
    if (!mounted || reviewedText == null || reviewedText.trim().isEmpty) return;
    _openSuperAgentDialog(initialDraftText: reviewedText.trim());
  }

  void _subscribeTaskActivityStream() {
    if (!AppDatabase.isInitialized) return;
    _taskActivitySubscription?.cancel();
    _taskActivitySubscription =
        LocalTaskExecutor.instance.runnableTaskActivitySnapshotStream.listen(
      (snapshot) {
        if (!mounted) return;
        final count = snapshot.total;
        setState(() {
          _taskActivitySnapshot = snapshot;
          _activeBackgroundTasks = count;
          _syncQueueBatchIds();
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        _logger.warning(
          'Task activity stream failed',
          error,
          stackTrace,
        );
      },
    );
  }

  void _subscribeForegroundTaskTracker() {
    if (!AppDatabase.isInitialized) return;
    _foregroundTaskSubscription?.cancel();
    _foregroundTaskSubscription =
        AgentForegroundTaskTracker.instance.watchSnapshot().listen(
      (snapshot) {
        if (!mounted) return;
        setState(() {
          _foregroundTaskSnapshot = snapshot;
          _syncQueueBatchIds();
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        _logger.warning(
          'Foreground task tracker stream failed',
          error,
          stackTrace,
        );
      },
    );
  }

  Future<void> _pauseQuickRecording() async {
    if (_recordingPath == null || _isQuickRecordingPaused) return;
    try {
      await _audioRecorder.pause();
      if (mounted) setState(() => _isQuickRecordingPaused = true);
    } catch (e, stackTrace) {
      _logger.warning('Could not pause quick recording', e, stackTrace);
    }
  }

  Future<void> _resumeQuickRecording() async {
    if (_recordingPath == null || !_isQuickRecordingPaused) return;
    try {
      await _audioRecorder.resume();
      if (mounted) setState(() => _isQuickRecordingPaused = false);
    } catch (e, stackTrace) {
      _logger.warning('Could not resume quick recording', e, stackTrace);
    }
  }

  Future<void> _resumeBackgroundTasks() async {
    try {
      await AgentForegroundTaskTracker.instance.clearPause();
      final userId = await UserStorage.getUserId();
      if (userId != null && userId.isNotEmpty) {
        unawaited(
          LocalTaskExecutor.instance.drainAvailableTasks(
            userId: userId,
            ownerKind: TaskQueueOwnerKind.foreground,
          ),
        );
      }
    } catch (e, stackTrace) {
      _logger.warning('Could not resume background tasks', e, stackTrace);
    }
  }

  void _syncQueueBatchIds() {
    final combinedActiveIds = <String>{
      ..._taskActivitySnapshot.activeTaskIds,
      ..._foregroundTaskSnapshot.activeTaskIds,
    };
    if (combinedActiveIds.isEmpty &&
        _activeBackgroundTasks == 0 &&
        !_foregroundTaskSnapshot.hasActiveTasks) {
      _queueBatchIds.clear();
    } else {
      _queueBatchIds.addAll(combinedActiveIds);
    }
  }

  Future<void> _openQuickNoteCapture() async {
    final router = context.read<MemexRouter>();
    final viewModel = FloatingCaptureViewModel(
      router: router,
      mode: FloatingChatMode.note,
    );
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => FloatingCaptureScreen(viewModel: viewModel),
        ),
      );
    } finally {
      viewModel.dispose();
    }
  }

  Future<void> _openNewTaskEditor() async {
    final todoViewModel = context.read<TodoViewModel>();
    _handleHorizonteTabTap(HorizonteBottomNavBar.tasksIndex);
    final draft = await showTodoEditorDialog(
      context: context,
      settings: todoViewModel.shortcutSettings,
      photos: todoViewModel,
    );
    if (draft == null || !mounted) return;
    await todoViewModel.add(
      text: draft.text,
      due: draft.due,
      recurrence: draft.recurrence,
      priority: draft.priority,
      subtasks: draft.subtasks,
      alertMinutes: draft.alertMinutes,
      attachments: draft.attachments,
    );
  }

  Future<void> _openHorizonteShortcutsList() async {
    _handleRadialCancel();
    final selection = await showHorizonteShortcutsSheet(
      context: context,
      items: _shortcuts,
    );
    if (!mounted || selection == null) return;
    switch (selection) {
      case ShortcutItemSelection(:final item):
        _handleShortcutSelect(item);
        break;
      case QuickVoiceSelection():
        await _openVoiceCaptureWithReview();
        break;
      case QuickNoteSelection():
        await _openQuickNoteCapture();
        break;
      case QuickTaskSelection():
        await _openNewTaskEditor();
        break;
    }
  }

  Future<void> _openHorizonteActivity() {
    final l10n = UserStorage.l10n;
    final isRecording = _recordingPath != null;
    final isAudioActive = isRecording || _isQuickCalibrating;
    final effectiveQueueCount = _foregroundTaskSnapshot.hasActiveTasks
        ? _foregroundTaskSnapshot.taskSnapshot.total
        : _activeBackgroundTasks;
    final isQueuePaused = _foregroundTaskSnapshot.paused &&
        _foregroundTaskSnapshot.hasActiveTasks;
    final hasBackgroundTasks = effectiveQueueCount > 0;

    if (isAudioActive) {
      final isAudioPaused = isRecording && _isQuickRecordingPaused;
      // PCM streaming via startStream() does not support pause/resume.
      final supportsPause = isRecording &&
          _recordingPath != 'streaming' &&
          !isAudioPaused &&
          !_isQuickCalibrating;
      return showHorizonteActivitySheet(
        context: context,
        isActive: !isAudioPaused,
        isPaused: isAudioPaused,
        activityTitle:
            _isQuickCalibrating ? l10n.speechTranscribing : l10n.voiceRecording,
        sourceMeta:
            _quickTranscribedText.isNotEmpty ? _quickTranscribedText : null,
        audioSamples: _quickAudioSamples.isNotEmpty
            ? List<double>.unmodifiable(_quickAudioSamples)
            : null,
        audioProgress: _quickAudioSamples.isNotEmpty ? 1.0 : null,
        onPause: supportsPause ? _pauseQuickRecording : null,
        onResume: isAudioPaused ? _resumeQuickRecording : null,
        onStop: _handleRadialCancel,
      );
    }

    if (isQueuePaused) {
      return showHorizonteActivitySheet(
        context: context,
        isPaused: true,
        activityTitle: l10n.horizonteActivityPausedTitle,
        sourceMeta: _foregroundTaskSnapshot.pausedMessage,
        onResume: () => unawaited(_resumeBackgroundTasks()),
      );
    }

    if (hasBackgroundTasks) {
      final activeIds = <String>{
        ..._taskActivitySnapshot.activeTaskIds,
        ..._foregroundTaskSnapshot.activeTaskIds,
      };
      final totalInBatch = _queueBatchIds.length > effectiveQueueCount
          ? _queueBatchIds.length
          : effectiveQueueCount;
      final completedInBatch = activeIds.isNotEmpty
          ? _queueBatchIds.difference(activeIds).length
          : (totalInBatch - effectiveQueueCount).clamp(0, totalInBatch);
      final double? realProgress = (totalInBatch > 0 && completedInBatch > 0)
          ? (completedInBatch / totalInBatch).clamp(0.0, 1.0)
          : null;
      final meta = realProgress != null
          ? l10n.horizonteActivityBatchProgress(completedInBatch, totalInBatch)
          : l10n.horizonteActivityActiveCount(effectiveQueueCount);
      return showHorizonteActivitySheet(
        context: context,
        isActive: true,
        activityTitle: l10n.horizonteOrbitSyncInProgress,
        sourceMeta: meta,
        progress: realProgress,
      );
    }

    return showHorizonteActivitySheet(context: context);
  }

  void _handleHorizonteTabTap(int index) {
    if (index == HorizonteBottomNavBar.journalIndex) {
      _handleTimelineTabTap();
      return;
    }
    setState(() => _currentTab = index);
  }

  void _handleTimelineTabTap() {
    _memoryButtonTapCount++;
    if (_memoryButtonTapCount == 1) {
      setState(() => _currentTab = HorizonteBottomNavBar.journalIndex);
      _memoryButtonTapTimer?.cancel();
      _memoryButtonTapTimer = Timer(const Duration(milliseconds: 300), () {
        _memoryButtonTapCount = 0;
      });
    } else if (_memoryButtonTapCount == 2) {
      _memoryButtonTapTimer?.cancel();
      _memoryButtonTapCount = 0;
      if (_currentTab == HorizonteBottomNavBar.journalIndex) {
        _timelineKey.currentState?.scrollToTopAndRefresh();
      }
    }
  }

  void _handleLibraryTabTap() {
    final knowledgeViewModel = context.read<KnowledgeBaseViewModel>();
    unawaited(knowledgeViewModel.ensureLoaded());
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => KnowledgeBaseScreen(
          key: _knowledgeBaseKey,
          viewModel: knowledgeViewModel,
        ),
      ),
    );
  }
}

/// The Timeline already shows the "Configure Now" banner when no default model
/// is set; avoid blocking cold start with a modal for background companion runs.
@visibleForTesting
bool shouldSuppressInvalidModelDialog(InvalidModelConfigMessage message) {
  return message.configKey == LLMConfig.defaultClientKey &&
      message.agentId.toLowerCase() == 'companion';
}

/// Runs the external `.memex` restore dialog workflow: shows localized progress
/// updates, presents the completion confirmation dialog, pops open routes, and
/// resets [RootShell] so all main-screen ViewModels rebuild with restored data.
Future<void> runExternalBackupRestoreFlow({
  required BuildContext dialogContext,
  required bool Function() isMounted,
  required Future<bool> Function(BackupProgressCallback onProgress)
      restoreBackup,
  required VoidCallback resetRootShell,
}) async {
  final rootNavigator = Navigator.of(dialogContext, rootNavigator: true);
  var statusText = UserStorage.l10n.restoreInProgress;
  StateSetter? setProgressState;

  showDialog<void>(
    context: dialogContext,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        setProgressState = setState;
        return AlertDialog(
          backgroundColor: AppColors.surface,
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(statusText)),
            ],
          ),
        );
      },
    ),
  );

  try {
    await restoreBackup((stage) {
      statusText = localizedBackupProgressStage(stage);
      setProgressState?.call(() {});
    });

    if (!isMounted() || !rootNavigator.mounted) return;
    rootNavigator.pop();
    await showDialog<void>(
      context: rootNavigator.context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(UserStorage.l10n.restoreComplete),
        content: Text(UserStorage.l10n.restoreRestartHint),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: Text(UserStorage.l10n.ok),
          ),
        ],
      ),
    );
    if (rootNavigator.mounted) {
      rootNavigator.popUntil((route) => route.isFirst);
    }
    resetRootShell();
  } catch (_) {
    if (isMounted() && rootNavigator.mounted) {
      rootNavigator.pop();
    }
    rethrow;
  }
}
