import 'package:file_picker/file_picker.dart';
import 'package:memex/config/app_config.dart';
import 'package:memex/ui/chat/widgets/chat_message_entrance.dart';
import 'package:memex/ui/chat/widgets/chat_saved_results.dart';
import 'package:memex/ui/chat/widgets/duplex_voice_screen.dart';
import 'package:memex/ui/chat/widgets/transcript_file_import_button.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:logging/logging.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:memex/l10n/app_localizations_ext.dart';
import 'package:memex/agent/run_mode/agent_action_approval_service.dart';
import 'package:memex/agent/run_mode/agent_run_mode.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/data/model/chat_artifact.dart';
import 'package:memex/data/model/chat_events.dart';
import 'package:memex/data/services/chat_service.dart' show buildChatErrorEvent;
import 'package:memex/data/services/task_handlers/llm_error_utils.dart'
    show LlmErrorCategory;
import 'package:uuid/uuid.dart';
import 'package:memex/data/services/demo_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/input_draft_service.dart';
import 'package:memex/data/services/speech_transcription_service.dart';
import 'package:memex/ui/card_attachments/widgets/system_action_card.dart';
import 'package:memex/ui/chat/widgets/discussion_reply_view.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/content_notice.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';
import 'package:memex/ui/floating_chat/floating_chat_host.dart';
import 'package:memex/ui/floating_chat/view_models/listen_once_viewmodel.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/core/widgets/reliable_asset_picker.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/insight/widgets/insight_detail_page.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_file_page.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/data/services/photo_suggestion_service.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/domain/models/agent_definitions.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/mention_parser.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/token_usage_utils.dart';
import 'package:memex/utils/time_context.dart';
import 'package:memex/ui/chat/chat_event_batcher.dart';
import 'package:memex/ui/chat/view_models/chat_starters.dart';
import 'package:memex/ui/chat/widgets/agent_work_summary.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/chat/view_models/photo_attachments_viewmodel.dart';
import 'package:memex/ui/chat/view_models/voice_dictation_viewmodel.dart';
import 'package:memex/ui/chat/widgets/selected_photo_attachment.dart';
import 'package:memex/ui/todo/view_models/todo_proposal_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_proposal_card.dart';

// --- Display Models ---

abstract class ChatDisplayItem {
  DateTime? get timestamp => null;
}

class UserMessageItem extends ChatDisplayItem {
  final String text;
  final String? turnId;
  final List<Map<String, String>>? refs;
  final List<String> imagePaths;
  @override
  final DateTime? timestamp;
  UserMessageItem(
    this.text, {
    this.turnId,
    this.refs,
    this.imagePaths = const [],
    this.timestamp,
  });
}

class AIMessageItem extends ChatDisplayItem {
  final String? turnId;
  String text;
  bool isStreaming;
  final List<ArtifactItem> artifacts;
  List<DiscussionSegment>? segments;
  @override
  DateTime? timestamp;
  AIMessageItem(
    this.text, {
    this.turnId,
    this.isStreaming = false,
    List<ArtifactItem>? artifacts,
    this.segments,
    this.timestamp,
  }) : artifacts = artifacts ?? <ArtifactItem>[];
}

class ThinkingItem extends ChatDisplayItem {
  String text;
  bool isExpanded;
  bool isFinished;
  ThinkingItem(this.text, {this.isExpanded = true, this.isFinished = false});
}

class ToolCallItem extends ChatDisplayItem {
  final String id;
  ChatTraceKind kind;
  final String toolName;
  String args;
  final DateTime startedAt;
  final List<ToolCallItem> childToolCalls = [];
  String? result;
  bool isError;
  bool isExpanded;
  DateTime? completedAt;
  Map<String, dynamic>? metadata;
  String? label;
  String? status;

  ToolCallItem(
    this.id,
    this.toolName,
    this.args, {
    this.kind = ChatTraceKind.tool,
    this.label,
    this.result,
    this.isError = false,
    this.isExpanded = false,
  }) : startedAt = DateTime.now();

  bool get isRunning => result == null;

  bool get isDelegate => kind == ChatTraceKind.delegate;

  Iterable<ToolCallItem> get selfAndDescendants sync* {
    yield this;
    for (final child in childToolCalls) {
      yield* child.selfAndDescendants;
    }
  }

  bool get hasRunningTrace =>
      isRunning || childToolCalls.any((child) => child.hasRunningTrace);

  bool get hasTraceError =>
      isError || childToolCalls.any((child) => child.hasTraceError);

  int get childTraceCount => childToolCalls.fold<int>(
        childToolCalls.length,
        (total, child) => total + child.childTraceCount,
      );

  Duration? get duration {
    final finishedAt = completedAt;
    if (finishedAt == null) return null;
    return finishedAt.difference(startedAt);
  }
}

class PendingChatTurnPayload {
  final String turnId;
  final String message;
  final List<XFile> images;
  final Map<String, String> imageOriginalFilenames;
  final List<Map<String, String>> files;
  final List<Map<String, String>>? refs;

  const PendingChatTurnPayload({
    required this.turnId,
    required this.message,
    this.images = const [],
    this.imageOriginalFilenames = const {},
    this.files = const [],
    this.refs,
  });
}

class ErrorItem extends ChatDisplayItem {
  final String error;
  final String? turnId;
  final LlmErrorCategory category;
  final String userMessage;
  final bool retryable;
  final String? technicalDetail;
  final PendingChatTurnPayload? failedTurn;
  @override
  final DateTime timestamp;
  ErrorItem(
    this.error, {
    this.turnId,
    this.category = LlmErrorCategory.unknownError,
    String? userMessage,
    this.retryable = true,
    this.technicalDetail,
    this.failedTurn,
    DateTime? timestamp,
  })  : userMessage = userMessage ?? error,
        timestamp = timestamp ?? DateTime.now();
}

/// Inline preview of something the agent produced (record, card, document).
class ArtifactItem extends ChatDisplayItem {
  final ChatArtifact artifact;
  final bool fromLiveTurn;

  /// Raw HTML captured from the producing tool call args, for mini previews
  /// of dynamic HTML cards.
  final String? html;
  @override
  final DateTime? timestamp;

  ArtifactItem(this.artifact,
      {this.html, this.timestamp, this.fromLiveTurn = false});
}

/// Merges append-only artifact revisions into their current UI projection.
/// Existing positions are preserved so an update does not make a card jump.
@visibleForTesting
void mergeArtifactItems(
  List<ArtifactItem> current,
  Iterable<ArtifactItem> incoming,
) {
  final indexByIdentity = <String, int>{};
  for (var index = 0; index < current.length; index++) {
    indexByIdentity[current[index].artifact.identityKey] = index;
  }
  for (final item in incoming) {
    final identity = item.artifact.identityKey;
    final existingIndex = indexByIdentity[identity];
    if (existingIndex == null) {
      indexByIdentity[identity] = current.length;
      current.add(item);
    } else {
      current[existingIndex] = item;
    }
  }
}

/// Inline ask-first approval card for one pending mutating tool call.
class ApprovalRequestItem extends ChatDisplayItem {
  final AgentActionApprovalRequest request;
  String status; // 'pending' | 'approved' | 'denied'
  ApprovalRequestItem(this.request) : status = 'pending';
}

class ProcessItem extends ChatDisplayItem {
  final List<ChatDisplayItem> children = [];
  @override
  final DateTime timestamp;
  bool isExpanded;

  /// Reasoning, tool calls and tokens are open.
  bool showsTechnical = false;
  bool isFinished;
  bool needsAttention;
  ProcessItem({
    this.isExpanded = false,
    this.isFinished = false,
    this.needsAttention = false,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  List<ToolCallItem> get toolCalls =>
      children.whereType<ToolCallItem>().toList();

  List<ToolCallItem> get allTraceCalls =>
      toolCalls.expand((tool) => tool.selfAndDescendants).toList();

  List<ThinkingItem> get thinkingItems =>
      children.whereType<ThinkingItem>().toList();

  bool get hasRunningTool => toolCalls.any((tool) => tool.hasRunningTrace);

  bool get hasToolError => toolCalls.any((tool) => tool.hasTraceError);
}

enum SuperAgentProcessVisualState { running, needsAttention, done }

@visibleForTesting
SuperAgentProcessVisualState superAgentProcessVisualState(ProcessItem item) {
  if (!item.isFinished) return SuperAgentProcessVisualState.running;
  if (item.needsAttention) {
    return SuperAgentProcessVisualState.needsAttention;
  }
  return SuperAgentProcessVisualState.done;
}

const double _agentChatSheetHeightFactor = 0.75;
const int _agentChatHistoryTurnPageSize = 20;
const Duration _agentChatKeyboardShowAnimationDuration =
    Duration(milliseconds: 220);
const Duration _agentChatKeyboardHideAnimationDuration = Duration.zero;
const BorderRadius _agentChatSheetBorderRadius = BorderRadius.vertical(
  top: Radius.circular(32),
);
@visibleForTesting
const Key superAgentPhotoSuggestionSlotKey =
    ValueKey('super_agent_photo_suggestion_slot');
@visibleForTesting
const double superAgentPhotoSuggestionSlotHeight = 68;

@visibleForTesting
double resolveAgentChatDialogHeight(
  Size viewportSize, {
  required bool isFullScreen,
  double keyboardInset = 0,
  double topSafeInset = 0,
}) {
  final baseHeight = isFullScreen
      ? viewportSize.height
      : viewportSize.height * _agentChatSheetHeightFactor;
  if (keyboardInset <= 0) return baseHeight;

  final reservedTopInset = isFullScreen ? 0.0 : topSafeInset;
  final availableHeight = math.max(
    0.0,
    viewportSize.height - keyboardInset - reservedTopInset,
  );
  if (availableHeight <= 0) return baseHeight;
  return math.min(baseHeight, availableHeight);
}

@visibleForTesting
BorderRadius resolveAgentChatDialogBorderRadius({required bool isFullScreen}) {
  return isFullScreen ? BorderRadius.zero : _agentChatSheetBorderRadius;
}

@visibleForTesting
double resolveSuperAgentInputBottomInset({
  required double keyboardInset,
  required bool inputFocused,
  required bool isStreaming,
}) {
  return keyboardInset;
}

@visibleForTesting
bool shouldScrollChatToBottom({
  required DateTime now,
  required DateTime? lastScrollAt,
  required Duration minInterval,
  required bool force,
}) {
  if (force) return true;
  if (lastScrollAt == null) return true;
  if (now.isBefore(lastScrollAt)) return true;
  return now.difference(lastScrollAt) >= minInterval;
}

@visibleForTesting
bool shouldCreateAIMessageForResponseChunk({
  required String text,
  required bool isDone,
}) {
  return !(isDone && text.isEmpty);
}

@visibleForTesting
bool shouldRequestOlderSuperAgentHistory({
  required bool hasMoreHistory,
  required bool isLoading,
  required double pixels,
  required double maxScrollExtent,
}) {
  if (!hasMoreHistory || isLoading) return false;
  if (maxScrollExtent <= 0) return true;
  return pixels >= maxScrollExtent * 0.8;
}

@visibleForTesting
int superAgentItemIndexForReversedList({
  required int listIndex,
  required int itemCount,
  required int extraItems,
}) {
  return itemCount - 1 - (listIndex - extraItems);
}

@visibleForTesting
String formatSuperAgentTimeDivider(DateTime date) {
  final now = DateTime.now();
  final locale = UserStorage.l10n.localeName;
  final time = DateFormat('HH:mm', locale).format(date);

  if (_isSameDay(date, now)) {
    return time;
  }

  if (_isSameDay(date, now.subtract(const Duration(days: 1)))) {
    return '${UserStorage.l10n.yesterday} $time';
  }

  final daysAgo = DateTime(now.year, now.month, now.day)
      .difference(DateTime(date.year, date.month, date.day))
      .inDays;

  if (daysAgo < 7) {
    final weekday = DateFormat.E(locale).format(date);
    return '$weekday $time';
  }

  if (date.year == now.year) {
    return '${DateFormat.MMMd(locale).format(date)} $time';
  }

  return '${DateFormat.yMMMd(locale).format(date)} $time';
}

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

@visibleForTesting
String formatSuperAgentTokenUsage(ChatTokenUsageEvent item) {
  final cacheRate = TokenUsageUtils.formatCacheRateFromAggregated(
    effectivePromptTokens: item.effectivePromptTokens,
    cachedTokens: item.cachedTokensForRate,
  );
  return 'Tokens: ${item.totalTokens} '
      '(P:${item.promptTokens} C:${item.completionTokens} Cache:$cacheRate)';
}

@visibleForTesting
bool shouldShowSuperAgentThinkingRow({
  required bool isLoadingAgent,
  required ChatDisplayItem? primaryItem,
}) {
  if (!isLoadingAgent) return false;
  if (primaryItem is ProcessItem) return false;
  if (primaryItem is AIMessageItem && primaryItem.isStreaming) return false;
  return true;
}

@visibleForTesting
bool shouldAttachArtifactsToAssistantReply({
  required String turnId,
  required ChatDisplayItem? primaryItem,
}) {
  return primaryItem is AIMessageItem && primaryItem.turnId == turnId;
}

@visibleForTesting
Duration resolveSuperAgentKeyboardInsetAnimationDuration({
  required double previousInset,
  required double nextInset,
}) {
  return nextInset < previousInset
      ? _agentChatKeyboardHideAnimationDuration
      : _agentChatKeyboardShowAnimationDuration;
}

@visibleForTesting
bool shouldShowSuperAgentPhotoSuggestionStatus({
  required bool isLoading,
  required bool hasSuggestions,
  required bool hasLoadedSuggestions,
}) {
  return !hasSuggestions && (isLoading || !hasLoadedSuggestions);
}

@visibleForTesting
bool shouldQueueSuperAgentSend({
  required bool isStreaming,
  required bool hasSessionId,
  required bool hasChatSubscription,
}) {
  return isStreaming && hasSessionId && hasChatSubscription;
}

@visibleForTesting
bool shouldExplainMemexAgentNotificationPermission({
  required TargetPlatform platform,
  required bool isDemoActive,
  required bool alreadyPrompted,
  required PermissionStatus notificationStatus,
}) {
  return platform == TargetPlatform.android &&
      !isDemoActive &&
      !alreadyPrompted &&
      notificationStatus.isDenied;
}

@visibleForTesting
Map<String, String> initialOriginalFilenamesForSelectedImages(
  List<XFile> images,
  Map<String, String> provided,
) {
  if (images.isEmpty || provided.isEmpty) return const <String, String>{};

  final selectedPaths = images.map((image) => image.path).toSet();
  return {
    for (final entry in provided.entries)
      if (selectedPaths.contains(entry.key) && entry.value.trim().isNotEmpty)
        entry.key: entry.value,
  };
}

@visibleForTesting
Key? superAgentDemoPublishTargetKey(DemoStep? currentStep) {
  return currentStep == DemoStep.tapSend
      ? DemoService.instance.sendButtonKey
      : null;
}

@visibleForTesting
String superAgentUserMessageImageSourceForLocalDisplay(String source) {
  final trimmed = source.trim();
  if (trimmed.isEmpty) return trimmed;
  if (trimmed.startsWith('http://') ||
      trimmed.startsWith('https://') ||
      trimmed.startsWith('fs://')) {
    return trimmed;
  }
  return FileSystemService.instance.toAbsolutePath(trimmed);
}

/// Agent Chat Dialog with Real-time Event Streaming
class AgentChatDialog extends StatefulWidget {
  final String? initialSessionId;
  final String? sceneId;
  final List<Map<String, String>>? initialRefs;
  final String? initialDraftText;
  final List<XFile> initialImages;
  final Map<String, String> initialImageOriginalFilenames;
  final List<Map<String, String>> initialFiles;
  @visibleForTesting
  final List<ChatDisplayItem> initialItems;
  @visibleForTesting
  final bool initialIsLoadingAgent;
  @visibleForTesting
  final ChatTokenUsageEvent? initialTokenUsage;
  @visibleForTesting
  final Stream<ChatEvent>? chatEventsForTesting;
  @visibleForTesting
  final DateTime Function()? scrollClockForTesting;

  /// Set when the dialog is the floating chat sheet (F15-02): closing goes to
  /// the host and the header shows "Abrir no app" and "Fechar".
  final FloatingChatHost? floatingHost;
  final bool autofocusInput;

  /// Starts listening for one utterance, which is sent when it ends (F15-02).
  final bool listenOnStart;
  @visibleForTesting
  final ListenOnceViewModel? listenOnceForTesting;

  @visibleForTesting
  final VoiceDictationViewModel? voiceDictationForTesting;
  @visibleForTesting
  final PhotoAttachmentsViewModel? photoAttachmentsForTesting;
  @visibleForTesting
  final TodoProposalViewModel? todoProposalViewModelForTesting;
  @visibleForTesting
  final List<List<EnhancedPhoto>>? photoSuggestionsForTesting;
  @visibleForTesting
  final Future<List<AssetEntity>?> Function(BuildContext)?
      imagePickerForTesting;
  @visibleForTesting
  final MemexRouter? routerForTesting;
  @visibleForTesting
  final List<CharacterModel>? personasForTesting;
  @visibleForTesting
  final bool isQuickQuery;

  const AgentChatDialog({
    super.key,
    this.initialSessionId,
    this.sceneId,
    this.initialRefs,
    this.initialDraftText,
    this.initialImages = const [],
    this.initialImageOriginalFilenames = const {},
    this.initialFiles = const [],
    this.initialItems = const [],
    this.initialIsLoadingAgent = false,
    this.initialTokenUsage,
    this.chatEventsForTesting,
    this.scrollClockForTesting,
    this.floatingHost,
    this.autofocusInput = false,
    this.listenOnStart = false,
    this.listenOnceForTesting,
    this.voiceDictationForTesting,
    this.photoAttachmentsForTesting,
    this.todoProposalViewModelForTesting,
    this.photoSuggestionsForTesting,
    this.imagePickerForTesting,
    this.routerForTesting,
    this.personasForTesting,
    this.isQuickQuery = false,
  });

  @override
  State<AgentChatDialog> createState() => _AgentChatDialogState();
}

class _AgentChatDialogState extends State<AgentChatDialog>
    with SingleTickerProviderStateMixin {
  final Logger _logger = getLogger('AgentChatDialog');

  // Services
  MemexRouter? _memexRouter;
  MemexRouter get _router =>
      _memexRouter ??= widget.routerForTesting ?? MemexRouter();
  late final TodoProposalViewModel _todoProposalViewModel =
      widget.todoProposalViewModelForTesting ??
          TodoProposalViewModel(router: _router);
  final InputDraftService _draftService = InputDraftService.instance;
  late final VoiceDictationViewModel _voice =
      widget.voiceDictationForTesting ?? VoiceDictationViewModel();
  ListenOnceViewModel? _listenOnce;
  late final AppLifecycleListener _lifecycleListener;

  // State
  List<ChatDisplayItem> _items = [];

  /// Items already on screen once; only the others play the entrance.
  final Set<ChatDisplayItem> _settledItems = Set.identity();
  List<CharacterModel> _personas = const [];
  ActiveMentionQuery? _activeMentionQuery;
  List<CharacterModel> _mentionSuggestions = const [];
  String? _currentSessionId;
  bool _isLoading = false;
  bool _isPreparingVoice = false;
  bool _isLoadingMoreHistory = false;
  bool _hasMoreHistory = false;
  String? _olderHistoryCursor;
  bool _isStreaming = false;
  bool _isLoadingAgent = false;
  bool _isDiscussionActive = false;
  bool _isQuickQuerySession = false;
  bool _isRefreshingAgentState = false;
  bool _nextResponseStartsNewMessage = true;

  /// The item that follows the running turn, so its reply stays with its
  /// question; null when the turn is the last one.
  ChatDisplayItem? _streamAnchor;
  ChatTokenUsageEvent? _lastTokenUsage;
  late bool _isFullScreen = widget.floatingHost == null;
  List<ChatStarter> _starters = const [];
  AgentRunMode _runMode = AgentRunMode.auto;
  bool get _isQuickQuery =>
      widget.isQuickQuery ||
      _isQuickQuerySession ||
      _runMode == AgentRunMode.readOnly;
  StreamSubscription<AgentActionApprovalRequest>? _approvalSubscription;

  // Controllers
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  DateTime? _lastChatScrollAt;
  bool _forceNextChatScroll = false;
  final FocusNode _messageFocusNode = FocusNode();
  final ImagePicker _imagePicker = ImagePicker();
  final List<XFile> _selectedImages = [];
  // PDF/audio picked for the next send: {path, name, mime}.
  final List<Map<String, String>> _attachedFiles = [];
  PhotoAttachmentsViewModel? _galleryAttachments;
  bool get _canSubmitAttachments => _galleryAttachments?.canSubmit ?? true;
  List<XFile> get _allSelectedImages => [
        ..._selectedImages,
        for (final item
            in _galleryAttachments?.items ?? <SelectedPhotoAttachment>[])
          if (item.prepared != null) XFile(item.prepared!.path),
      ];

  PhotoAttachmentsViewModel get _attachments =>
      _galleryAttachments ??= PhotoAttachmentsViewModel(router: _router)
        ..addListener(_onAttachmentsChanged);

  void _onAttachmentsChanged() {
    if (!mounted) return;
    setState(() {});
    if (!(_galleryAttachments?.isPreparing ?? false) &&
        !_hasLoadedPhotoSuggestions) {
      _requestPhotoSuggestions();
    }
  }

  final Map<String, String> _originalFilenames = {};
  final Uuid _turnUuid = const Uuid();
  final Map<String, PendingChatTurnPayload> _pendingTurnsById = {};
  String? _activeStreamTurnId;
  bool _hasPendingDraftClear = false;
  String? _preservedFailedDraftText;
  StreamSubscription<ChatEvent>? _chatSubscription;
  final List<StreamSubscription<ChatEvent>> _queuedSendSubscriptions = [];
  Timer? _draftSaveDebounce;
  bool _isApplyingDraft = false;
  bool _isLoadingPhotoSuggestions = false;
  bool _hasLoadedPhotoSuggestions = false;
  bool _isPhotoPickerActive = false;
  PhotoSuggestionCancellationToken? _photoSuggestionCancellationToken;
  Future<void>? _photoSuggestionLoadFuture;
  bool _reloadPhotoSuggestionsAfterCurrentWork = false;
  bool _notificationPermissionPromptInFlight = false;
  List<List<EnhancedPhoto>> _photoSuggestionClusters = [];
  double _lastKeyboardBottomOffset = 0;
  final Map<String, Future<String?>> _timelineCardArtifactImageSourceFutures =
      {};
  final Map<String, List<ArtifactItem>> _pendingReplyArtifactsByTurn = {};
  late final ChatEventBatcher _chatEventBatcher;

  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  bool _contextSent = false;

  @override
  void initState() {
    super.initState();
    _photoSuggestionClusters = widget.photoSuggestionsForTesting ?? [];
    _galleryAttachments = widget.photoAttachmentsForTesting;
    _galleryAttachments?.addListener(_onAttachmentsChanged);
    _chatEventBatcher = ChatEventBatcher(
      apply: _applyChatEvent,
      onFlush: () {
        if (!mounted) return;
        setState(() {});
        final force = _forceNextChatScroll;
        _forceNextChatScroll = false;
        _scrollToBottom(force: force);
      },
    );
    _currentSessionId = widget.initialSessionId;
    _items = List<ChatDisplayItem>.from(widget.initialItems);
    _settledItems.addAll(_items);
    _personas = widget.personasForTesting ?? const [];
    if (widget.personasForTesting == null) unawaited(_loadPersonas());
    unawaited(_loadRunMode());
    if (_items.isEmpty && widget.floatingHost == null) {
      unawaited(_loadStarters());
    }
    _isLoadingAgent = widget.initialIsLoadingAgent;
    _lastTokenUsage = widget.initialTokenUsage;
    final initialDraftText = widget.initialDraftText;
    if (initialDraftText != null && initialDraftText.isNotEmpty) {
      _messageController.text = initialDraftText;
      _messageController.selection = TextSelection.collapsed(
        offset: initialDraftText.length,
      );
      _syncMentionSuggestions(notify: false);
    }
    _messageController.addListener(_handleDraftTextChanged);
    _scrollController.addListener(_handleHistoryScroll);
    _selectedImages.addAll(widget.initialImages);
    _attachedFiles.addAll(widget.initialFiles);
    _originalFilenames.addAll(
      initialOriginalFilenamesForSelectedImages(
        widget.initialImages,
        widget.initialImageOriginalFilenames,
      ),
    );
    unawaited(_loadActiveDraftIfNeeded());

    // Animations
    _controller = AnimationController(
      duration: HorizonteTokens.actionDuration,
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.16),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: HorizonteTokens.sheetCurve),
    );
    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.addStatusListener(_handleEntranceAnimationStatus);
    _controller.forward();

    final sessionId = _currentSessionId;
    if (sessionId != null) {
      AgentActionApprovalService.instance.attachSession(sessionId);
    }
    _approvalSubscription = AgentActionApprovalService.instance.requests
        .listen(_handleApprovalRequest);

    if (_currentSessionId != null) {
      _loadSessionHistory();
    }
    final chatEvents = widget.chatEventsForTesting;
    if (chatEvents != null) {
      _listenToChatStream(chatEvents);
    }
    if (widget.autofocusInput) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _messageFocusNode.requestFocus();
      });
    }
    _lifecycleListener = AppLifecycleListener(onHide: _releaseMicrophone);
    _voice.onInterruptedText = _appendDictation;
    if (widget.listenOnStart) {
      final listenOnce = widget.listenOnceForTesting ?? ListenOnceViewModel();
      listenOnce.onText = _onListenedText;
      _listenOnce = listenOnce;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(listenOnce.start());
      });
    }
  }

  void _onListenedText(String text) {
    if (!mounted) return;
    _messageController.text = text;
    _handleSuperAgentSubmit();
  }

  /// Nothing may keep recording once the conversation is off the screen. The
  /// floating window closes before the next frame, so dispose() alone would only
  /// run when the app is opened again. A dictation still goes to the text field.
  void _releaseMicrophone() {
    unawaited(_listenOnce?.cancel());
    if (_voice.isRecording) unawaited(_toggleVoice());
  }

  void _dismiss() {
    final host = widget.floatingHost;
    if (host != null) {
      host.onClose();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _handleEntranceAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _controller.removeStatusListener(_handleEntranceAnimationStatus);
      _requestPhotoSuggestions();
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    if (widget.voiceDictationForTesting == null) _voice.dispose();
    if (widget.listenOnceForTesting == null) _listenOnce?.dispose();
    _galleryAttachments?.removeListener(_onAttachmentsChanged);
    if (widget.photoAttachmentsForTesting == null) {
      _galleryAttachments?.dispose();
    }
    _chatEventBatcher.dispose();
    _photoSuggestionCancellationToken?.cancel();
    _photoSuggestionCancellationToken = null;
    _chatSubscription?.cancel();
    for (final subscription in _queuedSendSubscriptions) {
      subscription.cancel();
    }
    _queuedSendSubscriptions.clear();
    _approvalSubscription?.cancel();
    final sessionId = _currentSessionId;
    if (sessionId != null) {
      // Denies anything still pending so a gated tool call never hangs.
      AgentActionApprovalService.instance.detachSession(sessionId);
    }
    _flushDraftOnDispose();
    if (widget.todoProposalViewModelForTesting == null) {
      _todoProposalViewModel.dispose();
    }
    _messageController.removeListener(_handleDraftTextChanged);
    _scrollController.removeListener(_handleHistoryScroll);
    _controller.removeStatusListener(_handleEntranceAnimationStatus);
    _controller.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    _messageFocusNode.dispose();
    super.dispose();
  }

  void _handleApprovalRequest(AgentActionApprovalRequest request) {
    if (!mounted || request.sessionId != _currentSessionId) return;
    setState(() => _items.add(ApprovalRequestItem(request)));
    _scrollToBottom();
  }

  // --- Logic ---

  void _handleHistoryScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (shouldRequestOlderSuperAgentHistory(
      hasMoreHistory: _hasMoreHistory,
      isLoading: _isLoadingMoreHistory || _isLoading,
      pixels: position.pixels,
      maxScrollExtent: position.maxScrollExtent,
    )) {
      unawaited(_loadMoreSessionHistory());
    }
  }

  void _loadMoreIfHistoryDoesNotFillViewport() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (shouldRequestOlderSuperAgentHistory(
        hasMoreHistory: _hasMoreHistory,
        isLoading: _isLoadingMoreHistory || _isLoading,
        pixels: 0,
        maxScrollExtent: position.maxScrollExtent,
      )) {
        unawaited(_loadMoreSessionHistory());
      }
    });
  }

  Future<void> _loadSessionHistory() async {
    if (_currentSessionId == null) return;
    setState(() {
      _isLoading = true;
      _isDiscussionActive = false;
    });

    try {
      // Note: We still use MemexRouter (or directly file service via a helper) to fetch history.
      // Since ChatService doesn't expose fetchHistory yet, reusing existing endpoint logic is fine.
      final sessionData = await _router.fetchChatSessionDetail(
        _currentSessionId!,
        messageLimit: _agentChatHistoryTurnPageSize,
      );
      if (!mounted) return;
      final messagesData = sessionData['messages'] as List<dynamic>? ?? [];
      final historyItems = _chatItemsFromSessionMessages(messagesData);
      final isQuickQuerySession = sessionData['is_quick_query'] == true;

      ChatTokenUsageEvent? restoredUsage;
      if (sessionData['total_usage'] != null) {
        final usage = sessionData['total_usage'] as Map<String, dynamic>;
        final prompt = usage['prompt_tokens'] as int? ?? 0;
        final cached = usage['cached_tokens'] as int? ?? 0;
        restoredUsage = ChatTokenUsageEvent(
          promptTokens: prompt,
          completionTokens: usage['completion_tokens'] as int? ?? 0,
          cachedTokens: cached,
          effectivePromptTokens:
              usage['effective_prompt_tokens'] as int? ?? prompt,
          cachedTokensForRate:
              usage['cached_tokens_for_rate'] as int? ?? cached,
          totalTokens: usage['total_tokens'] as int? ?? 0,
          estimatedCost: usage['total_cost'] as double? ?? 0.0,
        );
      }

      setState(() {
        _items = historyItems;
        _settledItems.addAll(historyItems);
        _lastTokenUsage = restoredUsage;
        _isQuickQuerySession = isQuickQuerySession;
        // A read-only conversation goes on read-only until the person changes it.
        if (isQuickQuerySession) _runMode = AgentRunMode.readOnly;
        _olderHistoryCursor = sessionData['older_cursor'] as String?;
        _hasMoreHistory =
            sessionData['has_more_messages'] == true && messagesData.isNotEmpty;
        _isLoading = false;
      });
      _scrollToBottom();
      _loadMoreIfHistoryDoesNotFillViewport();
    } catch (e) {
      _logger.severe('Error loading history', e);
      if (!mounted) return;
      unawaited(_clearLatestSuperAgentHomeSessionIdIfCurrent());
      setState(() => _isLoading = false);
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.loadHistoryFailed('$e'),
        );
      }
    }
    // After history is on screen, resume following an in-flight run if the
    // dialog was closed mid-reply.
    unawaited(_maybeReattachToActiveRun());
  }

  Future<void> _loadMoreSessionHistory() async {
    final sessionId = _currentSessionId;
    if (sessionId == null ||
        _isLoadingMoreHistory ||
        _isLoading ||
        !_hasMoreHistory) {
      return;
    }

    setState(() => _isLoadingMoreHistory = true);
    try {
      final sessionData = await _router.fetchChatSessionDetail(
        sessionId,
        messageLimit: _agentChatHistoryTurnPageSize,
        messageBeforeCursor: _olderHistoryCursor,
      );
      final messagesData = sessionData['messages'] as List<dynamic>? ?? [];
      final olderItems = _chatItemsFromSessionMessages(messagesData);
      if (!mounted || sessionId != _currentSessionId) return;

      setState(() {
        _items = [...olderItems, ..._items];
        _settledItems.addAll(olderItems);
        _olderHistoryCursor = sessionData['older_cursor'] as String?;
        _hasMoreHistory =
            sessionData['has_more_messages'] == true && messagesData.isNotEmpty;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || sessionId != _currentSessionId) return;
        setState(() => _isLoadingMoreHistory = false);
        _loadMoreIfHistoryDoesNotFillViewport();
      });
    } catch (e, st) {
      _logger.warning('Failed to load older chat history: $e', e, st);
      if (!mounted) return;
      setState(() => _isLoadingMoreHistory = false);
    }
  }

  List<ChatDisplayItem> _chatItemsFromSessionMessages(List<dynamic> messages) {
    final historyItems = <ChatDisplayItem>[];
    final bufferedArtifactsByTurn = <String, List<ArtifactItem>>{};
    final repliesByTurn = <String, AIMessageItem>{};
    final orphanArtifacts = <ArtifactItem>[];

    void addArtifactsForMessage(
      Map<String, dynamic> message,
      List<ArtifactItem> artifacts,
    ) {
      if (artifacts.isEmpty) return;
      final turnId = message['turn_id']?.toString();
      if (turnId != null && turnId.isNotEmpty) {
        final reply = repliesByTurn[turnId];
        if (reply != null) {
          mergeArtifactItems(reply.artifacts, artifacts);
          return;
        }
        final buffered = bufferedArtifactsByTurn.putIfAbsent(
          turnId,
          () => <ArtifactItem>[],
        );
        mergeArtifactItems(buffered, artifacts);
        return;
      }
      mergeArtifactItems(orphanArtifacts, artifacts);
    }

    for (final msg in messages) {
      if (msg is! Map) continue;
      final message = Map<String, dynamic>.from(msg);
      final role = message['role'] as String? ?? 'user';
      final contentList = message['content'] as List<dynamic>? ?? [];
      final imagePaths = <String>[];
      final textParts = contentList
          .where((item) {
            if (item is Map && item['type'] == 'image_url') {
              final imageUrl = item['image_url'];
              if (imageUrl is Map) {
                final filePath = imageUrl['filePath']?.toString();
                if (filePath != null && filePath.isNotEmpty) {
                  imagePaths.add(filePath);
                }
              }
            }
            return item is Map && item['type'] == 'text';
          })
          .map((item) => item['text'] as String? ?? '')
          .where((text) => text.isNotEmpty);
      final text = textParts.join(' ');

      final hasArtifacts = message['artifacts'] is List &&
          (message['artifacts'] as List).isNotEmpty;
      final segments = role == 'user'
          ? null
          : DiscussionSegment.listFromJson(
              message[DiscussionSegment.storageKey],
            );
      if (text.isEmpty &&
          imagePaths.isEmpty &&
          !hasArtifacts &&
          segments == null) {
        continue;
      }
      final timestamp = tryParseDateTime(message['timestamp']);
      final artifacts =
          _artifactItemsFromSessionMessage(message, timestamp: timestamp);
      if (role == 'user') {
        List<Map<String, String>>? refs;
        if (message['refs'] != null) {
          refs = (message['refs'] as List)
              .map((e) => Map<String, String>.from(e as Map))
              .toList();
        }
        historyItems.add(
          UserMessageItem(
            text.isNotEmpty
                ? text
                : UserStorage.l10n.attachedImagesMessage(imagePaths.length),
            turnId: message['turn_id']?.toString(),
            refs: refs,
            imagePaths: imagePaths,
            timestamp: timestamp,
          ),
        );
      } else {
        if (artifacts.isNotEmpty &&
            text.isEmpty &&
            imagePaths.isEmpty &&
            segments == null) {
          addArtifactsForMessage(message, artifacts);
          continue;
        }
        if (text.isNotEmpty || segments != null) {
          final turnId = message['turn_id']?.toString();
          final itemArtifacts = <ArtifactItem>[];
          if (turnId != null && turnId.isNotEmpty) {
            mergeArtifactItems(
              itemArtifacts,
              bufferedArtifactsByTurn.remove(turnId) ?? const [],
            );
          }
          mergeArtifactItems(itemArtifacts, orphanArtifacts);
          mergeArtifactItems(itemArtifacts, artifacts);
          orphanArtifacts.clear();
          final resolvedText = text.isNotEmpty
              ? text
              : plainTextFromDiscussionSegments(segments!);
          final item = AIMessageItem(
            resolvedText,
            turnId: turnId,
            artifacts: itemArtifacts,
            segments: segments,
            timestamp: timestamp,
          );
          historyItems.add(item);
          if (turnId != null && turnId.isNotEmpty) {
            repliesByTurn[turnId] = item;
          }
        }
      }
    }
    for (final entry in bufferedArtifactsByTurn.entries) {
      final artifacts = entry.value;
      if (artifacts.isEmpty) continue;
      historyItems
          .add(AIMessageItem('', turnId: entry.key, artifacts: artifacts));
    }
    if (orphanArtifacts.isNotEmpty) {
      historyItems.add(AIMessageItem('', artifacts: orphanArtifacts));
    }
    return historyItems;
  }

  List<ArtifactItem> _artifactItemsFromSessionMessage(
    Map<String, dynamic> message, {
    DateTime? timestamp,
  }) {
    final rawArtifacts = message['artifacts'];
    if (rawArtifacts is! List) return const [];

    final items = <ArtifactItem>[];
    for (final raw in rawArtifacts) {
      if (raw is! Map) continue;
      final artifact = ChatArtifact.fromJson(Map<String, dynamic>.from(raw));
      if (artifact == null) continue;
      items.add(ArtifactItem(artifact, timestamp: timestamp));
    }
    return items;
  }

  bool get _hasInitialReferenceContext =>
      widget.initialRefs != null && widget.initialRefs!.isNotEmpty;

  bool get _shouldPersistDraft => !_hasInitialReferenceContext;

  bool get _shouldLoadStoredDraft =>
      _shouldPersistDraft &&
      widget.initialImages.isEmpty &&
      (widget.initialDraftText == null || widget.initialDraftText!.isEmpty);

  Future<void> _loadActiveDraftIfNeeded() async {
    if (!_shouldLoadStoredDraft || _messageController.text.isNotEmpty) return;

    final draft = await _draftService.loadActiveDraft();
    if (!mounted ||
        draft == null ||
        !_shouldLoadStoredDraft ||
        _messageController.text.isNotEmpty) {
      return;
    }

    _isApplyingDraft = true;
    _messageController.text = draft.text;
    _messageController.selection = TextSelection.collapsed(
      offset: _messageController.text.length,
    );
    _isApplyingDraft = false;
    _syncMentionSuggestions(notify: false);
    setState(() {});
  }

  void _handleDraftTextChanged() {
    if (_isApplyingDraft) return;
    _syncMentionSuggestions();
    _preservedFailedDraftText = null;
    // Typing takes over from a listen in progress (F15-02).
    unawaited(_listenOnce?.cancel());
    if (!_shouldPersistDraft) return;
    _scheduleDraftSave();
  }

  void _syncMentionSuggestions({bool notify = true}) {
    final enabledPersonas =
        _personas.where((p) => p.enabled).toList(growable: false);
    final selection = _messageController.selection;
    final ActiveMentionQuery? nextQuery =
        enabledPersonas.isNotEmpty && selection.isValid && selection.isCollapsed
            ? detectActiveMentionQuery(
                _messageController.text,
                selection.baseOffset,
              )
            : null;
    final List<CharacterModel> nextSuggestions = nextQuery == null
        ? const []
        : filterMentionCandidates<CharacterModel>(
            nextQuery.query,
            enabledPersonas,
            idOf: (p) => p.id,
            nameOf: (p) => p.name,
          );

    final queryChanged = nextQuery != _activeMentionQuery;
    final suggestionsChanged =
        nextSuggestions.length != _mentionSuggestions.length ||
            [
              for (var i = 0; i < nextSuggestions.length; i++)
                nextSuggestions[i].id != _mentionSuggestions[i].id,
            ].any((diff) => diff);

    if (!queryChanged && !suggestionsChanged) return;

    void apply() {
      _activeMentionQuery = nextQuery;
      _mentionSuggestions = nextSuggestions;
    }

    if (notify && mounted) {
      setState(apply);
    } else {
      apply();
    }
  }

  void _applyMentionSuggestion(CharacterModel persona) {
    final active = _activeMentionQuery;
    if (active == null) return;

    final replaced = replaceActiveMentionQuery(
      _messageController.text,
      active,
      persona.name,
    );
    _messageController.value = TextEditingValue(
      text: replaced.text,
      selection: TextSelection.collapsed(offset: replaced.cursorOffset),
    );
    _messageFocusNode.requestFocus();
  }

  void _scheduleDraftSave() {
    _draftSaveDebounce?.cancel();
    _draftSaveDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!_shouldPersistDraft) return;
      unawaited(_draftService.saveTextDraft(_messageController.text));
    });
  }

  void _clearDraftAfterAcceptedSend() {
    _hasPendingDraftClear = false;
    _preservedFailedDraftText = null;
    if (!_shouldPersistDraft) return;
    _draftSaveDebounce?.cancel();
    unawaited(_draftService.clearActiveDraft());
  }

  void _confirmAcceptedSendDraftClear() {
    if (!_hasPendingDraftClear) return;
    _hasPendingDraftClear = false;
    if (_messageController.text.isEmpty) {
      _clearDraftAfterAcceptedSend();
    }
  }

  void _restoreDraftInServiceAfterFailure(PendingChatTurnPayload? failedTurn) {
    _hasPendingDraftClear = false;
    if (!_shouldPersistDraft) return;
    if (_messageController.text.isNotEmpty) return;
    final text = failedTurn?.message ?? '';
    if (text.isEmpty) return;
    _draftSaveDebounce?.cancel();
    _preservedFailedDraftText = text;
    unawaited(_draftService.saveTextDraft(text));
  }

  void _flushDraftOnDispose() {
    _draftSaveDebounce?.cancel();
    if (!_shouldPersistDraft) return;
    if (_messageController.text.isEmpty && _preservedFailedDraftText != null) {
      unawaited(_draftService.saveTextDraft(_preservedFailedDraftText!));
      return;
    }
    unawaited(_draftService.saveTextDraft(_messageController.text));
  }

  Future<void> _loadPhotoSuggestions() async {
    if (_isPhotoPickerActive ||
        (_galleryAttachments?.isPreparing ?? false) ||
        _isLoadingPhotoSuggestions ||
        _photoSuggestionClusters.isNotEmpty) {
      return;
    }

    final cancellationToken = PhotoSuggestionCancellationToken();
    _photoSuggestionCancellationToken = cancellationToken;
    setState(() => _isLoadingPhotoSuggestions = true);
    try {
      final clusters = await PhotoSuggestionService.fetchAndClusterRecentPhotos(
        maxCount: 10,
        cancellationToken: cancellationToken,
      );
      if (!mounted ||
          cancellationToken.isCancelled ||
          !identical(_photoSuggestionCancellationToken, cancellationToken)) {
        return;
      }
      setState(() {
        _photoSuggestionClusters =
            clusters.where((cluster) => cluster.isNotEmpty).take(8).toList();
        _isLoadingPhotoSuggestions = false;
        _hasLoadedPhotoSuggestions = true;
      });
    } catch (e, st) {
      _logger.warning('Failed to load photo suggestions: $e', e, st);
      if (!mounted ||
          cancellationToken.isCancelled ||
          !identical(_photoSuggestionCancellationToken, cancellationToken)) {
        return;
      }
      setState(() {
        _isLoadingPhotoSuggestions = false;
        _hasLoadedPhotoSuggestions = true;
      });
    } finally {
      if (identical(_photoSuggestionCancellationToken, cancellationToken)) {
        _photoSuggestionCancellationToken = null;
      }
    }
  }

  void _requestPhotoSuggestions() {
    // Sugestões de fotos recentes desativadas: a faixa saiu do chat.
    return;
    // ignore: dead_code
    if (_isPhotoPickerActive || _photoSuggestionLoadFuture != null) return;

    late final Future<void> loadFuture;
    loadFuture = _loadPhotoSuggestions().whenComplete(() {
      if (!identical(_photoSuggestionLoadFuture, loadFuture)) return;
      _photoSuggestionLoadFuture = null;
      if (!mounted) return;
      if (_reloadPhotoSuggestionsAfterCurrentWork) {
        _reloadPhotoSuggestionsAfterCurrentWork = false;
        _requestPhotoSuggestions();
      }
    });
    _photoSuggestionLoadFuture = loadFuture;
  }

  void _pausePhotoSuggestionsForPicker() {
    _isPhotoPickerActive = true;
    _photoSuggestionCancellationToken?.cancel();
    _photoSuggestionCancellationToken = null;
    if (_isLoadingPhotoSuggestions && mounted) {
      setState(() => _isLoadingPhotoSuggestions = false);
    }
  }

  void _resumePhotoSuggestionsAfterPicker() {
    _isPhotoPickerActive = false;
    if (!_hasLoadedPhotoSuggestions && _photoSuggestionClusters.isEmpty) {
      if (_photoSuggestionLoadFuture != null) {
        _reloadPhotoSuggestionsAfterCurrentWork = true;
      } else {
        _requestPhotoSuggestions();
      }
    }
  }

  void _recordSentImageHashes(
    List<XFile> images,
    Map<String, String>? originalFilenames,
  ) {
    if (images.isEmpty) return;

    unawaited(() async {
      final hashes = <String>[];
      for (final image in images) {
        try {
          final length = await image.length();
          final effectiveName = originalFilenames?[image.path] ?? image.name;
          final rawHashStr = 'photo_${effectiveName}_$length';
          hashes.add(crypto.md5.convert(utf8.encode(rawHashStr)).toString());
        } catch (e, st) {
          _logger.warning('Failed to hash sent image ${image.path}: $e', e, st);
        }
      }

      if (hashes.isEmpty) return;
      try {
        await _router.recordProcessedHashes(hashes);
      } catch (e, st) {
        _logger.warning('Failed to record sent image hashes: $e', e, st);
      }
    }());
  }

  bool _sendMessage(
    String message, {
    List<XFile> images = const [],
    Map<String, String>? imageOriginalFilenames,
    List<Map<String, String>> files = const [],
    List<Map<String, String>>? refsOverride,
    String? turnIdOverride,
    bool appendUserBubble = true,
    bool clearComposer = true,
  }) {
    if (message.trim().isEmpty && images.isEmpty && files.isEmpty) return false;

    final queueBehindActiveRun = shouldQueueSuperAgentSend(
      isStreaming: _isStreaming,
      hasSessionId: _currentSessionId != null,
      hasChatSubscription: _chatSubscription != null,
    );
    _messageFocusNode.unfocus();
    final String finalMessage = message.trim();
    final displayText = finalMessage.isNotEmpty
        ? finalMessage
        : (images.isEmpty && files.isNotEmpty
            ? UserStorage.l10n.attachedFilesMessage(files.length)
            : UserStorage.l10n.attachedImagesMessage(images.length));
    final sentAt = DateTime.now();
    List<Map<String, String>>? refs = refsOverride;
    if (refs == null && widget.initialRefs != null && !_contextSent) {
      refs = widget.initialRefs;
      _contextSent = true;
    }

    final turnId = (turnIdOverride != null && turnIdOverride.isNotEmpty)
        ? turnIdOverride
        : _turnUuid.v4();
    final snapshotImages = List<XFile>.from(images);
    final snapshotOriginalFilenames = Map<String, String>.from(
      imageOriginalFilenames ?? const {},
    );
    final snapshotFiles = [
      for (final file in files) Map<String, String>.from(file),
    ];
    final snapshotRefs =
        refs?.map((ref) => Map<String, String>.from(ref)).toList();

    _pendingTurnsById[turnId] = PendingChatTurnPayload(
      turnId: turnId,
      message: finalMessage,
      images: snapshotImages,
      imageOriginalFilenames: snapshotOriginalFilenames,
      files: snapshotFiles,
      refs: snapshotRefs,
    );

    if (clearComposer || _messageController.text.isEmpty) {
      _draftSaveDebounce?.cancel();
      _hasPendingDraftClear = true;
    }

    setState(() {
      if (appendUserBubble) {
        final item = UserMessageItem(
          displayText,
          turnId: turnId,
          refs: snapshotRefs,
          imagePaths: snapshotImages.map((image) => image.path).toList(),
          timestamp: sentAt,
        );
        _items.add(item);
        // The running turn keeps writing above the message sent meanwhile.
        if (_isStreaming) _streamAnchor ??= item;
      }
      _isStreaming = true;
      _isDiscussionActive = false;
      if (clearComposer) {
        _isApplyingDraft = true;
        _messageController.clear();
        _isApplyingDraft = false;
        _activeMentionQuery = null;
        _mentionSuggestions = const [];
        _attachedFiles.clear();
        if (snapshotImages.isNotEmpty) {
          _selectedImages.clear();
          _galleryAttachments?.clear();
          _originalFilenames.clear();
        }
      }
    });
    _scrollToBottom();

    final stream = _router.sendMessage(
      finalMessage,
      sessionId: _currentSessionId,
      turnId: turnId,
      agentName: 'memex_agent',
      scene: 'super_agent_home',
      sceneId: widget.sceneId,
      refs: snapshotRefs,
      images: snapshotImages,
      imageOriginalFilenames: snapshotOriginalFilenames,
      files: snapshotFiles,
      isQuickQuery: _runMode == AgentRunMode.readOnly,
      runMode: _runMode.wireName,
    );
    _recordSentImageHashes(snapshotImages, snapshotOriginalFilenames);
    if (queueBehindActiveRun) {
      _listenToQueuedSend(stream, turnId: turnId);
    } else {
      _listenToChatStream(stream, turnId: turnId);
    }
    return true;
  }

  /// Subscribes the dialog to a chat event stream — either a freshly started
  /// send or a re-attached in-flight run.
  void _listenToChatStream(Stream<ChatEvent> stream, {String? turnId}) {
    _chatSubscription?.cancel();
    _activeStreamTurnId = turnId;
    late final StreamSubscription<ChatEvent> subscription;
    subscription = stream.listen(
      (event) {
        _handleChatEvent(event);
      },
      onError: (e) {
        if (_chatSubscription == subscription) {
          _chatSubscription = null;
        }
        _handleChatStreamError(e, turnId: turnId ?? _activeStreamTurnId);
      },
      onDone: () {
        if (_chatSubscription == subscription) {
          _chatSubscription = null;
        }
        _handleChatStreamDone();
      },
    );
    _chatSubscription = subscription;
  }

  /// Consumes the enqueue/session events from a send made while this dialog is
  /// already attached to the active run. The existing live subscription remains
  /// responsible for agent progress and responses.
  void _listenToQueuedSend(Stream<ChatEvent> stream, {String? turnId}) {
    late final StreamSubscription<ChatEvent> subscription;
    var promotedToChatStream = false;

    void promoteToChatStream(ChatEvent firstEvent) {
      promotedToChatStream = true;
      _queuedSendSubscriptions.remove(subscription);
      final previousSubscription = _chatSubscription;
      if (previousSubscription != null &&
          previousSubscription != subscription) {
        unawaited(previousSubscription.cancel());
      }
      _chatSubscription = subscription;
      _activeStreamTurnId = turnId;
      _handleChatEvent(firstEvent);
    }

    subscription = stream.listen(
      (event) {
        if (!mounted) return;
        if (!promotedToChatStream &&
            (event is ChatSessionCreatedEvent || event is ChatErrorEvent)) {
          _handleChatEvent(event);
          return;
        }
        if (!promotedToChatStream) {
          promoteToChatStream(event);
          return;
        }
        _handleChatEvent(event);
      },
      onError: (e) {
        if (!mounted) return;
        if (promotedToChatStream) {
          if (_chatSubscription == subscription) {
            _chatSubscription = null;
          }
          _handleChatStreamError(e, turnId: turnId);
        } else {
          final errorEvent = buildChatErrorEvent(turnId ?? '', e);
          setState(() {
            _applyChatErrorEvent(errorEvent, fallbackTurnId: turnId);
          });
          _scrollToBottom();
        }
      },
      onDone: () {
        if (promotedToChatStream) {
          if (_chatSubscription == subscription) {
            _chatSubscription = null;
          }
          _handleChatStreamDone();
        } else {
          _queuedSendSubscriptions.remove(subscription);
        }
      },
    );
    _queuedSendSubscriptions.add(subscription);
  }

  void _handleChatStreamError(Object error, {String? turnId}) {
    if (!mounted) return;
    _chatEventBatcher.flush();
    final errorEvent = buildChatErrorEvent(turnId ?? '', error);
    setState(() {
      _applyChatErrorEvent(errorEvent, fallbackTurnId: turnId);
      _isStreaming = false;
      _isLoadingAgent = false;
      _isDiscussionActive = false;
    });
    _scrollToBottom();
  }

  void _handleChatStreamDone() {
    if (!mounted) return;
    // The last chunks may still be waiting for the next frame.
    _chatEventBatcher.flush();
    setState(() {
      _isStreaming = false;
      _isLoadingAgent = false;
      _isDiscussionActive = false;
      // Ensure no AI message is left marked as streaming
      for (final item in _items.whereType<AIMessageItem>()) {
        item.isStreaming = false;
      }
      final primary = _streamPrimaryItem();
      if (primary is ProcessItem) {
        primary.isFinished = true;
        primary.isExpanded = false;
      }
      _streamAnchor = null;
    });
  }

  /// If this session has a run still executing (the dialog was closed while
  /// the agent worked), restore the streaming UI and replay missed events.
  Future<void> _maybeReattachToActiveRun() async {
    final sessionId = _currentSessionId;
    if (!mounted || sessionId == null) return;
    if (!await _router.hasActiveChatRun(sessionId)) return;
    if (!mounted || sessionId != _currentSessionId) return;

    AgentActionApprovalService.instance.attachSession(sessionId);
    _messageFocusNode.unfocus();
    setState(() {
      _isStreaming = true;
      _isDiscussionActive = false;
      _isLoadingAgent = true;
      _nextResponseStartsNewMessage = true;
    });
    _listenToChatStream(_router.attachToChatRun(sessionId));
    _scrollToBottom();
  }

  Future<void> _clearLatestSuperAgentHomeSessionIdIfCurrent() async {
    final sessionId = _currentSessionId;
    if (sessionId == null || sessionId.isEmpty) return;

    final cachedSessionId =
        await UserStorage.getLatestSuperAgentHomeSessionId();
    if (cachedSessionId == sessionId) {
      await UserStorage.clearLatestSuperAgentHomeSessionId();
    }
  }

  Future<void> _handleRefreshAgentState() async {
    final sessionId = _currentSessionId;
    if (sessionId == null || sessionId.isEmpty || _isRefreshingAgentState) {
      return;
    }

    if (await _router.hasActiveChatRun(sessionId)) {
      if (!mounted || sessionId != _currentSessionId) return;
      await _showRefreshAgentStateDialog(
        message: UserStorage.l10n.refreshSuperAgentStateActiveRunMessage,
        canRefresh: false,
      );
      return;
    }
    if (!mounted || sessionId != _currentSessionId) return;

    final confirmed = await _showRefreshAgentStateDialog(
      message: UserStorage.l10n.refreshSuperAgentStateMessage,
      canRefresh: true,
    );
    if (confirmed != true) return;
    if (!mounted || sessionId != _currentSessionId) return;

    setState(() => _isRefreshingAgentState = true);
    final result = await _router.refreshSuperAgentChatState(sessionId);
    if (!mounted || sessionId != _currentSessionId) return;
    setState(() => _isRefreshingAgentState = false);

    result.when(
      onOk: (_) {
        setState(() => _lastTokenUsage = null);
        ToastHelper.showSuccess(
          context,
          UserStorage.l10n.refreshSuperAgentStateSuccess,
        );
      },
      onError: (error, _) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.refreshSuperAgentStateFailed(error),
        );
      },
    );
  }

  Future<bool?> _showRefreshAgentStateDialog({
    required String message,
    required bool canRefresh,
  }) {
    final dismissLabel =
        canRefresh ? UserStorage.l10n.cancel : UserStorage.l10n.close;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(UserStorage.l10n.refreshSuperAgentStateTitle),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(dismissLabel),
          ),
          if (canRefresh)
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(UserStorage.l10n.refresh),
            ),
        ],
      ),
    );
  }

  /// Tells the user, without blocking, that the chat model may ignore photos.
  Future<void> _warnIfChatModelLacksVision() async {
    try {
      final config = await UserStorage.getAgentLLMConfig(
        AgentDefinitions.chatAgent,
        defaultClientKey: LLMConfig.defaultClientKey,
      );
      if (!mounted ||
          LLMConfig.isKnownMultimodal(config.type, config.modelId)) {
        return;
      }
      ToastHelper.showInfo(context, UserStorage.l10n.attachNoVisionWarning);
    } catch (_) {
      // No model configured yet: the missing-model banner already covers it.
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isPhotoPickerActive) return;
    try {
      if (source == ImageSource.camera) {
        final image = await _imagePicker.pickImage(
          source: source,
          imageQuality: 85,
        );
        if (image != null && mounted) {
          setState(() => _selectedImages.add(image));
          unawaited(_warnIfChatModelLacksVision());
        }
        return;
      }

      if (!mounted) return;
      _pausePhotoSuggestionsForPicker();
      try {
        final picker = widget.imagePickerForTesting;
        if (picker == null && defaultTargetPlatform == TargetPlatform.iOS) {
          final existing = _photoSuggestionClusters
              .expand((cluster) => cluster)
              .where((photo) => _selectedImages
                  .any((image) => image.path == photo.xFile.path))
              .map((photo) => photo.entity.id)
              .toSet();
          final result =
              await _attachments.pickNativePhotos(excludedAssetIds: existing);
          if (mounted) {
            result.when(
                onOk: (_) {},
                onError: (error, _) => ToastHelper.showError(context, error));
          }
          return;
        }
        final result = await (picker != null
            ? picker(context)
            : pickPlatformImageAssets(context, maxAssets: 9));
        if (!mounted || result == null) return;
        _attachments.addAssets(result.where((asset) => !_photoSuggestionClusters
            .expand((cluster) => cluster)
            .any((photo) =>
                photo.entity.id == asset.id &&
                _selectedImages
                    .any((image) => image.path == photo.xFile.path))));
        if (result.isNotEmpty) unawaited(_warnIfChatModelLacksVision());
      } finally {
        if (mounted) _resumePhotoSuggestionsAfterPicker();
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, e);
      }
    }
  }

  void _removeSelectedImage(int index) {
    if (index < 0 || index >= _selectedImages.length) return;
    setState(() {
      _originalFilenames.remove(_selectedImages[index].path);
      _selectedImages.removeAt(index);
    });
  }

  void _handleSuperAgentSubmit() {
    unawaited(_listenOnce?.cancel());
    if (!_canSubmitAttachments) return;
    final message = _messageController.text;
    final images = _allSelectedImages;
    final imageOriginalFilenames = {
      ..._originalFilenames,
      for (final item
          in _galleryAttachments?.items ?? <SelectedPhotoAttachment>[])
        if (item.prepared != null)
          item.prepared!.path: item.prepared!.originalName,
    };

    if (_handleDemoSubmitIfNeeded(message, images: images)) return;

    final didSend = _sendMessage(
      message,
      images: images,
      imageOriginalFilenames: imageOriginalFilenames,
      files: List.of(_attachedFiles),
    );
    if (didSend) {
      unawaited(_maybeExplainAndRequestNotificationPermission());
    }
  }

  bool _handleDemoSubmitIfNeeded(
    String message, {
    required List<XFile> images,
  }) {
    final demo = DemoService.instance;
    if (demo.currentStep != DemoStep.tapSend) return false;
    if (message.trim().isEmpty && images.isEmpty) return false;

    final combinedText = message.trim().isNotEmpty
        ? message.trim()
        : UserStorage.l10n.attachedImagesMessage(images.length);

    demo.tryAdvance(DemoStep.tapSend);
    _messageFocusNode.unfocus();
    _messageController.clear();
    _activeMentionQuery = null;
    _mentionSuggestions = const [];
    _selectedImages.clear();
    _galleryAttachments?.clear();
    _originalFilenames.clear();
    _clearDraftAfterAcceptedSend();

    unawaited(Navigator.of(context).maybePop());
    unawaited(_writeSuperAgentDemoSubmit(combinedText));
    return true;
  }

  Future<void> _maybeExplainAndRequestNotificationPermission() async {
    if (_notificationPermissionPromptInFlight) return;
    _notificationPermissionPromptInFlight = true;

    try {
      final platform = defaultTargetPlatform;
      final demo = DemoService.instance;
      final isDemoActive =
          demo.isActive || demo.currentStep == DemoStep.tapSend;
      final alreadyPrompted =
          await UserStorage.hasPromptedMemexAgentNotificationPermission();
      if (platform != TargetPlatform.android ||
          isDemoActive ||
          alreadyPrompted) {
        return;
      }

      final notificationStatus = await Permission.notification.status;
      if (!shouldExplainMemexAgentNotificationPermission(
        platform: platform,
        isDemoActive: isDemoActive,
        alreadyPrompted: alreadyPrompted,
        notificationStatus: notificationStatus,
      )) {
        return;
      }

      await UserStorage.setMemexAgentNotificationPermissionPrompted();
      if (!mounted) return;

      final shouldRequest = await showDialog<bool>(
            context: context,
            builder: (dialogContext) {
              final l10n = UserStorage.l10n;
              return AlertDialog(
                title: Text(l10n.memexAgentNotificationPermissionTitle),
                content: Text(l10n.memexAgentNotificationPermissionMessage),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    child: Text(l10n.agentChat.allow),
                  ),
                ],
              );
            },
          ) ??
          false;
      if (!shouldRequest || !mounted) return;

      await Permission.notification.request();
    } catch (e, st) {
      _logger.warning(
        'Failed to request Memex Agent notification permission: $e',
        e,
        st,
      );
    } finally {
      _notificationPermissionPromptInFlight = false;
    }
  }

  Future<void> _writeSuperAgentDemoSubmit(String combinedText) async {
    final userId = await UserStorage.getUserId();
    if (userId == null) {
      _logger.warning(
        'Cannot submit onboarding demo from Super Agent; user not logged in',
      );
      return;
    }
    await DemoService.instance.handleSuperAgentDemoSubmit(userId, combinedText);
  }

  void _handleChatEvent(ChatEvent event) {
    _chatEventBatcher.add(event);
  }

  void _applyChatEvent(ChatEvent event) {
    if (event is ChatAgentStartedEvent) {
      _confirmAcceptedSendDraftClear();
      _messageFocusNode.unfocus();
      _isStreaming = true;
      _isDiscussionActive = false;
      _isLoadingAgent = true;
      _nextResponseStartsNewMessage = true;
      _discardPendingReplyArtifactsExcept(event.turnId);
      // A reopened dialog loads what is already saved of a turn that is still
      // running and then replays the turn from its start.
      _streamAnchor = null;
      if (event.turnId.isEmpty) return;
      for (var i = _items.length - 1; i >= 0; i--) {
        final item = _items[i];
        if (item is! AIMessageItem || item.turnId != event.turnId) continue;
        if (item.text.isEmpty && item.segments == null) continue;
        if (item.artifacts.isNotEmpty) {
          mergeArtifactItems(
            _pendingReplyArtifactsByTurn.putIfAbsent(
              event.turnId,
              () => <ArtifactItem>[],
            ),
            item.artifacts,
          );
        }
        _items.removeAt(i);
        _streamAnchor = i < _items.length ? _items[i] : null;
      }
      if (_hasQuestion(event.turnId)) {
        _streamAnchor = _questionAfter(event.turnId);
      }
      return;
    }
    if (event is ChatAgentStoppedEvent) {
      _isLoadingAgent = false;
      _isDiscussionActive = false;
      _forceNextChatScroll = true;
      return;
    }
    if (event is ChatTokenUsageEvent) {
      _lastTokenUsage = event;
      return;
    }
    if (event is ChatSessionCreatedEvent) {
      _confirmAcceptedSendDraftClear();
      if (_currentSessionId != null && _currentSessionId != event.sessionId) {
        _isDiscussionActive = false;
        _isQuickQuerySession = false;
      }
      _currentSessionId = event.sessionId;
      AgentActionApprovalService.instance.attachSession(event.sessionId);
      unawaited(
        UserStorage.setLatestSuperAgentHomeSessionId(event.sessionId),
      );
      return;
    }
    if (event is ChatDiscussionStatusEvent) {
      if (_activeStreamTurnId == null ||
          event.turnId.isEmpty ||
          event.turnId == _activeStreamTurnId) {
        _isDiscussionActive = event.active;
      }
      return;
    }

    // Handle Thoughts and Tools (Grouping)
    if (event is ChatThoughtChunkEvent ||
        event is ChatTraceStartedEvent ||
        event is ChatTraceCompletedEvent) {
      _confirmAcceptedSendDraftClear();
      final processItem = _ensureProcessItem();

      if (event is ChatThoughtChunkEvent) {
        if (processItem.children.isNotEmpty &&
            processItem.children.last is ThinkingItem) {
          (processItem.children.last as ThinkingItem).text += event.text;
        } else {
          processItem.children.add(ThinkingItem(event.text));
        }
      } else if (event is ChatTraceStartedEvent) {
        _upsertTraceStart(processItem, event);
      } else if (event is ChatTraceCompletedEvent) {
        _completeTrace(processItem, event);
      }
      return; // Handled
    }

    if (event is ChatArtifactsEvent) {
      _confirmAcceptedSendDraftClear();
      if (event.artifacts.isEmpty) return;
      _attachArtifactsToCurrentReply(
        event.turnId,
        event.artifacts
            .map(
              (artifact) => ArtifactItem(
                artifact,
                timestamp: DateTime.now(),
                fromLiveTurn: true,
              ),
            )
            .toList(),
      );
      return;
    }

    if (event is ChatReplyCorrectedEvent) {
      final reply = _items
          .whereType<AIMessageItem>()
          .where((item) => item.turnId == event.turnId)
          .lastOrNull;
      if (reply != null) {
        reply.text = reply.text.replaceFirst(event.original, event.corrected);
      }
      return;
    }

    if (event is ChatReplySegmentsEvent) {
      if (event.segments.isEmpty) return;
      final reply = _items
          .whereType<AIMessageItem>()
          .where((item) => item.turnId == event.turnId)
          .lastOrNull;
      if (reply != null) {
        reply.segments = List<DiscussionSegment>.from(event.segments);
      } else {
        _confirmAcceptedSendDraftClear();
        final primary = _streamPrimaryItem();
        if (primary is ProcessItem) {
          primary.isFinished = true;
          primary.needsAttention = false;
          primary.isExpanded = false;
        }
        _addStreamItem(
          AIMessageItem(
            plainTextFromDiscussionSegments(event.segments),
            turnId: event.turnId,
            isStreaming: false,
            artifacts: _takePendingReplyArtifacts(event.turnId),
            segments: List<DiscussionSegment>.from(event.segments),
            timestamp: DateTime.now(),
          ),
        );
        _forceNextChatScroll = true;
      }
      return;
    }

    // Handle Response (Finish Progress)
    if (event is ChatResponseChunkEvent) {
      _confirmAcceptedSendDraftClear();
      final primary = _streamPrimaryItem();
      if (primary is ProcessItem) {
        primary.isFinished = true;
        primary.needsAttention = false;
        primary.isExpanded = false; // Collapse when answer starts
      }

      if (shouldAttachArtifactsToAssistantReply(
            turnId: event.turnId,
            primaryItem: primary,
          ) &&
          !_nextResponseStartsNewMessage) {
        final reply = primary as AIMessageItem;
        reply.text += event.text;
        reply.isStreaming = !event.isDone;
      } else if (shouldCreateAIMessageForResponseChunk(
            text: event.text,
            isDone: event.isDone,
          ) ||
          _hasPendingReplyArtifacts(event.turnId)) {
        _addStreamItem(
          AIMessageItem(
            event.text,
            turnId: event.turnId,
            isStreaming: !event.isDone,
            artifacts: _takePendingReplyArtifacts(event.turnId),
            timestamp: DateTime.now(),
          ),
        );
      }
      if (event.isDone) {
        _pendingTurnsById.remove(event.turnId);
        _nextResponseStartsNewMessage = true;
        _isDiscussionActive = false;
        _forceNextChatScroll = true;
      } else {
        _nextResponseStartsNewMessage = false;
      }
    } else if (event is ChatErrorEvent) {
      _applyChatErrorEvent(event);
    }
  }

  void _applyChatErrorEvent(ChatErrorEvent event, {String? fallbackTurnId}) {
    _isDiscussionActive = false;
    final primary = _streamPrimaryItem();
    if (primary is ProcessItem) {
      primary.isFinished = true;
      primary.needsAttention = true;
      primary.isExpanded = false;
    }
    final resolvedTurnId = event.turnId.isNotEmpty
        ? event.turnId
        : (fallbackTurnId ?? _activeStreamTurnId);
    final failedTurn =
        resolvedTurnId != null ? _pendingTurnsById[resolvedTurnId] : null;
    _restoreDraftInServiceAfterFailure(failedTurn);
    // One failed turn can report its error twice (agent stream and task).
    if (resolvedTurnId != null) {
      _items.removeWhere(
        (item) => item is ErrorItem && item.turnId == resolvedTurnId,
      );
    }
    // A queued message can fail while another turn is still writing, and that
    // turn must keep its own place.
    final runningAnchor = _streamAnchor;
    if (_hasQuestion(resolvedTurnId)) {
      _streamAnchor = _questionAfter(resolvedTurnId);
    }
    _addStreamItem(
      ErrorItem(
        event.error,
        turnId: resolvedTurnId,
        category: event.category,
        userMessage: event.userMessage,
        retryable: event.retryable,
        technicalDetail: event.technicalDetail,
        failedTurn: failedTurn,
      ),
    );
    _streamAnchor = runningAnchor;
    _forceNextChatScroll = true;
  }

  void _retryFailedTurn(ErrorItem item) {
    final payload = item.failedTurn;
    if (payload == null) return;
    setState(() {
      _items.remove(item);
      if (item.turnId != null) {
        _pendingTurnsById.remove(item.turnId);
      }
    });
    _sendMessage(
      payload.message,
      images: payload.images,
      imageOriginalFilenames: payload.imageOriginalFilenames,
      files: payload.files,
      refsOverride: payload.refs,
      turnIdOverride: payload.turnId,
      appendUserBubble: false,
      clearComposer: false,
    );
  }

  void _restoreDraftFromFailedTurn(ErrorItem item) {
    final payload = item.failedTurn;
    if (payload == null) return;
    _draftSaveDebounce?.cancel();
    _preservedFailedDraftText = null;
    _isApplyingDraft = true;
    _messageController.text = payload.message;
    _messageController.selection = TextSelection.collapsed(
      offset: payload.message.length,
    );
    _isApplyingDraft = false;

    setState(() {
      _galleryAttachments?.clear();
      _selectedImages
        ..clear()
        ..addAll(payload.images);
      _originalFilenames
        ..clear()
        ..addAll(payload.imageOriginalFilenames);
      _attachedFiles
        ..clear()
        ..addAll(
          payload.files.map((file) => Map<String, String>.from(file)),
        );
      if (payload.refs != null && payload.refs!.isNotEmpty) {
        _contextSent = false;
      }
    });
    if (_shouldPersistDraft) {
      unawaited(_draftService.saveTextDraft(payload.message));
    }
    _messageFocusNode.requestFocus();
  }

  void _openSettingsFromError() {
    GoRouter.maybeOf(context)?.push(AppRoutes.personalCenter);
  }

  void _attachArtifactsToCurrentReply(
    String turnId,
    List<ArtifactItem> artifacts,
  ) {
    if (artifacts.isEmpty) return;
    final primary = _streamPrimaryItem();
    if (shouldAttachArtifactsToAssistantReply(
      turnId: turnId,
      primaryItem: primary,
    )) {
      mergeArtifactItems((primary as AIMessageItem).artifacts, artifacts);
      return;
    }
    final pending = _pendingReplyArtifactsByTurn.putIfAbsent(
      turnId,
      () => <ArtifactItem>[],
    );
    mergeArtifactItems(pending, artifacts);
  }

  bool _hasPendingReplyArtifacts(String turnId) {
    return _pendingReplyArtifactsByTurn[turnId]?.isNotEmpty == true;
  }

  List<ArtifactItem> _takePendingReplyArtifacts(String turnId) {
    final pending = _pendingReplyArtifactsByTurn.remove(turnId);
    if (pending == null || pending.isEmpty) return const <ArtifactItem>[];
    final artifacts = List<ArtifactItem>.from(pending);
    return artifacts;
  }

  void _discardPendingReplyArtifactsExcept(String turnId) {
    _pendingReplyArtifactsByTurn.removeWhere(
      (pendingTurnId, _) => pendingTurnId != turnId,
    );
  }

  /// Auxiliary items (artifacts, approval cards) interleave with the process
  /// stream; grouping logic must look past them.
  bool _isAuxiliaryItem(ChatDisplayItem item) =>
      item is ArtifactItem || item is ApprovalRequestItem;

  ChatDisplayItem? _lastPrimaryItem({int? end}) {
    for (var i = (end ?? _items.length) - 1; i >= 0; i--) {
      final item = _items[i];
      if (_isAuxiliaryItem(item)) continue;
      return item;
    }
    return null;
  }

  ProcessItem _ensureProcessItem() {
    final primary = _streamPrimaryItem();
    if (primary is ProcessItem) return primary;
    final processItem = ProcessItem();
    _addStreamItem(processItem);
    return processItem;
  }

  bool _hasQuestion(String? turnId) =>
      turnId != null &&
      turnId.isNotEmpty &&
      _items.any((i) => i is UserMessageItem && i.turnId == turnId);

  /// The first user message after the one that opened [turnId].
  UserMessageItem? _questionAfter(String? turnId) => _items
      .skipWhile((i) => i is! UserMessageItem || i.turnId != turnId)
      .skip(1)
      .whereType<UserMessageItem>()
      .firstOrNull;

  int get _streamEnd {
    final anchor = _streamAnchor;
    final index = anchor == null ? -1 : _items.indexOf(anchor);
    return index < 0 ? _items.length : index;
  }

  void _addStreamItem(ChatDisplayItem item) => _items.insert(_streamEnd, item);

  /// The item the running turn is writing to.
  ChatDisplayItem? _streamPrimaryItem() => _lastPrimaryItem(end: _streamEnd);

  // Only stream flushes opt into throttling. Explicit user actions and
  // approval requests must still reveal the latest content immediately.
  void _scrollToBottom({bool force = true}) {
    final now = widget.scrollClockForTesting?.call() ?? DateTime.now();
    if (!shouldScrollChatToBottom(
      now: now,
      lastScrollAt: _lastChatScrollAt,
      minInterval: const Duration(milliseconds: 250),
      force: force,
    )) {
      return;
    }
    _lastChatScrollAt = now;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool get _showAgentThinkingRow {
    return shouldShowSuperAgentThinkingRow(
      isLoadingAgent: _isLoadingAgent,
      primaryItem: _lastPrimaryItem(),
    );
  }

  int _agentChatListItemCount() {
    return _items.length +
        (_showAgentThinkingRow ? 1 : 0) +
        ((_hasMoreHistory || _isLoadingMoreHistory) ? 1 : 0);
  }

  bool _shouldShowHistoryLoaderAt(int index) {
    if (!_hasMoreHistory && !_isLoadingMoreHistory) return false;
    return index == _agentChatListItemCount() - 1;
  }

  Widget _buildAgentThinkingItem() {
    return ChatMessageEntrance(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const ExcludeSemantics(
                child: HorizonteOrbitMark(isActive: true),
              ),
              const SizedBox(width: 10),
              Text(
                UserStorage.l10n.personaChatThinking,
                style: const TextStyle(
                  fontSize: 14,
                  color: HorizonteTokens.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryLoadMoreIndicator() {
    if (_isLoadingMoreHistory) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 1);
  }

  Widget _buildItemWithTimeDivider(int itemIndex) {
    final item = _items[itemIndex];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_shouldShowTimeDivider(itemIndex)) _buildTimeDivider(item),
        ChatMessageEntrance(
          key: ObjectKey(item),
          animate: _settledItems.add(item),
          alignment: item is UserMessageItem
              ? Alignment.bottomRight
              : Alignment.bottomLeft,
          child: _buildItem(item),
        ),
      ],
    );
  }

  bool _shouldShowTimeDivider(int itemIndex) {
    final timestamp = _items[itemIndex].timestamp;
    if (timestamp == null) return false;

    for (var i = itemIndex - 1; i >= 0; i--) {
      final previous = _items[i].timestamp;
      if (previous == null) continue;
      return timestamp.difference(previous).inMinutes.abs() >= 10;
    }
    return true;
  }

  Widget _buildTimeDivider(ChatDisplayItem item) {
    final timestamp = item.timestamp;
    if (timestamp == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      child: Center(
        child: Text(
          formatSuperAgentTimeDivider(timestamp),
          style: const TextStyle(
            fontSize: 13,
            color: HorizonteTokens.muted,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  // --- UI Building ---

  @override
  Widget build(BuildContext context) {
    final viewportSize = MediaQuery.of(context).size;
    final fillsWindow = widget.floatingHost?.fillsWindow ?? false;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final keyboardBottomOffset = resolveSuperAgentInputBottomInset(
      keyboardInset: MediaQuery.of(context).viewInsets.bottom,
      inputFocused: _messageFocusNode.hasFocus,
      isStreaming: _isStreaming,
    );
    final keyboardInsetAnimationDuration =
        resolveSuperAgentKeyboardInsetAnimationDuration(
      previousInset: _lastKeyboardBottomOffset,
      nextInset: keyboardBottomOffset,
    );
    _lastKeyboardBottomOffset = keyboardBottomOffset;
    final dialogHeight = fillsWindow
        ? double.infinity
        : resolveAgentChatDialogHeight(
            viewportSize,
            isFullScreen: _isFullScreen,
            keyboardInset: keyboardBottomOffset,
            topSafeInset: MediaQuery.viewPaddingOf(context).top,
          );
    final borderRadius = fillsWindow
        ? BorderRadius.zero
        : resolveAgentChatDialogBorderRadius(
            isFullScreen: _isFullScreen,
          );

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Backdrop
          if (!fillsWindow)
            FadeTransition(
              opacity: reduceMotion
                  ? const AlwaysStoppedAnimation(1)
                  : _fadeAnimation,
              child: Semantics(
                label: UserStorage.l10n.close,
                child: GestureDetector(
                  onTap: _dismiss,
                  child: Container(
                    color: AppColors.background.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ),
          // Dialog
          SlideTransition(
            position: fillsWindow || reduceMotion
                ? const AlwaysStoppedAnimation(Offset.zero)
                : _slideAnimation,
            child: AnimatedPadding(
              duration:
                  reduceMotion ? Duration.zero : keyboardInsetAnimationDuration,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(bottom: keyboardBottomOffset),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedContainer(
                  key: const ValueKey('agent_chat_dialog_container'),
                  duration: reduceMotion || fillsWindow
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: double.infinity,
                  height: dialogHeight,
                  decoration: BoxDecoration(
                    color: _isFullScreen
                        ? HorizonteTokens.bg
                        : AppColors.cardBackground,
                    borderRadius: borderRadius,
                  ),
                  foregroundDecoration: fillsWindow || _isFullScreen
                      ? null
                      : BoxDecoration(
                          borderRadius: borderRadius,
                          border: Border.all(color: AppColors.divider),
                        ),
                  clipBehavior: Clip.antiAlias,
                  child: SafeArea(
                    top: _isFullScreen,
                    bottom: false,
                    child: LayoutBuilder(
                      builder: (context, constraints) => Column(
                        children: [
                          _buildHeader(),
                          Expanded(
                            child: GestureDetector(
                              excludeFromSemantics: true,
                              behavior: HitTestBehavior.translucent,
                              onTap: _messageFocusNode.unfocus,
                              child: SizedBox.expand(
                                child: _items.isEmpty
                                    ? _isLoading
                                        ? const SizedBox.expand()
                                        : _buildEmptyState()
                                    : ListView.builder(
                                        controller: _scrollController,
                                        reverse: true,
                                        keyboardDismissBehavior:
                                            ScrollViewKeyboardDismissBehavior
                                                .onDrag,
                                        padding: const EdgeInsets.all(24),
                                        itemCount: _agentChatListItemCount(),
                                        itemBuilder: (context, index) {
                                          final extraItems =
                                              _showAgentThinkingRow ? 1 : 0;
                                          if (extraItems == 1 && index == 0) {
                                            return _buildAgentThinkingItem();
                                          }
                                          if (_shouldShowHistoryLoaderAt(
                                              index)) {
                                            return _buildHistoryLoadMoreIndicator();
                                          }
                                          final itemIndex =
                                              superAgentItemIndexForReversedList(
                                            listIndex: index,
                                            itemCount: _items.length,
                                            extraItems: extraItems,
                                          );
                                          return _buildItemWithTimeDivider(
                                            itemIndex,
                                          );
                                        },
                                      ),
                              ),
                            ),
                          ),
                          _buildDiscussionStatusBar(),
                          _buildContextIndicator(),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: constraints.maxHeight * 0.65,
                            ),
                            child: SingleChildScrollView(
                              reverse: true,
                              child: _buildInput(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContextIndicator() {
    if (widget.initialRefs == null ||
        widget.initialRefs!.isEmpty ||
        _contextSent) {
      return const SizedBox.shrink();
    }
    final title =
        widget.initialRefs!.first['title'] ?? UserStorage.l10n.referenceContent;

    return Container(
      width: double.infinity,
      color: AppColors.background,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.link, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              UserStorage.l10n.referenceWithTitle(title),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final l10n = UserStorage.l10n;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 40),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.chatEmptyTitle,
                  style: HorizonteTokens.displayStyle(
                    fontSize: 34,
                    height: 1.12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chatEmptyBody,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  color: HorizonteTokens.muted,
                ),
              ),
              if (_starters.isNotEmpty) const SizedBox(height: 18),
              for (final starter in _starters) _buildStarter(starter),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStarter(ChatStarter starter) {
    final l10n = UserStorage.l10n;
    final text = switch (starter) {
      ChatStarter.overdueTasks => l10n.chatStarterOverdue,
      ChatStarter.planToday => l10n.chatStarterPlanToday,
      ChatStarter.dayInRecords => l10n.chatStarterToday,
      ChatStarter.reviewWeek => l10n.chatStarterWeek,
    };
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey('chat_starter_${starter.name}'),
        // What is already typed or attached stays in the field.
        onTap: () => _sendMessage(text, clearComposer: false),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: HorizonteTokens.divider)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: HorizonteTokens.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final host = widget.floatingHost;
    if (host != null) return _buildFloatingHeader(host);
    final l10n = UserStorage.l10n;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      color: _isFullScreen ? HorizonteTokens.bg : null,
      child: Row(
        children: [
          _buildHeaderIconButton(
            key: const ValueKey('agent_chat_close_button'),
            tooltip: l10n.close,
            icon: _isFullScreen ? Icons.arrow_back : Icons.close,
            iconSize: 24,
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    'Segunda Mente',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HorizonteTokens.displayStyle(fontSize: 21),
                  ),
                ),
                _buildHeaderOrbit(),
              ],
            ),
          ),
          _buildHeaderIconButton(
            key: const ValueKey('agent_chat_history_button'),
            tooltip: l10n.conversationsTitle,
            icon: Icons.history,
            iconSize: 22,
            onPressed: () => context.push(AppRoutes.chatHistory),
          ),
          _buildHeaderMenu(),
        ],
      ),
    );
  }

  Widget _buildHeaderMenu() {
    final l10n = UserStorage.l10n;
    PopupMenuItem<VoidCallback> item(
      String key,
      IconData icon,
      String label,
      VoidCallback run,
    ) =>
        PopupMenuItem(
          key: ValueKey(key),
          value: run,
          child: Row(
            children: [
              Icon(icon, size: 20, color: HorizonteTokens.muted),
              const SizedBox(width: 12),
              Flexible(child: Text(label)),
            ],
          ),
        );
    return PopupMenuButton<VoidCallback>(
      key: const ValueKey('agent_chat_more_button'),
      tooltip: l10n.moreActions,
      color: HorizonteTokens.surfaceRaised,
      icon: const Icon(Icons.more_vert, size: 22, color: HorizonteTokens.muted),
      popUpAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        if (_currentSessionId != null)
          item(
            'agent_chat_refresh_state_button',
            Icons.refresh_rounded,
            l10n.refreshSuperAgentStateTooltip,
            _handleRefreshAgentState,
          ),
        item(
          'agent_chat_fullscreen_toggle',
          _isFullScreen ? Icons.close_fullscreen : Icons.open_in_full,
          _isFullScreen
              ? l10n.exitFullScreenTooltip
              : l10n.enterFullScreenTooltip,
          () {
            setState(() => _isFullScreen = !_isFullScreen);
            _scrollToBottom();
          },
        ),
      ],
    );
  }

  /// Floating sheet header: the two text actions replace the icon buttons.
  Widget _buildFloatingHeader(FloatingChatHost host) {
    final l10n = UserStorage.l10n;
    final titleStyle = HorizonteTokens.displayStyle(fontSize: 19);
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.only(start: 24, end: 4),
      decoration: const BoxDecoration(
        color: HorizonteTokens.bg,
        border: Border(bottom: BorderSide(color: HorizonteTokens.divider)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: LayoutBuilder(builder: (context, constraints) {
          final compact = constraints.maxWidth < 315 ||
              MediaQuery.textScalerOf(context).scale(14) > 18;
          return Row(
            children: [
              Expanded(
                child: Text(
                  'Segunda Mente',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
              ),
              if (compact)
                IconButton(
                  key: const ValueKey('floating_chat_open_in_app_button'),
                  tooltip: l10n.floatingOpenInApp,
                  color: AppColors.primary,
                  onPressed: () => host.onOpenInApp(_currentSessionId),
                  icon: const Icon(Icons.open_in_new),
                )
              else
                TextButton(
                  key: const ValueKey('floating_chat_open_in_app_button'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => host.onOpenInApp(_currentSessionId),
                  child: Text(l10n.floatingOpenInApp),
                ),
              if (compact)
                IconButton(
                  key: const ValueKey('floating_chat_close_button'),
                  tooltip: l10n.close,
                  onPressed: host.onClose,
                  icon: const Icon(Icons.close),
                )
              else
                TextButton(
                  key: const ValueKey('floating_chat_close_button'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: host.onClose,
                  child: Text(l10n.close),
                ),
            ],
          );
        }),
      ),
    );
  }

  /// Compact header action button with a guaranteed 48x48dp touch target
  /// around the compact icon glyph.
  Widget _buildHeaderIconButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    double iconSize = 18,
  }) {
    return AppIconActionButton(
      key: key,
      semanticLabel: tooltip,
      tooltip: tooltip,
      onTap: onPressed,
      child: Icon(icon, size: iconSize, color: HorizonteTokens.ivory),
    );
  }

  /// The horizon mark orbits only while a reply is really being produced.
  /// Hidden when large text needs the room for the title.
  Widget _buildHeaderOrbit() {
    if (MediaQuery.textScalerOf(context).scale(14) > 18 ||
        MediaQuery.sizeOf(context).width < 390) {
      return const SizedBox.shrink();
    }
    return ExcludeSemantics(
      child: Transform.scale(
        scale: 0.8,
        child: HorizonteOrbitMark(isActive: _isStreaming || _isLoadingAgent),
      ),
    );
  }

  Future<void> _loadRunMode() async {
    final mode =
        AgentRunMode.fromWire(await UserStorage.getSuperAgentRunMode());
    if (!mounted || _isQuickQuerySession || mode == _runMode) return;
    setState(() => _runMode = mode);
  }

  /// Starters are a convenience: without them the question alone is enough.
  Future<void> _loadStarters() async {
    try {
      final now = DateTime.now();
      final todos = await _router.loadTodos();
      final recent = await _router.fetchTimelineCards(
        limit: 1,
        dateFrom: DateTime(now.year, now.month, now.day - 6),
      );
      final last = switch (recent) {
        Ok(:final value) => value.firstOrNull,
        Error() => null,
      };
      final starters = chatStartersFor(
        todos: switch (todos) {
          Ok(:final value) => value,
          Error() => const []
        },
        hasRecords: last != null,
        hasRecordToday:
            last != null && DateUtils.isSameDay(last.timestamp.toLocal(), now),
        now: now,
      );
      if (mounted) setState(() => _starters = starters);
    } catch (e) {
      _logger.info('Conversation starters unavailable: $e');
    }
  }

  Future<void> _loadPersonas() async {
    try {
      final result = await _router.fetchCharacters();
      result.when(
        onOk: (personas) {
          if (mounted) {
            setState(() {
              _personas = personas;
              _syncMentionSuggestions(notify: false);
            });
          }
        },
        onError: (e, _) => _logger.warning('Personas unavailable: $e'),
      );
    } catch (e) {
      _logger.warning('Personas unavailable: $e');
    }
  }

  void _stopDiscussion() {
    final sessionId = _currentSessionId;
    setState(() => _isDiscussionActive = false);
    if (sessionId != null && sessionId.isNotEmpty) {
      _router.stopDiscussion(sessionId);
    }
  }

  Widget _buildDiscussionStatusBar() {
    if (!_isDiscussionActive) return const SizedBox.shrink();
    final l10n = UserStorage.l10n;
    return Container(
      key: const ValueKey('chat_discussion_status_bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(top: BorderSide(color: HorizonteTokens.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.discussionInProgress,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: HorizonteTokens.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: l10n.discussionStopSemantics,
            excludeSemantics: true,
            onTap: _stopDiscussion,
            child: TextButton(
              key: const ValueKey('chat_stop_discussion_button'),
              onPressed: _stopDiscussion,
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: HorizonteTokens.copperSoft,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: Text(
                l10n.discussionStop,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleHearAnotherView() {
    if (_isQuickQuery ||
        _isStreaming ||
        _isLoadingAgent ||
        _isDiscussionActive ||
        _isLoading) {
      return;
    }
    _sendMessage(
      UserStorage.l10n.discussionHearAnotherView,
      clearComposer: false,
    );
  }

  Widget _buildHearAnotherViewButton() {
    final label = UserStorage.l10n.discussionHearAnotherView;
    return OutlinedButton.icon(
      key: const ValueKey('chat_hear_another_view_button'),
      onPressed: _handleHearAnotherView,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: HorizonteTokens.copperSoft,
        side: const BorderSide(color: AppColors.controlBorder),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      icon: const Icon(Icons.forum_outlined, size: 16),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  static final MarkdownStyleSheet _replyMarkdownStyle = MarkdownStyleSheet(
    p: const TextStyle(
      fontSize: 15,
      color: HorizonteTokens.ivory,
      height: 1.5,
    ),
    strong: const TextStyle(fontWeight: FontWeight.w700),
    em: const TextStyle(fontStyle: FontStyle.italic),
    listBullet: const TextStyle(color: AppColors.primary),
    code: const TextStyle(
      fontSize: 13,
      color: AppColors.textPrimary,
      backgroundColor: AppColors.surface,
      fontFamily: 'monospace',
    ),
    codeblockDecoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(8),
    ),
    blockquote: const TextStyle(
      color: AppColors.textSecondary,
      fontStyle: FontStyle.italic,
    ),
    blockquoteDecoration: const BoxDecoration(
      border: Border(left: BorderSide(color: AppColors.primary, width: 3)),
    ),
  );

  Widget _buildInput() {
    return _buildSuperAgentInput();
  }

  Widget _buildMentionSuggestionBar() {
    return Material(
      key: const ValueKey('chat_mention_suggestions'),
      color: HorizonteTokens.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 168),
        child: ListView.separated(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: _mentionSuggestions.length,
          separatorBuilder: (_, __) => const Divider(
            height: 1,
            color: AppColors.divider,
          ),
          itemBuilder: (context, index) {
            final persona = _mentionSuggestions[index];
            final showIdHint = foldPtAscii(persona.id.trim()) !=
                foldPtAscii(persona.name.trim());
            return Semantics(
              button: true,
              label: '@${persona.name}',
              excludeSemantics: true,
              onTap: () => _applyMentionSuggestion(persona),
              child: InkWell(
                key: ValueKey('chat_mention_suggestion_${persona.id}'),
                onTap: () => _applyMentionSuggestion(persona),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: CharacterAvatar(
                            avatar: persona.avatar,
                            name: persona.name,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            persona.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (showIdHint) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '@${persona.id}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSuperAgentInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildListenOnceStatus(),
          if (!_canSubmitAttachments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _galleryAttachments!.isPreparing
                    ? UserStorage.l10n.preparingSelectedPhotos
                    : UserStorage.l10n.selectedPhotosPreparationFailed,
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          if (_selectedImages.isNotEmpty ||
              (_galleryAttachments?.items.isNotEmpty ?? false)) ...[
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedImages.length +
                    (_galleryAttachments?.items.length ?? 0),
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  if (index < _selectedImages.length) {
                    return _buildSelectedImageThumb(index);
                  }
                  final item = _galleryAttachments!
                      .items[index - _selectedImages.length];
                  return SelectedPhotoAttachmentThumb(
                    key: ValueKey('selected-photo-${item.id}'),
                    item: item,
                    onRemove: () => _galleryAttachments!.remove(item),
                    onRetry: () => _galleryAttachments!.retry(item),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_attachedFiles.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final file in _attachedFiles)
                  InputChip(
                    avatar: Icon(
                      file['mime']!.startsWith('audio/')
                          ? Icons.audiotrack
                          : Icons.picture_as_pdf,
                      size: 18,
                    ),
                    label: Text(file['name']!),
                    onDeleted: () =>
                        setState(() => _attachedFiles.remove(file)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          ListenableBuilder(
            listenable: _voice,
            builder: (context, _) {
              if (!_voice.isBusy) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.fiber_manual_record,
                      size: 12,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        key: const ValueKey('super_agent_voice_status'),
                        _voice.isRecording
                            ? UserStorage.l10n.voiceRecording
                            : UserStorage.l10n.voiceTranscribing,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (_activeMentionQuery != null &&
              _mentionSuggestions.isNotEmpty) ...[
            _buildMentionSuggestionBar(),
            const SizedBox(height: 8),
          ],
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: HorizonteTokens.surfaceRaised,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildInputIconButton(
                  key: const ValueKey('super_agent_attach_button'),
                  icon: Icons.add,
                  label: UserStorage.l10n.addAttachment,
                  onTap: _showAttachMenu,
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    focusNode: _messageFocusNode,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.newline,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: UserStorage.l10n.chatInputHint,
                      hintMaxLines: 1,
                      hintStyle: const TextStyle(
                        color: AppColors.textTertiary,
                        fontSize: 16,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 13,
                      ),
                    ),
                  ),
                ),
                _buildMicButton(),
                ListenableBuilder(
                  listenable: _messageController,
                  builder: (context, _) => _buildSendButton(),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Flexible(child: _buildRunModeButton()),
              if (AppConfig.enableDuplexVoice)
                _buildInputIconButton(
                  key: const ValueKey('super_agent_duplex_voice_button'),
                  icon: Icons.graphic_eq,
                  label: UserStorage.l10n.duplexOpen,
                  onTap: () => Navigator.of(context).push(
                    DuplexVoiceScreen.route(router: _router),
                  ),
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: ContentNoticeCaption(),
          ),
        ],
      ),
    );
  }

  /// Shown only when there is something to send. The first-use demo points at
  /// it, so it stays on screen while the demo runs.
  Widget _buildSendButton() {
    final demoKey = superAgentDemoPublishTargetKey(
      DemoService.instance.currentStep,
    );
    final hasContent = _messageController.text.trim().isNotEmpty ||
        _selectedImages.isNotEmpty ||
        _attachedFiles.isNotEmpty ||
        (_galleryAttachments?.items.isNotEmpty ?? false);
    if (!hasContent && demoKey == null) return const SizedBox.shrink();
    final onTap = _canSubmitAttachments ? _handleSuperAgentSubmit : null;
    return SizedBox(
      key: demoKey,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: UserStorage.l10n.sendLabel,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('super_agent_publish_button'),
          onTap: onTap,
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : HorizonteTokens.tabDuration,
            width: 48,
            height: 48,
            margin: const EdgeInsetsDirectional.only(start: 4),
            decoration: BoxDecoration(
              color: onTap != null ? AppColors.primary : AppColors.iconBgLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.arrow_upward,
              size: 22,
              color:
                  onTap != null ? AppColors.onPrimary : AppColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }

  // --- Run mode selector (super agent home) ---

  String _runModeLabel(AgentRunMode mode) {
    switch (mode) {
      case AgentRunMode.auto:
        return _agentChat.runModeAuto;
      case AgentRunMode.confirm:
        return _agentChat.runModeAskFirst;
      case AgentRunMode.readOnly:
        return _agentChat.runModeReadOnly;
    }
  }

  String _runModeDescription(AgentRunMode mode) {
    switch (mode) {
      case AgentRunMode.auto:
        return _agentChat.runModeAutoDescription;
      case AgentRunMode.confirm:
        return _agentChat.runModeConfirmDescription;
      case AgentRunMode.readOnly:
        return _agentChat.runModeReadOnlyDescription;
    }
  }

  IconData _runModeIcon(AgentRunMode mode) {
    switch (mode) {
      case AgentRunMode.auto:
        return Icons.bolt_rounded;
      case AgentRunMode.confirm:
        return Icons.verified_user_outlined;
      case AgentRunMode.readOnly:
        return Icons.visibility_outlined;
    }
  }

  void _selectRunMode(AgentRunMode mode) {
    setState(() {
      _runMode = mode;
      _isQuickQuerySession = mode == AgentRunMode.readOnly;
    });
    UserStorage.setSuperAgentRunMode(mode.wireName);
  }

  /// The active mode in words, next to the field (DESIGN.md).
  Widget _buildRunModeButton() {
    return TextButton(
      key: const ValueKey('super_agent_run_mode_chip'),
      style: TextButton.styleFrom(
        foregroundColor: HorizonteTokens.copperSoft,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      onPressed: _showRunModePicker,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_runModeIcon(_runMode), size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              _runModeLabel(_runMode),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  void _showRunModePicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _agentChat.runModeTitle,
                  style: HorizonteTokens.displayStyle(fontSize: 23),
                ),
                const SizedBox(height: 12),
                for (final mode in AgentRunMode.values)
                  InkWell(
                    key: ValueKey('run_mode_option_${mode.wireName}'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _selectRunMode(mode);
                    },
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _runMode == mode
                            ? AppColors.iconBgLight
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _runMode == mode
                              ? AppColors.primary
                              : AppColors.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _runModeIcon(mode),
                            size: 18,
                            color: _runMode == mode
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _runModeLabel(mode),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _runModeDescription(mode),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_runMode == mode)
                            const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAttachMenu() async {
    final l10n = UserStorage.l10n;
    Widget tile(String key, IconData icon, String label, VoidCallback run) =>
        ListTile(
          key: ValueKey(key),
          leading: Icon(icon),
          title: Text(label),
          onTap: () {
            Navigator.pop(context);
            run();
          },
        );
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            tile('attach_camera', Icons.photo_camera_outlined, l10n.camera,
                () => _pickImage(ImageSource.camera)),
            tile('attach_gallery', Icons.photo_library_outlined,
                l10n.attachGallery, () => _pickImage(ImageSource.gallery)),
            tile(
                'attach_txt',
                Icons.upload_file_outlined,
                l10n.importTranscriptFile,
                () => importTranscriptFiles(
                      context,
                      onConfirmed: (text) => _sendMessage(text),
                      onViewActivity: () => unawaited(
                        GoRouter.of(context).push(AppRoutes.activity),
                      ),
                    )),
            tile('attach_pdf', Icons.picture_as_pdf_outlined, l10n.attachPdf,
                () => _pickAttachment(FileType.custom, const ['pdf'])),
            tile('attach_audio', Icons.graphic_eq, l10n.attachAudio,
                () => _pickAttachment(FileType.audio, null)),
          ],
        ),
      ),
    );
  }

  static const _audioMimes = {
    'mp3': 'audio/mpeg',
    'wav': 'audio/wav',
    'm4a': 'audio/mp4',
    'aac': 'audio/aac',
    'ogg': 'audio/ogg',
    'opus': 'audio/ogg',
    'flac': 'audio/flac',
  };

  Future<void> _pickAttachment(FileType type, List<String>? extensions) async {
    final result = await FilePicker.platform.pickFiles(
      type: type,
      allowedExtensions: extensions,
    );
    final file = result?.files.single;
    final path = file?.path;
    if (file == null || path == null || !mounted) return;
    final ext = file.name.split('.').last.toLowerCase();
    setState(() => _attachedFiles.add({
          'path': path,
          'name': file.name,
          'mime': ext == 'pdf'
              ? 'application/pdf'
              : _audioMimes[ext] ?? 'audio/mpeg',
        }));
  }

  /// Tap to record, tap again to stop; the transcript lands in the text field
  /// so it can be reviewed before sending.
  Widget _buildMicButton() {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: _voice,
      builder: (context, _) {
        final recording = _voice.isRecording;
        final busy = _isPreparingVoice ||
            _voice.state == VoiceDictationState.transcribing;
        return Semantics(
          button: true,
          enabled: !busy,
          label: _isPreparingVoice
              ? l10n.speechModelDownloading
              : busy
                  ? l10n.voiceTranscribing
                  : recording
                      ? l10n.voiceStop
                      : l10n.voiceStart,
          onTap: busy ? null : _toggleVoice,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('super_agent_mic_button'),
            onTap: busy ? null : _toggleVoice,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: recording ? AppColors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
              ),
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      recording ? Icons.stop_rounded : Icons.mic_none,
                      size: 22,
                      color: recording
                          ? AppColors.onPrimary
                          : HorizonteTokens.copperSoft,
                    ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleVoice() async {
    if (_isPreparingVoice) return;
    final l10n = UserStorage.l10n;
    if (!_voice.isRecording) {
      setState(() => _isPreparingVoice = true);
      try {
        if (!await _prepareVoiceModel()) return;
      } catch (e, stackTrace) {
        _logger.severe('Could not prepare local speech model', e, stackTrace);
        if (mounted) ToastHelper.showError(context, e);
        return;
      } finally {
        if (mounted) setState(() => _isPreparingVoice = false);
      }
    }

    final text = await _voice.toggle();
    if (!mounted) return;
    if (_voice.permissionDenied) {
      ToastHelper.showInfo(context, l10n.voiceMicDenied);
    } else if (_voice.error != null) {
      ToastHelper.showError(context, _voice.error);
    } else if (text != null) {
      if (text.trim().isEmpty) {
        ToastHelper.showInfo(context, l10n.voiceNothingHeard);
      } else {
        _appendDictation(text);
        _messageFocusNode.requestFocus();
      }
    }
  }

  void _appendDictation(String text) {
    if (!mounted) return;
    final current = _messageController.text.trimRight();
    final next = current.isEmpty ? text.trim() : '$current ${text.trim()}';
    _messageController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  /// The mic only dictates: the local model is downloaded in Settings, so a
  /// missing model just points there (or to ChatGPT transcription).
  Future<bool> _prepareVoiceModel() async {
    if (!await SpeechTranscriptionService.instance
        .requiresLocalModelDownload()) {
      return true;
    }
    if (mounted) {
      ToastHelper.showInfo(context, UserStorage.l10n.speechModelMissingHint);
    }
    return false;
  }

  /// What the floating "Falar" sheet is doing, shown above the text field.
  Widget _buildListenOnceStatus() {
    final listenOnce = _listenOnce;
    if (listenOnce == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: listenOnce,
      builder: (context, _) {
        final l10n = UserStorage.l10n;
        final title = switch (listenOnce.state) {
          ListenOnceState.listening => l10n.floatingListening,
          ListenOnceState.transcribing => l10n.voiceTranscribing,
          ListenOnceState.permissionDenied => l10n.floatingMicDenied,
          ListenOnceState.modelMissing => l10n.floatingModelMissing,
          ListenOnceState.error => l10n.floatingListenFailed,
          ListenOnceState.idle =>
            listenOnce.nothingHeard ? l10n.voiceNothingHeard : null,
        };
        if (title == null) return const SizedBox.shrink();
        final hint = listenOnce.state == ListenOnceState.listening
            ? l10n.floatingListeningHint
            : null;
        return Padding(
          key: const ValueKey('floating_listen_status'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              if (hint != null)
                Text(
                  hint,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInputIconButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Icon(icon, size: 22, color: HorizonteTokens.copperSoft),
        ),
      ),
    );
  }

  Widget _buildSelectedImageThumb(int index) {
    final image = _selectedImages[index];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: LocalImage(
            url: image.path,
            width: 72,
            height: 72,
            fit: BoxFit.cover,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: AppIconActionButton(
            semanticLabel: UserStorage.l10n.removeImageTooltip,
            tooltip: UserStorage.l10n.removeImageTooltip,
            alignment: Alignment.topRight,
            onTap: () => _removeSelectedImage(index),
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(
                color: AppColors.overlayScrim,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close,
                size: 14,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _userMessageImageSource(String source) {
    return superAgentUserMessageImageSourceForLocalDisplay(source);
  }

  Future<String?> _timelineCardArtifactImageSource(String source) {
    return _timelineCardArtifactImageSourceFutures.putIfAbsent(
      source,
      () async {
        final trimmed = source.trim();
        if (trimmed.isEmpty) return null;
        if (!trimmed.startsWith('fs://')) return trimmed;

        final userId = await UserStorage.getUserId();
        if (userId == null || userId.isEmpty) return null;

        final converted = await FileSystemService.convertFsToLocalHttp(
          trimmed,
          userId,
        );
        if (converted.isEmpty || converted == trimmed) return null;
        return converted;
      },
    );
  }

  Widget _buildTimelineCardArtifactImage({
    required String source,
    required double width,
    required double height,
    required BoxFit fit,
    required Widget Function() fallbackBuilder,
  }) {
    return FutureBuilder<String?>(
      future: _timelineCardArtifactImageSource(source),
      builder: (context, snapshot) {
        final resolvedSource = snapshot.data;
        if (resolvedSource == null || resolvedSource.isEmpty) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SizedBox(width: width, height: height);
          }
          return fallbackBuilder();
        }

        return LocalImage(
          url: resolvedSource,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => fallbackBuilder(),
        );
      },
    );
  }

  String _artifactSectionTitle(int count) {
    return '${_agentChat.result} · $count';
  }

  Widget _buildAssistantArtifactSection(AIMessageItem reply) {
    final artifacts = reply.artifacts;
    final saved = <ArtifactItem>[];
    final other = <ArtifactItem>[];
    for (final item in artifacts) {
      final kind = item.artifact.kind;
      if (kind == ChatArtifact.kindTimelineCard ||
          kind == ChatArtifact.kindKnowledgeFile) {
        saved.add(item);
      } else {
        other.add(item);
      }
    }
    if (saved.isEmpty) return _buildArtifactDetails(other);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChatSavedResults(
          key: ObjectKey(reply),
          animateEntrance: saved.any((item) => item.fromLiveTurn),
          countLabel: _artifactSectionTitle(saved.length),
          results: [
            for (final item in saved)
              (
                label: _artifactHeading(item.artifact),
                icon: _artifactIcon(item.artifact),
                color: _artifactAccentColor(item.artifact),
                updated: item.artifact.updated,
              ),
          ],
          details: (_) => _buildArtifactDetails(saved, showHeading: false),
        ),
        if (other.isNotEmpty) _buildArtifactDetails(other),
      ],
    );
  }

  Widget _buildArtifactDetails(List<ArtifactItem> artifacts,
      {bool showHeading = true}) {
    final topPadding = artifacts.length == 1 ? 10.0 : 12.0;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.82,
      ),
      child: Padding(
        padding: EdgeInsets.only(top: showHeading ? topPadding : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showHeading)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 2, bottom: 2),
                child: Text(
                  _artifactSectionTitle(artifacts.length),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textTertiary,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ...artifacts.map(
              (artifact) => _buildArtifactItem(artifact, embedded: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageImageGrid(List<String> imagePaths) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: imagePaths.map((imagePath) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LocalImage(
            url: _userMessageImageSource(imagePath),
            width: 88,
            height: 88,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border.all(color: AppColors.divider),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.broken_image_outlined,
                color: AppColors.textSecondary,
                size: 22,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildItem(ChatDisplayItem item) {
    if (item is UserMessageItem) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.chatOwnBubble,
                borderRadius: BorderRadiusDirectional.only(
                  topStart: Radius.circular(22),
                  topEnd: Radius.circular(4),
                  bottomStart: Radius.circular(22),
                  bottomEnd: Radius.circular(22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.refs != null && item.refs!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: item.refs!.map((ref) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              border: Border.all(color: AppColors.divider),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.link,
                                  size: 12,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    ref['title'] ?? 'Reference',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  if (item.imagePaths.isNotEmpty) ...[
                    _buildMessageImageGrid(item.imagePaths),
                    const SizedBox(height: 8),
                  ],
                  SelectableText(
                    item.text,
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.textPrimary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (item is AIMessageItem) {
      final displaySegments = resolveDisplaySegments(
        text: item.text,
        storedSegments: item.segments,
        isStreaming: item.isStreaming,
        personas: _personas,
      );
      final hasPersona = displaySegments.any((s) => s.isPersona);
      final canHearAnotherView = hasPersona &&
          !_isQuickQuery &&
          !item.isStreaming &&
          !_isStreaming &&
          !_isLoadingAgent &&
          !_isDiscussionActive &&
          !_isLoading &&
          identical(_lastPrimaryItem(), item);
      final copyText = item.text.trim().isNotEmpty
          ? item.text
          : plainTextFromDiscussionSegments(displaySegments);
      final showCopy = !item.isStreaming && copyText.trim().isNotEmpty;
      return Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DiscussionReplySegmentsView(
                segments: displaySegments,
                personas: _personas,
                isStreaming: item.isStreaming,
                animateEntrance: item.isStreaming || _isStreaming,
                markdownStyleSheet: _replyMarkdownStyle,
                artifactsSection: item.artifacts.isNotEmpty
                    ? _buildAssistantArtifactSection(item)
                    : null,
              ),
              if (showCopy || canHearAnotherView)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (showCopy)
                        _CopyMessageButton(
                          text: copyText,
                          onCopied: () {
                            ToastHelper.showSuccess(
                              context,
                              UserStorage.l10n.copiedToClipboard,
                            );
                          },
                        ),
                      if (canHearAnotherView) _buildHearAnotherViewButton(),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    } else if (item is ProcessItem) {
      return _buildProcessItem(item);
    } else if (item is ErrorItem) {
      return _buildErrorItem(item);
    } else if (item is ApprovalRequestItem) {
      return _buildApprovalRequestItem(item);
    } else if (item is ArtifactItem) {
      return _buildArtifactItem(item);
    }
    return const SizedBox.shrink();
  }

  // --- Inline error recovery row ---

  Widget _buildErrorItem(ErrorItem item) {
    final copy = UserStorage.l10n.agentChat;
    final isAuthError = item.category == LlmErrorCategory.authenticationError;
    final canRetry = !isAuthError && item.retryable && item.failedTurn != null;
    final canRestore = item.failedTurn != null;
    final turnKeySuffix = item.turnId ?? 'unknown';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: '${copy.errorNoticeLabel}: ${item.userMessage}',
              child: Container(
                key: ValueKey('chat_error_item_$turnKeySuffix'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.error_outline,
                            size: 18,
                            color: isAuthError
                                ? AppColors.warning
                                : AppColors.danger,
                            semanticLabel: copy.errorNoticeLabel,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.userMessage,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.4,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isAuthError || canRetry || canRestore) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (isAuthError)
                            Semantics(
                              button: true,
                              label: copy.openSettings,
                              child: TextButton(
                                key: ValueKey(
                                  'chat_error_open_settings_$turnKeySuffix',
                                ),
                                onPressed: _openSettingsFromError,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                  foregroundColor: AppColors.primary,
                                ),
                                child: Text(
                                  copy.openSettings,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          if (canRetry)
                            Semantics(
                              button: true,
                              label: copy.retry,
                              child: TextButton(
                                key: ValueKey(
                                  'chat_error_retry_$turnKeySuffix',
                                ),
                                onPressed: () => _retryFailedTurn(item),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                  foregroundColor: AppColors.primary,
                                ),
                                child: Text(
                                  copy.retry,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          if (canRestore)
                            Semantics(
                              button: true,
                              label: copy.restoreDraft,
                              child: TextButton(
                                key: ValueKey(
                                  'chat_error_restore_draft_$turnKeySuffix',
                                ),
                                onPressed: () =>
                                    _restoreDraftFromFailedTurn(item),
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 12,
                                  ),
                                  foregroundColor: AppColors.textSecondary,
                                ),
                                child: Text(
                                  copy.restoreDraft,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Ask-first approval card ---

  void _resolveApproval(ApprovalRequestItem item, {required bool approved}) {
    AgentActionApprovalService.instance.resolve(
      item.request.id,
      approved: approved,
    );
    setState(() => item.status = approved ? 'approved' : 'denied');
  }

  Widget _buildApprovalRequestItem(ApprovalRequestItem item) {
    final isPending = item.status == 'pending';
    final isApproved = item.status == 'approved';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: isPending
                    ? AppColors.iconBgLight
                    : AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isPending ? AppColors.primary : AppColors.divider,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: isPending
                            ? AppColors.primary
                            : AppColors.textTertiary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isPending
                              ? _agentChat.approvalPrompt(
                                  _toolDisplayName(item.request.toolName),
                                )
                              : isApproved
                                  ? _agentChat.approved
                                  : _agentChat.denied,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isPending
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (!isPending)
                        Icon(
                          isApproved
                              ? Icons.check_circle_outline
                              : Icons.cancel_outlined,
                          size: 16,
                          color: isApproved
                              ? AppColors.success
                              : AppColors.textTertiary,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.request.summary,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  for (final entry in item.request.details.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${entry.key}: ${entry.value}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textTertiary,
                          height: 1.35,
                        ),
                      ),
                    ),
                  if (isPending) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: ValueKey(
                              'approval_deny_${item.request.id}',
                            ),
                            onPressed: () =>
                                _resolveApproval(item, approved: false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                              side: const BorderSide(color: AppColors.divider),
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              _agentChat.deny,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            key: ValueKey(
                              'approval_allow_${item.request.id}',
                            ),
                            onPressed: () =>
                                _resolveApproval(item, approved: true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.textPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              _agentChat.allow,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Artifact previews ---

  String _artifactHeading(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindTimelineCard:
        return artifact.updated
            ? _agentChat.cardUpdated
            : _agentChat.cardCreated;
      case ChatArtifact.kindKnowledgeFile:
      case ChatArtifact.kindWorkspaceFile:
      case ChatArtifact.kindUiTemplate:
        return artifact.updated
            ? _agentChat.documentUpdated
            : _agentChat.documentCreated;
      case ChatArtifact.kindSystemAction:
        return artifact.systemActionKind == 'calendar'
            ? UserStorage.l10n.discoveredCalendarEvent
            : UserStorage.l10n.discoveredReminder;
      case ChatArtifact.kindTodoProposal:
        return UserStorage.l10n.todoProposalHeading;
      case ChatArtifact.kindKnowledgeInsight:
        return _agentChat.insightSaved;
      case ChatArtifact.kindSchedule:
        return UserStorage.l10n.schedule;
      default:
        return _agentChat.done;
    }
  }

  IconData _artifactIcon(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindTimelineCard:
        return Icons.bookmark_added_outlined;
      case ChatArtifact.kindKnowledgeFile:
      case ChatArtifact.kindWorkspaceFile:
        return Icons.description_outlined;
      case ChatArtifact.kindUiTemplate:
        return Icons.auto_awesome_mosaic_outlined;
      case ChatArtifact.kindSystemAction:
        return Icons.notifications_active_outlined;
      case ChatArtifact.kindTodoProposal:
        return Icons.checklist_outlined;
      case ChatArtifact.kindKnowledgeInsight:
        return Icons.insights_outlined;
      case ChatArtifact.kindSchedule:
        return Icons.calendar_month_outlined;
      default:
        return Icons.check_circle_outline;
    }
  }

  void _openArtifact(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindTimelineCard:
        final cardId = artifact.timelineCardId;
        if (cardId == null || cardId.isEmpty) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TimelineCardDetailScreen(cardId: cardId),
          ),
        );
        return;
      case ChatArtifact.kindKnowledgeInsight:
        final insightId = artifact.knowledgeInsightId;
        if (insightId == null || insightId.isEmpty) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => InsightDetailPage(id: insightId)),
        );
        return;
      case ChatArtifact.kindKnowledgeFile:
        final path = artifact.knowledgeFilePath;
        if (path == null || path.isEmpty) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => KnowledgeFilePage(filePath: path),
          ),
        );
        return;
      default:
        return;
    }
  }

  bool _artifactIsTappable(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindTimelineCard:
        return artifact.timelineCardId != null;
      case ChatArtifact.kindKnowledgeInsight:
        return artifact.knowledgeInsightId != null;
      case ChatArtifact.kindKnowledgeFile:
        return artifact.knowledgeFilePath != null;
      default:
        return false;
    }
  }

  Color _artifactAccentColor(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindKnowledgeInsight:
        return AppColors.accentViolet;
      case ChatArtifact.kindKnowledgeFile:
      case ChatArtifact.kindWorkspaceFile:
      case ChatArtifact.kindUiTemplate:
        return AppColors.accentTeal;
      case ChatArtifact.kindSchedule:
        return AppColors.accentOrange;
      case ChatArtifact.kindSystemAction:
        return AppColors.priorityLow;
      case ChatArtifact.kindTodoProposal:
        return AppColors.primary;
      case ChatArtifact.kindTimelineCard:
        return AppColors.primary;
      default:
        return AppColors.success;
    }
  }

  /// Only the most recent HTML artifacts keep a live WebView preview; older
  /// ones degrade to a flat tile to bound WebView count in long sessions.
  static const int _maxLiveHtmlPreviews = 2;

  Set<ArtifactItem> _liveHtmlPreviewItems() {
    final allowed = <ArtifactItem>{};
    for (var i = _items.length - 1;
        i >= 0 && allowed.length < _maxLiveHtmlPreviews;
        i--) {
      final item = _items[i];
      if (item is ArtifactItem &&
          item.artifact.kind == ChatArtifact.kindTimelineCard &&
          item.html != null) {
        allowed.add(item);
      } else if (item is AIMessageItem) {
        for (var j = item.artifacts.length - 1;
            j >= 0 && allowed.length < _maxLiveHtmlPreviews;
            j--) {
          final artifactItem = item.artifacts[j];
          if (artifactItem.artifact.kind == ChatArtifact.kindTimelineCard &&
              artifactItem.html != null) {
            allowed.add(artifactItem);
          }
        }
      }
    }
    return allowed;
  }

  Widget? _buildArtifactMediaSection(ChatArtifact artifact) {
    switch (artifact.kind) {
      case ChatArtifact.kindTimelineCard:
        return _buildTimelineCardArtifactMedia(artifact);
      default:
        return null;
    }
  }

  Widget? _buildTimelineCardArtifactMedia(ChatArtifact artifact) {
    if (artifact.imagePaths.isEmpty) return null;

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: artifact.imagePaths.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: _buildTimelineCardArtifactImage(
              source: artifact.imagePaths[index],
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              fallbackBuilder: () => Container(
                width: 64,
                height: 64,
                color: AppColors.background,
                child: const Icon(
                  Icons.broken_image_outlined,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildArtifactItem(ArtifactItem item, {bool embedded = false}) {
    final artifact = item.artifact;
    final todoProposal = artifact.todoProposal;
    if (todoProposal != null) {
      final card = TodoProposalCard(
        key: ValueKey('todo_proposal_${todoProposal.id}'),
        proposal: todoProposal,
        viewModel: _todoProposalViewModel,
      );
      if (embedded) {
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: card,
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: card),
          ],
        ),
      );
    }
    final systemActionId = artifact.systemActionId;
    if (artifact.kind == ChatArtifact.kindSystemAction &&
        systemActionId != null) {
      final actionCard = SystemActionArtifactCard(
        key: ValueKey('system_action_artifact_$systemActionId'),
        actionId: systemActionId,
        actionKind: artifact.systemActionKind ?? 'action',
        fallbackTitle: artifact.title,
        fallbackSummary: artifact.summary,
      );
      if (embedded) {
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: actionCard,
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: actionCard),
          ],
        ),
      );
    }

    final tappable = _artifactIsTappable(artifact);
    final showHtmlPreview =
        item.html != null && _liveHtmlPreviewItems().contains(item);
    final accentColor = _artifactAccentColor(artifact);
    final artifactPath = artifact.workspacePath;
    final artifactMedia = _buildArtifactMediaSection(artifact);

    final content = Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 0, 4),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: accentColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _artifactIcon(artifact),
                  size: 15,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _artifactHeading(artifact),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (tappable)
                Container(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        UserStorage.l10n.artifactOpen,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: accentColor,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (artifact.title != null) ...[
            const SizedBox(height: 8),
            Text(
              artifact.title!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                height: 1.3,
              ),
            ),
          ],
          if (artifactPath != null) ...[
            const SizedBox(height: 8),
            Text(
              artifactPath,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                fontFamily: 'monospace',
              ),
            ),
          ],
          if (artifact.summary != null) ...[
            const SizedBox(height: 6),
            Text(
              // Notes come as Markdown; the preview shows only their words.
              artifact.summary!
                  .replaceAll(RegExp(r'<!--\s*fact_id:[\s\S]*?-->'), '')
                  .trim()
                  .replaceAll(
                    RegExp(r'^#{1,6}\s+|\n(?=\s*\n)', multiLine: true),
                    '',
                  ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
          if (artifact.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: artifact.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (artifactMedia != null) ...[
            const SizedBox(height: 10),
            artifactMedia,
          ],
          if (showHtmlPreview) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AbsorbPointer(
                child: HtmlWebViewCard(
                  html: item.html!,
                  title: artifact.title,
                  config: const HtmlWebViewConfig(
                    initialHeight: 140,
                    minHeightThreshold: 40,
                    maxHeight: 240,
                    heightPadding: 0,
                    showContainerDecoration: true,
                    borderRadius: 14,
                    borderColor: AppColors.surface,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final wrapped = tappable
        ? GestureDetector(
            onTap: () => _openArtifact(artifact),
            child: content,
          )
        : content;

    if (embedded) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: wrapped,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: wrapped),
        ],
      ),
    );
  }

  Widget _buildTokenUsageDisplay() {
    if (_lastTokenUsage == null) return const SizedBox.shrink();
    final item = _lastTokenUsage!;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('agent_chat_token_usage_debug'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.divider),
        ),
        child: Text(
          formatSuperAgentTokenUsage(item),
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
        ),
      ),
    );
  }

  /// One line in plain words about what the assistant did. It opens the steps;
  /// tool names, reasoning and tokens stay behind "Technical details".
  Widget _buildProcessItem(ProcessItem item) {
    final state = superAgentProcessVisualState(item);
    final steps = _processSteps(item);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: item.isExpanded,
            child: InkWell(
              key: const ValueKey('agent_chat_process_toggle'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => item.isExpanded = !item.isExpanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: switch (state) {
                        SuperAgentProcessVisualState.running =>
                          CircularProgressIndicator(
                            strokeWidth: 1.8,
                            value: reduceMotion ? 0.7 : null,
                            color: HorizonteTokens.copper,
                          ),
                        SuperAgentProcessVisualState.needsAttention =>
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: AppColors.danger,
                          ),
                        SuperAgentProcessVisualState.done => const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: HorizonteTokens.copperSoft,
                          ),
                      },
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        _processTitle(item),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: HorizonteTokens.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: item.isExpanded ? 0.5 : 0,
                      duration: reduceMotion
                          ? Duration.zero
                          : HorizonteTokens.revealDuration,
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: HorizonteTokens.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          EditorialReveal(
            open: item.isExpanded,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final step in steps)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        step,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: HorizonteTokens.muted,
                        ),
                      ),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Semantics(
                      expanded: item.showsTechnical,
                      child: TextButton(
                        key: const ValueKey('agent_chat_technical_toggle'),
                        style: TextButton.styleFrom(
                          foregroundColor: HorizonteTokens.copperSoft,
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => setState(
                          () => item.showsTechnical = !item.showsTechnical,
                        ),
                        child: Text(UserStorage.l10n.technicalDetails),
                      ),
                    ),
                  ),
                  if (item.showsTechnical) ...[
                    ...item.thinkingItems.map(_buildThinkingItem),
                    if (item.toolCalls.isNotEmpty)
                      _buildToolTraceList(item.toolCalls),
                    if (_lastTokenUsage != null) ...[
                      const SizedBox(height: 12),
                      _buildTokenUsageDisplay(),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _processTitle(ProcessItem item) {
    final calls = item.allTraceCalls;
    final state = superAgentProcessVisualState(item);
    if (state == SuperAgentProcessVisualState.needsAttention) {
      return _agentChat.actionNeedsAttention;
    }
    if (calls.isEmpty) {
      return state == SuperAgentProcessVisualState.done
          ? _agentChat.reasoningComplete
          : _agentChat.thinkingThroughRequest;
    }
    if (state == SuperAgentProcessVisualState.running) {
      return _agentChat.workingThroughActions(calls.length);
    }
    return describeAgentWork(
          [
            for (final call in calls)
              if (!call.isRunning && !call.isError)
                (toolName: call.toolName, args: call.args),
          ],
          _agentChat,
        ) ??
        _agentChat.completedActions(calls.length);
  }

  /// The known actions, once each. An unknown tool has no plain name, so it
  /// appears only under the technical details.
  List<String> _processSteps(ProcessItem item) {
    final counts = <String, int>{};
    for (final call in item.allTraceCalls) {
      final name = _toolDisplayName(call.toolName);
      if (name == call.toolName) continue;
      counts[name] = (counts[name] ?? 0) + 1;
    }
    return [
      for (final MapEntry(:key, :value) in counts.entries)
        value == 1 ? key : '$key ($value)',
    ];
  }

  Widget _buildToolTraceList(List<ToolCallItem> tools) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Text(
              _agentChat.toolActivity,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textTertiary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0,
              ),
            ),
          ),
          for (var index = 0; index < tools.length; index++) ...[
            if (index > 0)
              const Divider(height: 1, thickness: 1, color: AppColors.divider),
            _buildToolCallItem(tools[index]),
          ],
        ],
      ),
    );
  }

  void _upsertTraceStart(ProcessItem process, ChatTraceStartedEvent event) {
    final existing = _findTraceItem(process, event.id);
    if (existing != null) {
      existing.kind = event.kind;
      existing.label = event.label ?? existing.label;
      existing.args = event.args;
      return;
    }

    final item = ToolCallItem(
      event.id,
      event.name,
      event.args,
      kind: event.kind,
      label: event.label,
    );
    final parentId = event.parentId;
    if (parentId == null) {
      process.children.add(item);
      return;
    }

    final parent = _findTraceItem(process, parentId);
    if (parent == null) {
      process.children.add(item);
    } else {
      parent.childToolCalls.add(item);
    }
  }

  ToolCallItem? _completeTrace(
    ProcessItem process,
    ChatTraceCompletedEvent event,
  ) {
    final item = _findTraceItem(process, event.id);
    if (item == null) return null;
    if (!(item.isDelegate && event.status == null && item.result != null)) {
      item.result = event.result;
    }
    item.isError = event.isError;
    item.status = event.status ?? item.status;
    item.completedAt = DateTime.now();
    item.metadata = event.metadata ?? item.metadata;
    return item;
  }

  ToolCallItem? _findTraceItem(ProcessItem process, String id) {
    for (final item in process.children.whereType<ToolCallItem>()) {
      final found = _findTraceItemIn(item, id);
      if (found != null) return found;
    }
    return null;
  }

  ToolCallItem? _findTraceItemIn(ToolCallItem root, String id) {
    if (root.id == id) return root;
    for (final child in root.childToolCalls) {
      final found = _findTraceItemIn(child, id);
      if (found != null) return found;
    }
    return null;
  }

  IconData _toolIcon(String toolName) {
    switch (toolName.toLowerCase()) {
      case 'grep':
        return Icons.search_rounded;
      case 'glob':
        return Icons.travel_explore_rounded;
      case 'read':
      case 'batchread':
        return Icons.article_outlined;
      case 'write':
        return Icons.note_add_outlined;
      case 'edit':
        return Icons.edit_note_rounded;
      case 'ls':
        return Icons.folder_open_outlined;
      case 'move':
        return Icons.drive_file_move_outline;
      case 'remove':
        return Icons.delete_outline_rounded;
      case 'delegate_to_subagent':
        return Icons.account_tree_outlined;
      case 'create_dynamic_timeline_card':
      case 'update_dynamic_timeline_card':
        return Icons.auto_awesome_mosaic_outlined;
      case 'recommend_dynamic_timeline_design_patterns':
      case 'get_dynamic_timeline_design_pattern':
      case 'list_dynamic_timeline_design_patterns':
        return Icons.palette_outlined;
      default:
        return Icons.extension_outlined;
    }
  }

  String _toolDisplayName(String toolName) {
    switch (toolName.toLowerCase()) {
      case 'grep':
        return _agentChat.toolSearch;
      case 'glob':
        return _agentChat.toolFindFiles;
      case 'read':
        return _agentChat.toolRead;
      case 'batchread':
        return _agentChat.toolReadBatch;
      case 'write':
        return _agentChat.toolWrite;
      case 'edit':
        return _agentChat.toolEdit;
      case 'ls':
        return _agentChat.toolList;
      case 'move':
        return _agentChat.toolMove;
      case 'remove':
        return _agentChat.toolDelete;
      case 'delegate_to_subagent':
        return _agentChat.toolDelegateTask;
      case 'create_dynamic_timeline_card':
        return _agentChat.toolCreateUi;
      case 'update_dynamic_timeline_card':
        return _agentChat.toolUpdateUi;
      case 'recommend_dynamic_timeline_design_patterns':
        return _agentChat.toolFindStyles;
      case 'get_dynamic_timeline_design_pattern':
        return _agentChat.toolReadStyle;
      case 'list_dynamic_timeline_design_patterns':
        return _agentChat.toolStyleLibrary;
      case 'save_timeline_card':
        return _agentChat.toolSaveCard;
      case 'create_calendar_event':
        return _agentChat.toolCreateEvent;
      case 'create_reminder':
        return _agentChat.toolCreateReminder;
      case 'cancel_action':
        return _agentChat.toolCancelReminderEvent;
      case 'search_timeline_cards':
        return _agentChat.toolSearchCards;
      case 'inspect_timeline_card':
        return _agentChat.toolInspectCard;
      case 'update_timeline_card_insight':
        return _agentChat.toolUpdateInsight;
      case 'save_knowledge_insight_cards':
        return _agentChat.toolSaveInsights;
      case 'delete_knowledge_insight_card':
        return _agentChat.toolDeleteInsightCard;
      case 'delete_knowledge_insight_tags':
        return _agentChat.toolDeleteInsightTags;
      default:
        return toolName;
    }
  }

  String _toolStatusLabel(ToolCallItem item) {
    if (item.isDelegate && item.status != null) {
      final status = item.status!;
      if (status == 'running') return _agentChat.running;
      if (status == 'completed') return _agentChat.done;
      if (status == 'failed') return _agentChat.failed;
      if (status == 'noOp') return _agentChat.noOp;
      if (status == 'needsParentInput') {
        return _agentChat.needsInput;
      }
    }
    if (item.isRunning) return _agentChat.running;
    if (item.isError) return _agentChat.failed;
    final duration = item.duration;
    if (duration == null) return _agentChat.done;
    final milliseconds = duration.inMilliseconds;
    if (milliseconds < 1000) return '${milliseconds}ms';
    return '${(milliseconds / 1000).toStringAsFixed(1)}s';
  }

  AgentChatCopy get _agentChat => UserStorage.l10n.agentChat;

  String _compactPreview(String value, {int maxLength = 96}) {
    final compact = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= maxLength) return compact;
    return '${compact.substring(0, maxLength)}...';
  }

  String _delegatePreview(ToolCallItem item) {
    final childName = item.label ?? _agentChat.worker;
    final count = item.childTraceCount;
    final countLabel = _agentChat.toolCallCount(count);
    return '$childName · $countLabel';
  }

  Widget _buildThinkingItem(ThinkingItem item) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.psychology, size: 12, color: AppColors.divider),
              const SizedBox(width: 6),
              Text(
                _agentChat.thinking,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textTertiary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          MarkdownBody(
            data: item.text,
            styleSheet: MarkdownStyleSheet(
              p: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolCallItem(ToolCallItem item) {
    final statusColor = item.isError
        ? AppColors.danger
        : item.isRunning
            ? AppColors.primary
            : AppColors.success;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () {
            setState(() {
              item.isExpanded = !item.isExpanded;
            });
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _toolIcon(item.toolName),
                    size: 15,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _toolDisplayName(item.toolName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.isDelegate
                            ? _delegatePreview(item)
                            : _compactPreview(item.args),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textTertiary,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _toolStatusLabel(item),
                  style: TextStyle(
                    fontSize: 13,
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  item.isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ),
        ),
        if (item.isExpanded)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.childToolCalls.isNotEmpty) ...[
                  Text(
                    _agentChat.workerToolCalls,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      children: [
                        for (var index = 0;
                            index < item.childToolCalls.length;
                            index++) ...[
                          if (index > 0)
                            const Divider(
                              height: 1,
                              thickness: 1,
                              color: AppColors.surface,
                            ),
                          _buildToolCallItem(item.childToolCalls[index]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (item.isDelegate && item.result != null) ...[
                  Text(
                    _agentChat.workerResult,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    item.result!,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Text(
                  _agentChat.arguments,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  item.args,
                  style: const TextStyle(
                    fontSize: 13,
                    fontFamily: 'monospace',
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
                if (item.result != null && !item.isDelegate) ...[
                  const SizedBox(height: 10),
                  Text(
                    _agentChat.result,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    item.result!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
} // End of _AgentChatDialogState

/// A minimal copy icon shown below AI messages.
/// Only displays a small icon that transitions to a checkmark on success.
class _CopyMessageButton extends StatefulWidget {
  final String text;
  final VoidCallback? onCopied;

  const _CopyMessageButton({required this.text, this.onCopied});

  @override
  State<_CopyMessageButton> createState() => _CopyMessageButtonState();
}

class _CopyMessageButtonState extends State<_CopyMessageButton> {
  bool _copied = false;

  Future<void> _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (!mounted) return;
    setState(() => _copied = true);
    widget.onCopied?.call();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleCopy,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 140),
          switchInCurve: Curves.easeOutCubic,
          child: Icon(
            _copied ? Icons.check_rounded : Icons.copy_outlined,
            key: ValueKey(_copied),
            size: 18,
            color: _copied ? AppColors.success : AppColors.textTertiary,
          ),
        ),
      ),
    );
  }
}
