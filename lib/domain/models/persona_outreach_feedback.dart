/// Privacy-safe metadata about a recently dismissed persona suggestion.
///
/// Intentionally omits raw suggestion text, note content, or chat content.
class DismissedSuggestionSignal {
  const DismissedSuggestionSignal({
    required this.suggestionId,
    required this.taskId,
    required this.category,
    required this.timestamp,
    this.characterId,
  });

  final String suggestionId;
  final String taskId;
  final String category;
  final DateTime timestamp;
  final String? characterId;

  Map<String, dynamic> toJson() => {
        'suggestion_id': suggestionId,
        'task_id': taskId,
        'category': category,
        'timestamp': timestamp.toUtc().toIso8601String(),
        if (characterId != null) 'character_id': characterId,
      };
}

/// Snapshot of active snoozes and recent dismissals for persona outreach.
class PersonaOutreachFeedbackSnapshot {
  const PersonaOutreachFeedbackSnapshot({
    this.activeSnoozedTaskIds = const {},
    this.recentDismissedSuggestions = const [],
  });

  static const empty = PersonaOutreachFeedbackSnapshot();

  final Set<String> activeSnoozedTaskIds;
  final List<DismissedSuggestionSignal> recentDismissedSuggestions;

  bool get isEmpty =>
      activeSnoozedTaskIds.isEmpty && recentDismissedSuggestions.isEmpty;

  /// All task and suggestion IDs that should be excluded from outreach.
  Set<String> get excludedIds => {
        ...activeSnoozedTaskIds,
        for (final signal in recentDismissedSuggestions) ...[
          signal.taskId,
          signal.suggestionId,
        ],
      };

  bool isExcludedId(String id) {
    if (activeSnoozedTaskIds.contains(id)) return true;
    for (final signal in recentDismissedSuggestions) {
      if (signal.taskId == id || signal.suggestionId == id) {
        return true;
      }
    }
    return false;
  }

  PersonaFeedbackGate? gateForExcludedId(String id) {
    if (activeSnoozedTaskIds.contains(id)) {
      return PersonaFeedbackGate.snoozedTask;
    }
    for (final signal in recentDismissedSuggestions) {
      if (signal.taskId == id || signal.suggestionId == id) {
        return PersonaFeedbackGate.dismissedSuggestion;
      }
    }
    return null;
  }
}

/// Outreach surface where a feedback gate or adaptation was evaluated.
enum PersonaOutreachChannel {
  dailyMessage('daily_message'),
  characterInitiative('character_initiative');

  const PersonaOutreachChannel(this.wireValue);
  final String wireValue;
}

/// Feedback boundary or signal evaluated during persona outreach.
enum PersonaFeedbackGate {
  quietHours('quiet_hours'),
  temporarySilence('temporary_silence'),
  snoozedTask('snoozed_task'),
  dismissedSuggestion('dismissed_suggestion');

  const PersonaFeedbackGate(this.wireValue);
  final String wireValue;
}

/// Whether the outreach decision respected or overrode the feedback signal.
enum PersonaFeedbackComplianceStatus {
  respected('respected'),
  overridden('overridden');

  const PersonaFeedbackComplianceStatus(this.wireValue);
  final String wireValue;
}

/// Privacy-safe record of a gated or adapted persona outreach decision.
///
/// Never stores raw note, chat, or suggestion message text.
class PersonaFeedbackComplianceEvent {
  const PersonaFeedbackComplianceEvent({
    required this.channel,
    required this.gate,
    required this.status,
    required this.timestamp,
    this.characterId,
    this.targetId,
    this.deferredUntil,
  });

  final PersonaOutreachChannel channel;
  final PersonaFeedbackGate gate;
  final PersonaFeedbackComplianceStatus status;
  final DateTime timestamp;
  final String? characterId;
  final String? targetId;
  final DateTime? deferredUntil;

  Map<String, dynamic> toJson() => {
        'channel': channel.wireValue,
        'gate': gate.wireValue,
        'status': status.wireValue,
        'timestamp': timestamp.toUtc().toIso8601String(),
        if (characterId != null) 'character_id': characterId,
        if (targetId != null) 'target_id': targetId,
        if (deferredUntil != null)
          'deferred_until': deferredUntil!.toUtc().toIso8601String(),
      };
}
