import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/domain/models/persona_outreach_feedback.dart';
import 'package:memex/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef PersonaFeedbackComplianceRecorder = Future<void> Function(
  PersonaFeedbackComplianceEvent event,
);

/// Records privacy-safe feedback compliance events for persona outreach.
///
/// Only structured enum values, timestamps, and opaque IDs are logged or stored.
class PersonaOutreachFeedbackLogger {
  PersonaOutreachFeedbackLogger._({
    Future<SharedPreferences> Function()? getPrefs,
  }) : _getPrefs = getPrefs ?? SharedPreferences.getInstance;

  @visibleForTesting
  factory PersonaOutreachFeedbackLogger.forTesting({
    Future<SharedPreferences> Function()? getPrefs,
  }) =>
      PersonaOutreachFeedbackLogger._(getPrefs: getPrefs);

  static final PersonaOutreachFeedbackLogger instance =
      PersonaOutreachFeedbackLogger._();

  static const String prefsKey = 'persona_outreach_feedback_events_v1';
  static const int maxStoredEvents = 100;

  final Future<SharedPreferences> Function() _getPrefs;
  final _logger = getLogger('PersonaOutreachFeedbackLogger');

  Future<void> record(PersonaFeedbackComplianceEvent event) async {
    final encodedEvent = event.toJson();
    _logger.info(jsonEncode(encodedEvent));
    try {
      final prefs = await _getPrefs();
      final existingRaw = prefs.getString(prefsKey);
      final events = <Map<String, dynamic>>[];
      if (existingRaw != null && existingRaw.isNotEmpty) {
        final decoded = jsonDecode(existingRaw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              events.add(Map<String, dynamic>.from(item));
            }
          }
        }
      }
      events.add(encodedEvent);
      final bounded = events.length > maxStoredEvents
          ? events.sublist(events.length - maxStoredEvents)
          : events;
      await prefs.setString(prefsKey, jsonEncode(bounded));
    } catch (_) {
      // Best-effort local persistence; never fail outreach on log storage.
    }
  }
}
