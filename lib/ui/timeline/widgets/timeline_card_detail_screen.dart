import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/routing/routes.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/document_request.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/ui/thread_document/widgets/thread_document_prompts.dart';
import 'package:memex/ui/thread_document/widgets/thread_documents_section.dart';
import 'package:memex/ui/timeline/widgets/location_picker_page.dart';
import 'package:memex/ui/timeline/widgets/comment_chat_bubble.dart';
import 'package:memex/ui/timeline/widgets/comment_thread_entries.dart';
import 'package:memex/ui/calendar/view_models/calendar_viewmodel.dart';
import 'package:provider/provider.dart';

import 'package:flutter/gestures.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/time_context.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:latlong2/latlong.dart';
import 'package:memex/ui/timeline/widgets/timeline/asset_header_gallery.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/todo/view_models/todo_proposal_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_proposal_card.dart';
import 'package:memex/domain/use_cases/card_task_extractor.dart';
import 'package:memex/ui/timeline/view_models/card_tasks_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/card_tasks_section.dart';

import 'package:memex/ui/chat/widgets/open_super_agent_dialog.dart';
import 'package:memex/ui/chat/widgets/reference_asset_formatter.dart';
import 'package:memex/data/services/demo_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/cards/style/timeline_theme.dart';
import 'package:memex/ui/core/themes/design_system.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/character/widgets/persona_chat_screen.dart';
import 'package:memex/ui/character/view_models/persona_chat_viewmodel.dart';
import 'package:memex/utils/share_service.dart';
import 'package:memex/ui/core/cards/native_card_factory.dart';

@visibleForTesting
bool shouldShowCardAddress(String address) =>
    address.isNotEmpty && address != 'Unknown';

/// Timeline card detail screen - plays full card detail
class TimelineCardDetailScreen extends StatefulWidget {
  final String cardId;
  final bool showDemoHint;

  const TimelineCardDetailScreen({
    super.key,
    required this.cardId,
    this.showDemoHint = false,
  });

  @override
  State<TimelineCardDetailScreen> createState() =>
      _TimelineCardDetailScreenState();
}

class _TimelineCardDetailScreenState extends State<TimelineCardDetailScreen> {
  CardDetailModel? _detail;
  bool _isLoading = true;
  String? _errorMessage;
  late final MemexRouter _memexRouter;
  final _docsRefresh = ValueNotifier<int>(0);
  String _userName = '';
  String? _userAvatar;
  double? _firstImageAspectRatio;
  bool _showInsightText = true;
  String? _replyToCommentId;
  String? _replyToCommentName;
  String? _replyToCommentText;
  Color? _replyToCommentColor;
  // Chat thread: one key per message (to scroll to a quote), a flash counter
  // per message, and the ids already on screen (later ones animate in).
  static const String _insightCommentId = 'insight';
  final Map<String, GlobalKey> _commentKeys = {};
  final Map<String, int> _flashSignals = {};
  Set<String>? _seenCommentIds;
  Set<String> _newCommentIds = {};
  late final TodoProposalViewModel _todoProposalViewModel;
  CardTasksViewModel? _cardTasksViewModel;
  late bool _showDemoHint;

  @override
  void initState() {
    super.initState();
    _showDemoHint = widget.showDemoHint &&
        DemoService.instance.currentStep == DemoStep.tapCard;
    _memexRouter = MemexRouter();
    _todoProposalViewModel = TodoProposalViewModel(router: _memexRouter);
    _memexRouter.registerCardDetailForeground(widget.cardId);
    _fetchDetail();
    _loadUserInfo();
    _setupEventBus();
  }

  void _setupEventBus() {
    EventBusService.instance.addHandler(
      EventBusMessageType.cardDetailUpdated,
      _handleCardDetailUpdated,
    );
    EventBusService.instance.addHandler(
      EventBusMessageType.cardUpdated,
      _handleCardUpdated,
    );
  }

  void _handleCardDetailUpdated(EventBusMessage message) {
    if (message is CardDetailUpdatedMessage &&
        message.cardId == widget.cardId &&
        mounted) {
      _docsRefresh.value++;
      _fetchDetail();
    }
  }

  void _handleCardUpdated(EventBusMessage message) {
    if (message is CardUpdatedMessage &&
        message.id == widget.cardId &&
        mounted) {
      _fetchDetail();
    }
  }

  Future<void> _loadUserInfo() async {
    final name = await UserStorage.getUserId();
    final avatar = await _memexRouter.getUserAvatar();
    final settings = await _memexRouter.getCommentSettings();
    if (mounted) {
      setState(() {
        _userName = name ?? UserStorage.l10n.commentAuthorUser;
        _userAvatar = avatar;
        _showInsightText = settings.showInsightText;
      });
    }
  }

  void _resolveFirstImageAspectRatio(CardDetailModel detail) {
    if (_firstImageAspectRatio != null) return;
    final imageAssets = detail.assets.where((a) => a.isImage).toList();
    if (imageAssets.isEmpty) return;

    final dims = LocalImage.extractDimensionsFromUrl(imageAssets.first.url);
    if (dims != null && dims.width > 0 && dims.height > 0) {
      setState(() {
        _firstImageAspectRatio = dims.width / dims.height;
      });
    }
  }

  @override
  void dispose() {
    _todoProposalViewModel.dispose();
    _cardTasksViewModel?.dispose();
    _docsRefresh.dispose();
    _memexRouter.unregisterCardDetailForeground(widget.cardId);
    EventBusService.instance.removeHandler(
      EventBusMessageType.cardDetailUpdated,
      _handleCardDetailUpdated,
    );
    EventBusService.instance.removeHandler(
      EventBusMessageType.cardUpdated,
      _handleCardUpdated,
    );
    super.dispose();
  }

  /// Rebuilds the record's task block only when its ideas changed, so a
  /// detail refresh (a new comment, say) keeps the user's selection.
  void _syncCardTasks(CardDetailModel detail) {
    final candidates = extractCardTaskCandidates(detail);
    final current = _cardTasksViewModel;
    if (current != null && listEquals(current.candidates, candidates)) return;
    current?.dispose();
    final viewModel = CardTasksViewModel(
      router: _memexRouter,
      cardId: detail.id,
      candidates: candidates,
    );
    setState(() => _cardTasksViewModel = viewModel);
    viewModel.load();
  }

  Future<void> _fetchDetail() async {
    if (_detail == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final detail = await _memexRouter.fetchCardDetail(widget.cardId);
      if (!mounted) return;
      final ids = detail.insight.comments.map((c) => c.id).toSet();
      final seen = _seenCommentIds;
      setState(() {
        _detail = detail;
        // Nothing animates on the first load; later arrivals do.
        _newCommentIds = seen == null ? {} : ids.difference(seen);
        _seenCommentIds = {...?seen, ...ids};
      });
      _resolveFirstImageAspectRatio(detail);
      _syncCardTasks(detail);

      // Dismiss any pending card-detail notification for this card.
      _memexRouter.dismissCardDetailOnViewed(widget.cardId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = UserStorage.l10n.loadDetailFailedRetryShort;
      });
      ToastHelper.showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  bool _isTogglingFavorite = false;

  Future<void> _toggleFavorite() async {
    final current = _detail;
    if (current == null || _isTogglingFavorite) return;
    final nextFavorite = !current.isFavorite;
    setState(() {
      _isTogglingFavorite = true;
      _detail = current.copyWith(isFavorite: nextFavorite);
    });

    final result = await _memexRouter.setCardFavorite(current.id, nextFavorite);
    if (!mounted) return;
    result.when(
      onOk: (persisted) {
        setState(() {
          _isTogglingFavorite = false;
          if (_detail != null) {
            _detail = _detail!.copyWith(isFavorite: persisted);
          }
        });
      },
      onError: (e, _) {
        setState(() {
          _isTogglingFavorite = false;
          if (_detail != null) {
            _detail = _detail!.copyWith(isFavorite: current.isFavorite);
          }
        });
        ToastHelper.showError(context, e);
      },
    );
  }

  void _showChatDialog() {
    if (_detail == null) return;

    openSuperAgentDialog(
      context,
      sceneId: _detail!.id,
      initialRefs: [
        {
          'title': _detail!.title,
          'content': _buildCardReferenceContent(_detail!),
          'type': 'timeline_card',
        },
      ],
    );
  }

  String _buildCardReferenceContent(CardDetailModel detail) {
    final buffer = StringBuffer()
      ..writeln('Reference Type: timeline_card')
      ..writeln('Target Card ID: ${detail.id}')
      ..writeln(
          'Record Local Time: ${formatLocalDateTimeWithZone(detail.timestamp)}')
      ..writeln('Title: ${detail.title}')
      ..writeln('Status: ${detail.status}');

    if (detail.tags.isNotEmpty) {
      buffer.writeln('Tags: ${detail.tags.join(', ')}');
    }
    if (shouldShowCardAddress(detail.address)) {
      buffer.writeln('Location: ${detail.address}');
    }
    if (detail.rawContent.isNotEmpty) {
      buffer.writeln('Record Content:\n${detail.rawContent}');
    }
    if (detail.assets.isNotEmpty) {
      buffer.writeln('Assets:');
      for (final asset in detail.assets) {
        buffer.writeln(
          '- ${asset.type}: ${formatAssetReferenceForAgent(asset)}',
        );
      }
    }
    if (detail.insight.text.isNotEmpty) {
      buffer.writeln('Existing AI Insight:\n${detail.insight.text}');
    }
    if (detail.insight.comments.isNotEmpty) {
      buffer.writeln('Comments:');
      for (final comment in detail.insight.comments) {
        final authorName = comment.isAi
            ? (comment.character?.name ?? UserStorage.l10n.commentAuthorAi)
            : (comment.character?.name ?? UserStorage.l10n.commentAuthorUser);
        final time = formatLocalDateTimeWithZone(
          DateTime.fromMillisecondsSinceEpoch(comment.timestamp * 1000),
        );
        buffer.writeln('- [$time] $authorName: ${comment.content}');
      }
    }

    return buffer.toString();
  }

  void _openCalendar() {
    if (_detail == null) return;
    final initialDate = _detail!.timestamp;
    final vm = CalendarViewModel(
      router: context.read<MemexRouter>(),
      initialDate: initialDate,
    );
    vm.fetchMonthData(DateTime(initialDate.year, initialDate.month));
    context.push(AppRoutes.calendar, extra: initialDate);
  }

  Future<void> _editTime() async {
    if (_detail == null) return;

    final initialDate = _detail!.timestamp;
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date == null) return;
    if (!mounted) return;

    // Use CupertinoDatePicker for cleaner time selection
    // Default to initial time or now if same day
    final initialTime = TimeOfDay.fromDateTime(initialDate);
    var selectedDateTime = DateTime(
      date.year,
      date.month,
      date.day,
      initialTime.hour,
      initialTime.minute,
    );

    final timeResult = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    child: Text(UserStorage.l10n.cancel),
                    onPressed: () => Navigator.pop(context),
                  ),
                  CupertinoButton(
                    child: Text(UserStorage.l10n.confirm),
                    onPressed: () => Navigator.pop(context, selectedDateTime),
                  ),
                ],
              ),
              SizedBox(
                height: 200,
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  initialDateTime: selectedDateTime,
                  use24hFormat: true,
                  onDateTimeChanged: (DateTime newDateTime) {
                    selectedDateTime = newDateTime;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );

    if (timeResult == null) return;

    final newDateTime = DateTime(
      date.year,
      date.month,
      date.day,
      timeResult.hour,
      timeResult.minute,
    );

    // Optimistic Update
    final oldDetail = _detail;
    setState(() {
      _detail = _detail!.copyWith(timestamp: newDateTime);
    });

    try {
      // API call
      // Server expects unix timestamp in seconds
      final timestamp = newDateTime.millisecondsSinceEpoch ~/ 1000;
      await _memexRouter.updateCardTime(widget.cardId, timestamp);
      if (!mounted) return;
      ToastHelper.showSuccess(context, UserStorage.l10n.timeUpdated);
    } catch (e) {
      if (!mounted) return;
      // Revert
      setState(() {
        _detail = oldDetail;
      });
      ToastHelper.showError(
        context,
        UserStorage.l10n.updateFailed(e.toString()),
      );
    }
  }

  Future<void> _editLocation() async {
    if (_detail == null) return;

    final result = await Navigator.push<LocationPickerResult>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerPage(
          initialName: _detail!.address,
          initialPoint: (_detail!.lat != null && _detail!.lng != null)
              ? LatLng(_detail!.lat!, _detail!.lng!)
              : null,
        ),
      ),
    );

    if (result != null) {
      // Optimistic Update
      final oldDetail = _detail;
      setState(() {
        _detail = _detail!.copyWith(
          address: result.name ?? result.address,
          lat: result.point.latitude,
          lng: result.point.longitude,
        );
      });

      try {
        await _memexRouter.updateCardLocation(
          widget.cardId,
          result.point.latitude,
          result.point.longitude,
          result.name ?? result.address ?? '',
        );
        if (!mounted) return;
        ToastHelper.showSuccess(context, UserStorage.l10n.locationUpdated);
      } catch (e) {
        if (!mounted) return;
        // Revert
        setState(() {
          _detail = oldDetail;
        });
        ToastHelper.showError(
          context,
          UserStorage.l10n.updateFailed(e.toString()),
        );
      }
    }
  }

  Future<void> _deleteCard() async {
    if (_detail == null) return;

    // show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(UserStorage.l10n.confirmDelete),
        content: Text(UserStorage.l10n.confirmDeleteCardMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(UserStorage.l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final docs = (await _memexRouter.listThreadDocuments(widget.cardId))
        .when(onOk: (list) => list.length, onError: (_, __) => 0);
    bool? keepDocs;
    if (docs > 0) {
      if (!mounted) return;
      keepDocs = await askKeepDocuments(context, docs);
      if (keepDocs == null) return;
    }

    try {
      // call delete API
      await _memexRouter.deleteCard(widget.cardId);
      if (keepDocs != null) {
        await _memexRouter.resolveThreadDocumentsOnDelete(
          widget.cardId,
          keep: keepDocs,
        );
      }

      if (mounted) {
        ToastHelper.showSuccess(context, UserStorage.l10n.deleteSuccess);
        // go back
        Navigator.of(context).pop(true); // true = deleted, refresh timeline
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.deleteFailed(e.toString()),
        );
      }
    }
  }

  int _currentAssetIndex = 0;

  void _showFullScreenGallery() {
    if (_detail == null || _detail!.assets.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => _FullScreenGallery(
          assets: _detail!.assets,
          initialIndex: _currentAssetIndex,
        ),
      ),
    );
  }

  Future<void> _shareCard() async {
    if (_detail == null) return;
    ToastHelper.showInfo(context, UserStorage.l10n.processingEllipsis);

    List<UiConfig> displayConfigs;
    if (_detail!.uiConfigs.isNotEmpty) {
      displayConfigs = _detail!.uiConfigs;
    } else {
      final audioAssets = _detail!.assets.where((a) => a.isAudio).toList();
      displayConfigs = [
        UiConfig(
          templateId: 'classic_card',
          data: <String, dynamic>{
            'content': _detail!.rawContent,
            'images': _detail!.assets
                .where((a) => a.isImage)
                .map((a) => a.url)
                .toList(),
            'audioUrl': audioAssets.isNotEmpty ? audioAssets.first.url : null,
            'tags': _detail!.tags,
          },
        ),
      ];
    }

    final shareWidget = Container(
      width: 400,
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Timestamp Header mimicking list view
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, bottom: 12),
            child: Row(
              children: [
                Text(
                  DateFormat('MM/dd HH:mm').format(_detail!.timestamp),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (shouldShowCardAddress(_detail!.address)) ...[
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _detail!.address.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textTertiary,
                              letterSpacing: 0.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Card content scaled to fit
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 390,
                child: Column(
                  children: displayConfigs.map((config) {
                    return NativeCardFactory.build(
                      templateId: config.templateId,
                      data: config.data,
                      title: _detail!.title,
                      status: 'completed',
                      tags: _detail!.tags,
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // Build detail-style widget (long image with full content, images, comments)
    final detailWidget = _buildShareDetailWidget(_detail!);

    await ShareService.shareWidgetAsPoster(
      context,
      shareWidget,
      detailContent: detailWidget,
    );
  }

  /// Builds a long-form detail widget for the "detail style" share image.
  /// Mirrors the real detail page layout: images → title → content+tags →
  /// date/location → related memories → comments (insight as first comment).
  Widget _buildShareDetailWidget(CardDetailModel detail) {
    final imageAssets = detail.assets.where((a) => a.isImage).toList();

    return Container(
      width: 400,
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
      color: AppColors.cardBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Images (same as header media)
          if (imageAssets.isNotEmpty) ...[
            for (final asset in imageAssets) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LocalImage(
                  url: asset.url,
                  fit: BoxFit.cover,
                  width: double.infinity,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],

          const SizedBox(height: 4),

          // 2. Title (same style as detail page)
          if (detail.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                detail.title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.375,
                  letterSpacing: -0.45,
                ),
              ),
            ),

          // 3. Content with inline tags (same as detail page)
          if (detail.rawContent.isNotEmpty || detail.tags.isNotEmpty)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: detail.rawContent,
                    style: const TextStyle(
                      fontSize: 16,
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  if (detail.rawContent.isNotEmpty && detail.tags.isNotEmpty)
                    const TextSpan(text: ' '),
                  ...detail.tags.map((tag) {
                    return TextSpan(
                      text: '#$tag',
                      style: const TextStyle(
                        fontSize: 16,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w400,
                        height: 1.25,
                        letterSpacing: 0,
                      ),
                    );
                  }).expand((span) => [span, const TextSpan(text: ' ')]),
                ],
              ),
            ),

          const SizedBox(height: 16),

          // 4. Date and Location (same as detail page)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                DateFormat('MM-dd').format(detail.timestamp),
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textTertiary),
              ),
              if (shouldShowCardAddress(detail.address)) ...[
                const SizedBox(width: 6),
                Text(
                  detail.address,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 24),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 16),

          // 5. Related Memories (same as detail page)
          if (detail.insight.relatedCards.isNotEmpty) ...[
            _buildShareRelatedMemories(detail.insight.relatedCards),
            const SizedBox(height: 24),
          ],

          // 6. Comments — insight as first comment, then other comments
          //    (mirrors _buildCommentsList logic)
          _buildShareCommentsList(detail),
        ],
      ),
    );
  }

  /// Builds the related memories section for the share detail widget.
  /// Compact vertical list for the long image (horizontal carousel doesn't
  /// work well in a static off-screen capture).
  Widget _buildShareRelatedMemories(List<RelatedCard> cards) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header (same as detail page)
        Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                color: TimelineTheme.colors.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              UserStorage.l10n.relatedMemories,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
                letterSpacing: -0.15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Render related cards as compact list items
        ...cards.take(5).map((card) {
          final hasImage = card.assets.isNotEmpty && card.assets.first.isImage;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (hasImage) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: LocalImage(
                        url: card.assets.first.url,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        card.date,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// Builds the comments list for the share detail widget.
  /// Insight is rendered as the first "pinned" comment (same as detail page).
  Widget _buildShareCommentsList(CardDetailModel detail) {
    final List<Widget> commentWidgets = [];

    // Insight as first comment (same as _buildCommentsList)
    if (_showInsightText && detail.insight.character != null) {
      commentWidgets.add(
        _buildShareSingleComment(
          characterId: detail.insight.characterId,
          avatar: detail.insight.character!.avatar,
          name: detail.insight.character!.name,
          content: detail.insight.text,
          time: DateFormat('MM-dd').format(detail.timestamp),
          isAuthor: true,
        ),
      );
    }

    // Other comments
    for (var comment in detail.insight.comments) {
      final isUser = !comment.isAi;
      final displayUserName =
          _userName.isNotEmpty ? _userName : UserStorage.l10n.commentAuthorUser;
      final commentName = isUser
          ? displayUserName
          : (comment.character?.name ?? UserStorage.l10n.commentAuthorAi);
      commentWidgets.add(
        _buildShareSingleComment(
          characterId: isUser ? 'user' : comment.character?.id,
          avatar: isUser ? _userAvatar : comment.character?.avatar,
          name: commentName,
          content: comment.content,
          time: DateFormat('MM-dd').format(
            DateTime.fromMillisecondsSinceEpoch(comment.timestamp * 1000),
          ),
          isAi: comment.isAi,
          replyToName: comment.replyToName,
        ),
      );
    }

    return Column(
      children: commentWidgets
          .map(
            (w) =>
                Padding(padding: const EdgeInsets.only(bottom: 24), child: w),
          )
          .toList(),
    );
  }

  /// Builds a single comment for the share detail widget.
  /// Static version of _buildSingleComment (no tap handlers, no navigation).
  Widget _buildShareSingleComment({
    String? characterId,
    String? avatar,
    required String name,
    required String content,
    required String time,
    bool isAuthor = false,
    bool isAi = false,
    String? replyToName,
  }) {
    // Avatar logic — same as _buildSingleComment
    Widget avatarWidget;
    final isMemexSystem = (characterId == null || characterId == '0') && !isAi;
    final isUserComment = characterId == 'user';

    if (isUserComment) {
      avatarWidget = CharacterAvatar(
        avatar: avatar,
        name: name,
        size: 36,
        backgroundColor: AppColors.iconBgLight,
      );
    } else if (isMemexSystem || (characterId == null || characterId == '0')) {
      avatarWidget = CircleAvatar(
        radius: 18,
        backgroundColor: AppColors.cardBackground,
        child: ClipOval(
          child: Image.asset(
            'assets/icon.png',
            width: 36,
            height: 36,
            fit: BoxFit.cover,
          ),
        ),
      );
    } else {
      avatarWidget = CharacterAvatar(
        avatar: avatar,
        name: name,
        size: 36,
        backgroundColor: AppColors.iconBgLight,
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        avatarWidget,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Name row with optional reply chain indicator
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 0,
                children: [
                  Text(name, style: AppTextStyles.commentName),
                  if (replyToName != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 14,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    Text(
                      replyToName,
                      style: AppTextStyles.commentName.copyWith(
                        color: AppColors.primary,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              // Use plain Text for share (MarkdownBody may not render well offscreen)
              Text(content, style: AppTextStyles.commentContent),
              const SizedBox(height: 6),
              Text(time, style: AppTextStyles.commentDate),
            ],
          ),
        ),
      ],
    );
  }

  void _showInputModal(String cardId) {
    final replyId = _replyToCommentId;
    final replyName = _replyToCommentName;
    final replyText = _replyToCommentText;
    final replyColor = _replyToCommentColor;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.cardBackground,
          child: _CommentInputWidget(
            cardId: cardId,
            replyToId: replyId,
            replyToName: replyName,
            replyToText: replyText,
            replyToColor: replyColor,
            onCommentPosted: () {
              Navigator.pop(context);
              _fetchDetail();
            },
            autofocus: true,
          ),
        ),
      ),
    ).whenComplete(() {
      // Clear reply state when modal is dismissed
      if (mounted) {
        setState(() {
          _replyToCommentId = null;
          _replyToCommentName = null;
          _replyToCommentText = null;
          _replyToCommentColor = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: AgentLogoLoading()));
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(title: Text(UserStorage.l10n.detail)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_errorMessage!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _fetchDetail,
                child: Text(UserStorage.l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (_detail == null) {
      return Scaffold(
        body: Center(child: Text(UserStorage.l10n.cardDetailNotFound)),
      );
    }

    final detail = _detail!;

    return Scaffold(
      backgroundColor: AppColors.cardBackground,
      body: Column(
        children: [
          // Top Navigation Buttons
          Container(
            color: AppColors.cardBackground,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: UserStorage.l10n.lockBack,
                      onPressed: () => Navigator.pop(context),
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: const Icon(
                        Icons.arrow_back,
                        size: 24,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Row(
                      children: [
                        TimelineCardDetailFavoriteButton(
                          isFavorite: detail.isFavorite,
                          onPressed: _toggleFavorite,
                        ),
                        IconButton(
                          tooltip: UserStorage.l10n.mediaLibraryShare,
                          onPressed: _shareCard,
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: SvgPicture.asset(
                            'assets/icons/btn_share.svg',
                            width: 24,
                            height: 24,
                          ),
                        ),
                        IconButton(
                          tooltip: UserStorage.l10n.navChat,
                          onPressed: _showChatDialog,
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: SvgPicture.asset(
                            'assets/icons/chat_add.svg',
                            width: 22,
                            height: 20,
                          ),
                        ),
                        IconButton(
                          tooltip: UserStorage.l10n.delete,
                          onPressed: _deleteCard,
                          constraints:
                              const BoxConstraints(minWidth: 48, minHeight: 48),
                          icon: SvgPicture.asset(
                            'assets/icons/btn_delete.svg',
                            width: 24,
                            height: 24,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          // 1. Media Area (Assets or Text-as-Image)
                          SliverToBoxAdapter(
                            child: _buildHeaderMedia(context, detail),
                          ),

                          // 2. Content Area
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16.0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 16),
                                  if (detail.status == 'processing') ...[
                                    const CardProcessingBanner(),
                                    const SizedBox(height: 16),
                                  ],
                                  // Title
                                  if (detail.title.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: SelectionArea(
                                        child: Text(
                                          detail.title,
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                            height: 1.375, // 33/24
                                            letterSpacing: -0.45,
                                          ),
                                        ),
                                      ),
                                    ),

                                  TimelineCardDetailTemplateSection(
                                    detail: detail,
                                  ),

                                  TimelineCardDetailBodySection(
                                    detail: detail,
                                    onTagTap: (tag) {
                                      Navigator.pop(context, {
                                        'action': 'filter_tag',
                                        'tag': tag,
                                      });
                                    },
                                  ),

                                  const SizedBox(height: 16),

                                  // Date and Location
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      GestureDetector(
                                        onTap: _openCalendar,
                                        onLongPress: _editTime,
                                        child: Text(
                                          DateFormat(
                                            'MM-dd',
                                          ).format(detail.timestamp),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                      ),
                                      if (shouldShowCardAddress(
                                          detail.address)) ...[
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onLongPress: _editLocation,
                                          child: Text(
                                            detail.address,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppColors.textTertiary,
                                            ),
                                            maxLines: null,
                                            softWrap: true,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),

                                  if (_cardTasksViewModel case final tasks?)
                                    ListenableBuilder(
                                      listenable: tasks,
                                      builder: (context, _) => tasks.phase ==
                                                  CardTasksPhase.selecting ||
                                              tasks.phase ==
                                                  CardTasksPhase.added
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                top: 22,
                                              ),
                                              child: CardTasksSection(
                                                viewModel: tasks,
                                                onOpenTodo: () => context
                                                    .push(AppRoutes.todo),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),

                                  const SizedBox(height: 24),
                                  const Divider(
                                    height: 1,
                                    color: AppColors.divider,
                                  ),
                                  const SizedBox(height: 16),

                                  // Related Records
                                  // Related Records Bar Removed

                                  // Comments Area
                                  // Related Records Trigger (replacing comments count)
                                  // AI Related Memories Section
                                  if (detail
                                      .insight.relatedCards.isNotEmpty) ...[
                                    _buildRelatedMemoriesSection(
                                      context,
                                      detail.insight.relatedCards,
                                    ),
                                    const SizedBox(height: 24),
                                  ],
                                  const SizedBox(height: 16),

                                  // Display Comments
                                  _buildCommentsList(detail),
                                  ThreadDocumentsSection(
                                    router: _memexRouter,
                                    cardId: widget.cardId,
                                    refresh: _docsRefresh,
                                  ),

                                  const SizedBox(
                                    height: 100,
                                  ), // Bottom padding for fixed bar
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                _buildBottomBar(detail),
                if (_showDemoHint)
                  Positioned(
                    bottom: 88,
                    left: 16,
                    right: 16,
                    child: _buildDemoHintBanner(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDemoHintBanner() {
    return Material(
      key: const ValueKey('demo_detail_hint'),
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE0E7FF)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.auto_awesome,
                size: 16,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                UserStorage.l10n.demoDetailHint,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _showDemoHint = false),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderMedia(BuildContext context, CardDetailModel detail) {
    if (detail.assets.isNotEmpty) {
      final screenHeight = MediaQuery.of(context).size.height;
      final topPadding = MediaQuery.of(context).padding.top;
      final containerWidth = MediaQuery.of(context).size.width -
          32; // minus horizontal padding 16*2
      // Max: screen - status bar - nav bar(52) - bottom input bar(76) - title area(~60)
      final maxHeight = screenHeight - topPadding - 52 - 76 - 60;
      // Calculate height from first image aspect ratio
      final double imageHeight;
      if (_firstImageAspectRatio != null && _firstImageAspectRatio! > 0) {
        final naturalHeight = containerWidth / _firstImageAspectRatio!;
        imageHeight = naturalHeight.clamp(150.0, maxHeight);
      } else {
        imageHeight = (screenHeight * 0.55).clamp(150.0, maxHeight);
      }

      // Asset Gallery
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            SizedBox(
              height: imageHeight,
              child: GestureDetector(
                onTap: _showFullScreenGallery,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: PageView.builder(
                    itemCount: detail.assets.length,
                    onPageChanged: (index) {
                      setState(() => _currentAssetIndex = index);
                    },
                    itemBuilder: (context, index) {
                      final asset = detail.assets[index];
                      if (asset.isImage) {
                        return Container(
                          color: AppColors.background,
                          child: LocalImage(
                            url: asset.url,
                            fit: BoxFit.contain,
                          ),
                        );
                      } else if (asset.isAudio) {
                        return Container(
                          color: AppColors.textPrimary,
                          child: Center(
                            child: AudioPlayerWidget(url: asset.url),
                          ),
                        );
                      } else {
                        return const SizedBox.shrink();
                      }
                    },
                  ),
                ),
              ),
            ),
            if (detail.assets.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(detail.assets.length, (index) {
                    final isSelected = _currentAssetIndex == index;
                    return Container(
                      width: isSelected ? 7 : 5,
                      height: isSelected ? 7 : 5,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textTertiary,
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      );
    } else {
      // No assets — skip the large header, content area handles everything
      return const SizedBox.shrink();
    }
  }

  /// Comment thread as a chat: the pinned insight first, then the replies in
  /// order, with day separators and grouped messages.
  Widget _buildCommentsList(CardDetailModel detail) {
    final insight = detail.insight;
    final persona = insight.character;
    final pinned = _showInsightText && persona != null
        ? Comment(
            id: _insightCommentId,
            content: insight.text,
            isAi: true,
            timestamp: detail.timestamp.millisecondsSinceEpoch ~/ 1000,
            character: persona,
          )
        : null;
    final entries = buildCommentThreadEntries(
      insight.comments,
      pinned: pinned,
      aiFallbackName: UserStorage.l10n.commentAuthorAi,
      youLabel: UserStorage.l10n.commentReplyToYou,
    );

    final rows = <Widget>[];
    if (pinned != null && persona != null) {
      rows.add(_buildCommentDateChip(detail.timestamp));
      rows.add(
        KeyedSubtree(
          key: _commentKey(pinned.id),
          child: CommentChatBubble(
            isUser: false,
            content: insight.text,
            time: detail.timestamp,
            authorName: persona.name,
            characterId: insight.characterId,
            avatar: _buildPersonaAvatar(
              characterId: insight.characterId,
              avatar: persona.avatar,
              name: persona.name,
            ),
            flashSignal: _flashSignals[pinned.id] ?? 0,
          ),
        ),
      );
    }
    for (final entry in entries) {
      rows.add(switch (entry) {
        CommentDateEntry(:final day) => _buildCommentDateChip(day),
        CommentMessageEntry message => _buildCommentMessage(detail, message),
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildCommentDateChip(DateTime day) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: CommentDateChip(
        label: DateFormat.MMMMd(UserStorage.l10n.localeName).format(day),
      ),
    );
  }

  Widget _buildCommentMessage(
    CardDetailModel detail,
    CommentMessageEntry entry,
  ) {
    final comment = entry.comment;
    final persona = comment.character;
    final isUser = entry.isUser;
    final authorName = isUser
        ? (_userName.isNotEmpty
            ? _userName
            : UserStorage.l10n.commentAuthorUser)
        : (persona?.name ?? UserStorage.l10n.commentAuthorAi);
    final todoProposal = comment.todoProposal;
    return Padding(
      key: _commentKey(comment.id),
      padding: EdgeInsets.only(top: entry.showHeader ? 10 : 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CommentChatBubble(
            isUser: isUser,
            content: comment.content,
            time: DateTime.fromMillisecondsSinceEpoch(comment.timestamp * 1000),
            authorName: isUser ? null : authorName,
            characterId: persona?.id,
            avatar: isUser || !entry.showHeader
                ? null
                : _buildPersonaAvatar(
                    characterId: persona?.id,
                    avatar: persona?.avatar,
                    name: authorName,
                  ),
            showHeader: entry.showHeader,
            quote: entry.quote,
            onQuoteTap: _jumpToComment,
            onReply: () => _startReply(
              cardId: detail.id,
              commentId: comment.id,
              name: authorName,
              text: comment.content,
              color: commentAuthorColor(
                isUser: isUser,
                characterId: persona?.id,
              ),
            ),
            replyLabel: UserStorage.l10n.reply,
            animateIn: _newCommentIds.contains(comment.id),
            flashSignal: _flashSignals[comment.id] ?? 0,
          ),
          if (todoProposal != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 38, top: 8),
              child: TodoProposalCard(
                key: ValueKey('comment_todo_${todoProposal.id}'),
                proposal: todoProposal,
                viewModel: _todoProposalViewModel,
              ),
            ),
        ],
      ),
    );
  }

  GlobalKey _commentKey(String id) =>
      _commentKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'comment_$id'));

  void _startReply({
    required String cardId,
    required String commentId,
    required String name,
    required String text,
    required Color color,
  }) {
    setState(() {
      _replyToCommentId = commentId;
      _replyToCommentName = name;
      _replyToCommentText = text;
      _replyToCommentColor = color;
    });
    _showInputModal(cardId);
  }

  /// Scrolls to a quoted message and flashes it. A missing target does nothing.
  Future<void> _jumpToComment(String id) async {
    final target = _commentKeys[id]?.currentContext;
    if (target == null) return;
    final reduce = MediaQuery.disableAnimationsOf(target);
    await Scrollable.ensureVisible(
      target,
      alignment: 0.3,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 350),
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
    if (!mounted) return;
    setState(() {
      _flashSignals[id] = (_flashSignals[id] ?? 0) + 1;
    });
  }

  /// Persona avatar, 30dp. A system comment (no character id) shows the Memex
  /// logo; tapping a persona avatar opens its chat.
  Widget _buildPersonaAvatar({
    String? characterId,
    String? avatar,
    required String name,
  }) {
    if (characterId == null || characterId == '0') {
      return CircleAvatar(
        radius: 15,
        backgroundColor: AppColors.cardBackground,
        child: ClipOval(
          child: Image.asset(
            'assets/icon.png',
            width: 30,
            height: 30,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () {
        final viewModel = PersonaChatViewModel(
          router: _memexRouter,
          initialCharacterId: characterId,
        );
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PersonaChatScreen(viewModel: viewModel),
          ),
        );
      },
      child: CharacterAvatar(
        avatar: avatar,
        name: name,
        size: 30,
        backgroundColor: AppColors.iconBgLight,
      ),
    );
  }

  Widget _buildBottomBar(CardDetailModel detail) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          16,
          8,
          16,
          32,
        ), // Safe area handled by bottom padding
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          border: Border(
            top: BorderSide(
              color: AppColors.textTertiary.withValues(alpha: 0.2),
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => _showInputModal(detail.id),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: AppColors.textTertiary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        UserStorage.l10n.saySomething,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRelatedMemoriesSection(
    BuildContext context,
    List<RelatedCard> cards,
  ) {
    if (cards.isEmpty) return const SizedBox.shrink();

    // Calculate how many cards fit on screen
    // card width 170 + separator 12, horizontal padding 20 each side
    final screenWidth = MediaQuery.of(context).size.width;
    final availableWidth = screenWidth - 40; // minus left+right padding
    final visibleCount = (availableWidth + 12) ~/
        (170 + 12); // +12 because last card has no separator
    final hasOverflow = cards.length > visibleCount;

    return Container(
      width: double.infinity,
      color: TimelineTheme.colors.backgroundSecondary,
      padding: const EdgeInsets.only(top: 24, bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 16,
                  decoration: BoxDecoration(
                    color: TimelineTheme.colors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  UserStorage.l10n.relatedMemories,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                    letterSpacing: -0.15,
                  ),
                ),
                const Spacer(),
                if (hasOverflow)
                  GestureDetector(
                    onTap: () => _showRelatedCards(context, cards),
                    child: Row(
                      children: [
                        Text(
                          UserStorage.l10n.viewMore,
                          style: TimelineTheme.typography.label.copyWith(
                            color: TimelineTheme.colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward,
                          size: 14,
                          color: TimelineTheme.colors.textSecondary,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Horizontal Vertical-Poster Carousel
          SizedBox(
            height: 270,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: cards.length,
              separatorBuilder: (context, index) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final card = cards[index];
                return _buildRichRelatedCardItem(context, card);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRichRelatedCardItem(BuildContext context, RelatedCard card) {
    final hasImage = card.assets.isNotEmpty && card.assets.first.isImage;

    return Container(
      width: 170,
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(
          color: TimelineTheme.colors.textTertiary.withValues(alpha: 0.05),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => TimelineCardDetailScreen(cardId: card.id),
              ),
            );
          },
          child: hasImage
              ? _buildImageRelatedCard(card)
              : _buildTextRelatedCard(card),
        ),
      ),
    );
  }

  /// Related card with image: image top + compact title/date bottom
  Widget _buildImageRelatedCard(RelatedCard card) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: TimelineTheme.colors.backgroundSecondary,
              image: DecorationImage(
                image: LocalImage.provider(card.assets.first.url),
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        Container(
          height: 85,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                card.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TimelineTheme.typography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
              Row(
                children: [
                  if (card.rawContent.isNotEmpty)
                    Expanded(
                      child: Text(
                        card.rawContent,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TimelineTheme.typography.small.copyWith(
                          color: TimelineTheme.colors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (card.rawContent.isNotEmpty) const SizedBox(width: 4),
                  Text(
                    card.date.substring(5),
                    style: TimelineTheme.typography.small.copyWith(
                      color: TimelineTheme.colors.textTertiary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Text-only related card: same layout as image card, top area shows text content instead of image
  Widget _buildTextRelatedCard(RelatedCard card) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top area: text content replacing image, with quote decorations
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: AppColors.background,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Opening quote
                const Text(
                  '\u275D',
                  style: TextStyle(
                    fontSize: 36,
                    color: Color(0x0A334155),
                    height: 1,
                  ),
                ),
                // Text content, vertically centered in remaining space
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const style = TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                        height: 1.6,
                      );
                      final tp = TextPainter(
                        text: const TextSpan(text: 'A', style: style),
                        textDirection: ui.TextDirection.ltr,
                      )..layout();
                      final maxLines = (constraints.maxHeight / tp.height)
                          .floor()
                          .clamp(1, 999);
                      return Center(
                        child: Text(
                          card.rawContent,
                          maxLines: maxLines,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      );
                    },
                  ),
                ),
                // Closing quote
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '\u275E',
                    style: TextStyle(
                      fontSize: 36,
                      color: Color(0x0A334155),
                      height: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Bottom area: same structure as image card, rawContent already shown above
        Container(
          height: 85,
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                card.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TimelineTheme.typography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
              Row(
                children: [
                  Text(
                    card.date.substring(5),
                    style: TimelineTheme.typography.small.copyWith(
                      color: TimelineTheme.colors.textTertiary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showRelatedCards(BuildContext context, List<RelatedCard> cards) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: const BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Center(
                child: Text(
                  UserStorage.l10n.relatedRecords,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: cards.length,
                itemBuilder: (context, index) {
                  final card = cards[index];
                  return InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              TimelineCardDetailScreen(cardId: card.id),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  card.title,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  card.date,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: AppColors.divider,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TimelineCardDetailTemplateSection extends StatelessWidget {
  const TimelineCardDetailTemplateSection({
    super.key,
    required this.detail,
  });

  final CardDetailModel detail;

  @override
  Widget build(BuildContext context) {
    final hasHeroImage = detail.assets.any((a) => a.isImage);
    final configs = detail.uiConfigs
        .where((config) =>
            config.templateId != 'classic_card' &&
            config.templateId != 'audio_card' &&
            !(hasHeroImage && config.templateId == 'snapshot'))
        .toList(growable: false);
    if (configs.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final config in configs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: IgnorePointer(
              child: NativeCardFactory.build(
                templateId: config.templateId,
                data: _withoutRepeatedTitle(config.data, detail.title),
                title: detail.title,
                status: detail.status,
                overrideTitle: false,
              ),
            ),
          ),
      ],
    );
  }
}

/// The detail header already shows the card title; a saved template whose own
/// title is the same text would print it a second time right below.
Map<String, dynamic> _withoutRepeatedTitle(
  Map<String, dynamic> data,
  String cardTitle,
) {
  final saved = data['title'];
  if (saved is! String || saved.trim() != cardTitle.trim()) return data;
  return {...data}..remove('title');
}

class TimelineCardDetailBodySection extends StatelessWidget {
  const TimelineCardDetailBodySection({
    super.key,
    required this.detail,
    this.onTagTap,
  });

  final CardDetailModel detail;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    if (detail.rawContent.isEmpty && detail.tags.isEmpty) {
      return const SizedBox.shrink();
    }

    return SelectionArea(
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: detail.rawContent,
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
            if (detail.rawContent.isNotEmpty && detail.tags.isNotEmpty)
              const TextSpan(text: ' '),
            ...detail.tags.map((tag) {
              return TextSpan(
                text: '#$tag',
                style: const TextStyle(
                  fontSize: 16,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w400,
                  height: 1.25,
                  letterSpacing: 0,
                ),
                recognizer: onTagTap == null
                    ? null
                    : (TapGestureRecognizer()..onTap = () => onTagTap!(tag)),
              );
            }).expand(
              (span) => [
                span,
                const TextSpan(text: ' '),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FullScreenGallery extends StatefulWidget {
  final List<AssetData> assets;
  final int initialIndex;

  const _FullScreenGallery({required this.assets, required this.initialIndex});

  @override
  State<_FullScreenGallery> createState() => _FullScreenGalleryState();
}

class _FullScreenGalleryState extends State<_FullScreenGallery> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            scrollPhysics: const BouncingScrollPhysics(),
            builder: (BuildContext context, int index) {
              final asset = widget.assets[index];
              if (asset.isImage) {
                return PhotoViewGalleryPageOptions(
                  imageProvider: LocalImage.provider(asset.url),
                  initialScale: PhotoViewComputedScale.contained,
                  heroAttributes: PhotoViewHeroAttributes(tag: asset.url),
                );
              } else {
                return PhotoViewGalleryPageOptions.customChild(
                  child: Container(
                    color: Colors.black,
                    child: Center(child: AudioPlayerWidget(url: asset.url)),
                  ),
                  initialScale: PhotoViewComputedScale.contained,
                  heroAttributes: PhotoViewHeroAttributes(tag: asset.url),
                );
              }
            },
            itemCount: widget.assets.length,
            loadingBuilder: (context, event) => const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
            pageController: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
          ),
          PositionedDirectional(
            top: 50,
            start: 16,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 24),
              ),
            ),
          ),
          if (widget.assets.length > 1)
            Positioned(
              top: 50,
              right: 0,
              left: 0,
              child: Center(
                child: Text(
                  '${_currentIndex + 1}/${widget.assets.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommentInputWidget extends StatefulWidget {
  final String cardId;
  final VoidCallback onCommentPosted;
  final bool autofocus;
  final String? replyToId;
  final String? replyToName;
  final String? replyToText;
  final Color? replyToColor;

  const _CommentInputWidget({
    required this.cardId,
    required this.onCommentPosted,
    this.autofocus = false,
    this.replyToId,
    this.replyToName,
    this.replyToText,
    this.replyToColor,
  });

  @override
  State<_CommentInputWidget> createState() => _CommentInputWidgetState();
}

class _CommentInputWidgetState extends State<_CommentInputWidget> {
  final TextEditingController _controller = TextEditingController();
  bool _isPosting = false;
  // Kept here so the preview's X can clear the reply while the sheet is open.
  late String? _replyToId = widget.replyToId;
  late String? _replyToName = widget.replyToName;
  late String? _replyToText = widget.replyToText;
  late Color? _replyToColor = widget.replyToColor;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _cancelReply() {
    setState(() {
      _replyToId = null;
      _replyToName = null;
      _replyToText = null;
      _replyToColor = null;
    });
  }

  Future<void> _postComment() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _isPosting) return;

    var wantsDocument = false;
    if (looksLikeDocumentRequest(content)) {
      final answer = await askCreateFromText(context);
      if (answer == null || !mounted) return;
      wantsDocument = answer;
    }

    setState(() {
      _isPosting = true;
    });

    try {
      final memexRouter = MemexRouter();
      await memexRouter.postComment(
        widget.cardId,
        content,
        replyToId: _replyToId,
      );

      _controller.clear();
      if (wantsDocument) {
        final queued = await memexRouter.requestThreadDocument(
          cardId: widget.cardId,
          instruction: content,
        );
        if (queued.isOk && mounted) {
          ToastHelper.showSuccess(context, UserStorage.l10n.threadDocPreparing);
        }
      }
      widget.onCommentPosted();

      if (mounted) {
        ToastHelper.showSuccess(context, UserStorage.l10n.replySent);
      }
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, e);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPosting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final replyName = _replyToName;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (replyName != null)
          CommentReplyPreview(
            title: UserStorage.l10n.commentReplyingTo(replyName),
            excerpt: _replyToText,
            color: _replyToColor ?? AppColors.primary,
            cancelLabel: UserStorage.l10n.commentCancelReply,
            onCancel: _cancelReply,
          ),
        // Input field
        Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(
              replyName != null ? 0 : 20,
            ),
            border: replyName != null
                ? null
                : Border.all(
                    color: AppColors.primary.withValues(alpha: 0.0),
                    width: 1.5,
                  ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: widget.autofocus,
                  decoration: InputDecoration(
                    hintText: replyName != null
                        ? UserStorage.l10n.replyTo(replyName)
                        : UserStorage.l10n.saySomething,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    hintStyle: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 14,
                    ),
                  ),
                  style: const TextStyle(
                      fontSize: 14, color: AppColors.textPrimary),
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _postComment(),
                ),
              ),
              IconButton(
                tooltip: UserStorage.l10n.sendLabel,
                icon: _isPosting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.primary,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                onPressed: _isPosting ? null : _postComment,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class CardProcessingBanner extends StatelessWidget {
  const CardProcessingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          const AgentLogoLoading(size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              UserStorage.l10n.processingStatus,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TimelineCardDetailFavoriteButton extends StatelessWidget {
  const TimelineCardDetailFavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
  });

  final bool isFavorite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isFavorite,
      child: IconButton(
        key: const ValueKey('card-detail-favorite-button'),
        tooltip: isFavorite
            ? UserStorage.l10n.removeFromFavorites
            : UserStorage.l10n.addToFavorites,
        onPressed: onPressed,
        constraints: const BoxConstraints(
          minWidth: 48,
          minHeight: 48,
        ),
        icon: Icon(
          isFavorite ? Icons.bookmark : Icons.bookmark_border,
          size: 24,
          color: isFavorite ? AppColors.primary : AppColors.textPrimary,
        ),
      ),
    );
  }
}
