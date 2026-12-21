import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_task_suggestion.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/daily_briefing_builder.dart';
import 'package:memex/domain/use_cases/persona_suggestion_governor.dart';
import 'package:memex/domain/use_cases/stalled_task_detector.dart';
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

class ActiveAssistantService {
  ActiveAssistantService._({
    DateTime Function()? clock,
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

  Future<ActiveAssistantSettings> loadSettings() => _loadSettings();

  Future<void> saveSettings(ActiveAssistantSettings settings) async {
    await _saveSettings(settings);
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.preferenceChange,
      scopeKey: 'assistant_settings',
      expectedState:
          'suggestions=${settings.personaSuggestionsEnabled}|max=${settings.maxPersonaSuggestionsPerDay}|quiet=${settings.quietHoursEnabled}|stalled=${settings.stalledReminderEnabled}',
      timestamp: _clock(),
    );
  }

  Future<Map<String, String>> loadStalledSnoozeMap() => _loadStalledSnoozeMap();

  Future<void> saveStalledSnoozeMap(Map<String, String> map) =>
      _saveStalledSnoozeMap(map);

  Future<List<PersonaTaskSuggestion>> loadPersonaSuggestions() async {
    try {
      final raw = await _loadPersonaSuggestionsRaw();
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

  Future<void> _savePersonaSuggestions(
    List<PersonaTaskSuggestion> suggestions,
  ) async {
    final json = jsonEncode(suggestions.map((s) => s.toJson()).toList());
    await _savePersonaSuggestionsRaw(json);
  }

  Future<bool> tryAddPersonaSuggestion(
    PersonaTaskSuggestion suggestion, {
    DateTime? now,
  }) async {
    final currentTime = now ?? _clock();
    final settings = await loadSettings();
    final all = await loadPersonaSuggestions();
    final timestamps = all
        .map((s) => DateTime.tryParse(s.createdAt))
        .whereType<DateTime>()
        .toList();

    final allowed = PersonaSuggestionGovernor.canSuggestNow(
      now: currentTime,
      settings: settings,
      recentSuggestionTimestamps: timestamps,
    );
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
    await _savePersonaSuggestions(updated);
    return true;
  }

  static const Duration defaultDismissalLookback = Duration(days: 7);

  Future<void> dismissPersonaSuggestion(
    String suggestionId, {
    DateTime? now,
  }) async {
    final dismissedAtIso = (now ?? _clock()).toUtc().toIso8601String();
    final all = await loadPersonaSuggestions();
    var changed = false;
    final updated = all.map((s) {
      if (s.id == suggestionId && !s.dismissed) {
        changed = true;
        return s.copyWith(dismissed: true, dismissedAt: dismissedAtIso);
      }
      return s;
    }).toList();
    if (changed) {
      await _savePersonaSuggestions(updated);
      await _metricsService?.registerFeedbackDirective(
        type: FeedbackDirectiveType.dismissal,
        scopeKey: 'persona_suggestion:$suggestionId',
        expectedState: 'dismissed',
        timestamp: _clock(),
      );
    }
  }

  /// Builds a privacy-safe snapshot of currently active snoozed task IDs and
  /// recently dismissed persona suggestion metadata for outreach adaptation.
  Future<PersonaOutreachFeedbackSnapshot> loadOutreachFeedbackSnapshot({
    DateTime? now,
    Duration dismissalLookback = defaultDismissalLookback,
  }) async {
    final currentTime = now ?? _clock();
    final snoozeMap = await loadStalledSnoozeMap();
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
    final suggestions = await loadPersonaSuggestions();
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
    final currentTime = now ?? _clock();
    final settings = await loadSettings();
    final snoozeMap = await loadStalledSnoozeMap();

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
        final dismissedKey = await _loadDismissedBriefingKey();
        final briefingKey = '${candidate.dateKey}:${candidate.period.name}';
        if (dismissedKey != briefingKey) {
          briefing = candidate;
        }
      }
    }

    List<PersonaTaskSuggestion> personaSuggestions = const [];
    final allSuggestions = await loadPersonaSuggestions();
    if (settings.personaSuggestionsEnabled &&
        !settings.isSilencedAt(currentTime)) {
      personaSuggestions = [
        for (final s in allSuggestions)
          if (!s.dismissed) s
      ];
    }

    // Evaluate pending feedback directives on this relevant occasion.
    if (_metricsService != null) {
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
      final dismissedBriefingKey = await _loadDismissedBriefingKey();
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
    final briefingKey = '${briefing.dateKey}:${briefing.period.name}';
    await _saveDismissedBriefingKey(briefingKey);
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.dismissal,
      scopeKey: 'briefing:$briefingKey',
      expectedState: 'dismissed',
      timestamp: _clock(),
    );
  }

  Future<void> silenceFor(Duration duration, {DateTime? now}) async {
    final currentTime = now ?? _clock();
    final settings = await loadSettings();
    final untilDate = currentTime.add(duration).toUtc();
    final until = untilDate.toIso8601String();
    await _saveSettings(settings.copyWith(silencedUntilIso: until));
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
    final currentTime = now ?? _clock();
    final map = Map<String, String>.from(await loadStalledSnoozeMap());
    final untilDate = currentTime.add(duration).toUtc();
    map[taskId] = untilDate.toIso8601String();

    map.removeWhere((_, untilIso) {
      final parsed = DateTime.tryParse(untilIso);
      return parsed == null || !parsed.isAfter(currentTime);
    });

    await saveStalledSnoozeMap(map);
    await _metricsService?.registerFeedbackDirective(
      type: FeedbackDirectiveType.snooze,
      scopeKey: 'stalled_task:$taskId',
      expectedState: 'snoozed',
      effectiveUntil: untilDate,
      timestamp: currentTime,
    );
  }

  Future<void> clearStalledSnooze(String taskId) async {
    final map = Map<String, String>.from(await loadStalledSnoozeMap());
    if (map.containsKey(taskId)) {
      map.remove(taskId);
      await saveStalledSnoozeMap(map);
    }
  }
}
