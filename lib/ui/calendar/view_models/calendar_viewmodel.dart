import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:memex/data/services/google_agenda_service.dart';
import 'package:memex/domain/models/calendar_model.dart';
import 'package:memex/domain/models/google_agenda.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/utils/result.dart';

/// Activity level of a day in the month grid: 0, 1, 2, 3-4 or 5+ cards.
int activityLevel(int count) {
  if (count <= 0) return 0;
  if (count >= 5) return 4;
  return count >= 3 ? 3 : count;
}

/// ViewModel for the Calendar page. Holds month cache, selected date,
/// and delegates data to [MemexRouter].
class CalendarViewModel extends ChangeNotifier {
  CalendarViewModel({
    required MemexRouter router,
    required DateTime initialDate,
    GoogleAgendaService? googleAgenda,
  })  : _router = router,
        _google = googleAgenda,
        _selectedDate = initialDate,
        _focusedMonth = DateTime(initialDate.year, initialDate.month);

  final MemexRouter _router;
  final GoogleAgendaService? _google;
  int _googleGeneration = 0;
  int _monthGeneration = 0;
  int _onThisDayGeneration = 0;
  int _statsGeneration = 0;

  DateTime _selectedDate;
  DateTime _focusedMonth;

  /// Cache: 'yyyy-MM' -> List<CalendarDay>
  final Map<String, List<CalendarDay>> monthDataCache = {};
  final Map<String, String> _monthLoadErrors = {};
  bool isLoading = false;
  List<OnThisDayCard> onThisDayCards = const [];
  bool isLoadingOnThisDay = false;
  UserStatsSnapshot? journalingStats;
  bool isLoadingJournalingStats = false;
  String? journalingStatsError;
  GoogleAgendaSnapshot googleSnapshot = GoogleAgendaSnapshot.notConnected;

  MemexRouter get router => _router;
  DateTime get selectedDate => _selectedDate;
  DateTime get focusedMonth => _focusedMonth;
  String? get monthLoadError => _monthLoadErrors[_monthKey(_focusedMonth)];

  String? monthLoadErrorFor(DateTime month) =>
      _monthLoadErrors[_monthKey(month)];

  String _monthKey(DateTime month) => DateFormat('yyyy-MM').format(month);

  int get currentStreakDays => journalingStats?.summary.currentStreakDays ?? 0;

  int get activeDaysThisMonth {
    final snapshot = journalingStats;
    if (snapshot == null) return 0;
    final anchor = snapshot.range.end;
    if (snapshot.daily.isEmpty) {
      return snapshot.summary.activeDays;
    }
    return snapshot.daily
        .where((point) =>
            point.date.year == anchor.year &&
            point.date.month == anchor.month &&
            point.isActive)
        .length;
  }

  void setSelectedDate(DateTime date) {
    if (_selectedDate == date) return;
    _selectedDate = date;
    notifyListeners();
    refreshGoogle();
  }

  void setFocusedMonth(DateTime month) {
    if (_focusedMonth.year == month.year &&
        _focusedMonth.month == month.month) {
      return;
    }
    _focusedMonth = month;
    if (_selectedDate.year != month.year ||
        _selectedDate.month != month.month) {
      _selectedDate = DateTime(month.year, month.month, 1);
      refreshGoogle();
    }
    notifyListeners();
  }

  Future<void> refreshGoogle() async {
    final service = _google;
    if (service == null) return;
    final generation = ++_googleGeneration;
    final snapshot = await service.snapshotForDay(_selectedDate);
    if (generation != _googleGeneration) return;
    googleSnapshot = snapshot;
    notifyListeners();
  }

  Future<void> connectGoogle() async {
    final service = _google;
    if (service == null) return;
    final generation = ++_googleGeneration;
    final snapshot = await service.connectForDay(_selectedDate);
    if (generation != _googleGeneration) return;
    googleSnapshot = snapshot;
    notifyListeners();
  }

  Future<void> disconnectGoogle() async {
    final service = _google;
    if (service == null) return;
    _googleGeneration++;
    await service.disconnect();
    googleSnapshot = GoogleAgendaSnapshot.notConnected;
    notifyListeners();
  }

  Future<void> fetchMonthData(DateTime month, {bool force = false}) async {
    final key = _monthKey(month);
    if (!force && monthDataCache.containsKey(key)) {
      _monthGeneration++;
      _monthLoadErrors.remove(key);
      isLoading = false;
      notifyListeners();
      return;
    }

    final generation = ++_monthGeneration;
    _monthLoadErrors.remove(key);
    isLoading = true;
    notifyListeners();
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1)
        .subtract(const Duration(seconds: 1));
    final result = await _router.fetchCalendarData(
      start.millisecondsSinceEpoch ~/ 1000,
      end.millisecondsSinceEpoch ~/ 1000,
    );
    if (generation != _monthGeneration) return;
    result.when(
      onOk: (data) {
        monthDataCache[key] = data;
        _monthLoadErrors.remove(key);
      },
      onError: (error, _) {
        _monthLoadErrors[key] = error.toString();
      },
    );
    isLoading = false;
    notifyListeners();
  }

  Future<void> fetchOnThisDay({DateTime? referenceDate}) async {
    final target = (referenceDate ?? DateTime.now()).toLocal();
    final generation = ++_onThisDayGeneration;
    isLoadingOnThisDay = true;
    final result = await _router.fetchOnThisDayCards(
      target.month,
      target.day,
      target.year,
    );
    if (generation != _onThisDayGeneration) return;
    result.when(
      onOk: (cards) => onThisDayCards = cards,
      onError: (_, __) => onThisDayCards = const [],
    );
    isLoadingOnThisDay = false;
    notifyListeners();
  }

  Future<void> fetchJournalingStats({DateTime? referenceDate}) async {
    final target = (referenceDate ?? DateTime.now()).toLocal();
    final today = DateTime(target.year, target.month, target.day);
    final monthStart = DateTime(today.year, today.month, 1);
    final thirtyDaysStart = today.subtract(const Duration(days: 29));
    final rangeStart =
        monthStart.isBefore(thirtyDaysStart) ? monthStart : thirtyDaysStart;

    final generation = ++_statsGeneration;
    isLoadingJournalingStats = true;
    journalingStatsError = null;
    notifyListeners();
    final result = await _router.fetchUserStatsSnapshot(
      range: UserStatsDateRange(start: rangeStart, end: today),
    );
    if (generation != _statsGeneration) return;
    result.when(
      onOk: (snapshot) {
        journalingStats = snapshot;
        journalingStatsError = null;
      },
      onError: (error, _) {
        journalingStatsError = error.toString();
      },
    );
    isLoadingJournalingStats = false;
    notifyListeners();
  }

  List<CalendarCard> getSelectedDayCards() {
    final key = DateFormat('yyyy-MM').format(_focusedMonth);
    final days = monthDataCache[key];
    if (days == null) return [];

    try {
      final dayData = days.firstWhere((d) {
        final date =
            DateTime.fromMillisecondsSinceEpoch(d.timestamp * 1000).toLocal();
        return date.year == _selectedDate.year &&
            date.month == _selectedDate.month &&
            date.day == _selectedDate.day;
      });
      return dayData.cards;
    } catch (_) {
      return [];
    }
  }

  int getCardCountForDay(DateTime date) {
    final key = DateFormat('yyyy-MM').format(date);
    final days = monthDataCache[key];
    if (days == null) return 0;

    try {
      final dayData = days.firstWhere((d) {
        final dDate =
            DateTime.fromMillisecondsSinceEpoch(d.timestamp * 1000).toLocal();
        return dDate.year == date.year &&
            dDate.month == date.month &&
            dDate.day == date.day;
      });
      return dayData.total;
    } catch (_) {
      return 0;
    }
  }
}
