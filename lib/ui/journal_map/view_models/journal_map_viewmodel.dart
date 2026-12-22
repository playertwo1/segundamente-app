import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/journal_map_entry.dart';
import 'package:memex/utils/result.dart';

/// ViewModel managing geotagged journal entries and grouped pins for
/// [JournalMapScreen].
class JournalMapViewModel extends ChangeNotifier {
  JournalMapViewModel({
    required MemexRouter router,
    EventBusService? eventBus,
  })  : _router = router,
        _eventBus = eventBus ?? EventBusService.instance {
    _eventBus.addHandler(EventBusMessageType.cardUpdated, _handleCardEvent);
    _eventBus.addHandler(EventBusMessageType.cardAdded, _handleCardEvent);
    _eventBus.addHandler(EventBusMessageType.cardRemoved, _handleCardEvent);
  }

  final MemexRouter _router;
  final EventBusService _eventBus;

  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  List<JournalMapEntry> _entries = const [];
  List<JournalMapPinGroup> _pinGroups = const [];
  String? _selectedGroupKey;
  bool _disposed = false;
  int _loadGeneration = 0;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  List<JournalMapEntry> get entries => _entries;
  List<JournalMapPinGroup> get pinGroups => _pinGroups;
  String? get selectedGroupKey => _selectedGroupKey;

  void _handleCardEvent(EventBusMessage _) {
    if (_disposed) return;
    load();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Loads all non-deleted geotagged cards asynchronously via [MemexRouter].
  Future<void> load() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    final result = await _router.fetchJournalMapEntries();
    if (_disposed || generation != _loadGeneration) return;

    result.when(
      onOk: (items) {
        _entries = List<JournalMapEntry>.unmodifiable(items);
        _pinGroups = groupJournalMapEntries(items);
        if (_selectedGroupKey != null &&
            !_pinGroups.any((g) => g.groupKey == _selectedGroupKey)) {
          _selectedGroupKey = null;
        }
        _isLoading = false;
        _hasLoaded = true;
        _errorMessage = null;
        _notify();
      },
      onError: (e, _) {
        _errorMessage = e.toString();
        _isLoading = false;
        _hasLoaded = true;
        _notify();
      },
    );
  }

  /// Marks the currently inspected pin group, or clears selection when null.
  void selectGroup(String? groupKey) {
    if (_selectedGroupKey == groupKey) return;
    _selectedGroupKey = groupKey;
    _notify();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _eventBus.removeHandler(EventBusMessageType.cardUpdated, _handleCardEvent);
    _eventBus.removeHandler(EventBusMessageType.cardAdded, _handleCardEvent);
    _eventBus.removeHandler(EventBusMessageType.cardRemoved, _handleCardEvent);
    super.dispose();
  }
}
