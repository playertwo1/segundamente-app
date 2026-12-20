import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/model/chat_events.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_import_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/ui/settings/widgets/data_import_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('processing dialog updates impact text as options change',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ImportProcessingOptionsDialog(result: _result),
        ),
      ),
    );

    expect(find.text(UserStorage.l10n.dataImportImpactNone), findsOneWidget);

    await tester
        .tap(find.text(UserStorage.l10n.dataImportProcessKnowledgeBase));
    await tester.pump();

    expect(
      find.text(UserStorage.l10n.dataImportImpactKnowledgeBase),
      findsOneWidget,
    );

    await tester
        .tap(find.text(UserStorage.l10n.dataImportProcessTimelineCards));
    await tester.pump();

    expect(find.text(UserStorage.l10n.dataImportImpactBoth), findsOneWidget);

    await tester
        .tap(find.text(UserStorage.l10n.dataImportProcessKnowledgeBase));
    await tester.pump();

    expect(
      find.text(UserStorage.l10n.dataImportImpactTimelineCards),
      findsOneWidget,
    );
  });

  testWidgets(
      'blocks app bar back and system back during import, then unlocks when idle',
      (tester) async {
    final importCompleter = Completer<Result<FileImportResult>>();
    final router = _FakeMemexRouter(
      onImport: (_, __) => importCompleter.future,
    );
    final viewModel = DataImportViewModel(
      router: router,
      pickFiles: () async => ['/tmp/a.md'],
    );
    addTearDown(viewModel.dispose);

    await _pumpPushedDataImportPage(tester, viewModel);

    // Tap Select Files to enter importing state.
    await tester.tap(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    await tester.pump();

    expect(viewModel.isImporting, isTrue);

    // PopScope blocks system back while importing.
    final popScope = tester.widget<PopScope<dynamic>>(
      find.byWidgetPredicate((widget) => widget is PopScope),
    );
    expect(popScope.canPop, isFalse);

    // App bar back button does not pop and displays in-progress notice.
    await tester.tap(find.byKey(const ValueKey('data-import-back-button')));
    await tester.pump();
    expect(find.byType(DataImportPage), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.dataImportInProgressNotice),
      findsOneWidget,
    );

    // System back / maybePop does not unmount DataImportPage.
    final navigator = Navigator.of(
      tester.element(find.byType(DataImportPage)),
    );
    await navigator.maybePop();
    await tester.pump();
    expect(find.byType(DataImportPage), findsOneWidget);
    expect(find.text('open-import'), findsNothing);

    // Finish import and dismiss processing dialog.
    importCompleter.complete(const Ok(_result));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UserStorage.l10n.cancel));
    await tester.pumpAndSettle();

    // Now idle: back navigation works normally.
    final idlePopScope = tester.widget<PopScope<dynamic>>(
      find.byWidgetPredicate((widget) => widget is PopScope),
    );
    expect(idlePopScope.canPop, isTrue);

    await tester.tap(find.byKey(const ValueKey('data-import-back-button')));
    await tester.pumpAndSettle();
    expect(find.text('open-import'), findsOneWidget);
    expect(find.byType(DataImportPage), findsNothing);
  });

  testWidgets(
      'disables Select Files button with queueing indicator and blocks back while queueing',
      (tester) async {
    final sendController = StreamController<ChatEvent>();
    addTearDown(sendController.close);

    final router = _FakeMemexRouter(
      onImport: (_, __) async => const Ok(_result),
      onSendMessage: () => sendController.stream,
    );
    final viewModel = DataImportViewModel(
      router: router,
      pickFiles: () async => ['/tmp/a.md'],
    );
    addTearDown(viewModel.dispose);

    await _pumpPushedDataImportPage(tester, viewModel);

    // Start import -> dialog opens -> enable KB processing -> Start processing.
    await tester.tap(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    await tester.pumpAndSettle();
    await tester
        .tap(find.text(UserStorage.l10n.dataImportProcessKnowledgeBase));
    await tester.pump();
    await tester.tap(find.text(UserStorage.l10n.startProcessing));
    await tester.pump();
    await tester.pump();

    expect(viewModel.isQueueingProcessing, isTrue);

    // Button is disabled and shows queueing label + loading spinner.
    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    expect(button.onPressed, isNull);
    expect(find.text(UserStorage.l10n.dataImportQueueing), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('data-import-select-files-button')),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    // Back navigation is blocked while queueing.
    final popScope = tester.widget<PopScope<dynamic>>(
      find.byWidgetPredicate((widget) => widget is PopScope),
    );
    expect(popScope.canPop, isFalse);

    final navigator = Navigator.of(
      tester.element(find.byType(DataImportPage)),
    );
    await navigator.maybePop();
    await tester.pump();
    expect(find.byType(DataImportPage), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.dataImportInProgressNotice),
      findsOneWidget,
    );

    // Complete queueing cleanly -> button re-enables and success toast appears.
    sendController.add(ChatSessionCreatedEvent('session-1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(viewModel.isQueueingProcessing, isFalse);
    final enabledButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    expect(enabledButton.onPressed, isNotNull);
    expect(find.text(UserStorage.l10n.dataImportSelectFiles), findsOneWidget);
    expect(find.text(UserStorage.l10n.dataImportQueued), findsOneWidget);
  });

  testWidgets(
      'displays persistent inline error banner on import error with dismiss and retry',
      (tester) async {
    var importCalls = 0;
    final router = _FakeMemexRouter(
      onImport: (_, __) async {
        importCalls++;
        if (importCalls == 1) {
          return Error(Exception('disk full'));
        }
        return const Ok(_result);
      },
    );
    final viewModel = DataImportViewModel(
      router: router,
      pickFiles: () async => ['/tmp/a.md'],
    );
    addTearDown(viewModel.dispose);

    await _pumpPushedDataImportPage(tester, viewModel);

    await tester.tap(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsOneWidget,
    );
    expect(
      find.textContaining('disk full'),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.dataImportSuccess), findsNothing);

    // Dismiss hides banner.
    await tester.tap(
      find.byKey(const ValueKey('data-import-error-dismiss-button')),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsNothing,
    );

    // Trigger failure again, then tap Retry to succeed.
    importCalls = 0;
    await tester.tap(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('data-import-error-retry-button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsNothing,
    );
    expect(find.byType(ImportProcessingOptionsDialog), findsOneWidget);
  });

  testWidgets(
      'displays inline error banner on processing stream failure without false success toast and retries processing',
      (tester) async {
    var sendCalls = 0;
    final router = _FakeMemexRouter(
      onImport: (_, __) async => const Ok(_result),
      onSendMessage: () {
        sendCalls++;
        if (sendCalls == 1) {
          return Stream<ChatEvent>.error(Exception('stream failed'));
        }
        return Stream<ChatEvent>.value(ChatSessionCreatedEvent('session-ok'));
      },
    );
    final viewModel = DataImportViewModel(
      router: router,
      pickFiles: () async => ['/tmp/a.md'],
    );
    addTearDown(viewModel.dispose);

    await _pumpPushedDataImportPage(tester, viewModel);

    await tester.tap(
      find.byKey(const ValueKey('data-import-select-files-button')),
    );
    await tester.pumpAndSettle();
    await tester
        .tap(find.text(UserStorage.l10n.dataImportProcessKnowledgeBase));
    await tester.pump();
    await tester.tap(find.text(UserStorage.l10n.startProcessing));
    await tester.pumpAndSettle();

    // Error banner visible, and no false "queued" success toast.
    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsOneWidget,
    );
    expect(find.textContaining('stream failed'), findsOneWidget);
    expect(find.text(UserStorage.l10n.dataImportQueued), findsNothing);

    // Retry re-runs processing handoff directly and succeeds.
    await tester.tap(
      find.byKey(const ValueKey('data-import-error-retry-button')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(sendCalls, 2);
    expect(
      find.byKey(const ValueKey('data-import-error-banner')),
      findsNothing,
    );
    expect(find.text(UserStorage.l10n.dataImportQueued), findsOneWidget);
  });
}

Future<void> _pumpPushedDataImportPage(
  WidgetTester tester,
  DataImportViewModel viewModel,
) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DataImportPage(viewModel: viewModel),
                ),
              );
            },
            child: const Text('open-import'),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('open-import'));
  await tester.pumpAndSettle();
}

class _FakeMemexRouter extends Fake implements MemexRouter {
  _FakeMemexRouter({
    required this.onImport,
    this.onSendMessage,
  });

  final Future<Result<FileImportResult>> Function(
    List<String> sourcePaths,
    void Function(String status)? onProgress,
  ) onImport;
  final Stream<ChatEvent> Function()? onSendMessage;

  @override
  Future<Result<FileImportResult>> importFilesToUserSettingsImported(
    List<String> sourcePaths, {
    void Function(String status)? onProgress,
  }) {
    return onImport(sourcePaths, onProgress);
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async {
    return const Ok([
      {'scene': 'super_agent_home', 'session_id': 'super-1'},
    ]);
  }

  @override
  Stream<ChatEvent> sendMessage(
    String message, {
    String? sessionId,
    String? turnId,
    String? agentName = 'memex_agent',
    String? scene = 'assistant',
    String? sceneId,
    List<Map<String, String>>? refs,
    List<XFile> images = const [],
    Map<String, String>? imageOriginalFilenames,
    List<Map<String, String>> files = const [],
    bool isQuickQuery = false,
    String runMode = 'auto',
  }) {
    return onSendMessage?.call() ?? const Stream<ChatEvent>.empty();
  }
}

const _result = FileImportResult(
  sourceName: 'my-export',
  settingsRelativeDirectoryPath: 'Imported/my-export',
  workspaceRelativeDirectoryPath: '_UserSettings/Imported/my-export',
  absoluteDirectoryPath: '/tmp/workspace/_UserSettings/Imported/my-export',
  files: [
    ImportedFileRecord(
      relativePath: '_UserSettings/Imported/my-export/a.md',
      sizeBytes: 4,
    ),
  ],
  renamedConflictCount: 0,
  skippedUnsafeArchiveEntries: 0,
);
