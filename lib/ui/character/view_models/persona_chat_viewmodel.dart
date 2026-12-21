import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/utils/result.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PersonaChatViewModel extends ChangeNotifier {
  PersonaChatViewModel({
    required MemexRouter router,
    required String initialCharacterId,
    this.initialMessageId,
    EventBusService? eventBus,
    Duration typingIndicatorDelay = defaultTypingIndicatorDelay,
    Future<SharedPreferences> Function()? sharedPreferencesProvider,
  })  : _router = router,
        _currentCharacterId = initialCharacterId,
        _eventBus = eventBus ?? EventBusService.instance,
        _typingIndicatorDelay = typingIndicatorDelay,
        _sharedPreferencesProvider =
            sharedPreferencesProvider ?? SharedPreferences.getInstance {
    _eventBus.addHandler(
      EventBusMessageType.personaChatMessageAdded,
      _onPersonaChatMessageAdded,
    );
  }

  static const pageSize = 30;
  static const defaultTypingIndicatorDelay = Duration(milliseconds: 1200);
  static const maxPersistedDismissedRelevanceHashes = 200;
  static const _dismissedRelevancePrefsPrefix =
      'persona_dismissed_relevance_v1_';

  final MemexRouter _router;
  final int? initialMessageId;
  final EventBusService _eventBus;
  final Duration _typingIndicatorDelay;
  final Future<SharedPreferences> Function() _sharedPreferencesProvider;

  String _currentCharacterId;
  Timer? _typingIndicatorTimer;
  Future<void>? _refreshLatestFuture;
  bool _refreshLatestAgain = false;
  bool _replyPending = false;
  int? _olderCursor;
  int _newestCursor = 0;
  CharacterModel? character;
  String? userId;
  String? userAvatar;
  List<PersonaChatMessageModel> messages = const [];
  bool isLoading = true;
  bool isLoadingMore = false;
  bool hasMoreHistory = true;
  bool isReplying = false;
  String? errorMessage;
  bool _disposed = false;
  String? _hydratedRelevanceUserId;
  final Set<String> _ratedRelevanceMessageRefHashes = <String>{};
  final Set<String> _dismissedRelevanceMessageRefHashes = <String>{};
  final Set<int> _dismissedRelevanceMessageIds = <int>{};
  final Set<int> _submittingRelevanceMessageIds = <int>{};

  String get currentCharacterId => _currentCharacterId;

  bool shouldShowRelevanceFeedback(PersonaChatMessageModel message) {
    if (!message.isFromCharacter ||
        message.origin != PersonaChatMessageOrigin.initiative) {
      return false;
    }
    final refHash = _messageRefHash(message);
    return !_ratedRelevanceMessageRefHashes.contains(refHash) &&
        !_dismissedRelevanceMessageRefHashes.contains(refHash) &&
        !_dismissedRelevanceMessageIds.contains(message.id);
  }

  bool isSubmittingRelevanceFeedback(int messageId) =>
      _submittingRelevanceMessageIds.contains(messageId);

  Future<bool> submitRelevanceFeedback({
    required PersonaChatMessageModel message,
    required bool rightTarget,
    required bool clearWhyNow,
  }) async {
    final refHash = _messageRefHash(message);
    if (_submittingRelevanceMessageIds.contains(message.id) ||
        _ratedRelevanceMessageRefHashes.contains(refHash)) {
      return false;
    }
    _submittingRelevanceMessageIds.add(message.id);
    errorMessage = null;
    _notify();

    var recorded = false;
    final result = await _router.recordPersonaContextRelevanceSample(
      messageRefId: resolvePersonaMessageRefId(message),
      messageKind: inferPersonaMessageKind(message),
      targetKind: inferPersonaContextTargetKind(message),
      rightTarget: rightTarget,
      clearWhyNow: clearWhyNow,
    );

    _submittingRelevanceMessageIds.remove(message.id);
    result.when(
      onOk: (_) {
        if (refHash.isNotEmpty) {
          _ratedRelevanceMessageRefHashes.add(refHash);
        }
        recorded = true;
      },
      onError: (error, _) {
        errorMessage = error.toString();
      },
    );
    _notify();
    return recorded;
  }

  void dismissRelevanceFeedback(
    int messageId, {
    PersonaChatMessageModel? message,
  }) {
    final targetMessage = message ?? _findMessageById(messageId);
    final refHash = targetMessage != null
        ? _messageRefHash(targetMessage)
        : opaqueMetricHash('persona_msg:$messageId');

    final changedId = _dismissedRelevanceMessageIds.add(messageId);
    final changedHash = refHash.isNotEmpty && _recordDismissedHash(refHash);
    if (changedId || changedHash) {
      _notify();
      if (changedHash) {
        unawaited(_persistDismissedRelevanceHashes());
      }
    }
  }

  Future<void> init() async {
    isLoading = true;
    errorMessage = null;
    _notify();
    final result = await _router.loadPersonaChatThread(
      _currentCharacterId,
      limit: pageSize,
    );
    result.when(
      onOk: _applyThread,
      onError: (error, _) => errorMessage = error.toString(),
    );
    await _hydrateRelevanceFeedbackState();
    if (initialMessageId != null) {
      var pagesLoaded = 0;
      while (!messages.any((m) => m.id == initialMessageId) &&
          hasMoreHistory &&
          pagesLoaded < 10 &&
          !_disposed) {
        pagesLoaded++;
        await loadMoreHistory();
      }
    }
    isLoading = false;
    _notify();
  }

  Future<bool> sendMessage(String content) async {
    final text = content.trim();
    if (text.isEmpty) return false;
    final characterId = _currentCharacterId;
    errorMessage = null;
    _notify();

    var sent = false;
    final result = await _router.sendPersonaChatMessage(
      characterId,
      text,
    );
    result.when(
      onOk: (_) => sent = true,
      onError: (error, _) {
        errorMessage = error.toString();
      },
    );
    if (sent && characterId == _currentCharacterId) {
      unawaited(
        PersonaMetricsService.instance.recordMeaningfulReturn(
          userId: userId,
          characterId: characterId,
          action: PersonaReturnAction.reply,
        ),
      );
      _setReplyPending(true);
      await refreshLatest();
    } else {
      _notify();
    }
    return sent;
  }

  Future<void> refreshLatest() {
    final running = _refreshLatestFuture;
    if (running != null) {
      _refreshLatestAgain = true;
      return running;
    }
    final future = _runRefreshLatestLoop();
    _refreshLatestFuture = future;
    return future.whenComplete(() {
      if (identical(_refreshLatestFuture, future)) {
        _refreshLatestFuture = null;
      }
    });
  }

  Future<void> _runRefreshLatestLoop() async {
    do {
      _refreshLatestAgain = false;
      await _refreshLatestOnce();
    } while (_refreshLatestAgain && !_disposed);
  }

  Future<void> _refreshLatestOnce() async {
    final characterId = _currentCharacterId;
    final cursor = _newestCursor;
    final result = await _router.fetchNewPersonaChatMessages(
      characterId,
      afterCursor: cursor,
    );
    result.when(
      onOk: (page) {
        if (characterId != _currentCharacterId || cursor != _newestCursor) {
          return;
        }
        messages = _mergeMessages(messages, page.messages);
        _newestCursor = page.newestCursor;
      },
      onError: (error, _) => errorMessage = error.toString(),
    );
    _notify();
  }

  Future<void> loadMoreHistory() async {
    if (isLoadingMore || !hasMoreHistory) return;
    isLoadingMore = true;
    _notify();
    final characterId = _currentCharacterId;
    final beforeCursor = _olderCursor;
    if (beforeCursor == null) {
      hasMoreHistory = false;
      isLoadingMore = false;
      _notify();
      return;
    }
    final result = await _router.fetchPersonaChatMessagePage(
      characterId,
      limit: pageSize,
      beforeCursor: beforeCursor,
    );
    result.when(
      onOk: (page) {
        if (characterId != _currentCharacterId) return;
        messages = _mergeMessages(messages, page.messages);
        _olderCursor = page.olderCursor;
        hasMoreHistory = page.olderCursor != null;
      },
      onError: (error, _) => errorMessage = error.toString(),
    );
    isLoadingMore = false;
    _notify();
  }

  Future<List<CharacterModel>> loadEnabledCharacters() async {
    var characters = <CharacterModel>[];
    final result = await _router.fetchEnabledPersonaCharacters();
    result.when(
      onOk: (value) => characters = value,
      onError: (error, _) => errorMessage = error.toString(),
    );
    _notify();
    return characters;
  }

  Future<void> switchCharacter(String characterId) async {
    if (characterId == _currentCharacterId) return;
    isLoading = true;
    _typingIndicatorTimer?.cancel();
    _typingIndicatorTimer = null;
    _replyPending = false;
    _olderCursor = null;
    _newestCursor = 0;
    isReplying = false;
    errorMessage = null;
    _notify();
    final result = await _router.switchPersonaChatCharacter(
      characterId,
      limit: pageSize,
    );
    result.when(
      onOk: (thread) {
        _currentCharacterId = characterId;
        _applyThread(thread);
      },
      onError: (error, _) => errorMessage = error.toString(),
    );
    if (userId != _hydratedRelevanceUserId) {
      await _hydrateRelevanceFeedbackState();
    }
    isLoading = false;
    _notify();
  }

  Future<void> markVisibleMessagesRead() async {
    final result = await _router.markPersonaChatRead(_currentCharacterId);
    result.when(
      onOk: (_) {},
      onError: (error, _) => errorMessage = error.toString(),
    );
  }

  void _applyThread(PersonaChatThreadModel thread) {
    character = thread.character;
    userId = thread.userId;
    userAvatar = thread.userAvatar;
    messages = thread.messages;
    _olderCursor = thread.olderCursor;
    _newestCursor = thread.newestCursor;
    hasMoreHistory = thread.olderCursor != null;
  }

  String _messageRefHash(PersonaChatMessageModel message) =>
      opaqueMetricHash(resolvePersonaMessageRefId(message));

  PersonaChatMessageModel? _findMessageById(int messageId) {
    for (final item in messages) {
      if (item.id == messageId) return item;
    }
    return null;
  }

  String _dismissedPrefsKey(String resolvedUserId) =>
      '$_dismissedRelevancePrefsPrefix$resolvedUserId';

  bool _recordDismissedHash(String refHash) {
    final existed = _dismissedRelevanceMessageRefHashes.remove(refHash);
    _dismissedRelevanceMessageRefHashes.add(refHash);
    _trimDismissedHashes();
    return !existed;
  }

  void _trimDismissedHashes() {
    while (_dismissedRelevanceMessageRefHashes.length >
        maxPersistedDismissedRelevanceHashes) {
      _dismissedRelevanceMessageRefHashes.remove(
        _dismissedRelevanceMessageRefHashes.first,
      );
    }
  }

  Future<void> _hydrateRelevanceFeedbackState() async {
    final resolvedUserId = userId;
    _hydratedRelevanceUserId = resolvedUserId;

    try {
      final ratedResult = await _router.loadRatedPersonaMessageRefHashes(
        userId: resolvedUserId,
      );
      ratedResult.when(
        onOk: (hashes) {
          for (final hash in hashes) {
            if (hash.isNotEmpty) {
              _ratedRelevanceMessageRefHashes.add(hash);
            }
          }
        },
        onError: (_, __) {},
      );
    } catch (_) {
      // Fall back gracefully to in-memory state if storage reads fail.
    }

    if (resolvedUserId == null || resolvedUserId.isEmpty) return;

    try {
      final prefs = await _sharedPreferencesProvider();
      final stored = prefs.getStringList(_dismissedPrefsKey(resolvedUserId));
      if (stored != null && stored.isNotEmpty) {
        final merged = <String>{
          for (final hash in stored)
            if (hash.isNotEmpty) hash,
          ..._dismissedRelevanceMessageRefHashes,
        };
        _dismissedRelevanceMessageRefHashes
          ..clear()
          ..addAll(merged);
        _trimDismissedHashes();
      }
    } catch (_) {
      // Fall back gracefully to in-memory state if SharedPreferences fails.
    }
  }

  Future<void> _persistDismissedRelevanceHashes() async {
    final resolvedUserId = userId;
    if (resolvedUserId == null || resolvedUserId.isEmpty) return;
    try {
      final prefs = await _sharedPreferencesProvider();
      await prefs.setStringList(
        _dismissedPrefsKey(resolvedUserId),
        _dismissedRelevanceMessageRefHashes.toList(growable: false),
      );
    } catch (_) {
      // Keep in-memory dismissal state even if persistence fails.
    }
  }

  List<PersonaChatMessageModel> _mergeMessages(
    List<PersonaChatMessageModel> current,
    List<PersonaChatMessageModel> incoming,
  ) {
    final byId = <int, PersonaChatMessageModel>{
      for (final message in current) message.id: message,
      for (final message in incoming) message.id: message,
    };
    return byId.values.toList(growable: false)
      ..sort((a, b) => b.id.compareTo(a.id));
  }

  void _onPersonaChatMessageAdded(EventBusMessage message) {
    if (message is! PersonaChatMessageAddedMessage ||
        message.characterId != _currentCharacterId) {
      return;
    }
    if (message.replyPending != null) {
      _setReplyPending(message.replyPending!);
    }
    unawaited(refreshLatest());
  }

  void _setReplyPending(bool pending) {
    if (_disposed) return;
    _replyPending = pending;
    if (!pending) {
      _typingIndicatorTimer?.cancel();
      _typingIndicatorTimer = null;
      if (isReplying) {
        isReplying = false;
        _notify();
      }
      return;
    }

    if (isReplying || (_typingIndicatorTimer?.isActive ?? false)) return;
    _typingIndicatorTimer = Timer(_typingIndicatorDelay, () {
      _typingIndicatorTimer = null;
      if (_disposed || !_replyPending) return;
      isReplying = true;
      _notify();
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _typingIndicatorTimer?.cancel();
    _typingIndicatorTimer = null;
    _eventBus.removeHandler(
      EventBusMessageType.personaChatMessageAdded,
      _onPersonaChatMessageAdded,
    );
    super.dispose();
  }
}

/// Resolves a stable reference ID for privacy-safe metrics hashing, preferring
/// the message's `contactEpisodeId` (`turnId`) with fallback to its message ID.
String resolvePersonaMessageRefId(PersonaChatMessageModel message) {
  final episodeId = message.turnId?.trim();
  if (episodeId != null && episodeId.isNotEmpty) {
    return episodeId;
  }
  return 'persona_msg:${message.id}';
}

/// Classifies a proactive persona message as [PersonaMessageKind.contextualNudge]
/// or [PersonaMessageKind.dailyGreeting] without storing any raw text.
PersonaMessageKind inferPersonaMessageKind(PersonaChatMessageModel message) {
  final episodeId = message.turnId?.trim() ?? '';
  if (episodeId == 'greeting:first_message') {
    return PersonaMessageKind.dailyGreeting;
  }
  final hasFact = message.factId != null && message.factId!.trim().isNotEmpty;
  final hasCardLink = message.content.contains('memex://card/');
  if (hasFact || hasCardLink || episodeId.startsWith('character_initiative:')) {
    return PersonaMessageKind.contextualNudge;
  }
  return PersonaMessageKind.dailyGreeting;
}

/// Infers the referenced target kind for a proactive persona message.
PersonaContextTargetKind inferPersonaContextTargetKind(
  PersonaChatMessageModel message,
) {
  final hasFact = message.factId != null && message.factId!.trim().isNotEmpty;
  if (hasFact || message.content.contains('memex://card/')) {
    return PersonaContextTargetKind.note;
  }
  final episodeId = message.turnId?.trim() ?? '';
  if (episodeId.startsWith('character_initiative:')) {
    return PersonaContextTargetKind.conversation;
  }
  return PersonaContextTargetKind.none;
}
