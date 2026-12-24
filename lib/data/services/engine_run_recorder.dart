import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:memex/domain/models/engine_run.dart';

/// In-memory observable recorder of recent [EngineRun] executions.
///
/// Extends [ChangeNotifier] and exposes a broadcast [stream] so UI surfaces
/// (Inbox, Insights, Analysis, Diagnostics) can query recent executions and
/// react to observable stage changes without timers or simulated progress.
class EngineRunRecorder extends ChangeNotifier {
  EngineRunRecorder({this.maxEntries = defaultMaxEntries})
      : assert(maxEntries > 0, 'maxEntries must be greater than zero');

  static const int defaultMaxEntries = 200;

  /// Shared recorder instance used when no dedicated recorder is injected.
  static final EngineRunRecorder instance = EngineRunRecorder();

  final int maxEntries;
  final Map<String, EngineRun> _runsById = <String, EngineRun>{};
  final StreamController<List<EngineRun>> _streamController =
      StreamController<List<EngineRun>>.broadcast();

  int get length => _runsById.length;

  /// Most recently recorded [EngineRun], or `null` when empty.
  EngineRun? get latest =>
      _runsById.isEmpty ? null : _runsById.values.last;

  /// Broadcast stream emitting the updated recent runs list on every change.
  Stream<List<EngineRun>> get stream => _streamController.stream;

  void record(EngineRun run) {
    _runsById.remove(run.runId);
    _runsById[run.runId] = run;
    while (_runsById.length > maxEntries) {
      _runsById.remove(_runsById.keys.first);
    }
    _emitChange();
  }

  EngineRun? latestForSource(String source) {
    final values = _runsById.values.toList(growable: false);
    for (var i = values.length - 1; i >= 0; i--) {
      if (values[i].source == source) {
        return values[i];
      }
    }
    return null;
  }

  List<EngineRun> listRecent({
    String? profileId,
    String? source,
    EngineRunStatus? status,
    int limit = defaultMaxEntries,
  }) {
    if (limit <= 0) {
      return const <EngineRun>[];
    }
    final result = <EngineRun>[];
    final values = _runsById.values.toList(growable: false);
    for (var i = values.length - 1; i >= 0 && result.length < limit; i--) {
      final run = values[i];
      if (profileId != null && run.profileId != profileId) continue;
      if (source != null && run.source != source) continue;
      if (status != null && run.status != status) continue;
      result.add(run);
    }
    return List<EngineRun>.unmodifiable(result);
  }

  void clear() {
    if (_runsById.isEmpty) return;
    _runsById.clear();
    _emitChange();
  }

  void _emitChange() {
    notifyListeners();
    if (!_streamController.isClosed && _streamController.hasListener) {
      _streamController.add(listRecent());
    }
  }

  @override
  void dispose() {
    unawaited(_streamController.close());
    super.dispose();
  }
}
