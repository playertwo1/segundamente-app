import 'dart:io';

import 'package:logging/logging.dart';
import 'package:memex/data/services/jsonl_file_store.dart';
import 'package:memex/domain/models/re_engagement_metrics.dart';
import 'package:memex/domain/use_cases/re_engagement_metrics_aggregator.dart';
import 'package:memex/utils/logger.dart';
import 'package:path/path.dart' as path;
import 'package:synchronized/synchronized.dart';
import 'package:uuid/uuid.dart';

/// Dedicated local-first, privacy-safe metrics store for persona re-engagement
/// and reminder reliability.
///
/// Events are persisted as daily append-only JSONL files under:
/// `workspace/_<userId>/_System/ReEngagementMetrics/YYYY-MM-DD.jsonl`
///
/// Every write is validated by [ReEngagementMetricsSchemaGuard] to guarantee
/// zero raw note text, card titles, todo titles, or chat bodies enter the store.
/// Storage I/O errors are caught and logged so metric recording never blocks
/// notification delivery.
class ReEngagementMetricsService {
  ReEngagementMetricsService({
    required this.dataRoot,
    JsonlFileStore? jsonlStore,
    DateTime Function()? clock,
    String Function()? idGenerator,
  })  : _jsonlStore = jsonlStore ??
            JsonlFileStore(loggerName: 'ReEngagementMetricsJsonlStore'),
        _clock = clock ?? DateTime.now,
        _idGenerator = idGenerator ?? _defaultUuid.v4;

  static const Uuid _defaultUuid = Uuid();
  static final Map<String, Lock> _fileLocks = {};

  final String dataRoot;
  final JsonlFileStore _jsonlStore;
  final DateTime Function() _clock;
  final String Function() _idGenerator;
  final Logger _logger = getLogger('ReEngagementMetricsService');

  /// Directory containing daily JSONL metric files for [userId].
  String getMetricsDirectoryPath(String userId) {
    return path.join(
      dataRoot,
      'workspace',
      '_$userId',
      '_System',
      'ReEngagementMetrics',
    );
  }

  /// Daily JSONL file path for [userId] and [localDateKey] (`YYYY-MM-DD`).
  String getDailyMetricsPath(String userId, String localDateKey) {
    return path.join(getMetricsDirectoryPath(userId), '$localDateKey.jsonl');
  }

  /// Directory containing optional privacy-safe weekly JSON summary exports.
  String getExportsDirectoryPath(String userId) {
    return path.join(getMetricsDirectoryPath(userId), 'exports');
  }

  /// Validates [payload] with [ReEngagementMetricsSchemaGuard] and appends it
  /// to the appropriate daily JSONL file.
  ///
  /// Throws [ReEngagementMetricsSchemaException] if [payload] contains any
  /// forbidden free-text field or violates the privacy-safe schema.
  /// Catches filesystem/I/O errors (returning `false`) so storage failures
  /// never block callers.
  Future<bool> recordRawPayload({
    required String userId,
    required Map<String, dynamic> payload,
  }) async {
    ReEngagementMetricsSchemaGuard.validatePayload(payload);
    final dateKey = payload['local_date_key'] as String;
    return _appendValidatedPayloadBestEffort(
      userId: userId,
      localDateKey: dateKey,
      payload: payload,
    );
  }

  /// Records a typed [ReEngagementMetricEvent].
  ///
  /// Schema validation always runs first; filesystem errors are caught and
  /// logged so metric writes remain best-effort and non-blocking.
  Future<bool> recordEvent({
    required String userId,
    required ReEngagementMetricEvent event,
  }) async {
    final payload = event.toJson();
    return _appendValidatedPayloadBestEffort(
      userId: userId,
      localDateKey: event.localDateKey,
      payload: payload,
    );
  }

  /// Family 1: Records a persona delivery attempt (foreground or screen-locked
  /// background run), separating `contextual_nudge` vs `daily_greeting`.
  Future<bool> recordPersonaDelivery({
    required String userId,
    required PersonaMessageKind messageKind,
    required PersonaDeliveryOutcome outcome,
    String? episodeId,
    String? characterId,
    String? factId,
    bool? screenLocked,
    bool? hasReferenceLink,
    DateTime? timestamp,
  }) {
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.personaDelivery,
      timestamp: timestamp ?? _clock(),
      outcome: outcome.wireValue,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      factId: factId,
      screenLocked: screenLocked,
      hasReferenceLink: hasReferenceLink,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Records a notification-open-only event. Tracked for diagnostics but
  /// explicitly excluded from meaningful return rate.
  Future<bool> recordNotificationOpen({
    required String userId,
    PersonaMessageKind? messageKind,
    String? episodeId,
    String? characterId,
    DateTime? timestamp,
  }) {
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.notificationOpen,
      timestamp: timestamp ?? _clock(),
      outcome: NotificationOpenOutcome.notificationOpenOnly.wireValue,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Family 2: Records a meaningful return action (`reply`, `note_revisit`,
  /// `idea_edit`, `next_step`) attributable to a persona delivery within 24h.
  Future<bool> recordMeaningfulReturn({
    required String userId,
    required MeaningfulReturnAction action,
    required String episodeId,
    PersonaMessageKind? messageKind,
    String? characterId,
    String? factId,
    String? taskId,
    DateTime? timestamp,
  }) {
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.meaningfulReturn,
      timestamp: timestamp ?? _clock(),
      outcome: action.wireValue,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      factId: factId,
      taskId: taskId,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Family 3: Records a quick relevance sample (thumbs up/down) by [episodeId]
  /// along with whether a reference link was present.
  Future<bool> recordContextRelevance({
    required String userId,
    required String episodeId,
    required bool isRelevant,
    PersonaMessageKind? messageKind,
    String? characterId,
    String? factId,
    bool? hasReferenceLink,
    DateTime? timestamp,
  }) {
    final outcome = isRelevant
        ? ContextRelevanceOutcome.thumbsUp
        : ContextRelevanceOutcome.thumbsDown;
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.contextRelevance,
      timestamp: timestamp ?? _clock(),
      outcome: outcome.wireValue,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      factId: factId,
      isRelevant: isRelevant,
      hasReferenceLink: hasReferenceLink,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Family 4: Records a reminder lifecycle event (`scheduled`,
  /// `delivered_on_time`, `delivered_late`, `missed`, `duplicate`,
  /// `tap_verified`, `tap_mismatch`, `cancelled`).
  Future<bool> recordReminderLifecycle({
    required String userId,
    required String taskId,
    required ReminderLifecycleOutcome outcome,
    DateTime? scheduledAtUtc,
    int? deliveryDeltaSeconds,
    bool? tapTargetMatched,
    DateTime? timestamp,
  }) {
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.reminderLifecycle,
      timestamp: timestamp ?? _clock(),
      outcome: outcome.wireValue,
      taskId: taskId,
      scheduledAtUtc: scheduledAtUtc,
      deliveryDeltaSeconds: deliveryDeltaSeconds,
      tapTargetMatched: tapTargetMatched,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Family 5: Records a feedback adaptation event (`snooze`, `dismissal`,
  /// `quiet_hours_suppressed`, `quiet_hours_violated`, `preference_compliant`,
  /// `preference_violated`).
  Future<bool> recordFeedbackAdaptation({
    required String userId,
    required FeedbackAdaptationOutcome outcome,
    PersonaMessageKind? messageKind,
    String? episodeId,
    String? characterId,
    String? taskId,
    bool? withinQuietHours,
    bool? preferenceCompliant,
    DateTime? timestamp,
  }) {
    final event = ReEngagementMetricEvent.create(
      eventId: _idGenerator(),
      family: ReEngagementEventFamily.feedbackAdaptation,
      timestamp: timestamp ?? _clock(),
      outcome: outcome.wireValue,
      messageKind: messageKind,
      episodeId: episodeId,
      characterId: characterId,
      taskId: taskId,
      withinQuietHours: withinQuietHours,
      preferenceCompliant: preferenceCompliant,
    );
    return recordEvent(userId: userId, event: event);
  }

  /// Reads all valid [ReEngagementMetricEvent] rows for [userId] between
  /// [startLocalDate] and [endLocalDate] (inclusive).
  Future<List<ReEngagementMetricEvent>> readEvents({
    required String userId,
    required DateTime startLocalDate,
    required DateTime endLocalDate,
  }) async {
    final start = DateTime(
      startLocalDate.year,
      startLocalDate.month,
      startLocalDate.day,
    );
    final end = DateTime(
      endLocalDate.year,
      endLocalDate.month,
      endLocalDate.day,
    );
    if (end.isBefore(start)) return const [];

    final events = <ReEngagementMetricEvent>[];
    var current = start;
    while (!current.isAfter(end)) {
      final dateKey = formatMetricsLocalDateKey(current);
      final filePath = getDailyMetricsPath(userId, dateKey);
      final file = File(filePath);
      if (await file.exists()) {
        final lock = _fileLocks.putIfAbsent(filePath, () => Lock());
        final rows = await lock.synchronized(
          () => _jsonlStore.readAllRecoveringTail(file),
        );
        for (final row in rows) {
          try {
            events.add(ReEngagementMetricEvent.fromJson(row));
          } catch (error) {
            _logger.warning(
              'Skipping invalid re-engagement metric row in $filePath: $error',
            );
          }
        }
      }
      current = current.add(const Duration(days: 1));
    }
    return events;
  }

  /// Computes a deterministic weekly summary over [windowDays] local days
  /// ending at [windowEndLocal] (defaults to today on this service's clock).
  ///
  /// Reads one extra day after [windowEndLocal] so meaningful returns within
  /// 24h of a last-day delivery that cross midnight are still attributed.
  Future<WeeklyReEngagementSummary> computeWeeklySummary({
    required String userId,
    DateTime? windowEndLocal,
    int windowDays = 7,
    Duration meaningfulReturnWindow = kMeaningfulReturnWindow,
    int reminderOnTimeThresholdSeconds = kReminderOnTimeThresholdSeconds,
  }) async {
    final now = _clock();
    final end = windowEndLocal ?? now;
    final normalizedEnd = DateTime(end.year, end.month, end.day);
    final normalizedStart = normalizedEnd.subtract(
      Duration(days: windowDays - 1),
    );
    final events = await readEvents(
      userId: userId,
      startLocalDate: normalizedStart,
      endLocalDate: normalizedEnd.add(const Duration(days: 1)),
    );
    return ReEngagementMetricsAggregator.aggregateWeekly(
      events: events,
      windowEndLocal: normalizedEnd,
      windowDays: windowDays,
      meaningfulReturnWindow: meaningfulReturnWindow,
      reminderOnTimeThresholdSeconds: reminderOnTimeThresholdSeconds,
      generatedAtUtc: now.toUtc(),
    );
  }

  /// Computes and returns a privacy-safe JSON string for the weekly summary.
  Future<String> exportWeeklySummaryJson({
    required String userId,
    DateTime? windowEndLocal,
    int windowDays = 7,
    bool pretty = true,
  }) async {
    final summary = await computeWeeklySummary(
      userId: userId,
      windowEndLocal: windowEndLocal,
      windowDays: windowDays,
    );
    return summary.toPrivacySafeJsonString(pretty: pretty);
  }

  /// Writes the privacy-safe weekly JSON summary to
  /// `workspace/_<userId>/_System/ReEngagementMetrics/exports/`.
  Future<File> writeWeeklySummaryExport({
    required String userId,
    DateTime? windowEndLocal,
    int windowDays = 7,
    bool pretty = true,
  }) async {
    final summary = await computeWeeklySummary(
      userId: userId,
      windowEndLocal: windowEndLocal,
      windowDays: windowDays,
    );
    final exportsDir = Directory(getExportsDirectoryPath(userId));
    await exportsDir.create(recursive: true);
    final fileName =
        'weekly_summary_${summary.windowStartLocalDate}_to_${summary.windowEndLocalDate}.json';
    final file = File(path.join(exportsDir.path, fileName));
    await file.writeAsString(
      '${summary.toPrivacySafeJsonString(pretty: pretty)}\n',
      flush: true,
    );
    return file;
  }

  Future<bool> _appendValidatedPayloadBestEffort({
    required String userId,
    required String localDateKey,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final filePath = getDailyMetricsPath(userId, localDateKey);
      final lock = _fileLocks.putIfAbsent(filePath, () => Lock());
      await lock.synchronized(() async {
        await _jsonlStore.append(File(filePath), [payload]);
      });
      return true;
    } catch (error, stackTrace) {
      _logger.warning(
        'Best-effort re-engagement metric write failed',
        error,
        stackTrace,
      );
      return false;
    }
  }
}
