import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/chat_session_storage.dart';
import 'package:memex/data/services/related_sessions_service.dart';
import 'package:memex/data/services/session_report_service.dart';
import 'package:memex/data/services/topic_service.dart';
import 'package:memex/domain/models/report_memory.dart';
import 'package:memex/domain/models/session_report.dart';
import 'package:memex/domain/models/topic.dart';

class _Reports extends Fake implements SessionReportService {
  _Reports(this.reports, {this.onLoadAll});

  final List<SessionReport> reports;
  final Future<List<SessionReport>> Function()? onLoadAll;
  var loadAllCalls = 0;
  bool? lastVerifyImages;
  List<SessionReport>? lastSearchReports;

  @override
  Future<List<ReportHit>> search({
    required String userId,
    required String query,
    List<SessionReport>? reports,
  }) async {
    lastSearchReports = reports;
    return searchReports(reports ?? this.reports, query);
  }

  @override
  Future<List<SessionReport>> loadAll(
    String userId, {
    bool verifyImages = true,
  }) async {
    loadAllCalls++;
    lastVerifyImages = verifyImages;
    if (onLoadAll != null) return onLoadAll!();
    return reports;
  }
}

class _BrokenTopics extends Fake implements TopicService {
  var loadCalls = 0;

  @override
  Future<List<Topic>> load(String userId) async {
    loadCalls++;
    throw const FormatException('topic schema');
  }
}

class _Topics extends Fake implements TopicService {
  _Topics(this.topics, {this.onLoad});

  final List<Topic> topics;
  final Future<List<Topic>> Function()? onLoad;
  var loadCalls = 0;

  @override
  Future<List<Topic>> load(String userId) async {
    loadCalls++;
    if (onLoad != null) return onLoad!();
    return topics;
  }
}

class _Sessions extends Fake implements ChatSessionStorage {
  _Sessions({
    this.metadata = const [],
    this.onList,
  });

  final List<Map<String, dynamic>> metadata;
  final Future<List<Map<String, dynamic>>> Function()? onList;
  var listCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> listSessionMetadata(String userId) async {
    listCalls++;
    if (onList != null) return onList!();
    return metadata;
  }
}

SessionReport _report(String sessionId, String title, String text) {
  return SessionReport(
    schemaVersion: sessionReportSchemaVersion,
    sessionId: sessionId,
    kind: ReportKind.reuniao,
    title: title,
    sections: const [ReportItemKind.followUp],
    items: [
      ReportItem(
        id: 'i_$sessionId',
        kind: ReportItemKind.followUp,
        text: text,
        status: ReportItemStatus.approved,
        assignee: reportAssigneeUnknown,
        due: reportDueUnknown,
        source: ReportSource(segmentId: 's', excerpt: text),
      ),
    ],
  );
}

void main() {
  test('unreadable topics file still returns the text matches', () async {
    final report = _report('s1', 'Reunião', 'comprar cimento');
    final reports = _Reports([report]);
    final service = RelatedSessionsService(
      reports: reports,
      topics: _BrokenTopics(),
      sessions: _Sessions(),
    );

    final found = await service.find('u', 'cimento');

    expect(found.map((r) => r.sessionId), ['s1']);
    expect(found.single.isSeed, isTrue);
    expect(reports.loadAllCalls, 1);
    expect(reports.lastVerifyImages, isFalse);
    expect(reports.lastSearchReports, [report]);
  });

  test('loads reports once and orders topic siblings by shared topics and time',
      () async {
    final seed = _report('s1', 'Obra', 'comprar cimento');
    final olderSibling = _report('s2', 'Fornecedor', 'orçamento de areia');
    final newerSibling = _report('s3', 'Entrega', 'agendar caminhão');
    final reports = _Reports([seed, olderSibling, newerSibling]);
    final topics = _Topics(const [
      Topic(
        id: 't1',
        name: 'Reforma',
        isProject: true,
        sessionIds: ['s1', 's2', 's3'],
      ),
    ]);
    final sessions = _Sessions(metadata: const [
      {'session_id': 's1', 'updated_at': '2026-10-01T10:00:00Z'},
      {'session_id': 's2', 'updated_at': '2026-10-02T10:00:00Z'},
      {'session_id': 's3', 'updated_at': '2026-10-05T10:00:00Z'},
    ]);
    final service = RelatedSessionsService(
      reports: reports,
      topics: topics,
      sessions: sessions,
    );

    final found = await service.find('u', 'cimento');

    expect(found.map((r) => r.sessionId).toList(), ['s1', 's3', 's2']);
    expect(found.map((r) => r.isSeed).toList(), [true, false, false]);
    expect(found.map((r) => r.sharedTopics).toList(), [1, 1, 1]);
    expect(reports.loadAllCalls, 1);
    expect(reports.lastVerifyImages, isFalse);
    expect(reports.lastSearchReports, hasLength(3));
  });

  test('zero hits returns early without waiting for metadata or topics',
      () async {
    final metadataCompleter = Completer<List<Map<String, dynamic>>>();
    final topicsCompleter = Completer<List<Topic>>();
    final reports = _Reports([_report('s1', 'Reunião', 'comprar cimento')]);
    final service = RelatedSessionsService(
      reports: reports,
      topics: _Topics(const [], onLoad: () => topicsCompleter.future),
      sessions: _Sessions(onList: () => metadataCompleter.future),
    );

    final found = await service.find('u', 'inexistente');

    expect(found, isEmpty);
    expect(reports.loadAllCalls, 1);

    // Rejecting background futures after early return must not cause unhandled
    // async errors.
    metadataCompleter.completeError(StateError('metadata failed'));
    topicsCompleter.completeError(const FormatException('topics failed'));
    await Future<void>.delayed(Duration.zero);
  });

  test('blank query returns empty without any storage reads', () async {
    final reports = _Reports([_report('s1', 'Reunião', 'comprar cimento')]);
    final topics = _Topics(const []);
    final sessions = _Sessions();
    final service = RelatedSessionsService(
      reports: reports,
      topics: topics,
      sessions: sessions,
    );

    final found = await service.find('u', '   ');

    expect(found, isEmpty);
    expect(reports.loadAllCalls, 0);
    expect(topics.loadCalls, 0);
    expect(sessions.listCalls, 0);
  });

  test('starts report, metadata, and topic loads concurrently', () async {
    final reportsCompleter = Completer<List<SessionReport>>();
    final metadataCompleter = Completer<List<Map<String, dynamic>>>();
    final topicsCompleter = Completer<List<Topic>>();

    final report = _report('s1', 'Reunião', 'comprar cimento');
    final reports = _Reports(
      [report],
      onLoadAll: () => reportsCompleter.future,
    );
    final topics = _Topics(
      const [],
      onLoad: () => topicsCompleter.future,
    );
    final sessions = _Sessions(
      onList: () => metadataCompleter.future,
    );
    final service = RelatedSessionsService(
      reports: reports,
      topics: topics,
      sessions: sessions,
    );

    final future = service.find('u', 'cimento');

    // All three reads are already in flight before any completes.
    expect(reports.loadAllCalls, 1);
    expect(sessions.listCalls, 1);
    expect(topics.loadCalls, 1);

    reportsCompleter.complete([report]);
    metadataCompleter.complete(const []);
    topicsCompleter.complete(const []);

    final found = await future;
    expect(found.map((r) => r.sessionId), ['s1']);
  });
}
