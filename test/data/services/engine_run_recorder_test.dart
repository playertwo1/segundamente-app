import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';

EngineRun _run({
  required String id,
  String profileId = 'p1',
  String source = 'insights',
  String executor = 'local',
  EngineRunStatus status = EngineRunStatus.succeeded,
  EngineRunStage stage = EngineRunStage.saved,
  DateTime? updatedAt,
  List<String> sourceRefs = const <String>[],
}) {
  return EngineRun(
    runId: id,
    profileId: profileId,
    source: source,
    executor: executor,
    status: status,
    stage: stage,
    updatedAt: updatedAt ?? DateTime.utc(2026, 5, 12, 9, 0),
    sourceRefs: sourceRefs,
  );
}

void main() {
  test('EngineRunRecorder notifies ChangeNotifier and stream listeners', () async {
    final recorder = EngineRunRecorder(maxEntries: 2);
    addTearDown(recorder.dispose);

    var notifications = 0;
    recorder.addListener(() => notifications++);

    final emitted = <List<EngineRun>>[];
    final sub = recorder.stream.listen(emitted.add);
    addTearDown(sub.cancel);

    expect(recorder.latest, isNull);
    expect(recorder.length, 0);

    recorder.record(_run(id: 'r1', source: 'insights'));
    recorder.record(_run(id: 'r2', source: 'persona_daily'));
    recorder.record(_run(id: 'r3', source: 'lumen_pc', status: EngineRunStatus.failed));
    await Future<void>.delayed(Duration.zero);

    expect(recorder.length, 2);
    expect(recorder.latest?.runId, 'r3');
    expect(recorder.latestForSource('insights'), isNull);
    expect(recorder.latestForSource('persona_daily')?.runId, 'r2');
    expect(
      recorder.listRecent(status: EngineRunStatus.failed).map((e) => e.runId),
      ['r3'],
    );
    expect(
      recorder.listRecent(source: 'persona_daily').map((e) => e.runId),
      ['r2'],
    );
    expect(notifications, 3);
    expect(emitted.length, 3);
    expect(emitted.last.first.runId, 'r3');

    recorder.clear();
    await Future<void>.delayed(Duration.zero);
    expect(recorder.length, 0);
    expect(recorder.latest, isNull);
    expect(notifications, 4);
    expect(emitted.last, isEmpty);
  });
}
