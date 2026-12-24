import 'dart:async';

import 'package:flutter/material.dart';
import 'package:memex/data/services/speech_transcription_service.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/view_models/voice_dictation_viewmodel.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Opens the Horizonte voice capture & review sheet (`01-03` / `01-10`).
///
/// Records real audio via [VoiceDictationViewModel], transcribes it locally or
/// via the configured speech provider, and lets the user **review and edit**
/// the transcript before returning it. Never auto-sends.
Future<String?> showHorizonteVoiceCaptureSheet({
  required BuildContext context,
  VoiceDictationViewModel? voiceViewModel,
  Future<bool> Function()? requiresModelDownload,
  VoidCallback? onDownloadModel,
}) {
  return showHorizonteSuggestionSheet<String>(
    context: context,
    builder: (_) => HorizonteVoiceCaptureSheet(
      voiceViewModel: voiceViewModel,
      requiresModelDownload: requiresModelDownload,
      onDownloadModel: onDownloadModel,
    ),
  );
}

enum _VoiceCapturePhase {
  checking,
  modelMissing,
  permissionDenied,
  recording,
  transcribing,
  review,
  empty,
  interrupted,
  error,
}

/// Real audio capture sheet with explicit transcript review and no auto-send.
class HorizonteVoiceCaptureSheet extends StatefulWidget {
  const HorizonteVoiceCaptureSheet({
    super.key,
    this.voiceViewModel,
    this.requiresModelDownload,
    this.onDownloadModel,
  });

  final VoiceDictationViewModel? voiceViewModel;
  final Future<bool> Function()? requiresModelDownload;
  final VoidCallback? onDownloadModel;

  @override
  State<HorizonteVoiceCaptureSheet> createState() =>
      _HorizonteVoiceCaptureSheetState();
}

class _HorizonteVoiceCaptureSheetState
    extends State<HorizonteVoiceCaptureSheet> {
  late final VoiceDictationViewModel _voice;
  late final bool _ownsVoice;
  final TextEditingController _reviewController = TextEditingController();
  AppLifecycleListener? _lifecycleListener;

  _VoiceCapturePhase _phase = _VoiceCapturePhase.checking;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _ownsVoice = widget.voiceViewModel == null;
    _voice = widget.voiceViewModel ?? VoiceDictationViewModel();
    _voice
      ..onInterruptedText = _showReview
      ..addListener(_onVoiceChanged);
    _lifecycleListener = AppLifecycleListener(onHide: _releaseMicOnHide);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_startCapture());
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _voice
      ..onInterruptedText = null
      ..removeListener(_onVoiceChanged);
    unawaited(_voice.cancel());
    if (_ownsVoice) {
      _voice.dispose();
    }
    _reviewController.dispose();
    super.dispose();
  }

  /// Leaving the app releases the microphone but keeps what was already said.
  void _releaseMicOnHide() {
    if (_voice.isRecording) unawaited(_stopAndTranscribe());
  }

  /// The system can end the recording by itself, without a tap on stop.
  void _onVoiceChanged() {
    if (!mounted || !_voice.interruptedInBackground) return;
    if (_voice.state == VoiceDictationState.transcribing) {
      setState(() => _phase = _VoiceCapturePhase.transcribing);
    } else if (_voice.state == VoiceDictationState.idle &&
        _phase != _VoiceCapturePhase.review) {
      setState(() => _phase = _VoiceCapturePhase.interrupted);
    }
  }

  void _showReview(String text) {
    if (!mounted) return;
    _reviewController.text = text;
    _reviewController.selection = TextSelection.collapsed(offset: text.length);
    setState(() => _phase = _VoiceCapturePhase.review);
  }

  Future<void> _startCapture() async {
    if (_starting || !mounted) return;
    _starting = true;
    setState(() => _phase = _VoiceCapturePhase.checking);
    try {
      final needsModel = await (widget.requiresModelDownload?.call() ??
          SpeechTranscriptionService.instance.requiresLocalModelDownload());
      if (!mounted) return;
      if (needsModel) {
        setState(() => _phase = _VoiceCapturePhase.modelMissing);
        return;
      }

      await _voice.toggle();
      if (!mounted) return;
      if (_voice.permissionDenied) {
        setState(() => _phase = _VoiceCapturePhase.permissionDenied);
      } else if (_voice.error != null) {
        setState(() => _phase = _VoiceCapturePhase.error);
      } else if (_voice.isRecording) {
        setState(() => _phase = _VoiceCapturePhase.recording);
      } else {
        setState(() => _phase = _VoiceCapturePhase.error);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _phase = _VoiceCapturePhase.error);
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _stopAndTranscribe() async {
    if (!_voice.isRecording || !mounted) return;
    setState(() => _phase = _VoiceCapturePhase.transcribing);
    final text = await _voice.toggle();
    if (!mounted) return;
    if (_voice.permissionDenied) {
      setState(() => _phase = _VoiceCapturePhase.permissionDenied);
    } else if (_voice.interruptedInBackground) {
      setState(() => _phase = _VoiceCapturePhase.interrupted);
    } else if (_voice.error != null) {
      setState(() => _phase = _VoiceCapturePhase.error);
    } else {
      final trimmed = text?.trim() ?? '';
      if (trimmed.isEmpty) {
        setState(() => _phase = _VoiceCapturePhase.empty);
      } else {
        _showReview(trimmed);
      }
    }
  }

  Future<void> _cancelAndClose() async {
    await _voice.cancel();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _confirmReview() {
    final trimmed = _reviewController.text.trim();
    if (trimmed.isEmpty) return;
    Navigator.of(context).pop(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_cancelAndClose());
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, 12, 24, 24 + viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: HorizonteTokens.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.horizonteVoiceCaptureTitle,
                    style: HorizonteTokens.displayStyle(
                      fontSize: 26,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ..._buildBody(l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildBody(AppLocalizations l10n) {
    return switch (_phase) {
      _VoiceCapturePhase.checking => [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: CircularProgressIndicator(color: HorizonteTokens.copper),
            ),
          ),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.recording => [
          _statusBadge(
            icon: Icons.mic_rounded,
            label: l10n.voiceRecording,
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('horizonte_voice_stop_button'),
            onPressed: _stopAndTranscribe,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copperSoft,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
            ),
            child: Text(
              l10n.voiceStop,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.transcribing => [
          _statusBadge(
            icon: Icons.graphic_eq_rounded,
            label: l10n.voiceTranscribing,
            showSpinner: true,
          ),
          const SizedBox(height: 24),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.review => [
          Text(
            l10n.horizonteVoiceReviewHint,
            style: const TextStyle(
              fontSize: 14,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('horizonte_voice_review_field'),
            controller: _reviewController,
            minLines: 2,
            maxLines: 6,
            style: const TextStyle(color: HorizonteTokens.ivory, fontSize: 16),
            cursorColor: HorizonteTokens.copper,
            decoration: InputDecoration(
              filled: true,
              fillColor: HorizonteTokens.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: HorizonteTokens.divider),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: HorizonteTokens.divider),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: HorizonteTokens.copper),
              ),
            ),
          ),
          const SizedBox(height: 20),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _reviewController,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return FilledButton(
                key: const Key('horizonte_voice_continue_button'),
                onPressed: hasText ? _confirmReview : null,
                style: FilledButton.styleFrom(
                  backgroundColor: HorizonteTokens.copperSoft,
                  foregroundColor: HorizonteTokens.inkDark,
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  l10n.horizonteVoiceContinue,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  key: const Key('horizonte_voice_retry_button'),
                  onPressed: _startCapture,
                  style: TextButton.styleFrom(
                    foregroundColor: HorizonteTokens.copper,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(l10n.horizonteVoiceTryAgain),
                ),
              ),
              Expanded(child: _cancelButton(l10n)),
            ],
          ),
        ],
      _VoiceCapturePhase.modelMissing => [
          Text(
            l10n.speechModelMissingHint,
            style: const TextStyle(
              fontSize: 15,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          if (widget.onDownloadModel != null) ...[
            FilledButton(
              key: const Key('horizonte_voice_download_model_button'),
              onPressed: () {
                Navigator.of(context).pop();
                widget.onDownloadModel!();
              },
              style: FilledButton.styleFrom(
                backgroundColor: HorizonteTokens.copperSoft,
                foregroundColor: HorizonteTokens.inkDark,
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
              child: Text(l10n.speechModelStartDownload),
            ),
            const SizedBox(height: 8),
          ],
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.permissionDenied => [
          Text(
            l10n.voiceMicDenied,
            style: const TextStyle(
              fontSize: 15,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.empty => [
          Text(
            l10n.voiceNothingHeard,
            style: const TextStyle(
              fontSize: 15,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('horizonte_voice_retry_button'),
            onPressed: _startCapture,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copperSoft,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.horizonteVoiceTryAgain),
          ),
          const SizedBox(height: 8),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.interrupted => [
          Text(
            l10n.horizonteVoiceInterruptedInBackground,
            key: const Key('horizonte_voice_interrupted_message'),
            style: const TextStyle(
              fontSize: 15,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('horizonte_voice_retry_button'),
            onPressed: _startCapture,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copperSoft,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.horizonteVoiceTryAgain),
          ),
          const SizedBox(height: 8),
          _cancelButton(l10n),
        ],
      _VoiceCapturePhase.error => [
          Text(
            l10n.voiceRecordingStartFailed,
            style: const TextStyle(
              fontSize: 15,
              color: HorizonteTokens.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('horizonte_voice_retry_button'),
            onPressed: _startCapture,
            style: FilledButton.styleFrom(
              backgroundColor: HorizonteTokens.copperSoft,
              foregroundColor: HorizonteTokens.inkDark,
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
            ),
            child: Text(l10n.retry),
          ),
          const SizedBox(height: 8),
          _cancelButton(l10n),
        ],
    };
  }

  Widget _statusBadge({
    required IconData icon,
    required String label,
    bool showSpinner = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          label: label,
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: HorizonteTokens.copper.withValues(alpha: 0.14),
              border: Border.all(color: HorizonteTokens.divider, width: 1),
            ),
            alignment: Alignment.center,
            child: showSpinner
                ? const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: HorizonteTokens.copper,
                    ),
                  )
                : Icon(icon, color: HorizonteTokens.copper, size: 36),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: HorizonteTokens.ivory,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _cancelButton(AppLocalizations l10n) {
    return TextButton(
      key: const Key('horizonte_voice_cancel_button'),
      onPressed: _cancelAndClose,
      style: TextButton.styleFrom(
        foregroundColor: HorizonteTokens.muted,
        minimumSize: const Size.fromHeight(48),
      ),
      child: Text(
        l10n.cancel,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}
