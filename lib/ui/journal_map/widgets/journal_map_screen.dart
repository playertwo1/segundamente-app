import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/journal_map/view_models/journal_map_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

/// Interactive map screen displaying all geotagged journal entries as pins.
class JournalMapScreen extends StatefulWidget {
  const JournalMapScreen({
    super.key,
    required this.viewModel,
    this.tileProvider,
    this.onOpenCard,
  });

  final JournalMapViewModel viewModel;

  /// Optional tile provider override for deterministic offline widget tests.
  final TileProvider? tileProvider;

  /// Optional navigation callback override; defaults to pushing `/card/:id`.
  final ValueChanged<JournalMapEntry>? onOpenCard;

  @override
  State<JournalMapScreen> createState() => _JournalMapScreenState();
}

class _JournalMapScreenState extends State<JournalMapScreen> {
  static const LatLng _fallbackCenter = LatLng(-23.5505, -46.6333);
  static const double _fallbackZoom = 4.0;
  static const double _singlePinZoom = 14.0;
  static const Duration _tileErrorDebounceDuration =
      Duration(milliseconds: 200);

  late final MapController _mapController;
  bool _mapReady = false;
  bool _hasFittedInitialBounds = false;
  bool _wasLoading = false;
  Timer? _tileErrorDebounceTimer;
  bool _hasTileLoadError = false;
  bool _offlineNoticeDismissed = false;

  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? UserStorage.l10n;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _wasLoading = widget.viewModel.isLoading;
    widget.viewModel.addListener(_onViewModelChanged);
    if (!widget.viewModel.hasLoaded && !widget.viewModel.isLoading) {
      widget.viewModel.load();
    }
  }

  @override
  void dispose() {
    _tileErrorDebounceTimer?.cancel();
    widget.viewModel.removeListener(_onViewModelChanged);
    widget.viewModel.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onViewModelChanged() {
    if (!mounted) return;
    final vm = widget.viewModel;
    final reloadSucceeded =
        _wasLoading && !vm.isLoading && vm.hasLoaded && vm.errorMessage == null;
    _wasLoading = vm.isLoading;

    if (reloadSucceeded &&
        (_hasTileLoadError ||
            _offlineNoticeDismissed ||
            (_tileErrorDebounceTimer?.isActive ?? false))) {
      _tileErrorDebounceTimer?.cancel();
      _tileErrorDebounceTimer = null;
      setState(() {
        _hasTileLoadError = false;
        _offlineNoticeDismissed = false;
      });
    }

    if (_mapReady && !_hasFittedInitialBounds && vm.pinGroups.isNotEmpty) {
      _hasFittedInitialBounds = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _fitCameraToGroups(widget.viewModel.pinGroups);
        }
      });
    }
  }

  void _handleTileLoadError(
    TileImage tile,
    Object error,
    StackTrace? stackTrace,
  ) {
    if (!mounted || _hasTileLoadError || _offlineNoticeDismissed) return;
    if (_tileErrorDebounceTimer?.isActive ?? false) return;
    _tileErrorDebounceTimer = Timer(_tileErrorDebounceDuration, () {
      if (!mounted || _hasTileLoadError || _offlineNoticeDismissed) return;
      setState(() {
        _hasTileLoadError = true;
      });
    });
  }

  void _dismissOfflineNotice() {
    _tileErrorDebounceTimer?.cancel();
    _tileErrorDebounceTimer = null;
    if (!_offlineNoticeDismissed) {
      setState(() {
        _offlineNoticeDismissed = true;
      });
    }
  }

  void _onMapReady() {
    _mapReady = true;
    final groups = widget.viewModel.pinGroups;
    if (groups.isNotEmpty && !_hasFittedInitialBounds) {
      _hasFittedInitialBounds = true;
      _fitCameraToGroups(groups);
    }
  }

  void _fitCameraToGroups(List<JournalMapPinGroup> groups) {
    if (!_mapReady || groups.isEmpty) return;

    if (groups.length == 1) {
      final only = groups.first;
      _mapController.move(
          LatLng(only.latitude, only.longitude), _singlePinZoom);
      return;
    }

    final points = groups
        .map((g) => LatLng(g.latitude, g.longitude))
        .toList(growable: false);
    final bounds = LatLngBounds.fromPoints(points);
    if (bounds.north == bounds.south && bounds.east == bounds.west) {
      _mapController.move(points.first, _singlePinZoom);
      return;
    }

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(64),
        maxZoom: 16,
      ),
    );
  }

  void _openCard(JournalMapEntry entry) {
    final handler = widget.onOpenCard;
    if (handler != null) {
      handler(entry);
      return;
    }
    context.push('${AppRoutes.timelineCardDetail}/${entry.id}');
  }

  Future<void> _openGroupSheet(JournalMapPinGroup group) async {
    widget.viewModel.selectGroup(group.groupKey);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return _LocationEntriesSheet(
          group: group,
          onSelectEntry: (entry) {
            Navigator.of(sheetContext).pop();
            _openCard(entry);
          },
        );
      },
    );
    if (mounted) {
      widget.viewModel.selectGroup(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final l10n = _l10n;
        final vm = widget.viewModel;
        final groups = vm.pinGroups;
        final showErrorBanner = vm.hasLoaded && vm.errorMessage != null;
        final showOfflineNotice = _hasTileLoadError && !_offlineNoticeDismissed;

        final initialCenter = groups.isNotEmpty
            ? LatLng(groups.first.latitude, groups.first.longitude)
            : _fallbackCenter;
        final initialZoom = groups.isNotEmpty ? _singlePinZoom : _fallbackZoom;
        final initialCameraFit = groups.length > 1
            ? CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(
                  groups
                      .map((g) => LatLng(g.latitude, g.longitude))
                      .toList(growable: false),
                ),
                padding: const EdgeInsets.all(64),
                maxZoom: 16,
              )
            : null;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            surfaceTintColor: AppColors.background,
            elevation: 0,
            leading: const AppBackButton(),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.journalMapTitle,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (vm.hasLoaded && groups.isNotEmpty)
                  Text(
                    l10n.journalMapPlacesSummary(
                      vm.entries.length,
                      groups.length,
                    ),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
            actions: [
              if (groups.isNotEmpty)
                IconButton(
                  tooltip: l10n.journalMapFitAllTooltip,
                  onPressed: () => _fitCameraToGroups(groups),
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: const Icon(
                    Icons.fit_screen_outlined,
                    color: AppColors.textPrimary,
                  ),
                ),
              IconButton(
                key: const ValueKey('journal_map_refresh_button'),
                tooltip: l10n.journalMapRefreshTooltip,
                onPressed: vm.isLoading ? null : vm.load,
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                icon: vm.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(
                        Icons.refresh,
                        color: AppColors.textPrimary,
                      ),
              ),
            ],
          ),
          body: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  backgroundColor: AppColors.background,
                  initialCenter: initialCenter,
                  initialZoom: initialZoom,
                  initialCameraFit: initialCameraFit,
                  onMapReady: _onMapReady,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.memexlab.memex',
                    tileProvider: widget.tileProvider,
                    errorTileCallback: _handleTileLoadError,
                  ),
                  if (groups.isNotEmpty)
                    MarkerLayer(
                      markers: groups
                          .map(
                            (group) => Marker(
                              point: LatLng(group.latitude, group.longitude),
                              width: 56,
                              height: 56,
                              alignment: Alignment.center,
                              child: _MapPinMarker(
                                group: group,
                                selected: vm.selectedGroupKey == group.groupKey,
                                onTap: () => _openGroupSheet(group),
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
                ],
              ),
              if (vm.isLoading && vm.hasLoaded)
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    key: ValueKey('journal_map_reload_progress'),
                    minHeight: 3,
                    color: AppColors.primary,
                    backgroundColor: AppColors.surface,
                  ),
                ),
              if (vm.isLoading && !vm.hasLoaded)
                const Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.all(Radius.circular(14)),
                      border: Border.fromBorderSide(
                        BorderSide(color: AppColors.divider),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: AgentLogoLoading(),
                    ),
                  ),
                ),
              if (showErrorBanner || showOfflineNotice)
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (showErrorBanner)
                        _MapErrorBanner(
                          message: l10n.journalMapLoadError,
                          retryLabel: l10n.retry,
                          onRetry: vm.load,
                        ),
                      if (showErrorBanner && showOfflineNotice)
                        const SizedBox(height: 8),
                      if (showOfflineNotice)
                        Align(
                          alignment: Alignment.topCenter,
                          child: _OfflineTilesNotice(
                            message: l10n.journalMapOfflineTilesNotice,
                            dismissTooltip: l10n.close,
                            onDismiss: _dismissOfflineNotice,
                          ),
                        ),
                    ],
                  ),
                ),
              if (vm.hasLoaded && vm.errorMessage == null && groups.isEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: SafeArea(
                    top: false,
                    child: _MapEmptyStateBanner(
                      title: l10n.journalMapEmptyTitle,
                      description: l10n.journalMapEmptyDescription,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MapPinMarker extends StatelessWidget {
  const _MapPinMarker({
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final JournalMapPinGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final placeLabel = group.placeName.isNotEmpty
        ? group.placeName
        : l10n.journalMapUnknownPlace;
    final badgeText = group.count > 99 ? '99+' : '${group.count}';
    final isGrouped = group.count > 1;

    return Semantics(
      button: true,
      selected: selected,
      label: l10n.journalMapPinSemanticLabel(placeLabel, group.count),
      child: GestureDetector(
        key: ValueKey('journal_map_pin_${group.groupKey}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.symmetric(
              horizontal: isGrouped ? 8 : 0,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.textPrimary : AppColors.background,
                width: selected ? 2.5 : 2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.location_on,
                  size: 18,
                  color: AppColors.onPrimary,
                ),
                if (isGrouped) ...[
                  const SizedBox(width: 2),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          color: AppColors.onPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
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
  }
}

class _MapEmptyStateBanner extends StatelessWidget {
  const _MapEmptyStateBanner({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.location_on_outlined,
              size: 22,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MapErrorBanner extends StatelessWidget {
  const _MapErrorBanner({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.dangerBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            size: 20,
            color: AppColors.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size(48, 48),
            ),
            child: Text(retryLabel),
          ),
        ],
      ),
    );
  }
}

class _OfflineTilesNotice extends StatelessWidget {
  const _OfflineTilesNotice({
    required this.message,
    required this.dismissTooltip,
    required this.onDismiss,
  });

  final String message;
  final String dismissTooltip;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('journal_map_offline_notice'),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: AppColors.warningSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.warningBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 16,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('journal_map_offline_notice_dismiss'),
              tooltip: dismissTooltip,
              onPressed: onDismiss,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(
                minWidth: 36,
                minHeight: 36,
              ),
              icon: const Icon(
                Icons.close,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationEntriesSheet extends StatelessWidget {
  const _LocationEntriesSheet({
    required this.group,
    required this.onSelectEntry,
  });

  final JournalMapPinGroup group;
  final ValueChanged<JournalMapEntry> onSelectEntry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    final locale = Localizations.maybeLocaleOf(context)?.toLanguageTag();
    final placeTitle = group.placeName.isNotEmpty
        ? group.placeName
        : l10n.journalMapUnknownPlace;
    final coordinatesSubtitle =
        '${group.latitude.toStringAsFixed(4)}, ${group.longitude.toStringAsFixed(4)}';
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.45;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        placeTitle,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        group.placeName.isNotEmpty
                            ? l10n.journalMapEntriesCount(group.count)
                            : '${l10n.journalMapEntriesCount(group.count)} · $coordinatesSubtitle',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: AppColors.divider, height: 1, thickness: 1),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxListHeight),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: group.entries.length,
              separatorBuilder: (_, __) => const Divider(
                color: AppColors.divider,
                height: 1,
                indent: 20,
                endIndent: 20,
              ),
              itemBuilder: (context, index) {
                final entry = group.entries[index];
                final title = entry.title.isNotEmpty
                    ? entry.title
                    : l10n.journalMapUntitledEntry;
                final dateText = _formatTimestamp(entry.timestamp, locale);

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  minTileHeight: 56,
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        dateText,
                        style: const TextStyle(
                          color: AppColors.textTertiary,
                          fontSize: 13,
                        ),
                      ),
                      if (entry.preview != null &&
                          entry.preview!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          entry.preview!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: AppColors.textTertiary,
                    size: 20,
                  ),
                  onTap: () => onSelectEntry(entry),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(int unixSeconds, String? locale) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
    return DateFormat.yMMMd(locale).add_Hm().format(dt);
  }
}
