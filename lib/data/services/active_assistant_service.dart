import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/data/services/task_alarm.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/persona_suggestion_governor.dart';
import 'package:memex/domain/use_cases/stalled_task_detector.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

class ActiveAssistantState {
  const ActiveAssistantState({
    required this.settings,
    this.briefing,
    this.stalledNudges = const [],
    this.personaSuggestions = const [],
  });

  final ActiveAssistantSettings settings;
  final DailyBriefing? briefing;
  final List<StalledTaskNudge> stalledNudges;
  final List<PersonaTaskSuggestion> personaSuggestions;
}

/// Background task that posts the due notices of the Assistente Ativo.
const activeAssistantNoticeTask = 'active_assistant_notices';

class ActiveAssistantService {
  static const _taskAlarm = TaskAlarm();

  ActiveAssistantService._({
    DateTime Function()? clock,
    Future<String?> Function()? getUserId,
    Future<ActiveAssistantSettings> Function()? loadSettings,
    Future<void> Function(ActiveAssistantSettings)? saveSettings,
    Future<String?> Function()? loadDismissedBriefingKey,
    Future<void> Function(String?)? saveDismissedBriefingKey,
    Future<Map<String, String>> Function()? loadStalledSnoozeMap,
    Future<void> Function(Map<String, String>)? saveStalledSnoozeMap,
    Future<String?> Function()? loadPersonaSuggestionsRaw,
    Future<void> Function(String)? savePersonaSuggestionsRaw,
    PersonaMetricsService? metricsService,
  })  : _clock = clock ?? DateTime.now,
        _getUserId = getUserId ?? UserStorage.getUserId,
        _useScopedUserStorage = loadSettings == null &&
            saveSettings == null &&
            loadDismissedBriefingKey == null &&
            saveDismissedBriefingKey == null &&
            loadStalledSnoozeMap == null &&
            saveStalledSnoozeMap == null &&
            loadPersonaSuggestionsRaw == null &&
            savePersonaSuggestionsRaw == null,
        _loadSettings = loadSettings ?? UserStorage.getActiveAssistantSettings,
        _saveSettings = saveSettings ?? UserStorage.setActiveAssistantSettings,
        _loadDismissedBriefingKey = loadDismissedBriefingKey ??
            UserStorage.getActiveAssistantDismissedBriefingKey,
        _saveDismissedBriefingKey = saveDismissedBriefingKey ??
            UserStorage.setActiveAssistantDismissedBriefingKey,
        _loadStalledSnoozeMap = loadStalledSnoozeMap ??
            UserStorage.getActiveAssistantStalledSnoozeMap,
        _saveStalledSnoozeMap = saveStalledSnoozeMap ??
            UserStorage.setActiveAssistantStalledSnoozeMap,
        _loadPersonaSuggestionsRaw = loadPersonaSuggestionsRaw ??
            UserStorage.getActiveAssistantPersonaSuggestionsRaw,
        _savePersonaSuggestionsRaw = savePersonaSuggestionsRaw ??
            UserStorage.setActiveAssistantPersonaSuggestionsRaw,
        _metricsService = metricsService;

  @visibleForTesting
  ActiveAssistantService.forTesting({
    DateTime Function()? clock,
    Future<String?> Function()? getUserId,
    Future<ActiveAssistantSettings> Function()? loadSettings,
    Future<void> Function(ActiveAssistantSettings)? saveSettings,
    Future<String?> Function()? loadDismissedBriefingKey,
    Future<void> Function(String?)? saveDismissedBriefingKey,
    Future<Map<String, String>> Function()? loadStalledSnoozeMap,
    Future<void> Function(Map<String, String>)? saveStalledSnoozeMap,
    Future<String?> Function()? loadPersonaSuggestionsRaw,
    Future<void> Function(String)? savePersonaSuggestionsRaw,
    PersonaMetricsService? metricsService,
  }) : this._(
          clock: clock,
          getUserId: getUserId,
          loadSettings: loadSettings,
          saveSettings: saveSettings,
          loadDismissedBriefingKey: loadDismissedBriefingKey,
          saveDismissedBriefingKey: saveDismissedBriefingKey,
          loadStalledSnoozeMap: loadStalledSnoozeMap,
          saveStalledSnoozeMap: saveStalledSnoozeMap,
          loadPersonaSuggestionsRaw: loadPersonaSuggestionsRaw,
          savePersonaSuggestionsRaw: savePersonaSuggestionsRaw,
          metricsService: metricsService,
        );

  static final ActiveAssistantService instance = ActiveAssistantService._(
    metricsService: PersonaMetricsService.instance,
  );

  final DateTime Function() _clock;
  final PersonaMetricsService? _metricsService;
  final Future<String?> Function() _getUserId;
  final bool _useScopedUserStorage;

  /// Current time on this service's clock, so callers judge silence against
  /// the same time the service used to set it.
  DateTime now() => _clock();
  final Future<ActiveAssistantSettings> Function() _loadSettings;
  final Future<void> Function(ActiveAssistantSettings) _saveSettings;
  final Future<String?> Function() _loadDismissedBriefingKey;
  final Future<void> Function(String?) _saveDismissedBriefingKey;
  final Future<Map<String, String>> Function() _loadStalledSnoozeMap;
  final Future<void> Function(Map<String, String>) _saveStalledSnoozeMap;
  final Future<String?> Function() _loadPersonaSuggestionsRaw;
  final Future<void> Function(String) _savePersonaSuggestionsRaw;

  static String? _normalizeUserId(String? userId) {
    final normalized = userId?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }

  Future<bool> _isStillActiveUser(String? ownerUserId) async {
    return _normalizeUserId(await _getUserId()) ==
        _normalizeUserId(ownerUserId);
  }

  Future<ActiveAssistantSettings> _loadSettingsFor(String? ownerUserId) {
    if (_useScopedUserStorage) {
      return UserStorage.getActiveAssistantSettingsForUser(ownerUserId);
    }
    return _loadSettings();
  }

  Future<bool> _saveSettingsFor(
    String? ownerUserId,
    ActiveAssistantSettings settings,
  ) async {
    if (!await _isStillActiveUser(ownerUserId)) return false;
    if (_useScopedUserStorage) {
      return UserStorage.setActiveAssistantSettingsForUser(
        ownerUserId,
        settings,
      );
    }
    await _saveSettings(settings);
    return true;
  }

  Future<String?> _loadDismissedBriefingKeyFor(String? ownerUserId) {
    if (_useScopedUserStorage) {
      return UserStorage.getActiveAssistantDismissedBriefingKeyForUser(
        ownerUserId,
      );
    }
    return _loadDismissedBriefingKey();
  }

  Future<bool> _saveDismissedBriefingKeyFor(
    String? ownerUserId,
    String? key,
  ) async {
    if (!await _isStillActiveUser(ownerUserId)) return false;
    if (_useScopedUserStorage) {
      return UserStorage.setActiveAssistantDismissedBriefingKeyForUser(
        ownerUserId,
        key,
      );
    }
    await _saveDismissedBriefingKey(key);
    return true;
  }

  Future<Map<String, String>> _loadStalledSnoozeMapFor(String? ownerUserId) {
    if (_useScopedUserStorage) {
      return UserStorage.getActiveAssistantStalledSnoozeMapForUser(ownerUserId);
    }
    return _loadStalledSnoozeMap();
  }

  Future<bool> _saveStalledSnoozeMapFor(
    String? ownerUserId,
    Map<String, String> map,
  ) async {
    if (!await _isStillActiveUser(ownerUserId)) return false;
    if (_useScopedUserStorage) {
      return UserStorage.setActiveAssistantStalledSnoozeMapForUser(
        ownerUserId,
        map,
      );
    }
    await _saveStalledSnoozeMap(map);
    return true;
  }

  Future<String?> _loadPersonaSuggestionsRawFor(String? ownerUserId) {
    if (_useScopedUserStorage) {
      return UserStorage.getActiveAssistantPersonaSuggestionsRawForUser(
        ownerUserId,
      );
    }
    return _loadPersonaSuggestionsRaw();
  }

  Future<bool> _savePersonaSuggestionsFor(
    String? ownerUserId,
    List<PersonaTaskSuggestion> suggestions,
  ) async {
    if (!await _isStillActiveUser(ownerUserId)) return false;
    final json = jsonEncode(suggestions.map((s) => s.toJson()).toList());
    if (_useScopedUserStorage) {
      return UserStorage.setActiveAssistantPersonaSuggestionsRawForUser(
        ownerUserId,
        json,
      );
    }
    await _savePersonaSuggestionsRaw(json);
    return true;
  }

  Future<List<PersonaTaskSuggestion>> _loadPersonaSuggestionsFor(
    String? ownerUserId,
  ) async {
    try {
      final raw = await _loadPersonaSuggestionsRawFor(ownerUserId);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final list = <PersonaTaskSuggestion>[];
      for (final item in decoded) {
        if (item is Map) {
          try {
            list.add(
              PersonaTaskSuggestion.fromJson(item.cast<String, dynamic>()),
            );
          } catch (_) {}
        }
      }
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<ActiveAssistantSettings> loadSettings() async =>
      _loadSettingsFor(await _getUserId());

  Future<void> saveSettings(ActiveAssistantSettings settings) async {
    final ownerUserId = await _getUserId();
    if (!await _saveSettingsFor(ownerUserId, settings)) return;
    if (!await _isStillActiveUser(ownerUserId)) return;
    await scheduleNextBriefing();
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.preferenceChange,
      scopeKey: 'assistant_settings',
      expectedState:
          'suggestions=${settings.personaSuggestionsEnabled}|max=${settings.maxPersonaSuggestionsPerDay}|quiet=${settings.quietHoursEnabled}|stalled=${settings.stalledReminderEnabled}',
      timestamp: _clock(),
    );
  }

  /// Sets the alarm for the next briefing, or removes it when none is due.
  /// The hourly check alone is late, and stops while the app goes unused.
  Future<void> scheduleNextBriefing() async {
    try {
      final next = DailyBriefingBuilder.nextScheduledBriefingTime(
        now: _clock(),
        settings: await loadSettings(),
      );
      if (next == null) {
        await _taskAlarm.cancel(activeAssistantNoticeTask);
      } else {
        await _taskAlarm.schedule(activeAssistantNoticeTask, next);
      }
    } catch (error, stack) {
      getLogger('ActiveAssistantService')
          .warning('Briefing alarm was not set', error, stack);
    }
  }

  Future<Map<String, String>> loadStalledSnoozeMap() async =>
      _loadStalledSnoozeMapFor(await _getUserId());

  Future<void> saveStalledSnoozeMap(Map<String, String> map) async {
    final ownerUserId = await _getUserId();
    await _saveStalledSnoozeMapFor(ownerUserId, map);
  }

  Future<List<PersonaTaskSuggestion>> loadPersonaSuggestions() async =>
      _loadPersonaSuggestionsFor(await _getUserId());

  Future<bool> tryAddPersonaSuggestion(
    PersonaTaskSuggestion suggestion, {
    DateTime? now,
  }) async {
    final ownerUserId = await _getUserId();
    final currentTime = now ?? _clock();
    final settings = await _loadSettingsFor(ownerUserId);
    final all = await _loadPersonaSuggestionsFor(ownerUserId);
    final timestamps = all
        .map((s) => DateTime.tryParse(s.createdAt))
        .whereType<DateTime>()
        .toList();

    final allowed = PersonaSuggestionGovernor.canSuggestNow(
      now: currentTime,
      settings: settings,
      recentSuggestionTimestamps: timestamps,
    );
    if (!await _isStillActiveUser(ownerUserId)) return false;
    await _metricsService?.evaluateFeedbackDirectives(
      scopeKey: 'assistant_silence',
      type: FeedbackDirectiveType.snooze,
      timestamp: currentTime,
      wasHonored: (directive) {
        final until = directive.effectiveUntil;
        if (until != null && currentTime.isBefore(until)) {
          return !allowed;
        }
        return true;
      },
    );
    if (!await _isStillActiveUser(ownerUserId)) return false;
    await _metricsService?.evaluateFeedbackDirectives(
      scopeKey: 'assistant_settings',
      type: FeedbackDirectiveType.preferenceChange,
      timestamp: currentTime,
      wasHonored: (directive) {
        if (!settings.personaSuggestionsEnabled) return !allowed;
        return true;
      },
    );
    if (!allowed) {
      return false;
    }

    var updated = [...all, suggestion];
    if (updated.length > 50) {
      updated = updated.sublist(updated.length - 50);
    }
    return _savePersonaSuggestionsFor(ownerUserId, updated);
  }

  static const Duration defaultDismissalLookback = Duration(days: 7);

  Future<void> dismissPersonaSuggestion(
    String suggestionId, {
    DateTime? now,
  }) async {
    final ownerUserId = await _getUserId();
    final currentTime = (now ?? _clock()).toUtc();
    final all = await _loadPersonaSuggestionsFor(ownerUserId);
    var changed = false;
    final updated = all.map((s) {
      if (s.id == suggestionId && !s.dismissed) {
        changed = true;
        return s.copyWith(
            dismissed: true, dismissedAt: currentTime.toIso8601String());
      }
      return s;
    }).toList();
    if (!changed) return;

    if (!await _savePersonaSuggestionsFor(ownerUserId, updated)) return;

    final settings = await _loadSettingsFor(ownerUserId);
    final lastDismissedAt =
        DateTime.tryParse(settings.lastDismissedAtIso ?? '');
    final nextCount = PersonaSuggestionGovernor.nextConsecutiveDismissals(
      currentConsecutiveDismissals: settings.consecutiveDismissals,
      lastDismissedAt: lastDismissedAt,
      now: currentTime,
    );
    if (!await _saveSettingsFor(
      ownerUserId,
      settings.copyWith(
        consecutiveDismissals: nextCount,
        lastDismissedAtIso: currentTime.toIso8601String(),
      ),
    )) {
      return;
    }

    if (!await _isStillActiveUser(ownerUserId)) return;
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.dismissal,
      scopeKey: 'persona_suggestion:$suggestionId',
      expectedState: 'dismissed',
      timestamp: currentTime,
    );
  }

  /// Resets the consecutive dismissal streak when a real, non-dismissed
  /// persona suggestion (matched by suggestion id or proposal id) is accepted.
  /// Preserves all other settings including [ActiveAssistantSettings.silencedUntilIso].
  Future<void> recordPersonaSuggestionAccepted(
    String suggestionOrProposalId,
  ) async {
    final ownerUserId = await _getUserId();
    final all = await _loadPersonaSuggestionsFor(ownerUserId);
    final matched = all.any(
      (s) =>
          !s.dismissed &&
          (s.id == suggestionOrProposalId ||
              s.proposal.id == suggestionOrProposalId),
    );
    if (!matched) return;

    final settings = await _loadSettingsFor(ownerUserId);
    if (settings.consecutiveDismissals == 0 &&
        settings.lastDismissedAtIso == null) {
      return;
    }
    await _saveSettingsFor(
      ownerUserId,
      settings.copyWith(
        consecutiveDismissals: 0,
        clearLastDismissedAt: true,
      ),
    );
  }

  /// Builds a privacy-safe snapshot of currently active snoozed task IDs and
  /// recently dismissed persona suggestion metadata for outreach adaptation.
  Future<PersonaOutreachFeedbackSnapshot> loadOutreachFeedbackSnapshot({
    DateTime? now,
    Duration dismissalLookback = defaultDismissalLookback,
  }) async {
    final currentTime = now ?? _clock();
    final ownerUserId = await _getUserId();
    final snoozeMap = await _loadStalledSnoozeMapFor(ownerUserId);
    final activeSnoozedTaskIds = <String>{};
    for (final entry in snoozeMap.entries) {
      final until = DateTime.tryParse(entry.value);
      if (until != null && until.isAfter(currentTime)) {
        final taskId = entry.key.trim();
        if (taskId.isNotEmpty) {
          activeSnoozedTaskIds.add(taskId);
        }
      }
    }

    final cutoff = currentTime.subtract(dismissalLookback);
    final suggestions = await _loadPersonaSuggestionsFor(ownerUserId);
    final recentDismissals = <DismissedSuggestionSignal>[];
    for (final suggestion in suggestions) {
      if (!suggestion.dismissed) continue;
      final timestamp =
          DateTime.tryParse(suggestion.dismissedAt ?? suggestion.createdAt);
      if (timestamp == null || timestamp.isBefore(cutoff)) continue;
      recentDismissals.add(
        DismissedSuggestionSignal(
          suggestionId: suggestion.id,
          taskId: suggestion.proposal.id,
          category: 'task_suggestion',
          timestamp: timestamp.toUtc(),
          characterId: suggestion.characterId,
        ),
      );
    }

    return PersonaOutreachFeedbackSnapshot(
      activeSnoozedTaskIds: Set.unmodifiable(activeSnoozedTaskIds),
      recentDismissedSuggestions: List.unmodifiable(recentDismissals),
    );
  }

  Future<ActiveAssistantState> buildState(
    List<TodoItem> items, {
    DateTime? now,
  }) async {
    final ownerUserId = await _getUserId();
    final currentTime = now ?? _clock();
    final settings = await _loadSettingsFor(ownerUserId);
    final snoozeMap = await _loadStalledSnoozeMapFor(ownerUserId);

    final stalledNudges = StalledTaskDetector.detect(
      items: items,
      now: currentTime,
      settings: settings,
      snoozedUntilByTaskId: snoozeMap,
    );

    DailyBriefing? briefing;
    final period = DailyBriefingBuilder.activePeriodFor(
      now: currentTime,
      settings: settings,
    );
    if (period != null) {
      final candidate = DailyBriefingBuilder.build(
        items: items,
        now: currentTime,
        period: period,
      );
      if (!candidate.isEmpty) {
        final dismissedKey = await _loadDismissedBriefingKeyFor(ownerUserId);
        final briefingKey = '${candidate.dateKey}:${candidate.period.name}';
        if (dismissedKey != briefingKey) {
          briefing = candidate;
        }
      }
    }

    List<PersonaTaskSuggestion> personaSuggestions = const [];
    final allSuggestions = await _loadPersonaSuggestionsFor(ownerUserId);
    final isPausedByDismissals = PersonaSuggestionGovernor.isPausedByDismissals(
      consecutiveDismissals: settings.consecutiveDismissals,
      lastDismissedAt: DateTime.tryParse(settings.lastDismissedAtIso ?? ''),
      now: currentTime,
    );
    if (settings.personaSuggestionsEnabled &&
        !settings.isSilencedAt(currentTime) &&
        !isPausedByDismissals) {
      personaSuggestions = [
        for (final s in allSuggestions)
          if (!s.dismissed) s
      ];
    }

    // Evaluate pending feedback directives on this relevant occasion.
    if (_metricsService != null && await _isStillActiveUser(ownerUserId)) {
      final surfacedTaskIds = {for (final n in stalledNudges) n.item.id};
      for (final entry in snoozeMap.entries) {
        final until = DateTime.tryParse(entry.value);
        if (until != null && currentTime.isBefore(until)) {
          await _metricsService.evaluateFeedbackDirectives(
            scopeKey: 'stalled_task:${entry.key}',
            type: FeedbackDirectiveType.snooze,
            timestamp: currentTime,
            wasHonored: (_) => !surfacedTaskIds.contains(entry.key),
          );
        }
      }
      final surfacedSuggestionIds = {for (final s in personaSuggestions) s.id};
      for (final s in allSuggestions) {
        if (s.dismissed) {
          await _metricsService.evaluateFeedbackDirectives(
            scopeKey: 'persona_suggestion:${s.id}',
            type: FeedbackDirectiveType.dismissal,
            timestamp: currentTime,
            wasHonored: (_) => !surfacedSuggestionIds.contains(s.id),
          );
        }
      }
      final dismissedBriefingKey =
          await _loadDismissedBriefingKeyFor(ownerUserId);
      if (dismissedBriefingKey != null && dismissedBriefingKey.isNotEmpty) {
        final surfacedBriefingKey = briefing == null
            ? null
            : '${briefing.dateKey}:${briefing.period.name}';
        await _metricsService.evaluateFeedbackDirectives(
          scopeKey: 'briefing:$dismissedBriefingKey',
          type: FeedbackDirectiveType.dismissal,
          timestamp: currentTime,
          wasHonored: (_) => surfacedBriefingKey != dismissedBriefingKey,
        );
      }
    }

    return ActiveAssistantState(
      settings: settings,
      briefing: briefing,
      stalledNudges: stalledNudges,
      personaSuggestions: personaSuggestions,
    );
  }

  Future<void> dismissBriefing(DailyBriefing briefing) async {
    final ownerUserId = await _getUserId();
    final briefingKey = '${briefing.dateKey}:${briefing.period.name}';
    if (!await _saveDismissedBriefingKeyFor(ownerUserId, briefingKey)) return;
    if (!await _isStillActiveUser(ownerUserId)) return;
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.dismissal,
      scopeKey: 'briefing:$briefingKey',
      expectedState: 'dismissed',
      timestamp: _clock(),
    );
  }

  Future<void> silenceFor(Duration duration, {DateTime? now}) async {
    final ownerUserId = await _getUserId();
    final currentTime = now ?? _clock();
    final settings = await _loadSettingsFor(ownerUserId);
    final untilDate = currentTime.add(duration).toUtc();
    final until = untilDate.toIso8601String();
    if (!await _saveSettingsFor(
      ownerUserId,
      settings.copyWith(silencedUntilIso: until),
    )) {
      return;
    }
    if (!await _isStillActiveUser(ownerUserId)) return;
    await scheduleNextBriefing();

    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.snooze,
      scopeKey: 'assistant_silence',
      expectedState: 'silenced',
      effectiveUntil: untilDate,
      timestamp: currentTime,
    );
  }

  Future<void> snoozeStalledTask(
    String taskId, {
    Duration duration = const Duration(days: 3),
    DateTime? now,
  }) async {
    final ownerUserId = await _getUserId();
    final currentTime = now ?? _clock();
    final map =
        Map<String, String>.from(await _loadStalledSnoozeMapFor(ownerUserId));
    final untilDate = currentTime.add(duration).toUtc();
    map[taskId] = untilDate.toIso8601String();

    map.removeWhere((_, untilIso) {
      final parsed = DateTime.tryParse(untilIso);
      return parsed == null || !parsed.isAfter(currentTime);
    });

    if (!await _saveStalledSnoozeMapFor(ownerUserId, map)) return;
    if (!await _isStillActiveUser(ownerUserId)) return;
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.snooze,
      scopeKey: 'stalled_task:$taskId',
      expectedState: 'snoozed',
      effectiveUntil: untilDate,
      timestamp: currentTime,
    );
  }

  Future<void> clearStalledSnooze(String taskId) async {
    final ownerUserId = await _getUserId();
    final map =
        Map<String, String>.from(await _loadStalledSnoozeMapFor(ownerUserId));
    if (map.containsKey(taskId)) {
      map.remove(taskId);
      await _saveStalledSnoozeMapFor(ownerUserId, map);
    }
  }
}
