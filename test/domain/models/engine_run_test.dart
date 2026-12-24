import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';

EngineRun _makeRun({
  required String runId,
  String profileId = 'profile_a',
  String source = 'insight',
  String executor = 'insight_worker',
  EngineRunStatus status = EngineRunStatus.pending,
  EngineRunStage stage = EngineRunStage.scheduled,
  String? reasonCode,
  DateTime? updatedAt,
  List<String> sourceRefs = const <String>[],
  String? sanitizedError,
}) {
  return EngineRun(
    runId: runId,
    profileId: profileId,
    source: source,
    executor: executor,
    status: status,
    stage: stage,
    reasonCode: reasonCode,
    updatedAt: updatedAt ?? DateTime.utc(2026, 12, 20, 12, 0),
    sourceRefs: sourceRefs,
    sanitizedError: sanitizedError,
  );
}

void main() {
  group('EngineRun', () {
    test('roundtrips all fields through JSON', () {
      final original = _makeRun(
        runId: 'run-1',
        profileId: 'persona-1',
        source: 'persona_notification',
        executor: 'notification_scheduler',
        status: EngineRunStatus.skipped,
        stage: EngineRunStage.blocked,
        reasonCode: 'quiet_hours',
        updatedAt: DateTime.utc(2026, 12, 20, 15, 30, 45),
        sourceRefs: const <String>['fact:1', 'card:2'],
        sanitizedError: 'rate_limited',
      );

      final decoded = EngineRun.fromJson(original.toJson());

      expect(decoded.runId, original.runId);
      expect(decoded.profileId, original.profileId);
      expect(decoded.source, original.source);
      expect(decoded.executor, original.executor);
      expect(decoded.status, original.status);
      expect(decoded.stage, original.stage);
      expect(decoded.reasonCode, original.reasonCode);
      expect(decoded.updatedAt, original.updatedAt);
      expect(decoded.sourceRefs, original.sourceRefs);
      expect(decoded.sanitizedError, original.sanitizedError);
    });

    test('roundtrips minimal JSON with defaults for optional fields', () {
      final original = _makeRun(
        runId: 'run-2',
        status: EngineRunStatus.succeeded,
        stage: EngineRunStage.saved,
      );

      final decoded = EngineRun.fromJson(original.toJson());

      expect(decoded.reasonCode, isNull);
      expect(decoded.sanitizedError, isNull);
      expect(decoded.sourceRefs, isEmpty);
      expect(decoded.status, EngineRunStatus.succeeded);
      expect(decoded.stage, EngineRunStage.saved);
    });

    test('copyWith updates requested fields and clears nullable fields', () {
      final base = _makeRun(
        runId: 'run-3',
        status: EngineRunStatus.failed,
        stage: EngineRunStage.attempted,
        reasonCode: 'network_down',
        sanitizedError: 'timeout',
        sourceRefs: const <String>['fact:9'],
      );

      final updated = base.copyWith(
        status: EngineRunStatus.succeeded,
        stage: EngineRunStage.read,
        clearReasonCode: true,
        clearSanitizedError: true,
        sourceRefs: const <String>['fact:9', 'card:10'],
      );

      expect(updated.runId, base.runId);
      expect(updated.profileId, base.profileId);
      expect(updated.source, base.source);
      expect(updated.executor, base.executor);
      expect(updated.status, EngineRunStatus.succeeded);
      expect(updated.stage, EngineRunStage.read);
      expect(updated.reasonCode, isNull);
      expect(updated.sanitizedError, isNull);
      expect(updated.sourceRefs, const <String>['fact:9', 'card:10']);
      expect(base.reasonCode, 'network_down');
      expect(base.sanitizedError, 'timeout');
    });
  });

  group('EngineRunRecorder', () {
    test('upserts by runId without duplicating entries', () {
      final recorder = EngineRunRecorder();
      recorder.record(_makeRun(runId: 'run-a', stage: EngineRunStage.started));
      recorder.record(_makeRun(runId: 'run-b', stage: EngineRunStage.started));
      recorder.record(
        _makeRun(
          runId: 'run-a',
          status: EngineRunStatus.succeeded,
          stage: EngineRunStage.accepted,
        ),
      );

      expect(recorder.length, 2);
      final recent = recorder.listRecent();
      expect(recent.map((r) => r.runId), <String>['run-a', 'run-b']);
      expect(recent.first.status, EngineRunStatus.succeeded);
      expect(recent.first.stage, EngineRunStage.accepted);
    });

    test('latestForSource returns the most recent matching run', () {
      final recorder = EngineRunRecorder();
      recorder.record(_makeRun(runId: 'i-1', source: 'insight'));
      recorder.record(_makeRun(runId: 'n-1', source: 'notification'));
      recorder.record(
        _makeRun(
          runId: 'i-2',
          source: 'insight',
          status: EngineRunStatus.succeeded,
          stage: EngineRunStage.saved,
        ),
      );

      expect(recorder.latestForSource('insight')?.runId, 'i-2');
      expect(recorder.latestForSource('notification')?.runId, 'n-1');
      expect(recorder.latestForSource('unknown'), isNull);
    });

    test('listRecent filters by profileId and respects limit', () {
      final recorder = EngineRunRecorder();
      recorder.record(_makeRun(runId: '1', profileId: 'p1'));
      recorder.record(_makeRun(runId: '2', profileId: 'p2'));
      recorder.record(_makeRun(runId: '3', profileId: 'p1'));
      recorder.record(_makeRun(runId: '4', profileId: 'p1'));

      final p1All = recorder.listRecent(profileId: 'p1');
      expect(p1All.map((r) => r.runId), <String>['4', '3', '1']);

      final p1Limited = recorder.listRecent(profileId: 'p1', limit: 2);
      expect(p1Limited.map((r) => r.runId), <String>['4', '3']);

      expect(recorder.listRecent(limit: 0), isEmpty);
    });

    test('enforces FIFO limit of 200 entries', () {
      final recorder = EngineRunRecorder();
      for (var i = 0; i < 205; i++) {
        recorder.record(_makeRun(runId: 'run-$i'));
      }

      expect(recorder.length, EngineRunRecorder.defaultMaxEntries);
      final recent = recorder.listRecent();
      expect(recent.length, 200);
      expect(recent.first.runId, 'run-204');
      expect(recent.last.runId, 'run-5');
    });
  });
}
