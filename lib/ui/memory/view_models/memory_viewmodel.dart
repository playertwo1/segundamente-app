import 'package:flutter/foundation.dart';

import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/user_memory_store.dart';
import 'package:memex/domain/models/user_memory.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';

/// ViewModel for the Memory page. Holds memory data and delegates to [MemexRouter].
class MemoryViewModel extends ChangeNotifier {
  MemoryViewModel({required MemexRouter router}) : _router = router;

  final MemexRouter _router;
  final _logger = getLogger('MemoryViewModel');

  UserMemory? memory;
  bool isLoading = true;
  bool loadFailed = false;
  bool _disposed = false;

  Future<void> loadMemory() async {
    isLoading = true;
    loadFailed = false;
    _notify();
    final result = await _router.getMemory();
    result.when(
      onOk: (data) {
        memory = UserMemory.fromJson(data);
        loadFailed = false;
      },
      onError: (e, st) {
        _logger.warning('Failed to load memory', e, st);
        loadFailed = true;
      },
    );
    isLoading = false;
    _notify();
  }

  /// Each change answers whether it was saved, and shows what is stored now.
  Future<bool> add(String text) async => _done(await _router.addMemory(text));

  Future<bool> correct(UserMemoryEntry entry, String text) async =>
      _done(await _router.correctMemory(entry, text));

  /// Null when it could not be forgotten.
  Future<ForgottenMemory?> forget(UserMemoryEntry entry) async {
    final result = await _router.forgetMemory(entry);
    await _done(result);
    return result.when(
        onOk: (forgotten) => forgotten, onError: (_, __) => null);
  }

  Future<bool> restore(ForgottenMemory forgotten) async =>
      _done(await _router.restoreMemory(forgotten));

  Future<bool> resolveUpdate({required bool keepNew}) async =>
      _done(await _router.resolveMemoryUpdate(keepNew: keepNew));

  Future<bool> _done(Result<Object?> result) async {
    result.when(
      onOk: (_) {},
      onError: (e, st) => _logger.warning('Failed to change memory', e, st),
    );
    if (!_disposed) await loadMemory();
    return result.isOk;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
