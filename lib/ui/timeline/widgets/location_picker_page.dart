import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:logging/logging.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

class LocationPickerResult {
  final LatLng point;
  final String? name;
  final String? address;

  LocationPickerResult({
    required this.point,
    this.name,
    this.address,
  });
}

enum _LocationSearchState {
  idle,
  loading,
  results,
  empty,
  error,
}

class _LocationSuggestion {
  final String name;
  final String subtitle;
  final LatLng point;

  const _LocationSuggestion({
    required this.name,
    required this.subtitle,
    required this.point,
  });
}

class LocationPickerPage extends StatefulWidget {
  final LatLng? initialPoint;
  final String? initialName;
  final http.Client? httpClient;
  final TileProvider? tileProvider;

  const LocationPickerPage({
    super.key,
    this.initialPoint,
    this.initialName,
    this.httpClient,
    this.tileProvider,
  });

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  final Logger _logger = getLogger('LocationPickerPage');
  late final MapController _mapController;
  late LatLng _currentCenter;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<_LocationSuggestion> _suggestions = const [];
  _LocationSearchState _searchState = _LocationSearchState.idle;
  bool _showSuggestions = false;
  Timer? _debounceTimer;
  int _searchRequestId = 0;
  String _lastSearchQuery = '';

  AppLocalizations get _l10n =>
      AppLocalizations.of(context) ?? UserStorage.l10n;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _currentCenter =
        widget.initialPoint ?? const LatLng(-23.5505, -46.6333); // São Paulo

    _setSearchTextProgrammatically(widget.initialName ?? '');
    _searchFocusNode.addListener(_onSearchFocusChanged);

    // If no initial point but has name, try to auto-locate once without opening
    // the suggestion overlay.
    if (widget.initialPoint == null &&
        widget.initialName != null &&
        widget.initialName!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _autoSearchAndLocate(widget.initialName!.trim());
        }
      });
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _mapController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _setSearchTextProgrammatically(String text) {
    _searchController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onSearchQueryChanged(String rawValue) {
    _debounceTimer?.cancel();

    final query = rawValue.trim();
    if (query.isEmpty) {
      _searchRequestId++;
      _lastSearchQuery = '';
      setState(() {
        _suggestions = const [];
        _searchState = _LocationSearchState.idle;
        _showSuggestions = false;
      });
      return;
    }

    setState(() {});
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _searchLocations(query);
    });
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _searchRequestId++;
    _lastSearchQuery = '';
    _setSearchTextProgrammatically('');
    setState(() {
      _suggestions = const [];
      _searchState = _LocationSearchState.idle;
      _showSuggestions = false;
    });
  }

  void _retrySearch() {
    final query = _searchController.text.trim().isNotEmpty
        ? _searchController.text.trim()
        : _lastSearchQuery;
    if (query.isEmpty) return;
    _debounceTimer?.cancel();
    _searchLocations(query);
  }

  Future<void> _searchLocations(
    String query, {
    bool showOverlay = true,
  }) async {
    final requestId = ++_searchRequestId;
    _lastSearchQuery = query;

    if (showOverlay && mounted) {
      setState(() {
        _searchState = _LocationSearchState.loading;
        _showSuggestions = true;
      });
    }

    try {
      // OpenStreetMap Nominatim search API (free, no API key required)
      final uri = Uri.parse('https://nominatim.openstreetmap.org/search')
          .replace(queryParameters: {
        'q': query,
        'format': 'json',
        'limit': '10',
        'accept-language': UserStorage.localeNotifier.value.languageCode,
      });

      const headers = {'User-Agent': 'memex_app'};
      final response = widget.httpClient != null
          ? await widget.httpClient!.get(uri, headers: headers)
          : await http.get(uri, headers: headers);

      if (!mounted || requestId != _searchRequestId) {
        return;
      }

      if (response.statusCode == 200) {
        final decoded = json.decode(response.body);
        if (decoded is! List) {
          setState(() {
            _suggestions = const [];
            _searchState = _LocationSearchState.error;
            _showSuggestions = showOverlay;
          });
          return;
        }

        final validResults = <_LocationSuggestion>[];
        for (final item in decoded) {
          if (item is! Map) continue;
          final lat = double.tryParse(item['lat']?.toString() ?? '');
          final lon = double.tryParse(item['lon']?.toString() ?? '');
          if (lat == null || lon == null) continue;

          final displayName = item['display_name']?.toString() ?? '';
          final parts = displayName
              .split(',')
              .map((part) => part.trim())
              .where((part) => part.isNotEmpty)
              .toList();
          final name = parts.isNotEmpty ? parts.first : '';
          final subtitle = parts.length > 1 ? parts.skip(1).join(', ') : '';

          validResults.add(
            _LocationSuggestion(
              name: name,
              subtitle: subtitle,
              point: LatLng(lat, lon),
            ),
          );
        }

        setState(() {
          _suggestions = validResults;
          _searchState = validResults.isEmpty
              ? _LocationSearchState.empty
              : _LocationSearchState.results;
          _showSuggestions = showOverlay;
        });
      } else {
        _logger.warning(
          'Location search returned HTTP ${response.statusCode}',
        );
        setState(() {
          _suggestions = const [];
          _searchState = _LocationSearchState.error;
          _showSuggestions = showOverlay;
        });
      }
    } catch (e) {
      _logger.severe('Error searching locations: $e', e);
      if (!mounted || requestId != _searchRequestId) {
        return;
      }
      setState(() {
        _suggestions = const [];
        _searchState = _LocationSearchState.error;
        _showSuggestions = showOverlay;
      });
    }
  }

  Future<void> _autoSearchAndLocate(String query) async {
    await _searchLocations(query, showOverlay: false);
    if (!mounted) return;

    if (_suggestions.isNotEmpty) {
      _onSuggestionSelected(_suggestions.first);
    } else {
      setState(() {
        _showSuggestions = false;
        _searchState = _LocationSearchState.idle;
      });
    }
  }

  void _onSuggestionSelected(_LocationSuggestion suggestion) {
    _debounceTimer?.cancel();
    _searchRequestId++;
    _setSearchTextProgrammatically(suggestion.name);
    FocusScope.of(context).unfocus();

    setState(() {
      _showSuggestions = false;
      _searchState = _LocationSearchState.idle;
      _currentCenter = suggestion.point;
    });

    // Nominatim returns WGS-84, which matches OSM tiles directly
    _mapController.move(suggestion.point, 15);
  }

  void _onMapPositionChanged(MapPosition position, bool hasGesture) {
    final center = position.center;
    if (hasGesture && center != null) {
      setState(() {
        _currentCenter = center;
        _showSuggestions = false;
      });
    }
  }

  Future<void> _confirmSelection() async {
    final initialName = _searchController.text.trim().isNotEmpty
        ? _searchController.text.trim()
        : _l10n.selectedLocation;

    final confirmedName = await showDialog<String>(
      context: context,
      builder: (_) => _ConfirmLocationNameDialog(initialName: initialName),
    );

    if (confirmedName != null && mounted) {
      _returnResult(confirmedName);
    }
  }

  void _returnResult(String name) {
    final result = LocationPickerResult(
      point: _currentCenter,
      name: name.trim().isNotEmpty ? name.trim() : _l10n.selectedLocation,
      address:
          'Lat: ${_currentCenter.latitude.toStringAsFixed(4)}, Lng: ${_currentCenter.longitude.toStringAsFixed(4)}',
    );
    Navigator.pop(context, result);
  }

  Widget _buildSearchOverlay() {
    if (!_showSuggestions || _searchState == _LocationSearchState.idle) {
      return const SizedBox.shrink();
    }

    final Widget content;
    switch (_searchState) {
      case _LocationSearchState.loading:
        content = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _l10n.locationSearchLoading,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        );
      case _LocationSearchState.results:
        content = ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView.separated(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: _suggestions.length,
            separatorBuilder: (_, __) => const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.divider,
            ),
            itemBuilder: (context, index) {
              final suggestion = _suggestions[index];
              return ListTile(
                minTileHeight: 56,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: const Icon(
                  Icons.location_on_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                title: Text(
                  suggestion.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: suggestion.subtitle.isNotEmpty
                    ? Text(
                        suggestion.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      )
                    : null,
                onTap: () => _onSuggestionSelected(suggestion),
              );
            },
          ),
        );
      case _LocationSearchState.empty:
        content = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _l10n.locationSearchEmpty,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: _clearSearch,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(_l10n.clearSearchAction),
              ),
            ],
          ),
        );
      case _LocationSearchState.error:
        content = Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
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
                  _l10n.locationSearchError,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: _retrySearch,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(_l10n.retry),
              ),
            ],
          ),
        );
      case _LocationSearchState.idle:
        return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(left: 56, top: 8),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = _searchController.text.isNotEmpty;

    return Scaffold(
      backgroundColor: HorizonteTokens.bg,
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: 15,
              onPositionChanged: _onMapPositionChanged,
              onTap: (_, __) {
                FocusScope.of(context).unfocus();
                setState(() {
                  _showSuggestions = false;
                });
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.memexlab.memex',
                tileProvider: widget.tileProvider,
              ),
            ],
          ),

          // Center Pin (Fixed)
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Icon(
                  Icons.location_on,
                  size: 44,
                  color: HorizonteTokens.copper,
                ),
              ),
            ),
          ),

          // Top Search Bar & Back Button
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Back Button (48dp touch target, flat AMOLED surface)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.controlBorder),
                          ),
                          child: const AppBackButton(),
                        ),
                        const SizedBox(width: 8),
                        // Search Input
                        Expanded(
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: _searchFocusNode.hasFocus
                                    ? AppColors.primary
                                    : AppColors.controlBorder,
                              ),
                            ),
                            child: TextField(
                              controller: _searchController,
                              focusNode: _searchFocusNode,
                              onChanged: _onSearchQueryChanged,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (value) {
                                final trimmed = value.trim();
                                if (trimmed.isNotEmpty) {
                                  _debounceTimer?.cancel();
                                  _searchLocations(trimmed);
                                }
                              },
                              decoration: InputDecoration(
                                hintText: _l10n.inputPlaceNameHint,
                                hintStyle: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                suffixIconConstraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                suffixIcon: hasQuery
                                    ? Semantics(
                                        button: true,
                                        label: _l10n.clearSearchTooltip,
                                        child: IconButton(
                                          onPressed: _clearSearch,
                                          tooltip: _l10n.clearSearchTooltip,
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          icon: const Icon(
                                            Icons.close,
                                            size: 20,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      )
                                    : Semantics(
                                        label:
                                            _l10n.locationSearchSemanticLabel,
                                        child: const SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: Center(
                                            child: Icon(
                                              Icons.search,
                                              size: 20,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Search Overlay (loading, results, empty, error)
                    _buildSearchOverlay(),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Action Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(
                  top: BorderSide(color: AppColors.divider),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _l10n.currentCoordinates(
                          _currentCenter.latitude.toStringAsFixed(5),
                          _currentCenter.longitude.toStringAsFixed(5),
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _confirmSelection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HorizonteTokens.copper,
                          foregroundColor: AppColors.onPrimary,
                          minimumSize: const Size.fromHeight(48),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          _l10n.confirmLocation,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmLocationNameDialog extends StatefulWidget {
  final String initialName;

  const _ConfirmLocationNameDialog({required this.initialName});

  @override
  State<_ConfirmLocationNameDialog> createState() =>
      _ConfirmLocationNameDialogState();
}

class _ConfirmLocationNameDialogState
    extends State<_ConfirmLocationNameDialog> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? UserStorage.l10n;
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.divider),
      ),
      title: Text(
        l10n.confirmLocationName,
        style: const TextStyle(color: AppColors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.confirmLocationNameHint,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              border: const OutlineInputBorder(
                borderSide: BorderSide(color: AppColors.controlBorder),
              ),
              enabledBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: AppColors.controlBorder),
              ),
              focusedBorder: const OutlineInputBorder(
                borderSide: BorderSide(color: AppColors.primary),
              ),
              labelText: l10n.nameLabel,
              labelStyle: const TextStyle(color: AppColors.textSecondary),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
            ),
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
            minimumSize: const Size(48, 48),
          ),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _nameController.text),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primary,
            minimumSize: const Size(48, 48),
          ),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}
