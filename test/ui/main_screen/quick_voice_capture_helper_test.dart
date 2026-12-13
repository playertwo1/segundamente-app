import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/main_screen/quick_voice_capture_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  group('startQuickVoiceCapture', () {
    test('temporary mic denial cleans up radial menu and partial state',
        () async {
      var radialMenuOpen = true;
      var cleanedUp = false;
      var transcriberInitCalled = false;

      final result = await startQuickVoiceCapture(
        requiresLocalModelDownload: () async => false,
        requestMicrophonePermission: () async => PermissionStatus.denied,
        supportsStreamingTranscription: () async => true,
        initTranscriber: () async {
          transcriberInitCalled = true;
        },
        startAudioStream: () async => const Stream<Uint8List>.empty(),
        isStillActive: () => radialMenuOpen,
        cleanupPartialState: () {
          cleanedUp = true;
          radialMenuOpen = false;
        },
      );

      expect(result.status, QuickVoiceStartStatus.permissionDenied);
      expect(cleanedUp, isTrue);
      expect(radialMenuOpen, isFalse);
      expect(transcriberInitCalled, isFalse);
    });

    test('permanent mic denial cleans up radial menu and returns permanent status',
        () async {
      var radialMenuOpen = true;
      var cleanedUp = false;

      final result = await startQuickVoiceCapture(
        requiresLocalModelDownload: () async => false,
        requestMicrophonePermission: () async =>
            PermissionStatus.permanentlyDenied,
        supportsStreamingTranscription: () async => true,
        initTranscriber: () async {},
        startAudioStream: () async => const Stream<Uint8List>.empty(),
        isStillActive: () => radialMenuOpen,
        cleanupPartialState: () {
          cleanedUp = true;
          radialMenuOpen = false;
        },
      );

      expect(result.status, QuickVoiceStartStatus.permissionPermanentlyDenied);
      expect(cleanedUp, isTrue);
      expect(radialMenuOpen, isFalse);
    });

    test('StreamingTranscriber.init() error closes radial menu and disposes partial state',
        () async {
      var radialMenuOpen = true;
      var transcriberDisposed = false;
      String? recordingPath = 'partial';

      final result = await startQuickVoiceCapture(
        requiresLocalModelDownload: () async => false,
        requestMicrophonePermission: () async => PermissionStatus.granted,
        supportsStreamingTranscription: () async => true,
        initTranscriber: () async {
          throw StateError('VAD asset missing');
        },
        startAudioStream: () async => const Stream<Uint8List>.empty(),
        isStillActive: () => radialMenuOpen,
        cleanupPartialState: () {
          transcriberDisposed = true;
          recordingPath = null;
          radialMenuOpen = false;
        },
      );

      expect(result.status, QuickVoiceStartStatus.failed);
      expect(result.error, isA<StateError>());
      expect(transcriberDisposed, isTrue);
      expect(recordingPath, isNull);
      expect(radialMenuOpen, isFalse);
    });

    test('AudioRecorder.startStream() error closes radial menu and disposes initialized transcriber',
        () async {
      var radialMenuOpen = true;
      var transcriberInitialized = false;
      var transcriberDisposed = false;

      final result = await startQuickVoiceCapture(
        requiresLocalModelDownload: () async => false,
        requestMicrophonePermission: () async => PermissionStatus.granted,
        supportsStreamingTranscription: () async => true,
        initTranscriber: () async {
          transcriberInitialized = true;
        },
        startAudioStream: () async {
          throw Exception('Audio hardware busy');
        },
        isStillActive: () => radialMenuOpen,
        cleanupPartialState: () {
          transcriberDisposed = true;
          radialMenuOpen = false;
        },
      );

      expect(transcriberInitialized, isTrue);
      expect(result.status, QuickVoiceStartStatus.failed);
      expect(transcriberDisposed, isTrue);
      expect(radialMenuOpen, isFalse);
    });

    test('returns started with audio stream when permission and setup succeed',
        () async {
      var radialMenuOpen = true;
      var cleanedUp = false;
      final controller = StreamController<Uint8List>.broadcast();
      final stream = controller.stream;
      addTearDown(controller.close);

      final result = await startQuickVoiceCapture(
        requiresLocalModelDownload: () async => false,
        requestMicrophonePermission: () async => PermissionStatus.granted,
        supportsStreamingTranscription: () async => true,
        initTranscriber: () async {},
        startAudioStream: () async => stream,
        isStillActive: () => radialMenuOpen,
        cleanupPartialState: () {
          cleanedUp = true;
          radialMenuOpen = false;
        },
      );

      expect(result.status, QuickVoiceStartStatus.started);
      expect(result.audioStream, same(stream));
      expect(cleanedUp, isFalse);
      expect(radialMenuOpen, isTrue);
    });
  });

  group('presentQuickVoiceStartFeedback', () {
    testWidgets('temporary denial shows voiceMicDenied without settings action',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => presentQuickVoiceStartFeedback(
                  context,
                  const QuickVoiceStartResult.permissionDenied(),
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.voiceMicDenied), findsOneWidget);
      expect(find.text(l10n.openAppSettingsButton), findsNothing);
    });

    testWidgets(
        'permanent denial shows voiceMicDenied with Open app settings action',
        (tester) async {
      var openedSettings = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => presentQuickVoiceStartFeedback(
                  context,
                  const QuickVoiceStartResult.permissionPermanentlyDenied(),
                  openSettings: () async {
                    openedSettings = true;
                    return true;
                  },
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.voiceMicDenied), findsOneWidget);
      expect(find.text(l10n.openAppSettingsButton), findsOneWidget);

      await tester.tap(find.text(l10n.openAppSettingsButton));
      await tester.pump();
      expect(openedSettings, isTrue);
    });

    testWidgets('startup failure shows localized voiceRecordingStartFailed toast',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => presentQuickVoiceStartFeedback(
                  context,
                  QuickVoiceStartResult.failed(
                    Exception('native crash'),
                    StackTrace.empty,
                  ),
                ),
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.voiceRecordingStartFailed), findsOneWidget);
      expect(find.textContaining('native crash'), findsNothing);
    });
  });
}
