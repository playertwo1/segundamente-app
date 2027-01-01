import 'dart:async';

import 'package:flutter/foundation.dart';

/// Countdown of one focus session. It counts by the clock, so the time that
/// passes with the app in the background is not lost.
class FocusViewModel extends ChangeNotifier {
  FocusViewModel({
    Duration length = const Duration(minutes: 25),
    @visibleForTesting DateTime Function() now = DateTime.now,
  })  : _now = now,
        _total = length,
        _left = length {
    resume();
  }

  static const List<Duration> presetDurations = <Duration>[
    Duration(minutes: 15),
    Duration(minutes: 25),
    Duration(minutes: 45),
  ];

  static const Duration minRemaining = Duration(minutes: 1);

  final DateTime Function() _now;
  Duration _total;
  Duration _left;
  DateTime? _endsAt;
  Timer? _timer;

  bool get isRunning => _endsAt != null;
  bool get isOver => remaining == Duration.zero;
  Duration get total => _total;

  Duration get remaining {
    final endsAt = _endsAt;
    if (endsAt == null) return _left;
    final left = endsAt.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// How much of the session has gone by, from 0 to 1.
  double get progress => 1 - remaining.inMilliseconds / _total.inMilliseconds;

  /// Remaining time as `MM:SS`, rounded up so it starts at the full length.
  String get label {
    final seconds = (remaining.inMilliseconds / 1000).ceil();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
  }

  void resume() {
    if (isRunning || isOver) return;
    _endsAt = _now().add(_left);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isOver) pause();
      notifyListeners();
    });
    notifyListeners();
  }

  void pause() {
    if (!isRunning) return;
    _left = remaining;
    _endsAt = null;
    _timer?.cancel();
    notifyListeners();
  }

  void extend(Duration more) {
    pause();
    _left += more;
    if (_left > _total) _total = _left;
    resume();
  }

  /// Resets the countdown to [length] and restarts the clock whether running,
  /// paused, or finished.
  void setDuration(Duration length) {
    if (length <= Duration.zero) return;
    _timer?.cancel();
    _timer = null;
    _endsAt = null;
    _total = length;
    _left = length;
    resume();
  }

  /// Adds or subtracts [delta] from the remaining time while preserving the
  /// running or paused state. Negative adjustments are clamped to at least
  /// [minRemaining] (or the current remaining time if already below it) so
  /// subtracting never triggers premature completion.
  void adjust(Duration delta) {
    if (delta == Duration.zero) return;
    final current = remaining;
    if (delta.isNegative && current == Duration.zero) return;

    var next = current + delta;
    if (delta.isNegative) {
      final floor = current < minRemaining ? current : minRemaining;
      if (next < floor) next = floor;
    } else if (next > _total) {
      _total = next;
    }

    if (isRunning) {
      _timer?.cancel();
      _left = next;
      _endsAt = _now().add(next);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (isOver) pause();
        notifyListeners();
      });
    } else {
      _left = next;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
