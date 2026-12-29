import 'dart:async';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:logging/logging.dart';
import 'package:memex/agent/character_agent/discussion_reply_prompt.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/use_cases/discussion_policy.dart';
import 'package:memex/domain/use_cases/persona_reply_segments.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/mention_parser.dart';

typedef DiscussionOpenPolicy = DiscussionPlan Function({
  required String message,
  required List<CharacterModel> enabled,
  List<String> recentUserMessages,
  List<String> recentSpeakerIds,
});

typedef DiscussionNextPolicy = DiscussionInvite? Function({
  required String message,
  required DiscussionPlan plan,
  required List<DiscussionSegment> segments,
  required List<CharacterModel> enabled,
  required Set<String> attempted,
});

typedef DiscussionRedundancyCheck = bool Function(
  String text,
  List<DiscussionSegment> earlier,
);

/// Result of running late-joining / follow-up persona calls at the end of a
/// main-chat turn.
class PersonaDiscussionResult {
  const PersonaDiscussionResult({
    required this.finalText,
    required this.segments,
    required this.appendedChunks,
    required this.modelMessages,
    required this.attempted,
    required this.cancelled,
    required this.timedOut,
  });

  final String finalText;
  final List<DiscussionSegment> segments;
  final List<String> appendedChunks;
  final List<ModelMessage> modelMessages;
  final Set<String> attempted;
  final bool cancelled;
  final bool timedOut;
}

/// Runs bounded, tool-free follow-up calls for personas that join late or reply
/// back in the same main-chat turn.
///
/// The selection and redundancy rules live in [DiscussionPolicy] (injected here
/// so tests can supply deterministic policies). Network I/O, timeouts, budget,
/// cancellation and output validation live here.
class PersonaDiscussionService {
  PersonaDiscussionService({
    DiscussionNextPolicy? nextPolicy,
    DiscussionRedundancyCheck? isRedundant,
    DateTime Function()? clock,
    this.callTimeout = defaultCallTimeout,
    this.totalTimeout = defaultTotalTimeout,
  })  : _nextPolicy = nextPolicy ?? DiscussionPolicy.next,
        _isRedundant = isRedundant ?? DiscussionPolicy.isRedundant,
        _clock = clock ?? DateTime.now;

  static const Duration defaultCallTimeout = Duration(seconds: 30);
  static const Duration defaultTotalTimeout = Duration(seconds: 90);

  static final RegExp _passPattern =
      RegExp(r'^pass[.!?\s]*$', caseSensitive: false);

  final Logger _logger = getLogger('PersonaDiscussionService');
  final DiscussionNextPolicy _nextPolicy;
  final DiscussionRedundancyCheck _isRedundant;
  final DateTime Function() _clock;
  final Duration callTimeout;
  final Duration totalTimeout;

  static String attemptKey(DiscussionInvite invite) =>
      '${invite.character.id}|${invite.reason.name}';

  /// Continues a main-chat turn after the initial reply, spending at most
  /// [maxExtraTurns] tool-free `client.generate` calls.
  ///
  /// When [maxExtraTurns] is 0 or less, returns immediately without querying
  /// the policy or emitting status events. Errors and timeouts never lose what
  /// was already accepted.
  Future<PersonaDiscussionResult> continueDiscussion({
    required LLMClient client,
    required ModelConfig modelConfig,
    required String userMessage,
    required DiscussionPlan plan,
    required String initialReply,
    required List<CharacterModel> allCharacters,
    required int maxExtraTurns,
    required String languageInstruction,
    String userName = '',
    bool Function()? isCancelled,
    Future<void>? cancelFuture,
    FutureOr<void> Function(String chunk)? onAcceptedChunk,
    void Function(ModelMessage message)? onModelMessage,
    void Function(bool active)? onStatusChanged,
  }) async {
    final personaRefs = [
      for (final c in allCharacters) (id: c.id, name: c.name),
    ];
    final knownNames = [for (final c in allCharacters) c.name];
    final enabledCharacters = [
      for (final c in allCharacters)
        if (c.enabled) c,
    ];

    var currentReply = initialReply;
    var segments = buildDiscussionSegments(currentReply, personaRefs);
    final attempted = <String>{};
    final appendedChunks = <String>[];
    final modelMessages = <ModelMessage>[];
    final checkCancelled = isCancelled ?? () => false;

    if (maxExtraTurns <= 0) {
      return PersonaDiscussionResult(
        finalText: currentReply,
        segments: segments,
        appendedChunks: const [],
        modelMessages: const [],
        attempted: const {},
        cancelled: false,
        timedOut: false,
      );
    }

    if (checkCancelled()) {
      return PersonaDiscussionResult(
        finalText: currentReply,
        segments: segments,
        appendedChunks: const [],
        modelMessages: const [],
        attempted: const {},
        cancelled: true,
        timedOut: false,
      );
    }

    final startedAt = _clock();
    var remaining = maxExtraTurns;
    var statusActive = false;
    var cancelled = false;
    var timedOut = false;

    try {
      while (remaining > 0) {
        if (checkCancelled()) {
          cancelled = true;
          break;
        }
        final remainingTotal = totalTimeout - _clock().difference(startedAt);
        if (remainingTotal <= Duration.zero) {
          timedOut = true;
          break;
        }

        final invite = _nextPolicy(
          message: userMessage,
          plan: plan,
          segments: List<DiscussionSegment>.unmodifiable(segments),
          enabled: List<CharacterModel>.unmodifiable(enabledCharacters),
          attempted: Set<String>.unmodifiable(attempted),
        );
        if (invite == null) break;

        final key = attemptKey(invite);
        if (!attempted.add(key)) {
          // Guard against a policy repeating an already-attempted key.
          break;
        }

        // Every attempt spends budget, including failures, PASS, and discards.
        remaining--;

        if (!invite.character.enabled) {
          continue;
        }

        if (!statusActive) {
          statusActive = true;
          onStatusChanged?.call(true);
        }

        final effectiveTimeout =
            remainingTotal < callTimeout ? remainingTotal : callTimeout;
        final cancelToken = CancelToken();

        final response = await _generateWithCancellation(
          client: client,
          modelConfig: modelConfig,
          messages: [
            SystemMessage(
              buildDiscussionReplySystemPrompt(
                character: invite.character,
                languageInstruction: languageInstruction,
                reason: invite.reason,
                userName: userName,
              ),
            ),
            UserMessage([
              TextPart(
                buildDiscussionReplyUserMessage(
                  userMessage: userMessage,
                  segments: segments,
                ),
              ),
            ]),
          ],
          timeout: effectiveTimeout,
          cancelToken: cancelToken,
          characterId: invite.character.id,
          isCancelled: checkCancelled,
          cancelFuture: cancelFuture,
        );

        // Account for tokens spent even if the reply is PASS, discarded or
        // arrived after the user stopped.
        if (response != null) {
          modelMessages.add(response);
          onModelMessage?.call(response);
        }

        if (checkCancelled()) {
          cancelled = true;
          break;
        }

        if (response == null) {
          // Timed out or errored; check whether total timeout was reached.
          if (_clock().difference(startedAt) >= totalTimeout) {
            timedOut = true;
            break;
          }
          continue;
        }

        if (_clock().difference(startedAt) > totalTimeout) {
          timedOut = true;
          break;
        }

        final validated = _validateAndFormatReply(
          rawText: response.textOutput ?? '',
          character: invite.character,
          knownNames: knownNames,
          earlierSegments: segments,
        );
        if (validated == null) continue;

        final chunk = currentReply.isEmpty ? validated : '\n\n$validated';
        currentReply += chunk;
        appendedChunks.add(chunk);
        segments = buildDiscussionSegments(currentReply, personaRefs);
        await onAcceptedChunk?.call(chunk);
      }
    } finally {
      if (statusActive) {
        onStatusChanged?.call(false);
      }
    }

    return PersonaDiscussionResult(
      finalText: currentReply,
      segments: segments,
      appendedChunks: List<String>.unmodifiable(appendedChunks),
      modelMessages: List<ModelMessage>.unmodifiable(modelMessages),
      attempted: Set<String>.unmodifiable(attempted),
      cancelled: cancelled,
      timedOut: timedOut,
    );
  }

  Future<ModelMessage?> _generateWithCancellation({
    required LLMClient client,
    required ModelConfig modelConfig,
    required List<LLMMessage> messages,
    required Duration timeout,
    required CancelToken cancelToken,
    required String characterId,
    required bool Function() isCancelled,
    required Future<void>? cancelFuture,
  }) async {
    final resultCompleter = Completer<ModelMessage?>();
    var finished = false;

    void finish(ModelMessage? value) {
      if (!finished && !resultCompleter.isCompleted) {
        finished = true;
        resultCompleter.complete(value);
      }
    }

    if (cancelFuture != null) {
      cancelFuture.then((_) {
        if (finished) return;
        if (!cancelToken.isCancelled) {
          cancelToken.cancel('discussion_stopped');
        }
        // A reply that already came back still counts its tokens.
        Timer.run(() => finish(null));
      });
    }

    final generation = client
        .generate(
          messages,
          modelConfig: modelConfig,
          cancelToken: cancelToken,
        )
        .timeout(timeout);

    generation.then(
      finish,
      onError: (Object error, StackTrace stackTrace) {
        if (!isCancelled() && !cancelToken.isCancelled) {
          _logger.warning(
            'Late persona $characterId failed in discussion',
            error,
            stackTrace,
          );
        }
        finish(null);
      },
    );

    return resultCompleter.future;
  }

  String? _validateAndFormatReply({
    required String rawText,
    required CharacterModel character,
    required List<String> knownNames,
    required List<DiscussionSegment> earlierSegments,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty || _passPattern.hasMatch(trimmed)) return null;

    final myName = character.name.trim();
    if (myName.isEmpty) return null;
    final myKey = foldPtAscii(myName);

    final parts = splitPersonaReply(trimmed, [...knownNames, myName]);
    if (parts.isEmpty) return null;

    String? requestedTarget;
    for (final part in parts) {
      if (part.persona != null && foldPtAscii(part.persona!) != myKey) {
        // Model answered as another persona: discard.
        return null;
      }
      requestedTarget ??= part.replyTo;
    }

    final body = parts
        .map((part) => part.text.trim())
        .where((text) => text.isNotEmpty)
        .join('\n\n')
        .trim();
    if (body.isEmpty || _passPattern.hasMatch(body)) return null;

    if (_isRedundant(body, earlierSegments)) return null;

    String? validTarget;
    if (requestedTarget != null) {
      final targetKey = foldPtAscii(requestedTarget);
      if (targetKey != myKey) {
        for (final earlier in earlierSegments.reversed) {
          final earlierName = earlier.authorName;
          if (earlierName != null && foldPtAscii(earlierName) == targetKey) {
            validTarget = earlierName;
            break;
          }
        }
      }
    }

    final label = personaLabel(myName, replyTo: validTarget);
    return '$label $body';
  }
}
