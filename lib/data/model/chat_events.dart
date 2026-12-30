import 'chat_artifact.dart';
import 'package:memex/data/services/task_handlers/llm_error_utils.dart';
import 'package:memex/domain/models/discussion_segment.dart';

abstract class ChatEvent {}

class ChatResponseChunkEvent extends ChatEvent {
  final String turnId;
  final String text;
  final bool isDone;
  ChatResponseChunkEvent(this.turnId, this.text, {this.isDone = false});
}

/// Corrects a reply already streamed: [original] becomes [corrected].
class ChatReplyCorrectedEvent extends ChatEvent {
  final String turnId;
  final String original;
  final String corrected;
  ChatReplyCorrectedEvent(this.turnId, this.original, this.corrected);
}

/// Final segments of a finished collective reply, exactly as stored.
class ChatReplySegmentsEvent extends ChatEvent {
  final String turnId;
  final List<DiscussionSegment> segments;
  ChatReplySegmentsEvent(this.turnId, this.segments);
}

/// A late persona is being asked to join ([active]), or no more will join.
/// While active, the user may call `stopDiscussion`.
class ChatDiscussionStatusEvent extends ChatEvent {
  final String turnId;
  final bool active;
  ChatDiscussionStatusEvent(this.turnId, {required this.active});
}

class ChatThoughtChunkEvent extends ChatEvent {
  final String text;
  ChatThoughtChunkEvent(this.text);
}

enum ChatTraceKind { tool, delegate }

class ChatTraceStartedEvent extends ChatEvent {
  final String id;
  final String? parentId;
  final ChatTraceKind kind;
  final String name;
  final String args;
  final String? label;

  ChatTraceStartedEvent({
    required this.id,
    this.parentId,
    required this.kind,
    required this.name,
    required this.args,
    this.label,
  });
}

class ChatTraceCompletedEvent extends ChatEvent {
  final String id;
  final String result;
  final bool isError;
  final String? status;

  /// Structured metadata returned by the tool (e.g. an `artifact` entry
  /// describing a created record/card/document for UI previews).
  final Map<String, dynamic>? metadata;

  ChatTraceCompletedEvent({
    required this.id,
    required this.result,
    this.isError = false,
    this.status,
    this.metadata,
  });
}

class ChatErrorEvent extends ChatEvent {
  final String turnId;
  final String error;
  final LlmErrorCategory category;
  final String userMessage;
  final bool retryable;
  final String? technicalDetail;

  ChatErrorEvent(
    this.turnId,
    this.error, {
    this.category = LlmErrorCategory.unknownError,
    String? userMessage,
    this.retryable = true,
    this.technicalDetail,
  }) : userMessage = userMessage ?? error;
}

class ChatArtifactsEvent extends ChatEvent {
  final String turnId;
  final List<ChatArtifact> artifacts;
  ChatArtifactsEvent(this.turnId, this.artifacts);
}

class ChatAgentStartedEvent extends ChatEvent {
  final String turnId;
  ChatAgentStartedEvent(this.turnId);
}

class ChatAgentStoppedEvent extends ChatEvent {
  final String turnId;
  ChatAgentStoppedEvent(this.turnId);
}

class ChatTokenUsageEvent extends ChatEvent {
  final int promptTokens;
  final int completionTokens;
  final int cachedTokens;
  final int totalTokens;
  final double estimatedCost;

  /// Normalized denominator for cache rate, computed per-call then summed.
  final int effectivePromptTokens;

  /// Numerator for cache rate (excludes unknown-semantics calls).
  final int cachedTokensForRate;

  ChatTokenUsageEvent({
    required this.promptTokens,
    required this.completionTokens,
    required this.cachedTokens,
    required this.totalTokens,
    required this.estimatedCost,
    this.effectivePromptTokens = 0,
    this.cachedTokensForRate = 0,
  });
}

class ChatSessionCreatedEvent extends ChatEvent {
  final String sessionId;
  ChatSessionCreatedEvent(this.sessionId);
}
