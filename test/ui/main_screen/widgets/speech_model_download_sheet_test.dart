import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/main_screen/widgets/speech_model_download_sheet.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.memexlab.memex/app_update'),
      (call) async => call.method == 'isWifiConnected' ? true : null,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.memexlab.memex/app_update'),
      null,
    );
  });

  Widget wrapWithTrigger({
    required SpeechModelDownloader downloadModel,
    VoidCallback? onOpenSettings,
    Future<bool?> Function()? checkWifiConnected,
    bool? initialWifiOnly,
    bool autoStart = true,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () {
                showSpeechModelDownloadSheet(
                  context,
                  downloadModel: downloadModel,
                  onOpenSettings: onOpenSettings,
                  checkWifiConnected: checkWifiConnected,
                  initialWifiOnly: initialWifiOnly,
                  autoStart: autoStart,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows progress in percent and MB, extracting state, and cancels',
      (tester) async {
    final completer = Completer<void>();
    ValueChanged<double>? capturedProgress;
    WhisperDownloadCancelToken? capturedToken;

    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) {
          capturedProgress = onProgress;
          capturedToken = cancelToken;
          return completer.future;
        },
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final l10n = UserStorage.l10n;
    expect(find.text(l10n.speechModelDownloading), findsOneWidget);
    expect(find.text(l10n.speechModelConnecting), findsOneWidget);
    expect(find.text('0 / 538 MB'), findsOneWidget);

    final cancelFinder = find.widgetWithText(OutlinedButton, l10n.cancel);
    expect(cancelFinder, findsOneWidget);
    expect(tester.getSize(cancelFinder).height, greaterThanOrEqualTo(48));

    // Mid-download progress (45% overall => 50% of download => 269 / 538 MB)
    capturedProgress!(0.45);
    await tester.pump();
    expect(find.text('45%'), findsOneWidget);
    expect(find.text('269 / 538 MB'), findsOneWidget);

    // Extraction stage (90%)
    capturedProgress!(0.9);
    await tester.pump();
    expect(find.text(l10n.speechModelExtracting), findsOneWidget);
    expect(find.text('538 / 538 MB'), findsOneWidget);

    // Verify AMOLED v3 progress indicator color
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.color, AppColors.primary);
    expect(indicator.backgroundColor, AppColors.divider);

    // Tap Cancel -> aborts token and closes sheet cleanly
    await tester.tap(cancelFinder);
    await tester.pumpAndSettle();

    expect(capturedToken!.isCancelled, isTrue);
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
  });

  testWidgets(
      'network error transitions to inline error state with working Retry, Settings, and Close',
      (tester) async {
    var attempts = 0;
    var settingsOpened = false;
    final secondAttempt = Completer<void>();

    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) async {
          attempts++;
          if (attempts == 1) {
            throw const SocketException('Connection reset by peer');
          }
          await secondAttempt.future;
        },
        onOpenSettings: () => settingsOpened = true,
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.byType(SpeechModelDownloadSheet), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadErrorTitle), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadNetworkError), findsOneWidget);
    // Raw exception details must never leak into the UI.
    expect(find.textContaining('Connection reset by peer'), findsNothing);

    final retryFinder = find.widgetWithText(ElevatedButton, l10n.retry);
    final settingsFinder =
        find.widgetWithText(OutlinedButton, l10n.goToModelConfig);
    final closeFinder = find.widgetWithText(TextButton, l10n.close);
    expect(retryFinder, findsOneWidget);
    expect(settingsFinder, findsOneWidget);
    expect(closeFinder, findsOneWidget);
    expect(tester.getSize(retryFinder).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(settingsFinder).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(closeFinder).height, greaterThanOrEqualTo(48));

    // Tap Retry -> transitions back to downloading and closes on success
    await tester.tap(retryFinder);
    await tester.pump();
    expect(attempts, 2);
    expect(find.text(l10n.speechModelDownloading), findsOneWidget);

    secondAttempt.complete();
    await tester.pumpAndSettle();
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
    expect(settingsOpened, isFalse);
  });

  testWidgets(
      'corrupt archive error shows localized message and Settings/Close work',
      (tester) async {
    var settingsOpened = false;

    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) async {
          throw const FormatException('Whisper model archive is incomplete');
        },
        onOpenSettings: () => settingsOpened = true,
      ),
    );

    // First open: verify corrupt error message and Settings action
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.text(l10n.speechModelDownloadCorruptError), findsOneWidget);
    expect(find.textContaining('FormatException'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, l10n.goToModelConfig));
    await tester.pumpAndSettle();
    expect(settingsOpened, isTrue);
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);

    // Second open: verify Close button closes sheet cleanly
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, l10n.close));
    await tester.pumpAndSettle();
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
  });

  testWidgets(
      'error state omits Go to Settings button when onOpenSettings is null',
      (tester) async {
    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) async {
          throw const SocketException('offline');
        },
        onOpenSettings: null,
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.text(l10n.speechModelDownloadErrorTitle), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadNetworkError), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, l10n.retry), findsOneWidget);
    expect(find.widgetWithText(TextButton, l10n.close), findsOneWidget);
    expect(find.text(l10n.goToModelConfig), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, l10n.close));
    await tester.pumpAndSettle();
    expect(find.byType(SpeechModelDownloadSheet), findsNothing);
  });

  testWidgets('Portuguese copy renders cleanly in error state', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();

    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) async {
          throw const SocketException('offline');
        },
        onOpenSettings: () {},
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(find.text(l10n.speechModelDownloadErrorTitle), findsOneWidget);
    expect(find.text(l10n.speechModelDownloadNetworkError), findsOneWidget);
    expect(find.text(l10n.retry), findsOneWidget);
    expect(find.text(l10n.goToModelConfig), findsOneWidget);
    expect(find.text(l10n.close), findsOneWidget);
  });

  testWidgets(
      'blocks download on non-Wi-Fi when Wi-Fi-only is on and starts when turned off',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    var downloadCalls = 0;

    await tester.pumpWidget(
      wrapWithTrigger(
        checkWifiConnected: () async => false,
        downloadModel: ({required onProgress, required cancelToken}) async {
          downloadCalls++;
        },
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(downloadCalls, 0);
    expect(
      find.byKey(const Key('speech_model_wifi_waiting_message')),
      findsOneWidget,
    );
    expect(find.text(l10n.speechModelWifiWaiting), findsOneWidget);

    await tester.tap(find.byKey(const Key('speech_model_wifi_only_switch')));
    await tester.pumpAndSettle();

    expect(downloadCalls, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(speechModelWifiOnlyPrefsKey), isFalse);
  });

  testWidgets('starts download immediately when Wi-Fi is connected',
      (tester) async {
    final completer = Completer<void>();
    var downloadCalls = 0;

    await tester.pumpWidget(
      wrapWithTrigger(
        checkWifiConnected: () async => true,
        downloadModel: ({required onProgress, required cancelToken}) {
          downloadCalls++;
          return completer.future;
        },
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(downloadCalls, 1);
    expect(find.text(UserStorage.l10n.speechModelDownloading), findsOneWidget);
    completer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets(
      'blocks download when Wi-Fi check returns null on start or when toggled on',
      (tester) async {
    var downloadCalls = 0;
    bool? wifiState = true;
    final downloadCompleter = Completer<void>();

    await tester.pumpWidget(
      wrapWithTrigger(
        checkWifiConnected: () async => wifiState,
        downloadModel: ({required onProgress, required cancelToken}) {
          downloadCalls++;
          return downloadCompleter.future;
        },
        initialWifiOnly: false,
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(downloadCalls, 1);

    // Wi-Fi check now returns null (unknown/unavailable) while user toggles Wi-Fi-only ON.
    wifiState = null;
    await tester.tap(find.byKey(const Key('speech_model_wifi_only_switch')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('speech_model_wifi_waiting_message')),
      findsOneWidget,
    );
  });

  testWidgets(
      'blocks download on MissingPluginException and MethodChannel timeout when Wi-Fi-only is on',
      (tester) async {
    var downloadCalls = 0;

    // 1. MissingPluginException (no handler registered)
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.memexlab.memex/app_update'),
      null,
    );

    await tester.pumpWidget(
      wrapWithTrigger(
        downloadModel: ({required onProgress, required cancelToken}) async {
          downloadCalls++;
        },
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(downloadCalls, 0);
    expect(
      find.byKey(const Key('speech_model_wifi_waiting_message')),
      findsOneWidget,
    );

    // Close sheet before testing timeout
    await tester.tap(find.widgetWithText(OutlinedButton, UserStorage.l10n.close));
    await tester.pumpAndSettle();

    // 2. Timeout (> 2s)
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.memexlab.memex/app_update'),
      (call) => Completer<bool?>().future,
    );

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(downloadCalls, 0);
    expect(
      find.byKey(const Key('speech_model_wifi_waiting_message')),
      findsOneWidget,
    );
  });

  testWidgets(
      'default preview shows size and Wi-Fi toggle without downloading until explicit confirm (EN/PT)',
      (tester) async {
    for (final lang in ['en', 'pt']) {
      SharedPreferences.setMockInitialValues({'language': lang});
      await UserStorage.initL10n();
      var downloadCalls = 0;
      final completer = Completer<void>();

      await tester.pumpWidget(
        wrapWithTrigger(
          autoStart: false,
          checkWifiConnected: () async => true,
          downloadModel: ({required onProgress, required cancelToken}) {
            downloadCalls++;
            return completer.future;
          },
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final l10n = UserStorage.l10n;
      expect(downloadCalls, 0);
      expect(find.text('538 MB'), findsOneWidget);
      expect(find.byKey(const Key('speech_model_wifi_only_switch')), findsOneWidget);
      expect(find.text(l10n.speechModelStartDownload), findsOneWidget);

      // Explicit confirm starts download once (double-tap does not duplicate).
      final confirmBtn = find.byKey(const Key('speech_model_confirm_download'));
      await tester.tap(confirmBtn);
      await tester.tap(confirmBtn, warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(downloadCalls, 1);
      completer.complete();
      await tester.pumpAndSettle();
    }
  });
}
