import 'dart:async';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/event_bus_service.dart';

/// Represents a candidate client in the fallback sequence.
class FallbackCandidate {
  final String key;
  final String name;
  final LLMClient client;
  final ModelConfig modelConfig;

  const FallbackCandidate({
    required this.key,
    required this.name,
    required this.client,
    required this.modelConfig,
  });
}

/// An [LLMClient] wrapper that executes requests against candidates sequentially.
/// If candidate N fails (network error, 429 rate limit, 500, timeout), it automatically
/// fails over to candidate N+1.
///
/// Rate-limit / quota failures (e.g. HTTP 429, `insufficient_quota`,
/// `resource_exhausted`) place the candidate in a temporary cooldown so
/// subsequent requests go directly to the next provider (e.g. ChatGPT → Claude
/// → Gemini) without paying the failure latency on every call.
class FallbackLLMClient extends LLMClient {
  static const Duration defaultRateLimitCooldown = Duration(minutes: 5);
  static const Duration _minRetryAfterCooldown = Duration(seconds: 30);
  static const Duration _maxRetryAfterCooldown = Duration(minutes: 60);

  static final Map<String, DateTime> _sharedCooldowns = <String, DateTime>{};
  static final RegExp _rateLimitPattern = RegExp(
    r'\b429\b|rate[_\s-]?limit|too many requests|insufficient[_\s-]?quota|'
    r'quota[_\s-]?exceeded|resource[_\s-]?exhausted|usage[_\s-]?limit|'
    r'limit reached|overloaded',
    caseSensitive: false,
  );

  final List<FallbackCandidate> candidates;
  final Duration rateLimitCooldown;
  final DateTime Function() _now;
  final Logger _logger = Logger('FallbackLLMClient');

  FallbackLLMClient({
    required this.candidates,
    this.rateLimitCooldown = defaultRateLimitCooldown,
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now {
    if (candidates.isEmpty) {
      throw ArgumentError('FallbackLLMClient requires at least one candidate.');
    }
  }

  /// Clears all recorded provider rate-limit cooldowns.
  static void resetCooldowns() => _sharedCooldowns.clear();

  /// Returns whether [candidateKey] is currently in rate-limit cooldown.
  static bool isInCooldown(String candidateKey, {DateTime? now}) {
    final until = _sharedCooldowns[candidateKey];
    if (until == null) return false;
    final current = now ?? DateTime.now();
    if (!current.isBefore(until)) {
      _sharedCooldowns.remove(candidateKey);
      return false;
    }
    return true;
  }

  /// Returns the cooldown expiry for [candidateKey], if active.
  static DateTime? cooldownUntil(String candidateKey, {DateTime? now}) {
    if (!isInCooldown(candidateKey, now: now)) return null;
    return _sharedCooldowns[candidateKey];
  }

  /// Returns true when [error] looks like a rate-limit or quota exhaustion.
  static bool isRateLimitOrQuotaError(Object error) {
    if (error is DioException) {
      if (error.response?.statusCode == 429) return true;
      final responseData = error.response?.data?.toString() ?? '';
      if (_rateLimitPattern.hasMatch(responseData)) return true;
    }
    return _rateLimitPattern.hasMatch(error.toString());
  }

  Duration _resolveCooldownDuration(Object error) {
    if (error is DioException) {
      final header = error.response?.headers.value('retry-after');
      if (header != null) {
        final seconds = int.tryParse(header.trim());
        if (seconds != null && seconds > 0) {
          final parsed = Duration(seconds: seconds);
          if (parsed < _minRetryAfterCooldown) return _minRetryAfterCooldown;
          if (parsed > _maxRetryAfterCooldown) return _maxRetryAfterCooldown;
          return parsed;
        }
      }
    }
    return rateLimitCooldown;
  }

  void _recordCooldownIfNeeded(FallbackCandidate candidate, Object error) {
    if (!isRateLimitOrQuotaError(error)) return;
    final duration = _resolveCooldownDuration(error);
    final until = _now().add(duration);
    _sharedCooldowns[candidate.key] = until;
    _logger.warning(
      'Rate-limit/quota detected for ${candidate.name} (${candidate.key}); '
      'cooling down until ${until.toIso8601String()}.',
    );
  }

  List<FallbackCandidate> _orderedActiveCandidates() {
    final now = _now();
    final active = <FallbackCandidate>[];
    final skipped = <FallbackCandidate>[];

    for (final candidate in candidates) {
      if (isInCooldown(candidate.key, now: now)) {
        skipped.add(candidate);
      } else {
        active.add(candidate);
      }
    }

    // If every candidate is cooling down, still try them all in order so we
    // never silently fail when a quota window has reset early.
    if (active.isEmpty) {
      return List<FallbackCandidate>.from(candidates);
    }

    if (skipped.isNotEmpty) {
      _logger.info(
        'Skipping ${skipped.map((c) => c.name).join(', ')} (in rate-limit cooldown); '
        'starting with ${active.first.name}.',
      );
    }
    return active;
  }

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    final plan = _orderedActiveCandidates();

    for (int i = 0; i < plan.length; i++) {
      final candidate = plan[i];
      try {
        if (i > 0) {
          _logger.info(
            'Fallback attempt ($i/${plan.length - 1}): trying ${candidate.name} (${candidate.modelConfig.model})',
          );
        }
        final result = await candidate.client.generate(
          messages,
          tools: tools,
          toolChoice: toolChoice,
          modelConfig: candidate.modelConfig,
          jsonOutput: jsonOutput,
          cancelToken: cancelToken,
        );
        _sharedCooldowns.remove(candidate.key);
        return result;
      } catch (e, st) {
        lastError = e;
        lastStackTrace = st;
        _recordCooldownIfNeeded(candidate, e);
        _logger.warning(
          'Model candidate ${candidate.name} (${candidate.modelConfig.model}) failed: $e',
        );
        if (i < plan.length - 1) {
          _emitFallbackNotice(
            fromCandidate: candidate,
            toCandidate: plan[i + 1],
            error: e.toString(),
          );
        }
      }
    }

    Error.throwWithStackTrace(
      lastError ?? Exception('All fallback models failed'),
      lastStackTrace ?? StackTrace.current,
    );
  }

  @override
  Future<Stream<StreamingMessage>> stream(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    Object? lastError;
    StackTrace? lastStackTrace;
    final plan = _orderedActiveCandidates();

    for (int i = 0; i < plan.length; i++) {
      final candidate = plan[i];
      try {
        if (i > 0) {
          _logger.info(
            'Stream fallback attempt ($i/${plan.length - 1}): trying ${candidate.name} (${candidate.modelConfig.model})',
          );
        }
        final rawStream = await candidate.client.stream(
          messages,
          tools: tools,
          toolChoice: toolChoice,
          modelConfig: candidate.modelConfig,
          jsonOutput: jsonOutput,
          cancelToken: cancelToken,
        );
        _sharedCooldowns.remove(candidate.key);

        if (i == plan.length - 1) {
          return rawStream;
        }

        return _wrapResilientStream(
          initialStream: rawStream,
          plan: plan,
          currentIndex: i,
          messages: messages,
          tools: tools,
          toolChoice: toolChoice,
          jsonOutput: jsonOutput,
          cancelToken: cancelToken,
        );
      } catch (e, st) {
        lastError = e;
        lastStackTrace = st;
        _recordCooldownIfNeeded(candidate, e);
        _logger.warning(
          'Stream candidate ${candidate.name} (${candidate.modelConfig.model}) failed: $e',
        );
        if (i < plan.length - 1) {
          _emitFallbackNotice(
            fromCandidate: candidate,
            toCandidate: plan[i + 1],
            error: e.toString(),
          );
        }
      }
    }

    Error.throwWithStackTrace(
      lastError ?? Exception('All fallback models failed'),
      lastStackTrace ?? StackTrace.current,
    );
  }

  Stream<StreamingMessage> _wrapResilientStream({
    required Stream<StreamingMessage> initialStream,
    required List<FallbackCandidate> plan,
    required int currentIndex,
    required List<LLMMessage> messages,
    List<Tool>? tools,
    ToolChoice? toolChoice,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) {
    final controller = StreamController<StreamingMessage>();
    StreamSubscription<StreamingMessage>? sub;
    bool hasEmittedData = false;
    bool isSwitching = false;
    bool isDisposed = false;

    bool isCancellationError(Object error) =>
        (cancelToken?.isCancelled ?? false) ||
        (error is DioException && error.type == DioExceptionType.cancel);

    void listenToStream(Stream<StreamingMessage> currentStream, int index) {
      hasEmittedData = false;
      sub = currentStream.listen(
        (data) {
          if (data.modelMessage != null) {
            hasEmittedData = true;
          }
          if (!isDisposed && !controller.isClosed) {
            controller.add(data);
          }
        },
        onError: (e, st) async {
          final cancelled = isCancellationError(e);
          if (!cancelled) {
            _recordCooldownIfNeeded(plan[index], e);
          }
          _logger.warning('Stream error from ${plan[index].name}: $e');
          if (!cancelled &&
              !isDisposed &&
              !hasEmittedData &&
              index < plan.length - 1) {
            isSwitching = true;
            await sub?.cancel();
            for (int nextIndex = index + 1;
                nextIndex < plan.length;
                nextIndex++) {
              if (isDisposed || (cancelToken?.isCancelled ?? false)) {
                break;
              }
              _emitFallbackNotice(
                fromCandidate: plan[nextIndex - 1],
                toCandidate: plan[nextIndex],
                error: e.toString(),
              );
              try {
                final nextStream = await plan[nextIndex].client.stream(
                      messages,
                      tools: tools,
                      toolChoice: toolChoice,
                      modelConfig: plan[nextIndex].modelConfig,
                      jsonOutput: jsonOutput,
                      cancelToken: cancelToken,
                    );
                if (isDisposed || (cancelToken?.isCancelled ?? false)) {
                  isSwitching = false;
                  if (!isDisposed && !controller.isClosed) {
                    controller.addError(e, st);
                    await controller.close();
                  }
                  return;
                }
                _sharedCooldowns.remove(plan[nextIndex].key);
                isSwitching = false;
                listenToStream(nextStream, nextIndex);
                return;
              } catch (nextErr, nextSt) {
                e = nextErr;
                st = nextSt;
                if (isCancellationError(nextErr)) {
                  break;
                }
                _recordCooldownIfNeeded(plan[nextIndex], nextErr);
              }
            }
            isSwitching = false;
            if (!isDisposed && !controller.isClosed) {
              controller.addError(e, st);
              controller.close();
            }
            return;
          }
          if (!isDisposed && !controller.isClosed) {
            controller.addError(e, st);
          }
        },
        onDone: () {
          if (!isSwitching && !controller.isClosed) {
            controller.close();
          }
        },
        cancelOnError: false,
      );
    }

    controller.onCancel = () {
      isDisposed = true;
      return sub?.cancel();
    };
    listenToStream(initialStream, currentIndex);
    return controller.stream;
  }

  void _emitFallbackNotice({
    required FallbackCandidate fromCandidate,
    required FallbackCandidate toCandidate,
    required String error,
  }) {
    EventBusService.instance.emitEvent(
      ErrorNotificationMessage(
        errorCategory: 'llm_fallback',
        errorMessage:
            '${fromCandidate.name} indisponível. Alternando para ${toCandidate.name}...',
      ),
    );
  }
}
