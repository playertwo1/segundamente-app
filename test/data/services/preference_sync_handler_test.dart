import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/data/services/preference_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';

SyncEnvelope _prefEnvelope({
  required String mutationId,
  required String deviceId,
  required String originRole,
  required String entityId,
  required int baseVersion,
  required int newVersion,
  required String updatedAt,
  required Map<String, dynamic> payload,
}) =>
    SyncEnvelope(
      contractVersion: todoSyncContractVersion,
      mutationId: mutationId,
      deviceId: deviceId,
      originRole: originRole,
      entityType: 'preference',
      entityId: entityId,
      baseVersion: baseVersion,
      newVersion: newVersion,
      updatedAt: updatedAt,
      payload: payload,
    );

SyncEntityHandlerContext _ctx({
  String userId = 'u-syn',
  String deviceId = 'dev-phone-1',
  String nowIso = '2026-12-25T12:00:00Z',
}) =>
    SyncEntityHandlerContext(
      userId: userId,
      deviceId: deviceId,
      nowMs: DateTime.parse(nowIso).toUtc().millisecondsSinceEpoch,
      nowIso: nowIso,
    );

class _TestHarness {
  final Directory tempDir;
  TodoShortcutSettings shortcuts;
  CommentSettings commentSettings;
  DateTime clock;
  int _uuidCounter = 0;
  late final PreferenceSyncHandler handler;
  late final SyncEntityRouter router;
  static const v11Store = SyncV11StateStore();

  _TestHarness({
    required this.tempDir,
    TodoShortcutSettings? shortcuts,
    CommentSettings? commentSettings,
    DateTime? clock,
  })  : shortcuts = shortcuts ?? TodoShortcutSettings.defaults,
        commentSettings = commentSettings ??
            const CommentSettings(
              showInsightText: false,
              enableCharacterComment: true,
              maxCommentCharacters: 15,
            ),
        clock = clock ?? DateTime.utc(2026, 12, 25, 12, 0, 0) {
    handler = PreferenceSyncHandler(
      loadTodoShortcuts: () async => this.shortcuts,
      saveTodoShortcuts: (s) async => this.shortcuts = s,
      loadCommentSettings: (_) async => this.commentSettings,
      saveCommentSettings: (_, s) async => this.commentSettings = s,
      resolveTodoDir: (_) async => tempDir.path,
      now: () => this.clock,
      uuidGenerator: () {
        _uuidCounter++;
        return 'mut-syn-pref-${_uuidCounter.toString().padLeft(4, '0')}';
      },
    );
    router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [handler],
    );
  }

  Future<void> markInitialSyncDone({
    String roomDigest = 'room-syn-01',
  }) async {
    final v11Path = v11Store.filePathForTodoDir(tempDir.path);
    final state = await v11Store.readOrInit(v11Path);
    state.pairedRoom = roomDigest;
    state.initialSyncDone = true;
    await v11Store.writeAtomic(v11Path, state);
  }

  Future<SyncV11State> readV11State() async {
    final v11Path = v11Store.filePathForTodoDir(tempDir.path);
    return v11Store.readOrInit(v11Path);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pref_sync_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'applies remote todo.shortcuts and comment.settings preserving show_insight_text',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      commentSettings: const CommentSettings(
        showInsightText: false,
        enableCharacterComment: true,
        maxCommentCharacters: 15,
      ),
    );
    await harness.markInitialSyncDone();

    final shortcutsEnv = _prefEnvelope(
      mutationId: 'mut-pc-shortcuts-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'todo.shortcuts',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T13:00:00Z',
      payload: {
        'id': 'todo.shortcuts',
        'enabled_date_shortcuts': ['today', 'inThreeDays'],
        'time_shortcuts_minutes': [480, 780, 1140],
        'default_alert_minutes': 15,
        'version': 1,
        'deleted_at': null,
      },
    );
    final sOutcome = await harness.handler.apply(shortcutsEnv, _ctx());
    expect(sOutcome, SyncDispatchOutcome.applied);
    expect(
      harness.shortcuts.enabledDateShortcuts,
      {TodoDateShortcut.today, TodoDateShortcut.inThreeDays},
    );
    expect(harness.shortcuts.timeShortcutsMinutes, [480, 780, 1140]);
    expect(harness.shortcuts.defaultAlertMinutes, 15);

    final commentEnv = _prefEnvelope(
      mutationId: 'mut-pc-comment-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T13:05:00Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': false,
        'max_comment_characters': 4,
        'version': 1,
        'deleted_at': null,
      },
    );
    final cOutcome = await harness.handler.apply(commentEnv, _ctx());
    expect(cOutcome, SyncDispatchOutcome.applied);
    expect(harness.commentSettings.enableCharacterComment, isFalse);
    expect(harness.commentSettings.maxCommentCharacters, 4);
    // Phone-local field must stay untouched.
    expect(harness.commentSettings.showInsightText, isFalse);
  });

  test('enqueues local changes sorted and without show_insight_text', () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      shortcuts: TodoShortcutSettings(
        enabledDateShortcuts: {
          TodoDateShortcut.tomorrow,
          TodoDateShortcut.today
        },
        timeShortcutsMinutes: [1200, 540, 840],
        defaultAlertMinutes: 10,
      ),
      commentSettings: const CommentSettings(
        showInsightText: false,
        enableCharacterComment: true,
        maxCommentCharacters: 5,
      ),
    );

    final sEnv = await harness.handler.enqueueTodoShortcutsChange(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
    );
    expect(sEnv, isNotNull);
    expect(sEnv!.entityId, 'todo.shortcuts');
    expect(sEnv.payload['time_shortcuts_minutes'], [540, 840, 1200]);
    expect(sEnv.payload['deleted_at'], isNull);

    final cEnv = await harness.handler.enqueueCommentSettingsChange(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
    );
    expect(cEnv, isNotNull);
    expect(cEnv!.entityId, 'comment.settings');
    expect(cEnv.payload.containsKey('show_insight_text'), isFalse);
    expect(cEnv.payload['max_comment_characters'], 5);
    expect(cEnv.payload['deleted_at'], isNull);

    final v11 = await harness.readV11State();
    expect(v11.outbox.length, 2);
  });

  test(
      'first encounter: ignores PC overwrite before initial sync, then sends snapshot and sets initial_sync_done',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      shortcuts: TodoShortcutSettings(
        enabledDateShortcuts: {TodoDateShortcut.today},
        timeShortcutsMinutes: [540, 840, 1200],
        defaultAlertMinutes: 20,
      ),
      commentSettings: const CommentSettings(
        showInsightText: true,
        enableCharacterComment: true,
        maxCommentCharacters: 6,
      ),
    );

    // Paired, but initial_sync_done is still false.
    final v11Path = _TestHarness.v11Store.filePathForTodoDir(tempDir.path);
    final preState = await _TestHarness.v11Store.readOrInit(v11Path);
    preState.pairedRoom = 'room-syn-new';
    preState.initialSyncDone = false;
    await _TestHarness.v11Store.writeAtomic(v11Path, preState);

    final earlyPcEnv = _prefEnvelope(
      mutationId: 'mut-pc-early-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 9,
      updatedAt: '2026-12-30T10:00:00Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': false,
        'max_comment_characters': 2,
        'version': 9,
        'deleted_at': null,
      },
    );
    final earlyOutcome = await harness.handler.apply(earlyPcEnv, _ctx());
    expect(earlyOutcome, SyncDispatchOutcome.ignored);
    expect(harness.commentSettings.maxCommentCharacters, 6);
    expect(harness.commentSettings.enableCharacterComment, isTrue);

    final initResult = await harness.handler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-new',
      entityRouter: harness.router,
    );
    expect(initResult.todoShortcutsSkippedInvalid, isFalse);
    expect(initResult.peerInfoUpdated, isTrue);
    expect(initResult.queuedEnvelopes.length, 2);

    final v11After = await harness.readV11State();
    expect(v11After.initialSyncDone, isTrue);
    final peerInfoEntry =
        v11After.outbox.firstWhere((e) => e.entityType == 'peer_info');
    expect(peerInfoEntry.envelope.payload['initial_sync_done'], isTrue);

    // After initial sync completes, normal LWW applies.
    final laterPcOutcome = await harness.handler.apply(earlyPcEnv, _ctx());
    expect(laterPcOutcome, SyncDispatchOutcome.applied);
    expect(harness.commentSettings.maxCommentCharacters, 2);
    expect(harness.commentSettings.enableCharacterComment, isFalse);
  });

  test(
      'concurrent offline changes converge symmetrically via LWW and device_id tie-breaker',
      () async {
    final harnessA =
        _TestHarness(tempDir: await Directory.systemTemp.createTemp('pref_a_'));
    final harnessB =
        _TestHarness(tempDir: await Directory.systemTemp.createTemp('pref_b_'));
    addTearDown(() async {
      await harnessA.tempDir.delete(recursive: true);
      await harnessB.tempDir.delete(recursive: true);
    });
    await harnessA.markInitialSyncDone();
    await harnessB.markInitialSyncDone();

    final older = _prefEnvelope(
      mutationId: 'mut-conc-older-01',
      deviceId: 'dev-z',
      originRole: 'phone',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T14:00:00Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': false,
        'max_comment_characters': 3,
        'version': 1,
        'deleted_at': null,
      },
    );
    final newer = _prefEnvelope(
      mutationId: 'mut-conc-newer-01',
      deviceId: 'dev-a',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T14:00:01Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': true,
        'max_comment_characters': 8,
        'version': 1,
        'deleted_at': null,
      },
    );

    // Order A: older then newer.
    expect(await harnessA.handler.apply(older, _ctx()),
        SyncDispatchOutcome.applied);
    expect(await harnessA.handler.apply(newer, _ctx()),
        SyncDispatchOutcome.applied);
    // Order B: newer then older.
    expect(await harnessB.handler.apply(newer, _ctx()),
        SyncDispatchOutcome.applied);
    expect(await harnessB.handler.apply(older, _ctx()),
        SyncDispatchOutcome.ignored);

    expect(harnessA.commentSettings.maxCommentCharacters, 8);
    expect(harnessB.commentSettings.maxCommentCharacters, 8);
    expect(harnessA.commentSettings.enableCharacterComment, isTrue);
    expect(harnessB.commentSettings.enableCharacterComment, isTrue);

    // Tie on updated_at: lexicographically greater device_id wins.
    final tieLow = _prefEnvelope(
      mutationId: 'mut-tie-low-0001',
      deviceId: 'dev-a',
      originRole: 'phone',
      entityId: 'todo.shortcuts',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T15:00:00Z',
      payload: {
        'id': 'todo.shortcuts',
        'enabled_date_shortcuts': ['today'],
        'time_shortcuts_minutes': [500, 800, 1100],
        'default_alert_minutes': 5,
        'version': 1,
        'deleted_at': null,
      },
    );
    final tieHigh = _prefEnvelope(
      mutationId: 'mut-tie-high-0001',
      deviceId: 'dev-z',
      originRole: 'pc',
      entityId: 'todo.shortcuts',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T15:00:00Z',
      payload: {
        'id': 'todo.shortcuts',
        'enabled_date_shortcuts': ['nextMonday'],
        'time_shortcuts_minutes': [600, 900, 1200],
        'default_alert_minutes': 30,
        'version': 1,
        'deleted_at': null,
      },
    );

    expect(await harnessA.handler.apply(tieHigh, _ctx()),
        SyncDispatchOutcome.applied);
    expect(await harnessA.handler.apply(tieLow, _ctx()),
        SyncDispatchOutcome.ignored);
    expect(harnessB.handler.apply(tieLow, _ctx()),
        completion(SyncDispatchOutcome.applied));
    expect(await harnessB.handler.apply(tieHigh, _ctx()),
        SyncDispatchOutcome.applied);

    expect(harnessA.shortcuts.defaultAlertMinutes, 30);
    expect(harnessB.shortcuts.defaultAlertMinutes, 30);
    expect(
        harnessA.shortcuts.enabledDateShortcuts, {TodoDateShortcut.nextMonday});
    expect(
        harnessB.shortcuts.enabledDateShortcuts, {TodoDateShortcut.nextMonday});
  });

  test('replayed older value does not revert newer preference', () async {
    final harness = _TestHarness(tempDir: tempDir);
    await harness.markInitialSyncDone();

    final v2 = _prefEnvelope(
      mutationId: 'mut-replay-v2-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 1,
      newVersion: 2,
      updatedAt: '2026-12-25T16:00:00Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': false,
        'max_comment_characters': 9,
        'version': 2,
        'deleted_at': null,
      },
    );
    final oldResent = _prefEnvelope(
      mutationId: 'mut-replay-old-99',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 3,
      updatedAt: '2026-12-25T15:59:59Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': true,
        'max_comment_characters': 1,
        'version': 3,
        'deleted_at': null,
      },
    );

    expect(
        await harness.handler.apply(v2, _ctx()), SyncDispatchOutcome.applied);
    expect(await harness.handler.apply(oldResent, _ctx()),
        SyncDispatchOutcome.ignored);
    expect(harness.commentSettings.maxCommentCharacters, 9);
    expect(harness.commentSettings.enableCharacterComment, isFalse);
  });

  test(
      'rejects invalid preferences whole and quarantines unknown preference id',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      shortcuts: TodoShortcutSettings(
        enabledDateShortcuts: {TodoDateShortcut.today},
        timeShortcutsMinutes: [540, 840, 1200],
        defaultAlertMinutes: 20,
      ),
      commentSettings: const CommentSettings(
        showInsightText: true,
        enableCharacterComment: true,
        maxCommentCharacters: 7,
      ),
    );
    await harness.markInitialSyncDone();

    // max_comment_characters = 0
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-max-0000',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'comment.settings',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'comment.settings',
            'enable_character_comment': false,
            'max_comment_characters': 0,
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );

    // max_comment_characters = 16
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-max-0016',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'comment.settings',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'comment.settings',
            'enable_character_comment': false,
            'max_comment_characters': 16,
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );
    expect(harness.commentSettings.maxCommentCharacters, 7);
    expect(harness.commentSettings.enableCharacterComment, isTrue);

    // time_shortcuts_minutes with duplicate values
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-dup-time',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'todo.shortcuts',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'todo.shortcuts',
            'enabled_date_shortcuts': ['today'],
            'time_shortcuts_minutes': [540, 540, 840],
            'default_alert_minutes': 10,
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );

    // time_shortcuts_minutes with != 3 items
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-len-time',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'todo.shortcuts',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'todo.shortcuts',
            'enabled_date_shortcuts': ['today'],
            'time_shortcuts_minutes': [540, 840],
            'default_alert_minutes': 10,
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );

    // default_alert_minutes < 0
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-alert-01',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'todo.shortcuts',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'todo.shortcuts',
            'enabled_date_shortcuts': ['today'],
            'time_shortcuts_minutes': [540, 840, 1200],
            'default_alert_minutes': -1,
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );
    expect(harness.shortcuts.defaultAlertMinutes, 20);
    expect(harness.shortcuts.timeShortcutsMinutes, [540, 840, 1200]);

    // deleted_at != null rejected
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-bad-deleted1',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'comment.settings',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'comment.settings',
            'enable_character_comment': false,
            'max_comment_characters': 4,
            'version': 1,
            'deleted_at': '2026-12-25T17:00:00Z',
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.poison,
    );

    // Unknown preference id goes to quarantine.
    expect(
      await harness.handler.apply(
        _prefEnvelope(
          mutationId: 'mut-unknown-pref',
          deviceId: 'dev-pc-1',
          originRole: 'pc',
          entityId: 'future.setting',
          baseVersion: 0,
          newVersion: 1,
          updatedAt: '2026-12-25T17:00:00Z',
          payload: {
            'id': 'future.setting',
            'foo': 'bar',
            'version': 1,
            'deleted_at': null,
          },
        ),
        _ctx(),
      ),
      SyncDispatchOutcome.quarantine,
    );
  });

  test(
      'blocks send and apply of todo.shortcuts when local times have duplicates',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      shortcuts: TodoShortcutSettings(
        enabledDateShortcuts: {TodoDateShortcut.today},
        timeShortcutsMinutes: [540, 540, 840],
        defaultAlertMinutes: 20,
      ),
    );
    await harness.markInitialSyncDone();

    // Outgoing change refused and warning exposed.
    final env = await harness.handler.enqueueTodoShortcutsChange(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
    );
    expect(env, isNull);
    expect(harness.handler.hasInvalidLocalTodoShortcuts, isTrue);
    expect(
      harness.handler.todoShortcutsWarning,
      todoShortcutsDuplicateTimesWarning,
    );

    // Incoming remote todo.shortcuts also ignored while local is invalid.
    final incoming = _prefEnvelope(
      mutationId: 'mut-remote-valid1',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'todo.shortcuts',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T18:00:00Z',
      payload: {
        'id': 'todo.shortcuts',
        'enabled_date_shortcuts': ['tomorrow'],
        'time_shortcuts_minutes': [480, 780, 1140],
        'default_alert_minutes': 15,
        'version': 1,
        'deleted_at': null,
      },
    );
    expect(await harness.handler.apply(incoming, _ctx()),
        SyncDispatchOutcome.ignored);
    expect(harness.shortcuts.timeShortcutsMinutes, [540, 540, 840]);
    expect(harness.handler.hasInvalidLocalTodoShortcuts, isTrue);

    // Once user fixes local times, sync resumes normally.
    harness.shortcuts = TodoShortcutSettings(
      enabledDateShortcuts: {TodoDateShortcut.today},
      timeShortcutsMinutes: [540, 840, 1200],
      defaultAlertMinutes: 20,
    );
    expect(await harness.handler.apply(incoming, _ctx()),
        SyncDispatchOutcome.applied);
    expect(harness.handler.hasInvalidLocalTodoShortcuts, isFalse);
    expect(harness.shortcuts.timeShortcutsMinutes, [480, 780, 1140]);
  });

  test(
      'cross-handler first encounter: persona initial sync does not drop preference PC guard or publish initial_sync_done early',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      commentSettings: const CommentSettings(
        showInsightText: true,
        enableCharacterComment: true,
        maxCommentCharacters: 8,
      ),
    );
    final personaHandler = PersonaSyncHandler(
      loadAllCharacters: (_) async => [
        CharacterModel(
          id: 'curador',
          name: 'Curador',
          tags: const [],
          persona: 'Persona.',
          enabled: true,
        ),
      ],
      loadCharacter: (_, __) async => null,
      setCharacterEnabled: (_, __, ___) async => true,
      resolveTodoDir: (_) async => tempDir.path,
      now: () => harness.clock,
    );
    final sharedRouter = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference', 'persona'},
      handlers: [harness.handler, personaHandler],
    );

    // Only persona completes initial sync first.
    final personaInit = await personaHandler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-shared-2',
      entityRouter: sharedRouter,
    );
    expect(personaInit.peerInfoUpdated, isFalse);

    var v11 = await harness.readV11State();
    expect(v11.initialSyncDone, isFalse);
    expect(v11.completedInitialSyncTypes, {'persona'});
    expect(v11.outbox.where((e) => e.entityType == 'peer_info'), isEmpty);

    // PC preference update MUST still be ignored until preference initial sync runs.
    final earlyPcPref = _prefEnvelope(
      mutationId: 'mut-pc-cross-pref-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'comment.settings',
      baseVersion: 0,
      newVersion: 4,
      updatedAt: '2026-12-30T10:00:00Z',
      payload: {
        'id': 'comment.settings',
        'enable_character_comment': false,
        'max_comment_characters': 2,
        'version': 4,
        'deleted_at': null,
      },
    );
    expect(
      await harness.handler.apply(earlyPcPref, _ctx()),
      SyncDispatchOutcome.ignored,
    );
    expect(harness.commentSettings.maxCommentCharacters, 8);
    expect(harness.commentSettings.enableCharacterComment, isTrue);

    // Once preference completes initial sync too, initial_sync_done flips to
    // true and peer_info is published.
    final prefInit = await harness.handler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-shared-2',
      entityRouter: sharedRouter,
    );
    expect(prefInit.peerInfoUpdated, isTrue);

    v11 = await harness.readV11State();
    expect(v11.initialSyncDone, isTrue);
    expect(v11.completedInitialSyncTypes, {'preference', 'persona'});

    // Now PC preference update applies.
    expect(
      await harness.handler.apply(earlyPcPref, _ctx()),
      SyncDispatchOutcome.applied,
    );
    expect(harness.commentSettings.maxCommentCharacters, 2);
    expect(harness.commentSettings.enableCharacterComment, isFalse);
  });
}
