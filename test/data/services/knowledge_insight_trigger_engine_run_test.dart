import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/knowledge_insight_trigger_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/domain/models/system_event.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late Directory tempRoot;
  late String userId;
  late LocalTaskExecutor executor;
  late EngineRunRecorder recorder;
  late KnowledgeInsightTriggerService trigger;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(db);
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    userId = 'insight_engine_run_${DateTime.now().microsecondsSinceEpoch}';
    await UserStorage.saveUser(userId);
    tempRoot = await Directory.systemTemp.createTemp('memex_insight_run_');
    await FileSystemService.init(tempRoot.path);
    executor = LocalTaskExecutor.forTesting(db: db);
    recorder = EngineRunRecorder();
    trigger = KnowledgeInsightTriggerService(
      executor: executor,
      recorder: recorder,
      debounce: Duration.zero,
    );
  });

  tearDown(() async {
    await executor.stop();
    for (var attempt = 0; await tempRoot.exists(); attempt++) {
      try {
        await tempRoot.delete(recursive: true);
      } on PathAccessException {
        if (attempt >= 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    await db.close();
  });

  var counter = 0;
  Future<String> saveRecord(
    String text, {
    List<UiConfig> ui = const [],
    List<String> tags = const ['obra'],
  }) async {
    final factId = '2026/11/05.md#ts_${++counter}';
    await FileSystemService.instance.safeWriteCardFile(
      userId,
      factId,
      CardData(
        factId: factId,
        timestamp: 1762300000 + counter,
        status: 'completed',
        tags: tags,
        uiConfigs: ui,
        fact: text,
      ),
    );
    return factId;
  }

  SystemEvent<UserInputSubmittedPayload> saved(String factId) => SystemEvent(
        type: SystemEventTypes.userInputSubmitted,
        source: 'test',
        payload: UserInputSubmittedPayload(
          factId: factId,
          assetPaths: const [],
          combinedText: '',
          markdownEntry: '',
          createdAtTs: 1762300000,
          pkmCreatedAtTs: 1762300000,
        ),
      );

  group('onRecordSaved EngineRun recording', () {
    test('records skipped/empty_fact_id when factId is empty', () async {
      expect(await trigger.onRecordSaved(userId, saved('')), isFalse);

      final run = recorder.latestForSource('knowledge_insight_trigger');
      expect(run, isNotNull);
      expect(run!.profileId, userId);
      expect(run.executor, insightTaskType);
      expect(run.status, EngineRunStatus.skipped);
      expect(run.stage, EngineRunStage.blocked);
      expect(run.reasonCode, 'empty_fact_id');
      expect(run.sourceRefs, isEmpty);
    });

    test('records skipped/not_eligible for missing or ineligible card',
        () async {
      const missingId = '2026/11/05.md#ts_404';
      expect(await trigger.onRecordSaved(userId, saved(missingId)), isFalse);

      final runMissing = recorder.latestForSource('knowledge_insight_trigger');
      expect(runMissing, isNotNull);
      expect(runMissing!.status, EngineRunStatus.skipped);
      expect(runMissing.stage, EngineRunStage.blocked);
      expect(runMissing.reasonCode, 'not_eligible');
      expect(runMissing.sourceRefs, [missingId]);

      final emptyId = await saveRecord('   ');
      expect(await trigger.onRecordSaved(userId, saved(emptyId)), isFalse);

      final runEmpty = recorder.latestForSource('knowledge_insight_trigger');
      expect(runEmpty!.status, EngineRunStatus.skipped);
      expect(runEmpty.reasonCode, 'not_eligible');
      expect(runEmpty.sourceRefs, [emptyId]);
    });

    test('records pending/enqueued and then skipped/already_analyzed',
        () async {
      final id = await saveRecord('concreto da laje');

      expect(await trigger.onRecordSaved(userId, saved(id)), isTrue);
      final enqueued = recorder.latestForSource('knowledge_insight_trigger');
      expect(enqueued, isNotNull);
      expect(enqueued!.status, EngineRunStatus.pending);
      expect(enqueued.stage, EngineRunStage.scheduled);
      expect(enqueued.reasonCode, 'enqueued');
      expect(enqueued.sourceRefs, [id]);

      await db.update(db.tasks).write(
            const TasksCompanion(status: Value('completed')),
          );

      expect(await trigger.onRecordSaved(userId, saved(id)), isFalse);
      final duplicate = recorder.latestForSource('knowledge_insight_trigger');
      expect(duplicate, isNotNull);
      expect(duplicate!.status, EngineRunStatus.skipped);
      expect(duplicate.stage, EngineRunStage.blocked);
      expect(duplicate.reasonCode, 'already_analyzed');
      expect(duplicate.sourceRefs, [id]);
    });
  });

  group('requestManualInsightAnalysis EngineRun recording', () {
    test('records skipped/no_eligible_records when workspace is empty',
        () async {
      expect(
        await requestManualInsightAnalysis(
          userId,
          executor: executor,
          recorder: recorder,
        ),
        isFalse,
      );

      final run = recorder.latestForSource('knowledge_insight_manual');
      expect(run, isNotNull);
      expect(run!.status, EngineRunStatus.skipped);
      expect(run.stage, EngineRunStage.blocked);
      expect(run.reasonCode, 'no_eligible_records');
    });

    test('records pending/enqueued and then skipped/already_running', () async {
      final id = await saveRecord('registro para analise manual');

      expect(
        await requestManualInsightAnalysis(
          userId,
          executor: executor,
          recorder: recorder,
        ),
        isTrue,
      );
      final enqueued = recorder.latestForSource('knowledge_insight_manual');
      expect(enqueued, isNotNull);
      expect(enqueued!.status, EngineRunStatus.pending);
      expect(enqueued.stage, EngineRunStage.scheduled);
      expect(enqueued.reasonCode, 'enqueued');
      expect(enqueued.sourceRefs, [id]);

      expect(
        await requestManualInsightAnalysis(
          userId,
          executor: executor,
          recorder: recorder,
        ),
        isFalse,
      );
      final blocked = recorder.latestForSource('knowledge_insight_manual');
      expect(blocked, isNotNull);
      expect(blocked!.status, EngineRunStatus.skipped);
      expect(blocked.stage, EngineRunStage.blocked);
      expect(blocked.reasonCode, 'already_running');
    });

    test('records skipped/not_due for periodic analysis inside interval',
        () async {
      await saveRecord('registro antigo');
      final taskId = await executor.enqueueTask(
        userId: userId,
        taskType: insightTaskType,
        payload: const {},
        bizId: insightManualBatchKey(userId),
      );
      final recentSec = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 3600;
      await (db.update(db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(
          status: const Value('completed'),
          completedAt: Value(recentSec),
        ),
      );

      expect(
        await requestPeriodicInsightAnalysis(
          userId,
          executor: executor,
          recorder: recorder,
        ),
        isFalse,
      );
      final run = recorder.latestForSource('knowledge_insight_periodic');
      expect(run, isNotNull);
      expect(run!.status, EngineRunStatus.skipped);
      expect(run.stage, EngineRunStage.blocked);
      expect(run.reasonCode, 'not_due');
    });
  });
}
