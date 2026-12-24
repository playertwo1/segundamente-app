import 'dart:async';
import 'package:memex/ui/core/themes/app_colors.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/ui/card_attachments/card_attachment_factory.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/ui/core/widgets/viewport_gated.dart';
import 'package:memex/ui/main_screen/widgets/action_center_sheet.dart';

import 'package:memex/ui/core/cards/native_card_factory.dart';
import 'package:memex/data/services/demo_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/ui/core/cards/card_action_notification.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/ui/timeline/widgets/timeline_model_config_banner.dart';
import 'package:memex/ui/settings/widgets/personal_center_screen.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/insight/widgets/insight_screen.dart';
import 'package:memex/ui/insight/widgets/insight_detail_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/permission_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:memex/ui/settings/widgets/ai_service_setup_page.dart';
import 'package:memex/ui/settings/widgets/system_authorization_page.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/icon_action_button.dart';
import 'package:memex/ui/core/widgets/memex_brand_title.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/character/widgets/persona_avatar_button.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/routing/routes.dart';

/// Timeline screen - main memory view. Receives [viewModel] and [insightViewModel] from parent (Compass-style).
class TimelineScreen extends StatefulWidget {
  final TimelineViewModel viewModel;
  final InsightViewModel insightViewModel;
  final PersonaAvatarViewModel personaAvatarViewModel;
  final VoidCallback? onRefreshAction;
  final VoidCallback? onMenuTap;
  final Key? menuButtonKey;
  final VoidCallback? onOrbitTap;
  final bool isOrbitActive;

  const TimelineScreen({
    super.key,
    required this.viewModel,
    required this.insightViewModel,
    required this.personaAvatarViewModel,
    this.onRefreshAction,
    this.onMenuTap,
    this.menuButtonKey,
    this.onOrbitTap,
    this.isOrbitActive = false,
  });

  @override
  State<TimelineScreen> createState() => TimelineScreenState();
}

class TimelineScreenState extends State<TimelineScreen> {
  /// One controller per page: two lists are alive at once during a swipe.
  final Map<int, ScrollController> _scrollControllers = {};

  ScrollController _scrollControllerFor(int page) =>
      _scrollControllers.putIfAbsent(page, () {
        final controller = ScrollController();
        controller.addListener(() => _onScroll(page, controller));
        return controller;
      });
  bool _showPermissionBadge = false;
  String? _userAvatar;
  bool _showFitnessBanner = false;
  late PageController _pageController;
  int _currentPageIndex = 0;
  final ScrollController _tagScrollController = ScrollController();

  /// Scroll to top and refresh timeline (called from main screen).
  void scrollToTopAndRefresh() {
    final controller = _scrollControllerFor(_currentPageIndex);
    if (controller.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        controller.jumpTo(0);
      } else {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    }
    if (mounted) {
      widget.viewModel.refresh();
    }
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    EventBusService.instance.addHandler(
      EventBusMessageType.profileUpdated,
      _handleProfileUpdated,
    );
    _checkPermissionBadge();
    _loadUserAvatar();
    _checkFitnessBanner();
  }

  Future<void> _checkFitnessBanner() async {
    // Fitness permission banner is temporarily hidden — may be re-enabled in the future.
    return;
    // ignore: dead_code
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool('fitness_banner_dismissed') ?? false;
    if (dismissed) {
      if (mounted && _showFitnessBanner) {
        setState(() => _showFitnessBanner = false);
      }
      return;
    }
    final granted = await PermissionUtils.isFitnessPermissionGranted();
    if (mounted && _showFitnessBanner != !granted) {
      setState(() => _showFitnessBanner = !granted);
    }
  }

  Future<void> _dismissFitnessBanner() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(UserStorage.l10n.fitnessDismissTitle),
        content: Text(UserStorage.l10n.fitnessDismissMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              UserStorage.l10n.skipAnyway,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fitness_banner_dismissed', true);
    if (mounted) {
      setState(() => _showFitnessBanner = false);
    }
  }

  Future<void> _checkPermissionBadge() async {
    final granted = await PermissionUtils.isFitnessPermissionGranted();
    if (mounted && !granted != _showPermissionBadge) {
      setState(() => _showPermissionBadge = !granted);
    }
  }

  Future<void> _loadUserAvatar() async {
    final avatar = await MemexRouter().getUserAvatar();
    if (mounted) {
      setState(() => _userAvatar = avatar);
    }
  }

  void _handleProfileUpdated(EventBusMessage message) {
    if (mounted) {
      _loadUserAvatar();
    }
  }

  @override
  void dispose() {
    EventBusService.instance.removeHandler(
      EventBusMessageType.profileUpdated,
      _handleProfileUpdated,
    );
    _pageController.dispose();
    _tagScrollController.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onScroll(int page, ScrollController controller) {
    if (page != _currentPageIndex) return;
    final vm = widget.viewModel;
    if (controller.position.pixels >=
        controller.position.maxScrollExtent * 0.8) {
      if (!vm.isLoading && vm.hasMore) {
        vm.loadMore();
      }
    }
  }

  /// Get the total number of tab pages: All(0) + Insight(1) + Favorites(2) + user tags(3..)
  int _totalPageCount(TimelineViewModel vm) => 3 + vm.tags.length;

  /// Convert a page index to the corresponding filter string.
  String _pageIndexToFilter(int index, TimelineViewModel vm) {
    if (index == 0) return 'all';
    if (index == 1) return 'insight';
    if (index == 2) return 'favorites';
    return vm.tags[index - 3].name;
  }

  /// Convert the current active filter to a page index.
  int _filterToPageIndex(TimelineViewModel vm) {
    if (vm.viewMode == TimelineViewMode.insight) return 1;
    if (vm.favoritesOnly) return 2;
    if (vm.activeFilter == 'all') return 0;
    final idx = vm.tags.indexWhere((t) => t.name == vm.activeFilter);
    return idx >= 0 ? idx + 3 : 0;
  }

  /// Called when user swipes to a new page.
  void _onPageChanged(int index, TimelineViewModel vm) {
    if (index == _currentPageIndex) return;
    _currentPageIndex = index;
    final filter = _pageIndexToFilter(index, vm);
    if (index == 1) {
      unawaited(widget.insightViewModel.ensureLoaded());
      vm.setViewMode(TimelineViewMode.insight);
      vm.setActiveFilter('insight');
    } else if (index == 2) {
      vm.setViewMode(TimelineViewMode.timeline);
      vm.setFavoritesOnly(true);
      vm.loadCards(refresh: true);
    } else {
      vm.setViewMode(TimelineViewMode.timeline);
      vm.setActiveFilter(filter);
      vm.loadCards(refresh: true);
    }
    _scrollTagIntoView(index, vm);
  }

  /// Scroll the tag chip list so the active tag is visible.
  void _scrollTagIntoView(int index, TimelineViewModel vm) {
    if (!_tagScrollController.hasClients) return;
    // Estimate each chip width ~80px + 10px gap
    const estimatedChipWidth = 90.0;
    final targetOffset = (index * estimatedChipWidth) -
        (MediaQuery.of(context).size.width / 2 - estimatedChipWidth / 2);
    final maxScroll = _tagScrollController.position.maxScrollExtent;
    final clampedOffset = targetOffset.clamp(0.0, maxScroll);
    if (MediaQuery.disableAnimationsOf(context)) {
      _tagScrollController.jumpTo(clampedOffset);
      return;
    }
    _tagScrollController.animateTo(
      clampedOffset,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  /// Called when user taps a tag chip.
  void _jumpToPage(int index) {
    setState(() {
      _currentPageIndex = index;
    });
    _pageController.jumpToPage(index);
    _scrollTagIntoView(index, widget.viewModel);
  }

  Widget _buildChromeHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (widget.onMenuTap != null)
            IconButton(
              key: widget.menuButtonKey,
              onPressed: widget.onMenuTap,
              tooltip: UserStorage.l10n.navMenu,
              icon: const Icon(Icons.menu, color: AppColors.textPrimary),
            ),
          const Flexible(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MemexBrandTitle(),
              ),
            ),
          ),
          if (widget.onOrbitTap != null)
            Semantics(
              label: widget.isOrbitActive
                  ? UserStorage.l10n.horizonteOrbitSyncInProgress
                  : 'Horizonte',
              button: true,
              child: InkWell(
                key: const Key('timeline_horizonte_orbit_button'),
                onTap: widget.onOrbitTap,
                borderRadius: BorderRadius.circular(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: Center(
                    child: HorizonteOrbitMark(
                      isActive: widget.isOrbitActive,
                    ),
                  ),
                ),
              ),
            ),
          // Header actions: notification, companion, user avatar
          SizedBox(
            height: 48,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: UserStorage.l10n.globalSearchOpen,
                  onPressed: () => context.push(AppRoutes.search),
                  icon: const Icon(Icons.search, color: AppColors.textPrimary),
                ),
                // Notification button (only shown when there are pending actions
                // to keep the Diário header uncluttered).
                if (AppDatabase.isInitialized)
                  ListenableBuilder(
                    listenable: widget.viewModel,
                    builder: (context, _) {
                      final pendingCount =
                          widget.viewModel.pendingAttachmentCount;
                      if (pendingCount <= 0) return const SizedBox.shrink();
                      return Semantics(
                        button: true,
                        label: UserStorage.l10n.actionCenterTitle,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (context) => const ActionCenterSheet(),
                            );
                          },
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Stack(
                              children: [
                                Center(
                                  child: SvgPicture.asset(
                                    'assets/icons/notification_bell.svg',
                                    width: 19,
                                    height: 20,
                                  ),
                                ),
                                PositionedDirectional(
                                  top: 12,
                                  end: 12,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                // Companion character button (next to user avatar)
                PersonaAvatarButton(
                  viewModel: widget.personaAvatarViewModel,
                  onTap: (character) => context.push(
                    '${AppRoutes.personaChat}/${character.id}',
                  ),
                ),
                // Avatar button
                Semantics(
                  button: true,
                  label: UserStorage.l10n.navProfile,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) => const PersonalCenterScreen(),
                      ).then((_) {
                        _checkPermissionBadge();
                        _checkFitnessBanner();
                        _loadUserAvatar();
                      });
                    },
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: Badge(
                          isLabelVisible: _showPermissionBadge,
                          smallSize: 10,
                          backgroundColor: Colors.red,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.iconBgLight,
                            ),
                            child: CharacterAvatar(
                              avatar:
                                  _userAvatar ?? UserStorage.defaultAvatarSeed,
                              name: '',
                              size: 32,
                              backgroundColor: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildChromeHeader(),
        const SizedBox(height: 8),
        Expanded(
          child: ListenableBuilder(
            listenable:
                Listenable.merge([widget.viewModel, widget.viewModel.load]),
            builder: (context, _) {
              final vm = widget.viewModel;
              return Column(
                children: [
                  TimelineModelConfigBanner(
                    onConfigureTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AiServiceSetupPage(),
                        ),
                      );
                    },
                  ),
                  if (_showFitnessBanner)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.surface,
                              AppColors.surface,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.divider,
                            width: 0.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                            BoxShadow(
                              color: AppColors.success.withValues(alpha: 0.08),
                              blurRadius: 24,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const SystemAuthorizationPage(),
                                  ),
                                ).then((_) {
                                  _checkPermissionBadge();
                                  _checkFitnessBanner();
                                });
                              },
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF34D399),
                                      AppColors.success,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.favorite_rounded,
                                    size: 18, color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const SystemAuthorizationPage(),
                                    ),
                                  ).then((_) {
                                    _checkPermissionBadge();
                                    _checkFitnessBanner();
                                  });
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      UserStorage.l10n.enableFitness,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      UserStorage.l10n.fitnessBannerMessage,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary
                                            .withValues(alpha: 0.9),
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            AppIconActionButton(
                              semanticLabel:
                                  UserStorage.l10n.dismissBannerTooltip,
                              tooltip: UserStorage.l10n.dismissBannerTooltip,
                              onTap: _dismissFitnessBanner,
                              child: Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: AppColors.textTertiary
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.close_rounded,
                                    size: 14, color: AppColors.textTertiary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      height: 36,
                      child: _buildInlineTagChips(vm),
                    ),
                  ),

                  // Content
                  Expanded(
                    child: NotificationListener<CardActionNotification>(
                      onNotification: (notification) {
                        final action = notification.action;
                        if (action['action'] == 'filter_tag' &&
                            action['tag'] != null) {
                          vm.setActiveFilter(action['tag'] as String);
                          vm.setViewMode(action['tag'] == 'insight'
                              ? TimelineViewMode.insight
                              : TimelineViewMode.timeline);
                          if (action['tag'] == 'insight') {
                            unawaited(widget.insightViewModel.ensureLoaded());
                          }
                          final toastContext = context;
                          vm.loadCards(refresh: true).catchError((e) {
                            if (toastContext.mounted) {
                              ToastHelper.showError(toastContext, e);
                            }
                          });
                          // Also sync PageView
                          final pageIdx = _filterToPageIndex(vm);
                          _jumpToPage(pageIdx);
                          return true;
                        } else if (action['action'] == 'navigate_to_card' &&
                            action['card_id'] != null) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => InsightDetailPage(
                                  id: action['card_id'] as String),
                            ),
                          );
                          return true;
                        } else if (action['action'] == 'refresh_timeline') {
                          vm.refresh();
                          return true;
                        } else if (action['action'] == 'delete_card' &&
                            action['card_id'] != null) {
                          vm.removeCardById(action['card_id'] as String);
                          return true;
                        }
                        return false;
                      },
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _totalPageCount(vm),
                        onPageChanged: (index) => _onPageChanged(index, vm),
                        itemBuilder: (context, index) {
                          if (index == 1) {
                            // Insight page
                            return _DeferredActivePage(
                              isActive: _currentPageIndex == 1,
                              builder: (_) => InsightScreen(
                                isEmbedded: true,
                                viewModel: widget.insightViewModel,
                              ),
                            );
                          }
                          // Timeline page (All or filtered by tag)
                          return _buildTimelineBody(vm, index);
                        },
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInlineTagChips(TimelineViewModel vm) {
    return TimelineFilterBar(
      viewModel: vm,
      scrollController: _tagScrollController,
      onPageSelected: _jumpToPage,
      onInsightSelected: () {
        unawaited(widget.insightViewModel.ensureLoaded());
        DemoService.instance.tryAdvance(DemoStep.tapInsightTab);
      },
    );
  }

  Widget _buildTimelineBody(TimelineViewModel vm, int page) {
    if ((vm.isLoading || vm.load.running) && vm.cards.isEmpty) {
      return const Center(child: AgentLogoLoading(size: 72));
    }

    return _buildTimelineContent(vm, page);
  }

  Widget _buildTimelineContent(TimelineViewModel vm, int page) {
    if (vm.errorMessage != null) {
      return RefreshIndicator(
        onRefresh: () async {
          await vm.refresh();
          widget.onRefreshAction?.call();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off,
                      size: 48, color: AppColors.textTertiary),
                  const SizedBox(height: 12),
                  Text(
                    vm.errorMessage!,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => vm.loadCards(refresh: true),
                    child: Text(UserStorage.l10n.reload),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!AppDatabase.isInitialized) {
      return _buildTimelineList(vm, page);
    }

    if (vm.cards.isEmpty && (vm.isLoading || vm.load.running)) {
      return const Center(child: AgentLogoLoading(size: 72));
    }
    return _buildTimelineList(vm, page);
  }

  Widget _buildTimelineList(TimelineViewModel vm, int page) {
    final entries = _buildTimelineFeedEntries(vm);

    if (entries.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          await vm.refresh();
          widget.onRefreshAction?.call();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    vm.favoritesOnly
                        ? Icons.bookmark_border
                        : Icons.notes_outlined,
                    size: 40,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    vm.favoritesOnly
                        ? UserStorage.l10n.favoritesEmptyTitle
                        : UserStorage.l10n.nothingHere,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    vm.favoritesOnly
                        ? UserStorage.l10n.favoritesEmptyHint
                        : UserStorage.l10n.nothingHereHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textTertiary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await vm.refresh();
        widget.onRefreshAction?.call();
      },
      child: ListView.builder(
        controller: _scrollControllerFor(page),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 220),
        scrollCacheExtent: const ScrollCacheExtent.pixels(400),
        itemCount: entries.length + (vm.hasMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= entries.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final entry = entries[index];
          final card = entry.card;
          final isDemoTarget = DemoService.instance.isDemoTargetCardId(card.id);
          return TimelineEntryItem(
            key: ValueKey(card.id),
            card: card,
            isDemoTarget: isDemoTarget,
            attachments: vm.attachments[card.id] ?? const [],
            onRetryTap: card.status == 'failed'
                ? () {
                    final toastContext = context;
                    vm.retryCard(card.id).then((result) {
                      result.when(
                        onOk: (_) {},
                        onError: (e, _) {
                          if (toastContext.mounted) {
                            ToastHelper.showError(toastContext, e);
                          }
                        },
                      );
                    });
                  }
                : null,
            onTap: () async {
              final isDemoTapCardStep = isDemoTarget &&
                  DemoService.instance.currentStep == DemoStep.tapCard;
              if (isDemoTapCardStep) {
                DemoService.instance.suspendOverlay();
              }
              final Object? result;
              var shouldAdvanceDemo = false;
              try {
                result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TimelineCardDetailScreen(
                      cardId: card.id,
                      showDemoHint: isDemoTapCardStep,
                    ),
                  ),
                );
                shouldAdvanceDemo = isDemoTapCardStep;
              } finally {
                if (isDemoTapCardStep && !shouldAdvanceDemo) {
                  DemoService.instance.resumeOverlay();
                }
              }
              if (!mounted) {
                if (isDemoTapCardStep) {
                  DemoService.instance.resumeOverlay();
                }
                return;
              }

              // Advance demo AFTER returning from detail screen so the
              // knowledgeTab spotlight measures the correct position.
              if (shouldAdvanceDemo) {
                DemoService.instance.tryAdvance(DemoStep.tapCard);
                DemoService.instance.resumeOverlay();
              }

              if (result == true) {
                vm.loadCards(refresh: true);
              } else if (result is Map &&
                  result['action'] == 'filter_tag' &&
                  result['tag'] != null) {
                vm.setActiveFilter(result['tag'] as String);
                vm.loadCards(refresh: true);
              }
            },
          );
        },
      ),
    );
  }

  List<_TimelineFeedEntry> _buildTimelineFeedEntries(
    TimelineViewModel vm,
  ) {
    final entries = <_TimelineFeedEntry>[
      for (var i = 0; i < vm.cards.length; i++)
        _TimelineFeedEntry(card: vm.cards[i]),
    ];
    return entries;
  }
}

class _TimelineFeedEntry {
  const _TimelineFeedEntry({
    required this.card,
  });

  final TimelineCardModel card;
}

/// Horizontal page/filter navigation for Timeline.
class TimelineFilterBar extends StatelessWidget {
  const TimelineFilterBar({
    super.key,
    required this.viewModel,
    required this.onPageSelected,
    required this.onInsightSelected,
    this.scrollController,
  });

  final TimelineViewModel viewModel;
  final ValueChanged<int> onPageSelected;
  final VoidCallback onInsightSelected;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final userTags = viewModel.tags;
    // A filter set from the Tags screen or a saved view may not be one of the
    // chips; show it as its own selected chip so it can be seen and cleared.
    final showActive = viewModel.viewMode == TimelineViewMode.timeline &&
        !viewModel.favoritesOnly &&
        viewModel.activeFilter != 'all' &&
        (viewModel.extraTags.isNotEmpty ||
            !userTags.any((t) => t.name == viewModel.activeFilter));
    final lead = showActive ? 4 : 3;
    final totalCount = lead + userTags.length;

    return ListView.separated(
      controller: scrollController,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.only(start: 20, end: 20),
      itemCount: totalCount,
      separatorBuilder: (_, __) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildTagChip(
            context,
            label: UserStorage.l10n.timelineFilterAll,
            isSelected: !viewModel.favoritesOnly &&
                viewModel.activeFilter == 'all' &&
                viewModel.viewMode == TimelineViewMode.timeline,
            onTap: () {
              viewModel.setViewMode(TimelineViewMode.timeline);
              viewModel.setActiveFilter('all');
              viewModel.loadCards(refresh: true);
              onPageSelected(0);
            },
          );
        }

        if (index == 1) {
          final chip = _buildTagChip(
            context,
            label: UserStorage.l10n.insights,
            isSelected: viewModel.viewMode == TimelineViewMode.insight,
            onTap: () {
              onPageSelected(1);
              viewModel.setViewMode(TimelineViewMode.insight);
              viewModel.setActiveFilter('insight');
              onInsightSelected();
            },
          );
          if (DemoService.instance.isActive) {
            return KeyedSubtree(
              key: DemoService.instance.insightTabKey,
              child: chip,
            );
          }
          return chip;
        }

        if (index == 2) {
          return _buildTagChip(
            context,
            key: const ValueKey('timeline-filter-favorites'),
            label: UserStorage.l10n.timelineFilterFavorites,
            isSelected: viewModel.favoritesOnly &&
                viewModel.viewMode == TimelineViewMode.timeline,
            onTap: () {
              viewModel.setViewMode(TimelineViewMode.timeline);
              viewModel.setFavoritesOnly(true);
              viewModel.loadCards(refresh: true);
              onPageSelected(2);
            },
          );
        }

        if (showActive && index == 3) {
          return _buildTagChip(
            context,
            key: const ValueKey('timeline-active-filter'),
            label: [viewModel.activeFilter, ...viewModel.extraTags].join(' + '),
            isSelected: true,
            onTap: () {
              viewModel.setActiveFilter('all');
              viewModel.loadCards(refresh: true);
              onPageSelected(0);
            },
          );
        }

        final tag = userTags[index - lead];
        return _buildTagChip(
          context,
          label: tag.name,
          isSelected: !viewModel.favoritesOnly &&
              viewModel.activeFilter == tag.name &&
              viewModel.viewMode == TimelineViewMode.timeline,
          onTap: () {
            viewModel.setViewMode(TimelineViewMode.timeline);
            viewModel.setActiveFilter(tag.name);
            viewModel.loadCards(refresh: true);
            onPageSelected(index - lead + 3);
          },
        );
      },
    );
  }

  Widget _buildTagChip(
    BuildContext context, {
    Key? key,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      selected: isSelected,
      button: true,
      key: key,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: motion,
          curve: Curves.easeOutCubic,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color:
                isSelected ? AppColors.iconBgLight : AppColors.cardBackground,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.divider,
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedDefaultTextStyle(
                duration: motion,
                curve: Curves.easeOutCubic,
                style: (textTheme.labelLarge ?? const TextStyle()).copyWith(
                  color:
                      isSelected ? AppColors.primary : AppColors.textSecondary,
                  letterSpacing: -0.15,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeferredActivePage extends StatefulWidget {
  const _DeferredActivePage({
    required this.isActive,
    required this.builder,
  });

  final bool isActive;
  final WidgetBuilder builder;

  @override
  State<_DeferredActivePage> createState() => _DeferredActivePageState();
}

class _DeferredActivePageState extends State<_DeferredActivePage> {
  bool _showChild = false;
  bool _isScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleMountIfActive();
  }

  @override
  void didUpdateWidget(covariant _DeferredActivePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleMountIfActive();
  }

  void _scheduleMountIfActive() {
    if (!widget.isActive || _showChild || _isScheduled) return;
    _isScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _showChild = true;
        _isScheduled = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_showChild) {
      return const Center(child: CircularProgressIndicator());
    }
    return widget.builder(context);
  }
}

class TimelineEntryItem extends StatefulWidget {
  final TimelineCardModel card;
  final VoidCallback onTap;
  final VoidCallback? onRetryTap;
  final bool isDemoTarget;
  final List<CardAttachmentData> attachments;

  const TimelineEntryItem({
    super.key,
    required this.card,
    required this.onTap,
    required this.attachments,
    this.onRetryTap,
    this.isDemoTarget = false,
  });

  @override
  State<TimelineEntryItem> createState() => _TimelineEntryItemState();
}

class _TimelineEntryItemState extends State<TimelineEntryItem> {
  bool _isClassicMode = false;

  void _toggleClassicMode() {
    setState(() {
      _isClassicMode = !_isClassicMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final onTap = widget.onTap;

    // Determine the template config list to display
    List<UiConfig> displayConfigs = [];

    if (_isClassicMode) {
      // Use classic_card template
      final audioAssets = card.assets?.where((a) => a.isAudio).toList() ?? [];
      displayConfigs.add(UiConfig(
        templateId: 'classic_card',
        data: <String, dynamic>{
          'content': card.rawText ?? '',
          'images':
              card.assets?.where((a) => a.isImage).map((a) => a.url).toList() ??
                  [],
          'audioUrl': audioAssets.isNotEmpty ? audioAssets.first.url : null,
          'tags': card.tags,
        },
      ));
    } else {
      // Use the original template config list
      displayConfigs = card.uiConfigs;
    }

    final isAlreadyClassic = card.uiConfigs.length == 1 &&
        card.uiConfigs.first.templateId == 'classic_card';

    final canToggleClassic = !isAlreadyClassic;

    // Check for single compact card
    bool isSingleCompactCard = false;
    if (displayConfigs.length == 1 && !_isClassicMode) {
      final config = displayConfigs.first;
      if (config.templateId == 'compact_card' ||
          config.templateId == 'compact') {
        isSingleCompactCard = true;
      }
    }

    if (isSingleCompactCard) {
      final config = displayConfigs.first;
      final content = GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: EdgeInsets.zero,
          child: NativeCardFactory.build(
            status: card.status,
            templateId: config.templateId,
            data: config.data,
            title: card.title ?? '',
            tags: card.tags,
            onTap: onTap,
            cardId: card.id,
            configIndex: 0,
            failureReason: card.failureReason,
            onUpdate: (cardId, configIndex, data) {
              MemexRouter().updateCardUiConfig(cardId, configIndex, data);
            },
          ),
        ),
      );

      if (!AppDatabase.isInitialized) {
        return _buildEntryRow(
          [
            content,
          ],
        );
      }

      return _buildEntryRow(
        [
          content,
          ...widget.attachments.map((a) => Padding(
                key: ValueKey(a.id),
                padding: const EdgeInsets.only(top: 12),
                child: CardAttachmentFactory.build(a),
              )),
        ],
      );
    }

    final normalContent = Padding(
      padding: EdgeInsets.zero,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: canToggleClassic ? _toggleClassicMode : null,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Card Content Loop
            if (card.html != null && !_isClassicMode)
              ViewportGated(
                placeholder: const SizedBox(height: 160),
                builder: (context) => HtmlWebViewCard(
                  html: card.html!,
                  config: const HtmlWebViewConfig.timeline(),
                  onContentTap: onTap,
                  onRetryTap: widget.onRetryTap,
                  title: card.title,
                ),
              )
            else if (displayConfigs.isNotEmpty)
              ...displayConfigs.asMap().entries.map((entry) {
                final index = entry.key;
                final config = entry.value;
                final isLast = index == displayConfigs.length - 1;

                if (config.templateId == 'legacy_html') {
                  final html = config.data['html'] as String?;
                  if (html != null && html.isNotEmpty) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 8.0),
                      child: ViewportGated(
                        placeholder: const SizedBox(height: 160),
                        builder: (context) => HtmlWebViewCard(
                          html: html,
                          config: const HtmlWebViewConfig.timeline(),
                          onContentTap: onTap,
                          onRetryTap: widget.onRetryTap,
                          title: card.title,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }

                final cardWidget = NativeCardFactory.build(
                  status: card.status,
                  templateId: config.templateId,
                  data: config.data,
                  title: card.title ?? '',
                  tags: card.tags,
                  onTap: onTap,
                  cardId: card.id,
                  configIndex: index,
                  overrideTitle: index == 0,
                  failureReason: card.failureReason,
                  onUpdate: (cardId, configIndex, data) {
                    MemexRouter().updateCardUiConfig(cardId, configIndex, data);
                  },
                );

                return Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 8.0),
                  child: (widget.isDemoTarget &&
                          index == 0 &&
                          DemoService.instance.currentStep == DemoStep.tapCard)
                      ? Container(
                          key: DemoService.instance.firstCardKey,
                          child: cardWidget,
                        )
                      : cardWidget,
                );
              })
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
    );

    if (!AppDatabase.isInitialized) {
      return _buildEntryRow(
        [
          normalContent,
        ],
      );
    }

    return _buildEntryRow(
      [
        normalContent,
        ...widget.attachments.map((a) => Padding(
              key: ValueKey(a.id),
              padding: const EdgeInsets.only(top: 12),
              child: CardAttachmentFactory.build(a),
            )),
      ],
    );
  }

  /// Editorial timeline row (D-017): time column on the left, content on the
  /// right, a thin divider below. Card bodies still come from the factories.
  Widget _buildEntryRow(List<Widget> children) {
    final card = widget.card;
    final meta = _buildMeta();
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.divider, width: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              // Scales with the 13sp label (Android's text scaling is nonlinear)
              // so "Ontem 14:38" wraps at the space; capped to keep room.
              width: (60 * MediaQuery.textScalerOf(context).scale(13) / 13)
                  .clamp(60, 96),
              child: Padding(
                padding: const EdgeInsets.only(top: 2, right: 8),
                child: Text(
                  card.displayTime(UserStorage.l10n),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meta != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: meta,
                    ),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Processing hint, favorite indicator, or address shown above the content.
  Widget? _buildMeta() {
    final card = widget.card;
    final hasProcessingHint = card.status == 'processing' &&
        card.uiConfigs.isNotEmpty &&
        card.uiConfigs.first.templateId != 'classic_card';
    final hasAddress =
        !hasProcessingHint && card.address != null && card.address!.isNotEmpty;
    final children = <Widget>[
      if (card.isFavorite) ...[
        Icon(
          Icons.bookmark,
          key: ValueKey('timeline-card-favorite-${card.id}'),
          size: 13,
          color: AppColors.primary,
          semanticLabel: UserStorage.l10n.favoriteEntry,
        ),
        if (hasProcessingHint || hasAddress) const SizedBox(width: 6),
      ],
      if (hasProcessingHint) ...[
        const Icon(Icons.auto_awesome_outlined,
            size: 11, color: AppColors.textTertiary),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            UserStorage.l10n.pendingAiProcessingHint,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textTertiary,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ] else if (hasAddress) ...[
        const Icon(
          Icons.location_on_outlined,
          size: 14,
          color: AppColors.textTertiary,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            card.address!.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.textTertiary, // Using the requested color
              letterSpacing: 0.5,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
      ],
    ];
    if (children.isEmpty) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}
