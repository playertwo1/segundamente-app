import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/timeline_card_visibility.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/card_attachment_service.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/command.dart';

enum TimelineViewMode { timeline, insight }

typedef TimelineCardsFetcher = Future<Result<List<TimelineCardModel>>>
    Function({
  int page,
  int limit,
  List<String>? tags,
  DateTime? dateFrom,
  DateTime? dateTo,
  bool favoritesOnly,
});

typedef TimelineTagsFetcher = Future<Result<List<TagModel>>> Function();
typedef TimelineAttachmentFetcher = Future<List<CardAttachmentData>> Function(
    String factId);
typedef TimelineAttachmentsPageFetcher
    = Future<Map<String, List<CardAttachmentData>>> Function(
        List<String> factIds);
typedef PendingAttachmentsFetcher = Future<List<CardAttachmentData>> Function();
typedef TimelineCardRetrier = Future<Result<void>> Function(String cardId);
typedef TimelineCardFavoriteToggler = Future<Result<bool>> Function(
    String cardId);
typedef OfflineCapturesResumer = Future<int> Function();

/// Upserts a card into a timeline list by stable card id.
///
/// New local submissions and card-added events can describe the same fact, so
/// the in-memory list must be idempotent even when multiple sources race.
@visibleForTesting
List<TimelineCardModel> upsertTimelineCardById(
  List<TimelineCardModel> cards,
  TimelineCardModel card,
) {
  return [card, ...cards.where((existing) => existing.id != card.id)];
}

/// Replaces all existing copies of [updatedCard] while preserving the first
/// loaded position. If the card is not currently visible, the list is unchanged.
@visibleForTesting
List<TimelineCardModel> replaceTimelineCardById(
  List<TimelineCardModel> cards,
  TimelineCardModel updatedCard,
) {
  var inserted = false;
  var found = false;
  final next = <TimelineCardModel>[];

  for (final card in cards) {
    if (card.id != updatedCard.id) {
      next.add(card);
      continue;
    }

    found = true;
    if (!inserted) {
      next.add(updatedCard);
      inserted = true;
    }
  }

  return found ? next : cards;
}

/// Keeps the first occurrence of each card id, preserving timeline order.
@visibleForTesting
List<TimelineCardModel> dedupeTimelineCardsById(List<TimelineCardModel> cards) {
  final seen = <String>{};
  final next = <TimelineCardModel>[];

  for (final card in cards) {
    if (seen.add(card.id)) {
      next.add(card);
    }
  }

  return next;
}

/// Removes retired synthetic cards while preserving normal Timeline order.
@visibleForTesting
List<TimelineCardModel> prepareTimelineCards(List<TimelineCardModel> cards) {
  return dedupeTimelineCardsById(
    cards,
  ).where((card) => !isRetiredTimelineCard(card)).toList();
}

/// ViewModel for the Timeline page. Holds cards, tags, loading state, and
/// delegates data access to [MemexRouter]. Call [init] once after creation.
class TimelineViewModel extends ChangeNotifier {
  TimelineViewModel({
    required MemexRouter router,
    TimelineCardsFetcher? fetchTimelineCards,
    TimelineTagsFetcher? fetchTags,
    TimelineAttachmentFetcher? fetchAttachmentForCard,
    TimelineAttachmentsPageFetcher? fetchAttachmentsForCards,
    PendingAttachmentsFetcher? fetchPendingAttachments,
    TimelineCardRetrier? retryCard,
    TimelineCardFavoriteToggler? toggleCardFavorite,
    OfflineCapturesResumer? resumeOfflineCaptures,
    Duration auxiliaryQueryTimeout = defaultAuxiliaryQueryTimeout,
    bool autoLoad = true,
  }) : this._(
          fetchTimelineCards: fetchTimelineCards ??
              (({
                int page = 1,
                int limit = pageLimit,
                List<String>? tags,
                DateTime? dateFrom,
                DateTime? dateTo,
                bool favoritesOnly = false,
              }) =>
                  router.fetchTimelineCards(
                    page: page,
                    limit: limit,
                    tags: tags,
                    dateFrom: dateFrom,
                    dateTo: dateTo,
                    favoritesOnly: favoritesOnly,
                  )),
          fetchTags: fetchTags ?? router.fetchTags,
          fetchAttachmentForCard: fetchAttachmentForCard ??
              CardAttachmentService.instance.getAttachments,
          fetchAttachmentsForCards: fetchAttachmentsForCards ??
              CardAttachmentService.instance.getAttachmentsForFacts,
          fetchPendingAttachments: fetchPendingAttachments ??
              CardAttachmentService.instance.getPendingAttachments,
          retryCard: retryCard ?? router.retryCardProcessing,
          toggleCardFavorite: toggleCardFavorite ?? router.toggleCardFavorite,
          resumeOfflineCaptures:
              resumeOfflineCaptures ?? router.resumeOfflineCaptures,
          auxiliaryQueryTimeout: auxiliaryQueryTimeout,
          autoLoad: autoLoad,
        );

  @visibleForTesting
  factory TimelineViewModel.forTest({
    TimelineCardsFetcher? fetchTimelineCards,
    TimelineTagsFetcher? fetchTags,
    TimelineAttachmentFetcher? fetchAttachmentForCard,
    TimelineAttachmentsPageFetcher? fetchAttachmentsForCards,
    PendingAttachmentsFetcher? fetchPendingAttachments,
    TimelineCardRetrier? retryCard,
    TimelineCardFavoriteToggler? toggleCardFavorite,
    OfflineCapturesResumer? resumeOfflineCaptures,
    Duration auxiliaryQueryTimeout = defaultAuxiliaryQueryTimeout,
    bool autoLoad = false,
  }) {
    final perCard =
        fetchAttachmentForCard ?? (_) async => const <CardAttachmentData>[];
    return TimelineViewModel._(
      fetchTimelineCards: fetchTimelineCards ??
          ({
            int page = 1,
            int limit = pageLimit,
            List<String>? tags,
            DateTime? dateFrom,
            DateTime? dateTo,
            bool favoritesOnly = false,
          }) async =>
              const Ok(<TimelineCardModel>[]),
      fetchTags: fetchTags ?? () async => const Ok(<TagModel>[]),
      fetchAttachmentForCard: perCard,
      fetchAttachmentsForCards: fetchAttachmentsForCards ??
          (ids) async {
            final map = <String, List<CardAttachmentData>>{};
            for (final id in ids) {
              map[id] = await perCard(id);
            }
            return map;
          },
      fetchPendingAttachments:
          fetchPendingAttachments ?? () async => const <CardAttachmentData>[],
      retryCard: retryCard ?? (_) async => const Ok.v(),
      toggleCardFavorite: toggleCardFavorite ?? (_) async => const Ok(true),
      resumeOfflineCaptures: resumeOfflineCaptures ?? () async => 0,
      auxiliaryQueryTimeout: auxiliaryQueryTimeout,
      autoLoad: autoLoad,
    );
  }

  TimelineViewModel._({
    required TimelineCardsFetcher fetchTimelineCards,
    required TimelineTagsFetcher fetchTags,
    required TimelineAttachmentFetcher fetchAttachmentForCard,
    required TimelineAttachmentsPageFetcher fetchAttachmentsForCards,
    required PendingAttachmentsFetcher fetchPendingAttachments,
    required TimelineCardRetrier retryCard,
    required TimelineCardFavoriteToggler toggleCardFavorite,
    required OfflineCapturesResumer resumeOfflineCaptures,
    required Duration auxiliaryQueryTimeout,
    required bool autoLoad,
  })  : _fetchTimelineCards = fetchTimelineCards,
        _fetchTags = fetchTags,
        _fetchAttachmentForCard = fetchAttachmentForCard,
        _fetchAttachmentsForCards = fetchAttachmentsForCards,
        _fetchPendingAttachments = fetchPendingAttachments,
        _retryCard = retryCard,
        _toggleCardFavorite = toggleCardFavorite,
        _resumeOfflineCaptures = resumeOfflineCaptures,
        _auxiliaryQueryTimeout = auxiliaryQueryTimeout {
    load = Command0<void>(_loadInitial);
    if (autoLoad) {
      unawaited(load.execute());
    }
  }

  final Logger _logger = getLogger('TimelineViewModel');
  final TimelineCardsFetcher _fetchTimelineCards;
  final TimelineTagsFetcher _fetchTags;
  final TimelineAttachmentFetcher _fetchAttachmentForCard;
  final TimelineAttachmentsPageFetcher _fetchAttachmentsForCards;
  final PendingAttachmentsFetcher _fetchPendingAttachments;
  final TimelineCardRetrier _retryCard;
  final TimelineCardFavoriteToggler _toggleCardFavorite;
  final OfflineCapturesResumer _resumeOfflineCaptures;
  final Duration _auxiliaryQueryTimeout;

  static const int pageLimit = 20;
  static const Duration pollingInterval = Duration(seconds: 5);
  static const Duration defaultAuxiliaryQueryTimeout = Duration(seconds: 2);
  static const Duration tagsRefreshDelay = Duration(milliseconds: 300);

  // Timeline list state
  List<TimelineCardModel> cards = [];
  List<TagModel> tags = [];
  bool isLoading = false;
  bool hasMore = true;
  int _currentPage = 1;
  int _loadGeneration = 0;
  int? _visibleLoadGeneration;
  String? errorMessage;
  Timer? _tagsRefreshTimer;

  // Card attachments (system actions, clarification requests, etc.)
  // Keyed by factId.
  final Map<String, List<CardAttachmentData>> attachments = {};

  // Pending attachment count for notification badge.
  int pendingAttachmentCount = 0;

  // View mode state
  TimelineViewMode viewMode = TimelineViewMode.timeline;
  String activeFilter = 'all';
  bool favoritesOnly = false;

  /// Tags a saved view adds to [activeFilter]; a card must carry all of them.
  List<String> extraTags = const [];

  List<String>? _tagsFor(String filter) =>
      filter == 'all' ? null : [filter, ...extraTags];

  Timer? _pollingTimer;
  bool _eventBusSetup = false;
  bool _isResumingOfflineCaptures = false;
  bool _disposed = false;

  late final Command0<void> load;

  Future<Result<void>> _loadInitial({bool notifyLoading = false}) async {
    final generation = ++_loadGeneration;
    final filter = activeFilter;
    final favorites = favoritesOnly;
    if (notifyLoading) {
      _beginVisibleLoad(generation);
    }
    final cardsResult = await _fetchTimelineCards(
      page: 1,
      limit: pageLimit,
      tags: _tagsFor(filter),
      favoritesOnly: favorites,
    );
    return cardsResult.when(
      onOk: (list) async {
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return const Ok.v();
        }
        _currentPage = 1;
        final loadedHasMore = list.length >= pageLimit;
        final nextCards = prepareTimelineCards(list);
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return const Ok.v();
        }
        cards = nextCards;
        hasMore = loadedHasMore;
        _finishVisibleLoadIfCurrent(generation, notify: false);
        errorMessage = null;
        _startPollingIfNeeded();
        notifyListeners();
        _refreshAuxiliaryTimelineState(
          generation: generation,
          filter: filter,
          favorites: favorites,
          cardList: list,
        );
        return const Ok.v();
      },
      onError: (error, stackTrace) {
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return const Ok.v();
        }
        _finishVisibleLoadIfCurrent(generation, notify: false);
        errorMessage = UserStorage.l10n.timelineLoadFailedRetry;
        notifyListeners();
        return Error<void>(error, stackTrace);
      },
    );
  }

  /// Call once after construction to register event bus (initial data via [load]).
  void init() {
    _setupEventBus();
    fetchTags();
  }

  void _setupEventBus() {
    if (_eventBusSetup) return;
    _eventBusSetup = true;
    final eventBus = EventBusService.instance;
    eventBus.addHandler(EventBusMessageType.cardUpdated, _handleCardUpdated);
    eventBus.addHandler(EventBusMessageType.cardAdded, _handleCardAdded);
    eventBus.addHandler(EventBusMessageType.cardRemoved, _handleCardRemoved);
    eventBus.addHandler(
      EventBusMessageType.attachmentsChanged,
      _handleAttachmentsChanged,
    );
    eventBus.connect();
  }

  void _handleCardAdded(EventBusMessage message) {
    if (message is CardAddedMessage) {
      List<AssetData>? assets;
      if (message.assets != null && message.assets!.isNotEmpty) {
        assets = message.assets!.map((a) => AssetData.fromJson(a)).toList();
      }
      final newCard = TimelineCardModel(
        id: message.id,
        html: message.html.isEmpty ? null : message.html,
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          message.timestamp * 1000,
          isUtc: true,
        ).toLocal(),
        tags: message.tags,
        status: message.status,
        title: message.title,
        uiConfigs: message.uiConfigs,
        assets: assets,
        rawText: message.rawText,
        address: message.address,
        isFavorite: message.isFavorite,
      );
      addCard(newCard);
      _scheduleFetchTags();
    }
  }

  void _handleCardUpdated(EventBusMessage message) {
    if (message is CardUpdatedMessage) {
      List<AssetData>? assets;
      if (message.assets != null && message.assets!.isNotEmpty) {
        assets = message.assets!.map((a) => AssetData.fromJson(a)).toList();
      }
      final updatedCard = TimelineCardModel(
        id: message.id,
        html: message.html.isEmpty ? null : message.html,
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          message.timestamp * 1000,
          isUtc: true,
        ).toLocal(),
        tags: message.tags,
        status: message.status,
        title: message.title,
        uiConfigs: message.uiConfigs,
        assets: assets,
        rawText: message.rawText,
        address: message.address,
        failureReason: message.failureReason,
        isFavorite: message.isFavorite,
      );
      updateCard(updatedCard);
      unawaited(_refreshPendingCount());
      _scheduleFetchTags();
    }
  }

  void _handleCardRemoved(EventBusMessage message) {
    if (message is CardRemovedMessage) {
      removeCardById(message.id);
    }
  }

  void _handleAttachmentsChanged(EventBusMessage message) {
    if (message is AttachmentsChangedMessage) {
      final factId = message.factId;
      if (factId != null && cards.any((c) => c.id == factId)) {
        // Refresh attachments for the specific card
        unawaited(_refreshAttachments(factId));
      } else {
        // Global change (no factId) — refresh all
        unawaited(_loadAttachmentsForCards(cards, notify: true));
      }
      unawaited(_refreshPendingCount());
    }
  }

  Future<bool> _loadAttachmentsForCards(
    List<TimelineCardModel> cardList, {
    int? generation,
    String? filter,
    bool? favorites,
    bool notify = false,
  }) async {
    if (cardList.isEmpty) return false;
    final factIds = cardList.map((c) => c.id).toList();
    final map = await _runAuxiliaryQuery<Map<String, List<CardAttachmentData>>>(
      label: 'load attachments for page',
      query: () => _fetchAttachmentsForCards(factIds),
    );
    if (generation != null &&
        filter != null &&
        _isStaleTimelineLoad(generation, filter, favorites ?? favoritesOnly)) {
      return false;
    }
    if (map == null || map.isEmpty) return false;
    attachments.addAll(map);
    if (notify) notifyListeners();
    return true;
  }

  Future<void> _refreshAttachments(String factId) async {
    final data = await _runAuxiliaryQuery<List<CardAttachmentData>>(
      label: 'refresh attachments for $factId',
      query: () => _fetchAttachmentForCard(factId),
    );
    if (data == null) return;
    attachments[factId] = data;
    notifyListeners();
  }

  Future<bool> _refreshPendingCount({bool notify = true}) async {
    final pending = await _runAuxiliaryQuery<List<CardAttachmentData>>(
      label: 'refresh pending attachment count',
      query: _fetchPendingAttachments,
    );
    if (pending == null) {
      return false;
    }
    pendingAttachmentCount = pending.length;
    if (notify) notifyListeners();
    return true;
  }

  void _refreshAuxiliaryTimelineState({
    required int generation,
    required String filter,
    required bool favorites,
    required List<TimelineCardModel> cardList,
  }) {
    unawaited(() async {
      final attachmentChanged = await _loadAttachmentsForCards(
        cardList,
        generation: generation,
        filter: filter,
        favorites: favorites,
      );
      final pendingChanged = await _refreshPendingCount(notify: false);
      if (_isStaleTimelineLoad(generation, filter, favorites)) return;
      if (attachmentChanged || pendingChanged) {
        notifyListeners();
      }
    }());
  }

  Future<T?> _runAuxiliaryQuery<T>({
    required String label,
    required Future<T> Function() query,
  }) async {
    try {
      return await query().timeout(_auxiliaryQueryTimeout);
    } on TimeoutException catch (e, st) {
      _logger.warning('$label timed out', e, st);
    } catch (e, st) {
      _logger.warning('$label failed', e, st);
    }
    return null;
  }

  void _startPollingIfNeeded() {
    final hasProcessing = cards.any((c) => c.status == 'processing');
    if (hasProcessing && _pollingTimer == null) {
      _logger.info('Starting polling for processing cards');
      _pollingTimer = Timer.periodic(
        pollingInterval,
        (_) => _pollProcessingCards(),
      );
    } else if (!hasProcessing && _pollingTimer != null) {
      _stopPolling();
    }
  }

  void _checkAndStopPollingIfNeeded() {
    if (!cards.any((c) => c.status == 'processing') && _pollingTimer != null) {
      _stopPolling();
    }
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  void _pollProcessingCards() {
    final processingIds =
        cards.where((c) => c.status == 'processing').map((c) => c.id).toList();
    if (processingIds.isEmpty) {
      _stopPolling();
      return;
    }
    final eventBus = EventBusService.instance;
    if (eventBus.isConnected) {
      eventBus.sendMessage({
        'type': 'check_processing_cards',
        'data': {'card_ids': processingIds},
      });
    }
  }

  /// Refresh timeline and tags (e.g. after pull-to-refresh or scroll-to-top).
  Future<void> refresh() async {
    if (cards.any((c) => c.status == 'waiting_for_network')) {
      await resumeOfflineCaptures(reloadOnResume: false);
    }
    await load.execute();
    unawaited(fetchTags());
  }

  /// Resumes queued offline captures paused in `waiting_for_network` state.
  ///
  /// Guards against overlapping rapid invocations so concurrent taps do not
  /// spam resume calls or timeline reloads.
  Future<int> resumeOfflineCaptures({bool reloadOnResume = true}) async {
    if (_isResumingOfflineCaptures || _disposed) return 0;
    _isResumingOfflineCaptures = true;
    try {
      final resumed = await _resumeOfflineCaptures();
      if (resumed > 0 && reloadOnResume && !_disposed) {
        await load.execute();
      }
      return resumed;
    } catch (e, st) {
      _logger.warning('Failed to resume offline captures: $e', e, st);
      return 0;
    } finally {
      _isResumingOfflineCaptures = false;
    }
  }

  void addCard(TimelineCardModel card) {
    if (isRetiredTimelineCard(card)) return;
    cards = upsertTimelineCardById(cards, card);
    if (card.status == 'processing') {
      _startPollingIfNeeded();
    }
    notifyListeners();
  }

  void updateCard(TimelineCardModel updatedCard) {
    if (isRetiredTimelineCard(updatedCard) ||
        (favoritesOnly && !updatedCard.isFavorite)) {
      final previousLength = cards.length;
      cards = cards.where((card) => card.id != updatedCard.id).toList();
      _checkAndStopPollingIfNeeded();
      if (cards.length != previousLength) {
        notifyListeners();
      }
      return;
    }
    cards = replaceTimelineCardById(cards, updatedCard);
    _checkAndStopPollingIfNeeded();
    notifyListeners();
  }

  void removeCardById(String cardId) {
    cards.removeWhere((c) => c.id == cardId);
    _checkAndStopPollingIfNeeded();
    notifyListeners();
  }

  /// Shows the cards that carry every tag in [tags] (a saved view).
  void setTagFilters(List<String> tags) {
    if (tags.isEmpty) return setActiveFilter('all');
    setActiveFilter(tags.first, extra: tags.skip(1).toList());
  }

  void setActiveFilter(String tag, {List<String> extra = const []}) {
    if (activeFilter == tag && listEquals(extraTags, extra) && !favoritesOnly) {
      return;
    }
    extraTags = extra;
    favoritesOnly = false;
    _loadGeneration++;
    _visibleLoadGeneration = null;
    activeFilter = tag;
    cards = [];
    attachments.clear();
    hasMore = true;
    _currentPage = 1;
    isLoading = false;
    notifyListeners();
  }

  void setFavoritesOnly(bool value) {
    if (favoritesOnly == value && (!value || activeFilter == 'all')) return;
    favoritesOnly = value;
    if (value) {
      activeFilter = 'all';
      extraTags = const [];
    }
    _loadGeneration++;
    _visibleLoadGeneration = null;
    cards = [];
    attachments.clear();
    hasMore = true;
    _currentPage = 1;
    isLoading = false;
    notifyListeners();
  }

  void setViewMode(TimelineViewMode mode) {
    if (viewMode == mode) return;
    viewMode = mode;
    notifyListeners();
  }

  Future<void> loadCards({bool refresh = false}) async {
    if (refresh) {
      await _loadInitial(notifyLoading: true);
      return;
    }
    if (isLoading || !hasMore) return;
    final generation = _loadGeneration;
    final filter = activeFilter;
    final favorites = favoritesOnly;
    _beginVisibleLoad(generation);
    final result = await _fetchTimelineCards(
      page: _currentPage,
      limit: pageLimit,
      tags: _tagsFor(filter),
      favoritesOnly: favorites,
    );
    switch (result) {
      case Ok(:final value):
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return;
        }
        final newCards = value;
        _currentPage++;
        final loadedHasMore = newCards.length >= pageLimit;
        final nextCards = prepareTimelineCards([...cards, ...newCards]);
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return;
        }
        cards = nextCards;
        hasMore = loadedHasMore;
        _startPollingIfNeeded();
        _finishVisibleLoadIfCurrent(generation, notify: false);
        notifyListeners();
        _refreshAuxiliaryTimelineState(
          generation: generation,
          filter: filter,
          favorites: favorites,
          cardList: newCards,
        );
        return;
      case Error():
        break;
    }
    _finishVisibleLoadIfCurrent(generation, notify: false);
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (isLoading || !hasMore) return;
    final generation = _loadGeneration;
    final filter = activeFilter;
    final favorites = favoritesOnly;
    _beginVisibleLoad(generation);
    final result = await _fetchTimelineCards(
      page: _currentPage + 1,
      limit: pageLimit,
      tags: _tagsFor(filter),
      favoritesOnly: favorites,
    );
    switch (result) {
      case Ok(:final value):
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return;
        }
        final newCards = value;
        _currentPage++;
        final loadedHasMore = newCards.length >= pageLimit;
        final nextCards = prepareTimelineCards([...cards, ...newCards]);
        if (_isStaleTimelineLoad(generation, filter, favorites)) {
          _finishVisibleLoadIfCurrent(generation);
          return;
        }
        cards = nextCards;
        hasMore = loadedHasMore;
        _finishVisibleLoadIfCurrent(generation, notify: false);
        notifyListeners();
        _refreshAuxiliaryTimelineState(
          generation: generation,
          filter: filter,
          favorites: favorites,
          cardList: newCards,
        );
        return;
      case Error():
        break;
    }
    _finishVisibleLoadIfCurrent(generation, notify: false);
    notifyListeners();
  }

  bool _isStaleTimelineLoad(int generation, String filter, bool favorites) {
    return generation != _loadGeneration ||
        filter != activeFilter ||
        favorites != favoritesOnly;
  }

  void _scheduleFetchTags() {
    _tagsRefreshTimer?.cancel();
    _tagsRefreshTimer = Timer(tagsRefreshDelay, () {
      unawaited(fetchTags());
    });
  }

  Future<void> fetchTags() async {
    try {
      final result = await _fetchTags();
      final next = result.when(
        onOk: (t) => t,
        onError: (_, __) => <TagModel>[],
      );
      if (_sameTimelineTags(tags, next)) return;
      tags = next;
    } catch (e, stackTrace) {
      _logger.warning('Failed to fetch timeline tags: $e', e, stackTrace);
      if (tags.isEmpty) return;
      tags = <TagModel>[];
    }
    notifyListeners();
  }

  /// Optimistically switches a failed card back to `processing` and queues
  /// reprocessing via the configured router pipeline.
  Future<Result<void>> retryCard(String cardId) async {
    final index = cards.indexWhere((c) => c.id == cardId);
    final previous = index >= 0 ? cards[index] : null;
    if (previous != null) {
      final processingHtml = previous.uiConfigs.isEmpty
          ? getProcessingCardHtml(
              previous.rawText?.isNotEmpty == true
                  ? previous.rawText!
                  : (previous.title ?? ''),
            )
          : previous.html;
      final optimistic = previous.copyWith(
        html: processingHtml,
        status: 'processing',
        clearFailureReason: true,
      );
      updateCard(optimistic);
    }

    final result = await _retryCard(cardId);
    result.when(
      onOk: (_) {},
      onError: (e, st) {
        _logger.warning('Failed to retry card $cardId: $e', e, st);
        if (previous != null) {
          updateCard(previous);
        }
      },
    );
    return result;
  }

  /// Optimistically toggles a card's favorite flag and persists via the router.
  /// Rolls back the timeline list if persistence fails.
  Future<Result<bool>> toggleFavorite(String cardId) async {
    final index = cards.indexWhere((c) => c.id == cardId);
    final previousCards = List<TimelineCardModel>.from(cards);
    if (index >= 0) {
      final previous = cards[index];
      final optimistic = previous.copyWith(isFavorite: !previous.isFavorite);
      if (favoritesOnly && !optimistic.isFavorite) {
        cards = cards.where((c) => c.id != cardId).toList();
      } else {
        cards = replaceTimelineCardById(cards, optimistic);
      }
      notifyListeners();
    }

    final result = await _toggleCardFavorite(cardId);
    result.when(
      onOk: (isFavorite) {
        final currentIndex = cards.indexWhere((c) => c.id == cardId);
        if (currentIndex >= 0) {
          final current = cards[currentIndex];
          if (favoritesOnly && !isFavorite) {
            cards = cards.where((c) => c.id != cardId).toList();
            notifyListeners();
          } else if (current.isFavorite != isFavorite) {
            cards = replaceTimelineCardById(
              cards,
              current.copyWith(isFavorite: isFavorite),
            );
            notifyListeners();
          }
        }
      },
      onError: (e, st) {
        _logger.warning(
          'Failed to toggle favorite for card $cardId: $e',
          e,
          st,
        );
        cards = previousCards;
        notifyListeners();
      },
    );
    return result;
  }

  void _beginVisibleLoad(int generation) {
    _visibleLoadGeneration = generation;
    isLoading = true;
    notifyListeners();
  }

  void _finishVisibleLoadIfCurrent(int generation, {bool notify = true}) {
    if (_visibleLoadGeneration != generation) return;
    _visibleLoadGeneration = null;
    isLoading = false;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _tagsRefreshTimer?.cancel();
    _stopPolling();
    if (_eventBusSetup) {
      final eventBus = EventBusService.instance;
      eventBus.removeHandler(
        EventBusMessageType.cardUpdated,
        _handleCardUpdated,
      );
      eventBus.removeHandler(EventBusMessageType.cardAdded, _handleCardAdded);
      eventBus.removeHandler(
        EventBusMessageType.cardRemoved,
        _handleCardRemoved,
      );
      eventBus.removeHandler(
        EventBusMessageType.attachmentsChanged,
        _handleAttachmentsChanged,
      );
    }
    super.dispose();
  }
}

@visibleForTesting
bool sameTimelineTags(List<TagModel> current, List<TagModel> next) =>
    _sameTimelineTags(current, next);

bool _sameTimelineTags(List<TagModel> current, List<TagModel> next) {
  if (identical(current, next)) return true;
  if (current.length != next.length) return false;
  for (var i = 0; i < current.length; i++) {
    if (current[i].name != next[i].name ||
        current[i].icon != next[i].icon ||
        current[i].iconType != next[i].iconType) {
      return false;
    }
  }
  return true;
}
