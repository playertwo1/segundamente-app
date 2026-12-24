import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/data/services/persona_metrics_service.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/utils/logger.dart';

typedef PersonaFeedbackComplianceRecorder = Future<void> Function(
  PersonaFeedbackComplianceEvent event,
);

/// Delegates privacy-safe persona outreach feedback compliance events directly
/// to [PersonaMetricsService] and emits structured opaque logs.
///
/// Only structured enum values, timestamps, and opaque hashes are logged or
/// persisted; no separate write-only preference key is maintained.
class PersonaOutreachFeedbackLogger {
  PersonaOutreachFeedbackLogger._({
    PersonaMetricsService? metricsService,
  }) : _metricsService = metricsService ?? PersonaMetricsService.instance;

  @visibleForTesting
  factory PersonaOutreachFeedbackLogger.forTesting({
    PersonaMetricsService? metricsService,
  }) =>
      PersonaOutreachFeedbackLogger._(metricsService: metricsService);

  static final PersonaOutreachFeedbackLogger instance =
      PersonaOutreachFeedbackLogger._();

  final PersonaMetricsService _metricsService;
  final _logger = getLogger('PersonaOutreachFeedbackLogger');

  Future<void> record(
    PersonaFeedbackComplianceEvent event, {
    String? userId,
  }) async {
    _logger.info(
      jsonEncode({
        'channel': event.channel.wireValue,
        'gate': event.gate.wireValue,
        'status': event.status.wireValue,
        'timestamp': event.timestamp.toUtc().toIso8601String(),
        if (event.characterId != null && event.characterId!.trim().isNotEmpty)
          'character_id_hash': opaqueMetricHash(event.characterId!),
        if (event.targetId != null && event.targetId!.trim().isNotEmpty)
          'target_id_hash': opaqueMetricHash(event.targetId!),
        if (event.deferredUntil != null)
          'deferred_until': event.deferredUntil!.toUtc().toIso8601String(),
      }),
    );
    try {
      await _metricsService.recordOutreachFeedbackCompliance(
        userId: userId,
        event: event,
      );
    } catch (_) {
      // Best-effort local persistence; never fail outreach on metrics storage.
    }
  }
}
