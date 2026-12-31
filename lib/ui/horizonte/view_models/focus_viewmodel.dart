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

  final DateTime Function() _now;
  Duration _total;
  Duration _left;
  DateTime? _endsAt;
  Timer? _timer;

  bool get isRunning => _endsAt != null;
  bool get isOver => remaining == Duration.zero;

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

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
