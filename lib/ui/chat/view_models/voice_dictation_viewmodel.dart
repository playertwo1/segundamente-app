import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/speech_transcription_service.dart';
import 'package:memex/ui/main_screen/quick_recording_transcript.dart';
import 'package:memex/utils/logger.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

enum VoiceDictationState { idle, recording, transcribing }

/// Tap-to-record dictation for the chat input: the first [toggle] starts
/// recording, the second stops it and returns the transcript so the caller can
/// put it in the text field for review. Reuses the quick-recording transcription
/// path (`finalizeQuickRecordingTranscript`).
class VoiceDictationViewModel extends ChangeNotifier {
  VoiceDictationViewModel({
    Future<bool> Function()? requestPermission,
    Future<Stream<Uint8List>> Function()? startStream,
    Future<void> Function()? stopStream,
    Future<String?> Function(Float32List samples)? transcribe,
  })  : _requestPermission = requestPermission ?? _defaultPermission,
        _transcribe = transcribe ??
            ((samples) => SpeechTranscriptionService.instance
                .transcribeSamples(samples)) {
    if (startStream != null && stopStream != null) {
      _startStream = startStream;
      _stopStream = stopStream;
    } else {
      // Created on first use: the plugin is not available in widget tests.
      AudioRecorder? recorder;
      _startStream = () {
        recorder = AudioRecorder();
        return recorder!.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1,
          ),
        );
      };
      _stopStream = () async {
        final active = recorder;
        recorder = null;
        await active?.stop();
        await active?.dispose();
      };
    }
  }

  static final _logger = getLogger('VoiceDictation');

  static Future<bool> _defaultPermission() async =>
      (await Permission.microphone.request()).isGranted;

  final Future<bool> Function() _requestPermission;
  final Future<String?> Function(Float32List samples) _transcribe;
  late final Future<Stream<Uint8List>> Function() _startStream;
  late final Future<void> Function() _stopStream;

  final List<int> _pcm = [];
  StreamSubscription<Uint8List>? _sub;
  Future<void>? _cancelFuture;
  int _opGeneration = 0;
  bool _disposed = false;

  VoiceDictationState state = VoiceDictationState.idle;
  bool permissionDenied = false;
  bool interruptedInBackground = false;
  Object? error;

  /// Receives the transcript of a recording that the system cut short.
  ValueChanged<String>? onInterruptedText;

  bool get isRecording => state == VoiceDictationState.recording;
  bool get isBusy => state != VoiceDictationState.idle;

  /// Starts recording; when already recording, stops and returns the transcript
  /// (empty string when nothing was recognised). Returns null when it only
  /// started, was busy, or failed — see [permissionDenied] and [error].
  // shortcut: no maximum length, the cloud transcriber rejects long audio; add a cap if that shows up.
  Future<String?> toggle() async {
    if (_disposed || state == VoiceDictationState.transcribing) return null;
    if (_cancelFuture != null) {
      await _cancelFuture;
      if (_disposed) return null;
    }
    error = null;
    permissionDenied = false;
    if (state == VoiceDictationState.recording) return _finish();

    interruptedInBackground = false;
    final generation = ++_opGeneration;
    try {
      if (!await _requestPermission()) {
        if (_disposed || generation != _opGeneration) return null;
        permissionDenied = true;
        _notify();
        return null;
      }
      if (_disposed || generation != _opGeneration) return null;
      _pcm.clear();
      final stream = await _startStream();
      if (_disposed || generation != _opGeneration) {
        await _stopQuietly();
        return null;
      }
      _sub = stream.listen(
        _pcm.addAll,
        onError: (Object err, StackTrace stack) {
          if (_disposed || generation != _opGeneration) return;
          _logger.severe('Dictation stream error', err, stack);
          unawaited(_finishInterrupted(fallbackError: err));
        },
        onDone: () {
          if (_disposed ||
              generation != _opGeneration ||
              state != VoiceDictationState.recording) {
            return;
          }
          interruptedInBackground = true;
          unawaited(_finishInterrupted());
        },
      );
      state = VoiceDictationState.recording;
    } catch (e, stack) {
      if (_disposed || generation != _opGeneration) {
        await _stopQuietly();
        return null;
      }
      _logger.severe('Could not start dictation', e, stack);
      error = e;
      await _stopQuietly();
    }
    _notify();
    return null;
  }

  /// The microphone went away on its own: transcribe what was already heard and
  /// hand it to [onInterruptedText] instead of dropping it.
  Future<void> _finishInterrupted({Object? fallbackError}) async {
    if (state != VoiceDictationState.recording) return;
    if (_pcm.isEmpty) {
      await _stopQuietly();
      error = fallbackError;
      _notify();
      return;
    }
    final generation = _opGeneration;
    final text = (await _finish())?.trim() ?? '';
    if (_disposed || generation != _opGeneration) return;
    if (text.isNotEmpty) {
      onInterruptedText?.call(text);
    } else if (error == null && fallbackError != null) {
      error = fallbackError;
      _notify();
    }
  }

  Future<String?> _finish() async {
    final generation = _opGeneration;
    state = VoiceDictationState.transcribing;
    _notify();
    try {
      // Not awaited: cancel() on a plain controller can stay pending, and the
      // stop below ends the recording anyway.
      unawaited(_sub?.cancel() ?? Future<void>.value());
      _sub = null;
      await _stopStream();
      if (_disposed || generation != _opGeneration) return null;
      final result = await finalizeQuickRecordingTranscript(
        pcmBytes: List<int>.from(_pcm),
        existingText: '',
        transcribeSamples: _transcribe,
      );
      if (_disposed || generation != _opGeneration) return null;
      error = result.error;
      return result.error == null ? result.text : null;
    } catch (e, stack) {
      if (_disposed || generation != _opGeneration) return null;
      _logger.severe('Could not finish dictation', e, stack);
      error = e;
      return null;
    } finally {
      _pcm.clear();
      if (generation == _opGeneration || _disposed) {
        state = VoiceDictationState.idle;
      }
      _notify();
    }
  }

  /// Drops an in-progress recording without transcribing (e.g. dialog closed).
  Future<void> cancel({bool interruptedInBackground = false}) {
    _opGeneration++;
    if (interruptedInBackground && state != VoiceDictationState.idle) {
      this.interruptedInBackground = true;
    }
    final inFlight = _cancelFuture;
    if (inFlight != null) {
      return inFlight;
    }
    if (state == VoiceDictationState.idle && _sub == null) {
      _pcm.clear();
      return Future<void>.value();
    }
    final future = _performCancel();
    _cancelFuture = future;
    return future;
  }

  Future<void> _performCancel() async {
    try {
      await _stopQuietly();
      _pcm.clear();
      state = VoiceDictationState.idle;
      _notify();
    } finally {
      _cancelFuture = null;
    }
  }

  Future<void> _stopQuietly() async {
    try {
      unawaited(_sub?.cancel() ?? Future<void>.value());
      _sub = null;
      await _stopStream();
    } catch (_) {}
    state = VoiceDictationState.idle;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _opGeneration++;
    unawaited(cancel());
    super.dispose();
  }
}
