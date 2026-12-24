import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/active_assistant_service.dart';
import 'package:memex/data/services/character_initiative_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/data/services/task_handlers/character_initiative_handler.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rhythm of the persona's own contact (D-095).
void main() {
  // São Paulo is UTC-3; the default silence goes from 00:00 to 08:00.
  DateTime local(int day, int hour, [int minute = 0]) =>
      DateTime.utc(2026, 7, day, hour + 3, minute);

  final character = CharacterModel(
    id: 'curador',
    name: 'Curador',
    tags: const [],
    persona: 'Conecta ideias.',
    enabled: true,
  );

  late Directory root;
  late DateTime now;
  late PersonaDailyMessageService daily;
  late CharacterInitiativeContext? seen;
  late int decisions;
  late List<int> notified;
  late DateTime? nextWake;
  late ({DateTime at, Map<String, dynamic> payload})? postponed;
  late List<CharacterConversationTurn> chat;
  late List<TodoItem> todos;
  late CharacterInitiativeDecision Function(CharacterInitiativeContext) decide;
  late CharacterInitiativeTaskHandler handler;

  CharacterInitiativeDecision speak(
    CharacterInitiativeContext context, {
    String? commitmentId,
  }) =>
      CharacterInitiativeDecision.speak(
        const ['E aquele relatório, andou?'],
        wakeAt: now.add(const Duration(minutes: 5)),
        reason: 'ver depois',
        commitmentId: commitmentId,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('initiative_rhythm_');
    now = local(10, 10);
    daily = PersonaDailyMessageService(
      prefsStore: PersonaDailyMessageService.createSharedPrefsStore(),
      clock: () => now,
    );
    seen = null;
    decisions = 0;
    notified = [];
    nextWake = null;
    postponed = null;
    chat = [];
    todos = [];
    decide = speak;
    var messageId = 0;
    handler = CharacterInitiativeTaskHandler(
      workspaceService: CharacterWorkspaceService(
        fileSystem: FileSystemService.detached(dataRoot: root.path),
      ),
      primaryCompanionLoader: (_) async => character,
      dailyMessageService: daily,
      activeAssistantService: ActiveAssistantService.forTesting(
        getUserId: () async => 'u',
        loadSettings: () async => ActiveAssistantSettings(),
      ),
      clock: () => now,
      traceRecorder: (_) {},
      commitmentsLoader: ({
        required userId,
        required now,
        required excludedIds,
      }) =>
          daily.openCommitmentsFor(
        userId: userId,
        todos: todos,
        now: now,
        excludedIds: excludedIds,
      ),
      contextLoader: ({
        required userId,
        required character,
        required sourceEventId,
        required now,
        factId,
      }) async =>
          CharacterInitiativeContext(
        sourceEventId: sourceEventId,
        factId: factId,
        now: now,
        recentPrivateChat: chat,
      ),
      decider: ({
        required userId,
        required character,
        required context,
        CharacterWorkspaceService? workspaceService,
      }) async {
        decisions++;
        seen = context;
        return decide(context);
      },
      messageSender: ({
        required characterId,
        required messages,
        required timestamp,
        required contactEpisodeId,
        required expectedGeneration,
        factId,
      }) async =>
          ++messageId,
      notifier: ({
        required characterId,
        required characterName,
        required messageId,
        avatarPath,
        timestamp,
      }) async {
        notified.add(messageId);
        return true;
      },
      wakeScheduler: ({
        required userId,
        required wakeAt,
        required reason,
      }) async =>
          nextWake = wakeAt,
      initiativeRetryScheduler: ({
        required userId,
        required characterId,
        required payload,
        required retryAt,
        required reason,
      }) async =>
          postponed = (at: retryAt, payload: payload),
    );
  });

  tearDown(() => root.delete(recursive: true));

  Future<void> run(Map<String, dynamic> payload) => handler.call(
        'u',
        payload,
        TaskContext(taskId: 't', taskType: CharacterInitiativeService.taskType),
      );
  Future<void> wake() => run({
        'source_event_id': 'character_wake:${now.microsecondsSinceEpoch}',
        'wake_reason': 'ritmo',
      });
  Future<void> record(String id) =>
      run({'source_event_id': 'event:$id', 'fact_id': id});

  test('a wake at night costs no model call and waits for the day', () async {
    now = local(10, 3);
    await wake();

    expect(decisions, 0);
    expect(postponed!.at, local(10, 12));
    expect(postponed!.payload['wake_reason'], 'ritmo');
  });

  test('records in a row share one thought about contact', () async {
    await record('a');
    expect(decisions, 1);

    now = local(10, 10, 30);
    await record('b');
    expect(decisions, 1);
    expect(postponed!.at, local(10, 12));
    expect(postponed!.payload['fact_id'], 'b');

    now = local(10, 12);
    await record('c');
    expect(decisions, 2);
  });

  test('the next wake never comes minutes later', () async {
    await wake();
    expect(nextWake, local(10, 12));
  });

  test('sees open tasks and does not bring up the same one again', () async {
    todos = [
      TodoItem(
        id: 'relatorio',
        text: 'Enviar relatório',
        due: '',
        done: false,
        createdAt: local(9, 9).toIso8601String(),
        dueDate: '2026-07-10',
      ),
      TodoItem(
        id: 'feito',
        text: 'Comprar pão',
        due: '',
        createdAt: local(9, 9).toIso8601String(),
        done: true,
      ),
    ];
    decide = (context) => speak(context, commitmentId: 'todo:relatorio');
    await wake();
    expect(seen!.openCommitments.map((c) => c.factId), ['todo:relatorio']);

    now = local(10, 14);
    await wake();
    expect(seen!.openCommitments, isEmpty);
  });

  test('notifies up to three times a day, three hours apart', () async {
    for (final hour in [9, 11, 13, 16, 20]) {
      now = local(10, hour);
      await wake();
    }
    // 11h is too close to 9h and 20h would be the fourth.
    expect(notified, [1, 3, 4]);

    now = local(11, 10);
    await wake();
    expect(notified, [1, 3, 4, 6]);
  });

  test('steps back when the last contacts got no answer', () async {
    chat = [
      for (final id in [1, 2])
        CharacterConversationTurn(
          id: id,
          isFromCharacter: true,
          content: 'oi',
          timestamp: local(9, 10 + id),
          origin: 'initiative',
          contactEpisodeId: 'e$id',
        ),
    ];
    await wake();
    expect(seen!.unansweredContacts, 2);
    expect(notified, [1]);
    expect(nextWake, local(10, 16));

    now = local(10, 18);
    await wake();
    expect(notified, [1]);
  });

  test('the daily message keeps its own record when a persona writes later',
      () async {
    final store = PersonaDailyMessageService.createSharedPrefsStore();
    const key = 'u:2026-07-10';
    await store.saveDeliveryRecord(
      PersonaDailyDeliveryRecord(
        profileDateKey: key,
        userId: 'u',
        localDateKey: '2026-07-10',
        characterId: 'mentor',
        episodeId: 'daily',
        historySaved: true,
        notificationPosted: true,
        notificationBlocked: false,
        source: PersonaDailyMessageSource.contextAi,
        timezoneOffsetMinutes: -180,
        updatedAt: local(10, 9),
      ),
    );
    now = local(10, 13);
    await wake();
    expect(notified, hasLength(1));

    final read = (await store.loadDeliveryRecord(key))!;
    expect(read.source, PersonaDailyMessageSource.contextAi);
    expect(read.notifiedAt, [local(10, 9), local(10, 13)]);
  });

  group('memory brief', () {
    late CharacterWorkspaceService service;
    setUp(() => service = CharacterWorkspaceService(
          fileSystem: FileSystemService.detached(dataRoot: root.path),
        ));
    Future<void> note(String path, String text) => service.writePkmNote(
          userId: 'u',
          characterId: character.id,
          relativePath: path,
          content: text,
        );

    test('is empty for a persona that remembers nothing', () async {
      expect(await service.loadMemoryBrief('u', character), isNull);
    });

    test('shows short notes whole and only lists the long ones', () async {
      await service.ensureInitialized('u', character);
      await note('people/ana.md', 'Ana é irmã dela.');
      await note('longa.md', 'x' * 3000);
      await service.appendLivingMemory('u', character.id, 'Prefere café.');

      final brief = (await service.loadMemoryBrief('u', character))!;
      expect(brief, contains('### PKM/people/ana.md\nAna é irmã dela.'));
      expect(brief, contains('Prefere café.'));
      expect(brief, contains('- /PKM/longa.md'));
      expect(brief, isNot(contains('xxxx')));
      expect(brief, isNot(contains('Conecta ideias.')));
    });

    test('stays within its size with many notes', () async {
      await service.ensureInitialized('u', character);
      for (var i = 0; i < 60; i++) {
        await note('n$i.md', 'nota $i ${'y' * 300}');
      }
      final brief = (await service.loadMemoryBrief('u', character))!;
      expect(brief.length, lessThan(5000));
      expect(brief, contains('more'));
    });
  });
}
