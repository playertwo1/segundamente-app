import 'dart:async';

import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/session_report_service.dart';
import 'package:memex/data/services/topic_service.dart';
import 'package:memex/domain/models/related_sessions.dart';
import 'package:memex/domain/models/topic.dart';
import 'package:memex/utils/logger.dart';

final _logger = getLogger('RelatedSessionsService');

/// Joins report search, topics and session dates for
/// [relatedSessions].
class RelatedSessionsService {
  RelatedSessionsService({
    SessionReportService? reports,
    TopicService? topics,
    ChatSessionStorage? sessions,
  })  : _reports = reports ?? SessionReportService(),
        _topics = topics ?? TopicService(),
        _sessions = sessions ?? ChatSessionStorage.instance;

  final SessionReportService _reports;
  final TopicService _topics;
  final ChatSessionStorage _sessions;

  Future<List<RelatedSession>> find(String userId, String query) async {
    if (query.trim().isEmpty) return const [];

    final reportsFuture = _reports.loadAll(userId, verifyImages: false);
    final metadataFuture = _sessions.listSessionMetadata(userId);
    final topicsFuture = _loadTopics(userId);

    // Prevent unhandled async errors if we return early before awaiting
    // metadataFuture (for example when search yields no hits or throws).
    unawaited(metadataFuture.then<void>((_) {}, onError: (_, __) {}));

    final reports = await reportsFuture;
    final hits = await _reports.search(
      userId: userId,
      query: query,
      reports: reports,
    );
    if (hits.isEmpty) return const [];

    final times = <String, DateTime>{};
    for (final meta in await metadataFuture) {
      final at = DateTime.tryParse('${meta['updated_at'] ?? ''}');
      if (at != null) times['${meta['session_id']}'] = at;
    }

    // A broken topics file must not hide the text matches.
    final topicsResult = await topicsFuture;
    if (topicsResult.error != null) {
      _logger.warning(
        'Topics unreadable, using text matches only',
        topicsResult.error,
        topicsResult.stackTrace,
      );
    }

    return relatedSessions(
      seedHits: hits,
      topics: topicsResult.topics,
      reports: reports,
      sessionTimes: times,
    );
  }

  Future<({List<Topic> topics, Object? error, StackTrace? stackTrace})>
      _loadTopics(String userId) async {
    try {
      return (
        topics: await _topics.load(userId),
        error: null,
        stackTrace: null
      );
    } catch (error, stackTrace) {
      return (topics: const <Topic>[], error: error, stackTrace: stackTrace);
    }
  }
}
