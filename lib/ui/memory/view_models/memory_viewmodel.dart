import 'package:flutter/foundation.dart';

import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';

/// ViewModel for the Memory page. Holds memory data and delegates to [MemexRouter].
class MemoryViewModel extends ChangeNotifier {
  MemoryViewModel({required MemexRouter router}) : _router = router;

  final MemexRouter _router;
  final _logger = getLogger('MemoryViewModel');

  Map<String, dynamic>? memoryData;
  bool isLoading = true;
  bool loadFailed = false;

  Future<void> loadMemory() async {
    isLoading = true;
    loadFailed = false;
    notifyListeners();
    final result = await _router.getMemory();
    result.when(
      onOk: (data) {
        memoryData = data;
        loadFailed = false;
      },
      onError: (e, st) {
        _logger.warning('Failed to load memory', e, st);
        loadFailed = true;
      },
    );
    isLoading = false;
    notifyListeners();
  }
}
