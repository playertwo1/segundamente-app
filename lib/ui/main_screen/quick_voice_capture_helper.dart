import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:permission_handler/permission_handler.dart';

enum QuickVoiceStartStatus {
  requiresModelDownload,
  permissionDenied,
  permissionPermanentlyDenied,
  abortedBeforeStart,
  started,
  failed,
}

class QuickVoiceStartResult {
  const QuickVoiceStartResult._({
    required this.status,
    this.audioStream,
    this.error,
    this.stackTrace,
  });

  const QuickVoiceStartResult.requiresModelDownload()
      : this._(status: QuickVoiceStartStatus.requiresModelDownload);

  const QuickVoiceStartResult.permissionDenied()
      : this._(status: QuickVoiceStartStatus.permissionDenied);

  const QuickVoiceStartResult.permissionPermanentlyDenied()
      : this._(status: QuickVoiceStartStatus.permissionPermanentlyDenied);

  const QuickVoiceStartResult.abortedBeforeStart()
      : this._(status: QuickVoiceStartStatus.abortedBeforeStart);

  const QuickVoiceStartResult.started(Stream<Uint8List> stream)
      : this._(status: QuickVoiceStartStatus.started, audioStream: stream);

  const QuickVoiceStartResult.failed(Object error, StackTrace stackTrace)
      : this._(
          status: QuickVoiceStartStatus.failed,
          error: error,
          stackTrace: stackTrace,
        );

  final QuickVoiceStartStatus status;
  final Stream<Uint8List>? audioStream;
  final Object? error;
  final StackTrace? stackTrace;
}

/// Runs the quick voice capture startup sequence while guaranteeing that any
/// permission denial, early abort, or transcriber/recorder exception triggers
/// [cleanupPartialState] so radial menu and transcriber resources are never
/// left dangling.
Future<QuickVoiceStartResult> startQuickVoiceCapture({
  required Future<bool> Function() requiresLocalModelDownload,
  required Future<PermissionStatus> Function() requestMicrophonePermission,
  required Future<bool> Function() supportsStreamingTranscription,
  required Future<void> Function() initTranscriber,
  required Future<Stream<Uint8List>> Function() startAudioStream,
  required bool Function() isStillActive,
  required void Function() cleanupPartialState,
}) async {
  try {
    if (await requiresLocalModelDownload()) {
      cleanupPartialState();
      return const QuickVoiceStartResult.requiresModelDownload();
    }

    final permissionStatus = await requestMicrophonePermission();
    if (!permissionStatus.isGranted) {
      cleanupPartialState();
      if (permissionStatus.isPermanentlyDenied ||
          permissionStatus.isRestricted) {
        return const QuickVoiceStartResult.permissionPermanentlyDenied();
      }
      return const QuickVoiceStartResult.permissionDenied();
    }

    if (!isStillActive()) {
      cleanupPartialState();
      return const QuickVoiceStartResult.abortedBeforeStart();
    }

    if (await supportsStreamingTranscription()) {
      await initTranscriber();
    }

    if (!isStillActive()) {
      cleanupPartialState();
      return const QuickVoiceStartResult.abortedBeforeStart();
    }

    final audioStream = await startAudioStream();
    if (!isStillActive()) {
      cleanupPartialState();
      return const QuickVoiceStartResult.abortedBeforeStart();
    }

    return QuickVoiceStartResult.started(audioStream);
  } catch (e, stackTrace) {
    cleanupPartialState();
    return QuickVoiceStartResult.failed(e, stackTrace);
  }
}

/// Presents localized user feedback for quick voice startup failures.
void presentQuickVoiceStartFeedback(
  BuildContext context,
  QuickVoiceStartResult result, {
  Future<bool> Function()? openSettings,
}) {
  final l10n = UserStorage.l10n;
  switch (result.status) {
    case QuickVoiceStartStatus.permissionDenied:
      ToastHelper.showError(context, l10n.voiceMicDenied);
    case QuickVoiceStartStatus.permissionPermanentlyDenied:
      ToastHelper.showError(
        context,
        l10n.voiceMicDenied,
        action: SnackBarAction(
          label: l10n.openAppSettingsButton,
          textColor: AppColors.primary,
          onPressed: () {
            (openSettings ?? openAppSettings)();
          },
        ),
      );
    case QuickVoiceStartStatus.failed:
      ToastHelper.showError(context, l10n.voiceRecordingStartFailed);
    case QuickVoiceStartStatus.requiresModelDownload:
    case QuickVoiceStartStatus.abortedBeforeStart:
    case QuickVoiceStartStatus.started:
      break;
  }
}
