import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/local_task_executor.dart'
    show ActiveTasksTimeoutException;
import 'package:memex/data/services/semantic_search_model_service.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/ui/main_screen/widgets/speech_model_download_sheet.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SemanticSearchManagerFake extends ChangeNotifier
    implements SemanticSearchModelManager {
  _SemanticSearchManagerFake(
      {this.waitForCompletion = false,
      this.fail = false,
      this.hasDownloadedFiles = false});

  final bool waitForCompletion;
  final bool fail;
  final completion = Completer<Result<void>>();

  @override
  bool hasDownloadedFiles;

  @override
  SemanticSearchModelState state = SemanticSearchModelState.off;

  @override
  double progress = 0;

  @override
  bool get isReady => state == SemanticSearchModelState.ready;

  @override
  Future<void> refreshModelAvailability() async {}

  @override
  Future<Result<void>> ensureReady({required bool allowDownload}) async {
    expect(allowDownload, isTrue);
    state = SemanticSearchModelState.downloading;
    progress = 0.25;
    notifyListeners();
    late final Result<void> result;
    if (waitForCompletion) {
      result = await completion.future;
    } else if (fail) {
      result = Error<void>(StateError('test download failed'));
    } else {
      result = const Ok.v();
    }
    state = result.isOk
        ? SemanticSearchModelState.ready
        : SemanticSearchModelState.error;
    hasDownloadedFiles = result.isOk;
    progress = result.isOk ? 1 : 0;
    notifyListeners();
    return result;
  }

  @override
  Future<Result<void>> disable() async {
    state = SemanticSearchModelState.off;
    progress = 0;
    notifyListeners();
    return const Ok.v();
  }

  @override
  Future<Result<void>> deleteModel() async {
    hasDownloadedFiles = false;
    return disable();
  }

  @override
  Future<List<double>> embedQuery(String text) async => [1, 0];

  @override
  Future<List<double>> embedItem(String text) async => [1, 0];
}

class _SpeechModelFake implements WhisperService {
  _SpeechModelFake({this.downloaded = false});

  bool downloaded;
  Completer<void> download = Completer<void>();
  Object? downloadError;
  Object? deleteError;
  int downloadCalls = 0;
  int deleteCalls = 0;
  ValueChanged<double>? onProgress;
  WhisperDownloadCancelToken? cancelToken;

  @override
  Future<bool> isModelDownloaded() async => downloaded;

  @override
  Future<void> downloadModel({
    required ValueChanged<double> onProgress,
    WhisperDownloadCancelToken? cancelToken,
  }) async {
    downloadCalls++;
    this.onProgress = onProgress;
    this.cancelToken = cancelToken;
    if (downloadError != null) {
      throw downloadError!;
    }
    await download.future;
    if (cancelToken?.isCancelled ?? false) {
      throw const WhisperDownloadCancelledException();
    }
    downloaded = true;
  }

  @override
  Future<bool> deleteDownloadedModel() async {
    deleteCalls++;
    if (deleteError != null) {
      throw deleteError!;
    }
    downloaded = false;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Confirms the download inside the sheet and lets the Wi-Fi check answer.
Future<void> confirmSpeechDownload(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('speech_model_confirm_download')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// scrollUntilVisible stops once the row is built, which can still be outside
/// the viewport; this also brings it on screen, so it can be tapped.
Future<void> _scrollTo(WidgetTester tester, Finder target, double step) async {
  await tester.scrollUntilVisible(target, step);
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    // The speech model only downloads on Wi-Fi by default.
    const updateChannel = MethodChannel('com.memexlab.memex/app_update');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      updateChannel,
      (call) async => call.method == 'isWifiConnected' ? true : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(updateChannel, null));
  });

  testWidgets('settings are open rows with hairline dividers, no shadows',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();

    expect(find.text(UserStorage.l10n.languageSettings), findsOneWidget);
    // The list grew past the 800x600 test viewport; scroll like a user would.
    final insight = find.text(UserStorage.l10n.showInsightTextTitle);
    await _scrollTo(tester, insight, 250);
    expect(insight, findsOneWidget);

    final decorations = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>();
    expect(decorations.where((d) => d.boxShadow?.isNotEmpty ?? false), isEmpty);
    expect(
      decorations.where((d) =>
          d.border is Border &&
          (d.border! as Border).bottom.color == AppColors.divider),
      isNotEmpty,
    );
  });

  testWidgets('settings show the content notice in pt and en', (tester) async {
    final notices = {
      'pt':
          'Este app é um diário pessoal. Não digite nem importe conteúdo sensível de trabalho ou do banco.',
      'en':
          'This app is a personal diary. Do not type or import sensitive work or bank content.',
    };
    for (final entry in notices.entries) {
      SharedPreferences.setMockInitialValues({'language': entry.key});
      await UserStorage.initL10n();
      await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
      await tester.pump();
      final row = find.byKey(const ValueKey('content-notice-settings'));
      expect(row, findsOneWidget, reason: entry.key);
      expect(
        find.descendant(of: row, matching: find.text(entry.value)),
        findsOneWidget,
        reason: entry.key,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('link previews start off and the switch is remembered',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();
    final tile = find.byKey(const ValueKey('link-preview-switch'));
    await _scrollTo(tester, tile, 200);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await UserStorage.isLinkPreviewEnabled(), isFalse);

    await tester.tap(tile);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(await UserStorage.isLinkPreviewEnabled(), isTrue);
    expect(find.text(UserStorage.l10n.linkPreviewDesc), findsOneWidget);
  });

  testWidgets('on-device transcription starts off and the switch is remembered',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();
    final tile = find.byKey(const ValueKey('local-speech-switch'));
    await _scrollTo(tester, tile, 200);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await UserStorage.getUseLocalSpeechToText(), isFalse);

    await tester.tap(tile);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(await UserStorage.getUseLocalSpeechToText(), isTrue);
    expect(
        find.text(UserStorage.l10n.useLocalSpeechToTextDesc), findsOneWidget);
  });

  testWidgets(
      'the local speech model is downloaded via sheet and deleted with confirmation, '
      'only when on-device transcription is on', (tester) async {
    final speech = _SpeechModelFake();
    await tester
        .pumpWidget(MaterialApp(home: SettingsPage(speechModel: speech)));
    await tester.pump();
    final l10n = UserStorage.l10n;
    final tile = find.byKey(const ValueKey('local-speech-switch'));
    await _scrollTo(tester, tile, 200);
    // Off means ChatGPT/cloud: nothing to download.
    expect(find.byKey(const ValueKey('speech-model-download')), findsNothing);

    await tester.tap(tile);
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.speechModelMissing), findsOneWidget);
    final downloadButton = find.byKey(const ValueKey('speech-model-download'));
    expect(find.text(l10n.speechModelDownloadButton(538)), findsOneWidget);

    await tester.tap(downloadButton);
    await tester.pumpAndSettle();
    expect(find.byType(SpeechModelDownloadSheet), findsOneWidget);
    // Nothing is fetched until the size is confirmed in the sheet.
    expect(speech.downloadCalls, 0);
    await confirmSpeechDownload(tester);
    expect(speech.cancelToken, isNotNull);
    expect(speech.cancelToken!.isCancelled, isFalse);

    speech.onProgress!(0.45);
    await tester.pump();
    expect(find.text('45%'), findsOneWidget);
    expect(find.text('269 / 538 MB'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    speech.onProgress!(0.9);
    await tester.pump();
    expect(find.text(l10n.speechModelExtracting), findsOneWidget);
    expect(find.text('538 / 538 MB'), findsOneWidget);

    speech.download.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
    expect(find.text(l10n.speechModelReady), findsOneWidget);

    // Tapping delete opens confirmation dialog; Cancel keeps the model intact.
    await tester.tap(find.byKey(const ValueKey('speech-model-delete')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(l10n.confirmDeleteSpeechModelMessage), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, l10n.cancel));
    await tester.pumpAndSettle();
    expect(speech.deleteCalls, 0);
    expect(speech.downloaded, isTrue);
    expect(find.text(l10n.speechModelReady), findsOneWidget);

    // Confirming deletion removes the model and updates status to missing.
    await tester.tap(find.byKey(const ValueKey('speech-model-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l10n.delete));
    await tester.pumpAndSettle();
    expect(speech.deleteCalls, 1);
    expect(speech.downloaded, isFalse);
    expect(find.text(l10n.speechModelMissing), findsOneWidget);
  });

  testWidgets(
      'cancelling speech model download from Settings aborts token via Cancel button and back gesture',
      (tester) async {
    final speech = _SpeechModelFake();
    await tester
        .pumpWidget(MaterialApp(home: SettingsPage(speechModel: speech)));
    await tester.pump();
    final l10n = UserStorage.l10n;
    final tile = find.byKey(const ValueKey('local-speech-switch'));
    await _scrollTo(tester, tile, 200);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    // Cancel via button
    await tester.tap(find.byKey(const ValueKey('speech-model-download')));
    await tester.pumpAndSettle();
    await confirmSpeechDownload(tester);
    final firstToken = speech.cancelToken!;
    expect(firstToken.isCancelled, isFalse);

    final cancelFinder = find.widgetWithText(OutlinedButton, l10n.cancel);
    expect(cancelFinder, findsOneWidget);
    expect(tester.getSize(cancelFinder).height, greaterThanOrEqualTo(48));

    await tester.tap(cancelFinder);
    await tester.pumpAndSettle();
    expect(firstToken.isCancelled, isTrue);
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
    expect(find.text(l10n.speechModelMissing), findsOneWidget);

    // Cancel via system back gesture
    speech.download = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('speech-model-download')));
    await tester.pumpAndSettle();
    await confirmSpeechDownload(tester);
    final secondToken = speech.cancelToken!;
    expect(secondToken.isCancelled, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(secondToken.isCancelled, isTrue);
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
    expect(find.text(l10n.speechModelMissing), findsOneWidget);
  });

  testWidgets(
      'speech model download error in Settings shows inline recovery without Go to Settings',
      (tester) async {
    final speech = _SpeechModelFake()
      ..downloadError = const SocketException('Connection reset by peer');
    await tester
        .pumpWidget(MaterialApp(home: SettingsPage(speechModel: speech)));
    await tester.pump();
    final l10n = UserStorage.l10n;
    final tile = find.byKey(const ValueKey('local-speech-switch'));
    await _scrollTo(tester, tile, 200);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('speech-model-download')));
    await tester.pumpAndSettle();
    await confirmSpeechDownload(tester);
    await tester.pumpAndSettle();

    expect(find.byType(SpeechModelDownloadSheet), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadErrorTitle), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadNetworkError), findsOneWidget);
    expect(find.textContaining('Connection reset by peer'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, l10n.retry), findsOneWidget);
    expect(find.widgetWithText(TextButton, l10n.close), findsOneWidget);
    expect(find.text(l10n.goToModelConfig), findsNothing);

    // Retry succeeds and updates Settings to ready.
    speech.downloadError = null;
    await tester.tap(find.widgetWithText(ElevatedButton, l10n.retry));
    await tester.pump();
    expect(speech.downloadCalls, 2);
    speech.download.complete();
    await tester.pumpAndSettle();

    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
    expect(find.text(l10n.speechModelReady), findsOneWidget);
  });

  testWidgets(
      'speech model delete failure in Settings shows plain-language localized error',
      (tester) async {
    final speech = _SpeechModelFake(downloaded: true)
      ..deleteError =
          const FileSystemException('Permission denied /data/local/whisper');
    await tester
        .pumpWidget(MaterialApp(home: SettingsPage(speechModel: speech)));
    await tester.pump();
    final l10n = UserStorage.l10n;
    final tile = find.byKey(const ValueKey('local-speech-switch'));
    await _scrollTo(tester, tile, 200);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text(l10n.speechModelReady), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('speech-model-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l10n.delete));
    await tester.pumpAndSettle();

    expect(speech.deleteCalls, 1);
    expect(find.text(l10n.speechModelDeleteError), findsOneWidget);
    expect(find.textContaining('Permission denied'), findsNothing);
    expect(find.textContaining('FileSystemException'), findsNothing);
    expect(find.text(l10n.speechModelReady), findsOneWidget);
  });

  testWidgets('semantic search starts off and explains the local download',
      (tester) async {
    final semantic = _SemanticSearchManagerFake();
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(semanticSearchManager: semantic)),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('semantic-search-switch'));
    await _scrollTo(tester, tile, 250);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await UserStorage.isSemanticSearchEnabled(), isFalse);
    expect(find.text(UserStorage.l10n.semanticSearchStatusOff), findsOneWidget);
    expect(
      find.text(UserStorage.l10n.semanticSearchDescription),
      findsOneWidget,
    );
  });

  testWidgets('semantic search shows download progress while enabling',
      (tester) async {
    final semantic = _SemanticSearchManagerFake(waitForCompletion: true);
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(semanticSearchManager: semantic)),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('semantic-search-switch'));
    await _scrollTo(tester, tile, 250);
    await tester.tap(tile);
    await tester.pump();

    expect(
      find.text(UserStorage.l10n.semanticSearchStatusDownloading(25)),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).onChanged, isNull);

    semantic.completion.complete(const Ok.v());
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(await UserStorage.isSemanticSearchEnabled(), isTrue);
  });

  testWidgets('semantic search shows ready state after a verified download',
      (tester) async {
    final semantic = _SemanticSearchManagerFake();
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(semanticSearchManager: semantic)),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('semantic-search-switch'));
    await _scrollTo(tester, tile, 250);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(
      find.text(UserStorage.l10n.semanticSearchStatusReady),
      findsOneWidget,
    );
    expect(
        find.text(UserStorage.l10n.semanticSearchDeleteModel), findsOneWidget);
    expect(await UserStorage.isSemanticSearchEnabled(), isTrue);
  });

  testWidgets('semantic search reports a download error and stays off',
      (tester) async {
    final semantic = _SemanticSearchManagerFake(fail: true);
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(semanticSearchManager: semantic)),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('semantic-search-switch'));
    await _scrollTo(tester, tile, 250);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(
      find.text(UserStorage.l10n.semanticSearchStatusError),
      findsOneWidget,
    );
    expect(await UserStorage.isSemanticSearchEnabled(), isFalse);
  });

  testWidgets('downloaded model can be deleted while semantic search is off',
      (tester) async {
    final semantic = _SemanticSearchManagerFake(hasDownloadedFiles: true);
    await tester.pumpWidget(
      MaterialApp(home: SettingsPage(semanticSearchManager: semantic)),
    );
    await tester.pumpAndSettle();

    final tile = find.byKey(const ValueKey('semantic-search-switch'));
    await _scrollTo(tester, tile, 250);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    final delete = find.text(UserStorage.l10n.semanticSearchDeleteModel);
    await _scrollTo(tester, delete, 250);
    expect(delete, findsOneWidget);

    await tester.tap(delete);
    await tester.pumpAndSettle();

    expect(semantic.hasDownloadedFiles, isFalse);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await UserStorage.isSemanticSearchEnabled(), isFalse);
  });

  testWidgets(
      'delete account dialog stays open with progress, blocks pop and duplicate taps during slow teardown',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('ana');

    final deleteCompleter = Completer<void>();
    var deleteCalls = 0;
    var deletedCallbackCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          deleteLocalAccount: (userId) {
            expect(userId, 'ana');
            deleteCalls += 1;
            return deleteCompleter.future;
          },
          onAccountDeleted: () {
            deletedCallbackCalls += 1;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final deleteRow = find.text(UserStorage.l10n.deleteAccount);
    await _scrollTo(tester, deleteRow, 300);
    await tester.ensureVisible(deleteRow);
    await tester.pumpAndSettle();
    await tester.tap(deleteRow);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump();

    final confirmButton = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(UserStorage.l10n.deleteAccount),
    );
    await tester.tap(confirmButton);
    await tester.pump();

    expect(deleteCalls, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(
      find.text(UserStorage.l10n.deleteAccountInProgress),
      findsOneWidget,
    );

    final popScope = tester.widget<PopScope>(find.byType(PopScope).last);
    expect(popScope.canPop, isFalse);

    // Duplicate taps while deleting are ignored and buttons are disabled.
    await tester.tap(confirmButton, warnIfMissed: false);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(UserStorage.l10n.cancel),
      ),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(deleteCalls, 1);
    expect(find.byType(AlertDialog), findsOneWidget);

    deleteCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(deletedCallbackCalls, 1);
  });

  testWidgets(
      'delete account dialog shows localized timeout recovery and retries without re-typing username',
      (tester) async {
    for (final lang in ['pt', 'en']) {
      SharedPreferences.setMockInitialValues({'language': lang});
      await UserStorage.initL10n();
      await UserStorage.saveUser('ana');

      var attempts = 0;
      var deletedCallbackCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            deleteLocalAccount: (userId) async {
              expect(userId, 'ana');
              attempts += 1;
              if (attempts == 1) {
                throw const ActiveTasksTimeoutException(
                  timeout: Duration(seconds: 30),
                  activeTaskCount: 2,
                );
              }
            },
            onAccountDeleted: () {
              deletedCallbackCalls += 1;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deleteRow = find.text(UserStorage.l10n.deleteAccount);
      await _scrollTo(tester, deleteRow, 300);
      await tester.ensureVisible(deleteRow);
      await tester.pumpAndSettle();
      await tester.tap(deleteRow);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'ana');
      await tester.pump();

      final confirmButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(UserStorage.l10n.deleteAccount),
      );
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      expect(attempts, 1, reason: lang);
      expect(find.byType(AlertDialog), findsOneWidget, reason: lang);
      expect(
        find.text(UserStorage.l10n.backgroundTasksStillRunningError),
        findsOneWidget,
        reason: lang,
      );
      expect(
        find.text(UserStorage.l10n.deleteAccountNotRemovedHint),
        findsOneWidget,
        reason: lang,
      );
      expect(find.textContaining('ActiveTasksTimeoutException'), findsNothing);
      expect(find.byType(TextField), findsNothing, reason: lang);

      final retryButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(UserStorage.l10n.retry),
      );
      expect(retryButton, findsOneWidget, reason: lang);

      await tester.tap(retryButton);
      await tester.pumpAndSettle();

      expect(attempts, 2, reason: lang);
      expect(find.byType(AlertDialog), findsNothing, reason: lang);
      expect(deletedCallbackCalls, 1, reason: lang);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('delete account unexpected error hides raw text and offers Retry',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('alice');

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          deleteLocalAccount: (_) async {
            throw Exception('raw_internal_sqlite_failure');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final deleteRow = find.byKey(const ValueKey('delete-account-row'));
    await _scrollTo(tester, deleteRow, 300);
    await tester.ensureVisible(deleteRow);
    await tester.pumpAndSettle();

    await tester.tap(deleteRow);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'alice');
    await tester.pump();

    final confirmButton = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(UserStorage.l10n.deleteAccount),
    );
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(
      find.text(UserStorage.l10n.workspaceTeardownGenericError),
      findsOneWidget,
    );
    expect(find.textContaining('raw_internal_sqlite_failure'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(UserStorage.l10n.retry),
      ),
      findsOneWidget,
    );
  });
}
