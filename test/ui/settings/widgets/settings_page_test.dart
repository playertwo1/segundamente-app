import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  testWidgets('settings are open rows with hairline dividers, no shadows',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pump();

    expect(find.text(UserStorage.l10n.languageSettings), findsOneWidget);
    // The list grew past the 800x600 test viewport; scroll like a user would.
    final insight = find.text(UserStorage.l10n.showInsightTextTitle);
    await tester.scrollUntilVisible(insight, 250);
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
    await tester.scrollUntilVisible(tile, 200);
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
    await tester.scrollUntilVisible(tile, 200);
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
    await tester.scrollUntilVisible(tile, 200);
    // Off means ChatGPT/cloud: nothing to download.
    expect(find.byKey(const ValueKey('speech-model-download')), findsNothing);

    await tester.tap(tile);
    await tester.pump();
    await tester.pump();
    expect(find.text(l10n.speechModelMissing), findsOneWidget);
    final downloadButton = find.byKey(const ValueKey('speech-model-download'));
    expect(find.text(l10n.speechModelDownloadButton(538)), findsOneWidget);

    await tester.tap(downloadButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SpeechModelDownloadSheet), findsOneWidget);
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
    await tester.scrollUntilVisible(tile, 200);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    // Cancel via button
    await tester.tap(find.byKey(const ValueKey('speech-model-download')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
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
    await tester.scrollUntilVisible(tile, 200);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('speech-model-download')));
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
    await tester.scrollUntilVisible(tile, 200);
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
    await tester.scrollUntilVisible(tile, 250);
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
    await tester.scrollUntilVisible(tile, 250);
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
    await tester.scrollUntilVisible(tile, 250);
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
    await tester.scrollUntilVisible(tile, 250);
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
    await tester.scrollUntilVisible(tile, 250);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    final delete = find.text(UserStorage.l10n.semanticSearchDeleteModel);
    await tester.scrollUntilVisible(delete, 250);
    expect(delete, findsOneWidget);
    // scrollUntilVisible stops once the row is built, which can still be
    // below the viewport; bring it fully on screen before tapping.
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();

    await tester.tap(delete);
    await tester.pumpAndSettle();

    expect(semantic.hasDownloadedFiles, isFalse);
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await UserStorage.isSemanticSearchEnabled(), isFalse);
  });

  testWidgets('ESP32-S3 tile uses localized title and subtitle in English',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pumpAndSettle();

    final esp32Tile = find.byKey(const ValueKey('esp32-board-settings'));
    await tester.scrollUntilVisible(esp32Tile, 250);
    await tester.ensureVisible(esp32Tile);
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.esp32BoardTitle), findsOneWidget);
    expect(find.text(UserStorage.l10n.esp32BoardSubtitle), findsOneWidget);
    expect(find.text('Placa ESP32-S3'), findsNothing);
    expect(find.text('Pareamento MQTT, tarefas e notificações'), findsNothing);
  });

  testWidgets(
      'delete account shows busy spinner, blocks back navigation, and pops on completion',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await UserStorage.saveUser('alice');

    final deletionCompleter = Completer<void>();
    var deleteCalls = 0;
    var onDeletedCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsPage(
                      deleteLocalAccount: (userId) {
                        expect(userId, 'alice');
                        deleteCalls += 1;
                        return deletionCompleter.future;
                      },
                      onAccountDeleted: () {
                        onDeletedCalls += 1;
                      },
                    ),
                  ),
                );
              },
              child: const Text('Open Settings'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();

    final deleteRow = find.byKey(const ValueKey('delete-account-row'));
    await tester.scrollUntilVisible(deleteRow, 300);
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
    await tester.pump();
    await tester.pump();

    expect(deleteCalls, 1);
    expect(
        find.byKey(const ValueKey('delete-account-spinner')), findsOneWidget);
    expect(
        find.text(UserStorage.l10n.deleteAccountBusySubtitle), findsOneWidget);
    expect(tester.widget<InkWell>(deleteRow).onTap, isNull);
    expect(
      tester.widget<PopScope>(find.byType(PopScope)).canPop,
      isFalse,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byKey(const ValueKey('settings-back-button')),
          )
          .onPressed,
      isNull,
    );

    // Back navigation is blocked while deletion is running.
    await Navigator.of(
      tester.element(find.byType(SettingsPage)),
    ).maybePop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(SettingsPage), findsOneWidget);

    // Repeated tap on the disabled row does not re-trigger deletion.
    await tester.tap(deleteRow);
    await tester.pump();
    expect(deleteCalls, 1);

    // Completing deletion unlocks navigation and pops back to root.
    deletionCompleter.complete();
    await tester.pumpAndSettle();

    expect(onDeletedCalls, 1);
    expect(find.text('Open Settings'), findsOneWidget);
    expect(find.byType(SettingsPage), findsNothing);
  });

  testWidgets(
      'delete account timeout shows localized error and Retry works in en and pt',
      (tester) async {
    for (final lang in ['en', 'pt']) {
      SharedPreferences.setMockInitialValues({'language': lang});
      await UserStorage.initL10n();
      await UserStorage.saveUser('alice');

      var attempts = 0;
      var onDeletedCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: SettingsPage(
            deleteLocalAccount: (_) async {
              attempts += 1;
              if (attempts == 1) {
                throw const ActiveTasksTimeoutException();
              }
            },
            onAccountDeleted: () {
              onDeletedCalls += 1;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deleteRow = find.byKey(const ValueKey('delete-account-row'));
      await tester.scrollUntilVisible(deleteRow, 300);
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

      expect(attempts, 1, reason: lang);
      expect(onDeletedCalls, 0, reason: lang);
      expect(
        tester.widget<PopScope>(find.byType(PopScope)).canPop,
        isTrue,
        reason: lang,
      );
      expect(
        find.text(UserStorage.l10n.activeTasksTimeoutError),
        findsOneWidget,
        reason: lang,
      );
      expect(find.textContaining('ActiveTasksTimeoutException'), findsNothing);
      expect(find.text(UserStorage.l10n.retry), findsOneWidget, reason: lang);

      await tester.tap(find.text(UserStorage.l10n.retry));
      await tester.pumpAndSettle();

      expect(attempts, 2, reason: lang);
      expect(onDeletedCalls, 1, reason: lang);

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
    await tester.scrollUntilVisible(deleteRow, 300);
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

    expect(find.text(UserStorage.l10n.deleteAccountFailed), findsOneWidget);
    expect(find.textContaining('raw_internal_sqlite_failure'), findsNothing);
    expect(find.text(UserStorage.l10n.retry), findsOneWidget);
  });
}
