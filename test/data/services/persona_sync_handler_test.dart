import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/data/services/preference_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/character_memory.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

final RegExp _uuidV4Pattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

SyncEnvelope _personaEnvelope({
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
      entityType: 'persona',
      entityId: entityId,
      baseVersion: baseVersion,
      newVersion: newVersion,
      updatedAt: updatedAt,
      payload: payload,
    );

Map<String, dynamic> _personaPayload({
  required String id,
  String name = 'Persona Teste',
  String persona = 'Texto da persona',
  List<String> tags = const ['trabalho'],
  bool enabled = true,
  String? avatar = 'asset://characters/socio_tecnico.png',
  bool isPrimaryCompanion = false,
  String? role,
  String? identity,
  String? userProfile,
  String? rules,
  String? color,
  int version = 1,
}) =>
    {
      'id': id,
      'name': name,
      'persona': persona,
      'tags': tags,
      'enabled': enabled,
      'avatar': avatar,
      'is_primary_companion': isPrimaryCompanion,
      'interest_filter': null,
      'first_message': null,
      'system_prompt_override': null,
      'post_history_instructions': null,
      'mes_example': null,
      if (role != null) 'role': role,
      if (identity != null) 'identity': identity,
      if (userProfile != null) 'user_profile': userProfile,
      if (rules != null) 'rules': rules,
      if (color != null) 'color': color,
      'version': version,
      'deleted_at': null,
    };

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
  final Map<String, CharacterModel> characters;
  DateTime clock;
  int _uuidCounter = 0;
  late final PersonaSyncHandler handler;
  late final SyncEntityRouter router;
  static const v11Store = SyncV11StateStore();

  _TestHarness({
    required this.tempDir,
    Map<String, CharacterModel>? characters,
    DateTime? clock,
  })  : characters = characters ?? {},
        clock = clock ?? DateTime.utc(2026, 12, 25, 12, 0, 0) {
    handler = PersonaSyncHandler(
      loadAllCharacters: (_) async => this.characters.values.toList(),
      loadCharacter: (_, id) async => this.characters[id],
      setCharacterEnabled: (_, id, enabled) async {
        final existing = this.characters[id];
        if (existing == null) return false;
        this.characters[id] = existing.copyWith(enabled: enabled);
        return true;
      },
      resolveTodoDir: (_) async => tempDir.path,
      now: () => this.clock,
      uuidGenerator: () {
        _uuidCounter++;
        return 'mut-syn-pers-${_uuidCounter.toString().padLeft(4, '0')}';
      },
    );
    router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'persona'},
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
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('persona_sync_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
      'creates UUID v4 personas in CharacterService and sanitizes outgoing payload while preserving Lumen fields',
      () async {
    final fsRoot = await Directory.systemTemp.createTemp('persona_cs_root_');
    addTearDown(() async {
      CharacterService.instance.onCharacterChanged = null;
      CharacterService.instance.onCharacterDeleted = null;
      CharacterService.instance.loadTombstonedIds = null;
      if (await fsRoot.exists()) {
        await fsRoot.delete(recursive: true);
      }
    });

    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await FileSystemService.init(fsRoot.path);
    await EventBusService.instance.connect();

    final created = await CharacterService.instance.createCharacter(
      userId: 'u-uuid',
      characterData: {
        'name': 'Nova Persona',
        'tags': ['foco'],
        'persona': 'Direta e prática.',
        'avatar': '/storage/emulated/0/foto.png',
        'chat_background': '/storage/emulated/0/bg.png',
        'memory': [
          {'label': 'segredo', 'content': 'nao deve sair'},
        ],
        'enabled': true,
      },
    );
    expect(_uuidV4Pattern.hasMatch(created.id), isTrue, reason: created.id);

    final harness = _TestHarness(
      tempDir: tempDir,
      characters: {
        created.id: created,
        'socio_tecnico': CharacterModel(
          id: 'socio_tecnico',
          name: 'Sócio Técnico',
          tags: const ['codigo'],
          persona: 'Revisor técnico.',
          enabled: true,
          avatar: 'asset://characters/socio_tecnico.png',
          memory: [
            CharacterMemoryBlock(
              label: 'mem1',
              value: 'local only',
            ),
          ],
          chatBackground: 'workspace/_u/_System/media/bg.png',
        ),
      },
    );

    // Non-asset avatar -> null; memory & chat_background never travel.
    final createdEnv = await harness.handler.enqueuePersonaUpsert(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
      character: created,
    );
    expect(createdEnv.entityType, 'persona');
    expect(createdEnv.entityId, created.id);
    expect(createdEnv.payload['avatar'], isNull);
    expect(createdEnv.payload.containsKey('memory'), isFalse);
    expect(createdEnv.payload.containsKey('chat_background'), isFalse);

    // Bundled asset:// avatar is preserved.
    final assetEnv = await harness.handler.enqueuePersonaUpsert(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
      character: harness.characters['socio_tecnico']!,
    );
    expect(assetEnv.payload['avatar'], 'asset://characters/socio_tecnico.png');
    expect(assetEnv.payload.containsKey('memory'), isFalse);
    expect(assetEnv.payload.containsKey('chat_background'), isFalse);

    // Receive Lumen-only optional fields and ensure phone echoes them back.
    await harness.markInitialSyncDone();
    final lumenEnv = _personaEnvelope(
      mutationId: 'mut-pc-lumen-001',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'socio_tecnico',
      baseVersion: 1,
      newVersion: 2,
      updatedAt: '2026-12-25T13:00:00Z',
      payload: _personaPayload(
        id: 'socio_tecnico',
        name: 'Nome Ignorado Pelo Celular',
        persona: 'Texto ignorado pelo celular',
        enabled: false,
        role: 'engineer',
        identity: 'Identidade do Lumen',
        userProfile: 'Perfil do dono',
        rules: 'Regras locais do PC',
        color: '#3B82F6',
        version: 2,
      ),
    );
    expect(await harness.handler.apply(lumenEnv, _ctx()),
        SyncDispatchOutcome.applied);

    // Subsequent phone edit echoes Lumen fields verbatim.
    final edited = harness.characters['socio_tecnico']!.copyWith(
      name: 'Sócio Editado',
    );
    harness.characters['socio_tecnico'] = edited;
    final editedEnv = await harness.handler.enqueuePersonaUpsert(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
      character: edited,
    );
    expect(editedEnv.payload['name'], 'Sócio Editado');
    expect(editedEnv.payload['role'], 'engineer');
    expect(editedEnv.payload['identity'], 'Identidade do Lumen');
    expect(editedEnv.payload['user_profile'], 'Perfil do dono');
    expect(editedEnv.payload['rules'], 'Regras locais do PC');
    expect(editedEnv.payload['color'], '#3B82F6');
  });

  test(
      'delete records short tombstone (>= 90d retention) and blocks default seed from recreating deleted persona',
      () async {
    final fsRoot = await Directory.systemTemp.createTemp('persona_seed_del_');
    addTearDown(() async {
      CharacterService.instance.onCharacterChanged = null;
      CharacterService.instance.onCharacterDeleted = null;
      CharacterService.instance.loadTombstonedIds = null;
      if (await fsRoot.exists()) {
        await fsRoot.delete(recursive: true);
      }
    });

    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await FileSystemService.init(fsRoot.path);
    await EventBusService.instance.connect();

    const userId = 'u-del-seed';
    final initial = await CharacterService.instance.getAllCharacters(userId);
    expect(initial.map((c) => c.id), contains('socio_tecnico'));

    // Delete via CharacterService -> writes tombstone to sync_personas_state.json.
    expect(
      await CharacterService.instance.deleteCharacter(userId, 'socio_tecnico'),
      isTrue,
    );

    final todoDir = FileSystemService.instance.getTodoPath(userId);
    final personaStore = const PersonaSyncStateStore();
    final statePath = personaStore.filePathForTodoDir(todoDir);
    final savedState = await personaStore.readOrInit(statePath);
    expect(savedState.hasTombstone('socio_tecnico'), isTrue);
    final tombstone = savedState.tombstones['socio_tecnico']!;
    expect(tombstone.id, 'socio_tecnico');
    expect(tombstone.deletedAt, endsWith('Z'));

    // Still retained at 90 days; pruned only strictly after 90 days.
    final deletedMs =
        DateTime.parse(tombstone.deletedAt).millisecondsSinceEpoch;
    expect(
      tombstone
          .isExpiredAt(deletedMs + const Duration(days: 90).inMilliseconds),
      isFalse,
    );
    expect(
      tombstone.isExpiredAt(
        deletedMs + const Duration(days: 90, seconds: 1).inMilliseconds,
      ),
      isTrue,
    );

    // Delete remaining default characters so Characters dir is empty (simulates
    // restart + fresh seed run).
    for (final c in initial) {
      if (c.id != 'socio_tecnico') {
        await CharacterService.instance.deleteCharacter(userId, c.id);
      }
    }
    final afterReseed =
        await CharacterService.instance.getAllCharacters(userId);
    expect(afterReseed, isEmpty);

    // Handler enqueuePersonaDelete produces short tombstone payload only.
    final harness = _TestHarness(tempDir: tempDir);
    final delEnv = await harness.handler.enqueuePersonaDelete(
      userId: userId,
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
      characterId: 'curador',
    );
    expect(delEnv.entityType, 'persona');
    expect(delEnv.entityId, 'curador');
    expect(delEnv.payload.keys.toSet(), {'id', 'version', 'deleted_at'});
    expect(delEnv.payload['id'], 'curador');
    expect(delEnv.payload['deleted_at'], isA<String>());
  });

  test(
      'receiving from Lumen applies ONLY enabled (even sequentially), resolves LWW tie-break, and never resurrects tombstone',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      characters: {
        'curador': CharacterModel(
          id: 'curador',
          name: 'Curador Original',
          tags: const ['leitura'],
          persona: 'Persona original do celular.',
          enabled: true,
          avatar: 'asset://characters/curador.png',
          isPrimaryCompanion: true,
        ),
      },
    );

    // Before initialSyncDone, PC cannot overwrite enabled.
    final v11Path = _TestHarness.v11Store.filePathForTodoDir(tempDir.path);
    final preState = await _TestHarness.v11Store.readOrInit(v11Path);
    preState.pairedRoom = 'room-syn-01';
    preState.initialSyncDone = false;
    await _TestHarness.v11Store.writeAtomic(v11Path, preState);

    final earlyPc = _personaEnvelope(
      mutationId: 'mut-pc-early-001',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 0,
      newVersion: 5,
      updatedAt: '2026-12-30T10:00:00Z',
      payload: _personaPayload(id: 'curador', enabled: false, version: 5),
    );
    expect(
      await harness.handler.apply(earlyPc, _ctx()),
      SyncDispatchOutcome.ignored,
    );
    expect(harness.characters['curador']!.enabled, isTrue);

    // Mark initial sync done, then send sequential PC update changing ALL fields.
    await harness.markInitialSyncDone();
    final seqPc = _personaEnvelope(
      mutationId: 'mut-pc-seq-00001',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 0,
      newVersion: 1,
      updatedAt: '2026-12-25T13:00:00Z',
      payload: _personaPayload(
        id: 'curador',
        name: 'Nome Hacking',
        persona: 'Persona Hacking',
        tags: const ['hacked'],
        enabled: false,
        avatar: 'asset://characters/other.png',
        isPrimaryCompanion: false,
        version: 1,
      ),
    );
    expect(
      await harness.handler.apply(seqPc, _ctx()),
      SyncDispatchOutcome.applied,
    );

    final afterSeq = harness.characters['curador']!;
    expect(afterSeq.enabled, isFalse);
    // Everything else MUST remain untouched.
    expect(afterSeq.name, 'Curador Original');
    expect(afterSeq.persona, 'Persona original do celular.');
    expect(afterSeq.tags, ['leitura']);
    expect(afterSeq.avatar, 'asset://characters/curador.png');
    expect(afterSeq.isPrimaryCompanion, isTrue);

    // Older timestamp loses LWW and does not flip enabled back.
    final olderPc = _personaEnvelope(
      mutationId: 'mut-pc-older-001',
      deviceId: 'dev-z',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 1,
      newVersion: 2,
      updatedAt: '2026-12-25T12:59:59Z',
      payload: _personaPayload(id: 'curador', enabled: true, version: 2),
    );
    expect(
      await harness.handler.apply(olderPc, _ctx()),
      SyncDispatchOutcome.ignored,
    );
    expect(harness.characters['curador']!.enabled, isFalse);

    // Tie on updated_at: lexicographically greater device_id wins.
    final tieWin = _personaEnvelope(
      mutationId: 'mut-pc-tie-win01',
      deviceId: 'dev-pc-z',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 1,
      newVersion: 2,
      updatedAt: '2026-12-25T13:00:00Z',
      payload: _personaPayload(id: 'curador', enabled: true, version: 2),
    );
    expect(
      await harness.handler.apply(tieWin, _ctx()),
      SyncDispatchOutcome.applied,
    );
    expect(harness.characters['curador']!.enabled, isTrue);

    // Tombstoned persona never resurrects from remote enabled update.
    await harness.handler.enqueuePersonaDelete(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-01',
      characterId: 'curador',
    );
    harness.characters.remove('curador');
    final reviveAttempt = _personaEnvelope(
      mutationId: 'mut-pc-revive-01',
      deviceId: 'dev-pc-z',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 2,
      newVersion: 9,
      updatedAt: '2026-12-31T23:59:59Z',
      payload: _personaPayload(id: 'curador', enabled: true, version: 9),
    );
    expect(
      await harness.handler.apply(reviveAttempt, _ctx()),
      SyncDispatchOutcome.ignored,
    );
    expect(harness.characters.containsKey('curador'), isFalse);
  });

  test(
      'first encounter sends all live personas (at most one primary) plus tombstones and sets initial_sync_done: true',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      characters: {
        'a_persona': CharacterModel(
          id: 'a_persona',
          name: 'Alpha',
          tags: const [],
          persona: 'Primeira.',
          enabled: true,
          avatar: 'asset://characters/curador.png',
          isPrimaryCompanion: true,
        ),
        'b_persona': CharacterModel(
          id: 'b_persona',
          name: 'Beta',
          tags: const [],
          persona: 'Segunda.',
          enabled: false,
          avatar: 'local/photo.jpg',
          isPrimaryCompanion: true,
        ),
      },
    );

    await harness.handler.recordLocalTombstone(
      userId: 'u-syn',
      characterId: 'apagada_padrao',
    );

    final result = await harness.handler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-syn-new',
      entityRouter: harness.router,
    );

    expect(result.queuedLiveEnvelopes, hasLength(2));
    expect(result.queuedTombstoneEnvelopes, hasLength(1));
    expect(result.peerInfoUpdated, isTrue);

    final primaryCount = result.queuedLiveEnvelopes
        .where((e) => e.payload['is_primary_companion'] == true)
        .length;
    expect(primaryCount, 1);

    final tombEnv = result.queuedTombstoneEnvelopes.single;
    expect(tombEnv.entityId, 'apagada_padrao');
    expect(tombEnv.payload.keys.toSet(), {'id', 'version', 'deleted_at'});

    final v11 = await harness.readV11State();
    expect(v11.initialSyncDone, isTrue);
    final peerInfo =
        v11.outbox.firstWhere((e) => e.entityType == 'peer_info').envelope;
    expect(peerInfo.payload['initial_sync_done'], isTrue);
    expect(peerInfo.payload['entity_types'], contains('persona'));
  });

  test(
      'end-to-end deletion hook avoids double tombstone increment for synced v2 and unsynced personas',
      () async {
    final fsRoot = await Directory.systemTemp.createTemp('persona_del_hook_');
    addTearDown(() async {
      CharacterService.instance.onCharacterChanged = null;
      CharacterService.instance.onCharacterDeleted = null;
      CharacterService.instance.loadTombstonedIds = null;
      if (await fsRoot.exists()) {
        await fsRoot.delete(recursive: true);
      }
    });

    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await FileSystemService.init(fsRoot.path);
    await EventBusService.instance.connect();

    const userId = 'u-del-hook';
    const roomDigest = 'room-del-hook';
    const deviceId = 'dev-phone-1';
    final todoDir = FileSystemService.instance.getTodoPath(userId);

    final handler = PersonaSyncHandler(
      resolveTodoDir: (_) async => todoDir,
      now: () => DateTime.utc(2026, 12, 26, 10, 0, 0),
    );

    final queuedDeletes = <SyncEnvelope>[];
    CharacterService.instance.onCharacterDeleted = (uid, characterId) async {
      final env = await handler.enqueuePersonaDelete(
        userId: uid,
        deviceId: deviceId,
        roomDigest: roomDigest,
        characterId: characterId,
      );
      queuedDeletes.add(env);
    };

    // Create two characters on disk.
    final syncedChar = await CharacterService.instance.createCharacter(
      userId: userId,
      characterData: {
        'name': 'Synced V2',
        'persona': 'Test persona',
      },
      notifySync: false,
    );
    final unsyncedChar = await CharacterService.instance.createCharacter(
      userId: userId,
      characterData: {
        'name': 'Unsynced',
        'persona': 'Unsynced persona',
      },
      notifySync: false,
    );

    // Sync first character twice so it is at version 2.
    await handler.enqueuePersonaUpsert(
      userId: userId,
      deviceId: deviceId,
      roomDigest: roomDigest,
      character: syncedChar,
    );
    await handler.enqueuePersonaUpsert(
      userId: userId,
      deviceId: deviceId,
      roomDigest: roomDigest,
      character: syncedChar,
    );

    // Delete synced v2 persona via CharacterService -> base_version == 2, new_version == 3.
    expect(
      await CharacterService.instance.deleteCharacter(userId, syncedChar.id),
      isTrue,
    );
    expect(queuedDeletes, hasLength(1));
    expect(queuedDeletes[0].entityId, syncedChar.id);
    expect(queuedDeletes[0].baseVersion, 2);
    expect(queuedDeletes[0].newVersion, 3);

    // Delete unsynced persona via CharacterService -> base_version == 0, new_version == 1.
    expect(
      await CharacterService.instance.deleteCharacter(userId, unsyncedChar.id),
      isTrue,
    );
    expect(queuedDeletes, hasLength(2));
    expect(queuedDeletes[1].entityId, unsyncedChar.id);
    expect(queuedDeletes[1].baseVersion, 0);
    expect(queuedDeletes[1].newVersion, 1);

    // Unpaired callback returning early without writing a tombstone still
    // falls back to recording a local tombstone so default seeding stays blocked.
    final unpairedChar = await CharacterService.instance.createCharacter(
      userId: userId,
      characterData: {
        'name': 'Unpaired',
        'persona': 'Unpaired persona',
      },
      notifySync: false,
    );
    CharacterService.instance.onCharacterDeleted = (_, __) async {
      // Simulates unpaired no-op callback.
    };
    expect(
      await CharacterService.instance.deleteCharacter(userId, unpairedChar.id),
      isTrue,
    );
    final stateAfterUnpaired = await handler.loadState(userId);
    expect(stateAfterUnpaired.hasTombstone(unpairedChar.id), isTrue);
  });

  test(
      'cross-handler first encounter: preference initial sync does not drop persona PC guard or publish initial_sync_done early',
      () async {
    final harness = _TestHarness(
      tempDir: tempDir,
      characters: {
        'curador': CharacterModel(
          id: 'curador',
          name: 'Curador',
          tags: const ['leitura'],
          persona: 'Persona.',
          enabled: true,
        ),
      },
    );
    final prefHandler = PreferenceSyncHandler(
      loadTodoShortcuts: () async => TodoShortcutSettings.defaults,
      saveTodoShortcuts: (_) async {},
      loadCommentSettings: (_) async => const CommentSettings(
        showInsightText: false,
        enableCharacterComment: true,
        maxCommentCharacters: 10,
      ),
      saveCommentSettings: (_, __) async {},
      resolveTodoDir: (_) async => tempDir.path,
      now: () => harness.clock,
    );
    final sharedRouter = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference', 'persona'},
      handlers: [prefHandler, harness.handler],
    );

    // Only preference completes initial sync first.
    final prefInit = await prefHandler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-shared-1',
      entityRouter: sharedRouter,
    );
    expect(prefInit.peerInfoUpdated, isFalse);

    var v11 = await harness.readV11State();
    expect(v11.initialSyncDone, isFalse);
    expect(v11.completedInitialSyncTypes, {'preference'});
    expect(v11.outbox.where((e) => e.entityType == 'peer_info'), isEmpty);

    // PC persona update MUST still be ignored until persona initial sync runs.
    final earlyPcPersona = _personaEnvelope(
      mutationId: 'mut-pc-cross-01',
      deviceId: 'dev-pc-1',
      originRole: 'pc',
      entityId: 'curador',
      baseVersion: 0,
      newVersion: 2,
      updatedAt: '2026-12-30T10:00:00Z',
      payload: _personaPayload(id: 'curador', enabled: false, version: 2),
    );
    expect(
      await harness.handler.apply(earlyPcPersona, _ctx()),
      SyncDispatchOutcome.ignored,
    );
    expect(harness.characters['curador']!.enabled, isTrue);

    // Once persona completes initial sync too, initial_sync_done flips to true
    // and peer_info is published.
    final personaInit = await harness.handler.queueInitialSync(
      userId: 'u-syn',
      deviceId: 'dev-phone-1',
      roomDigest: 'room-shared-1',
      entityRouter: sharedRouter,
    );
    expect(personaInit.peerInfoUpdated, isTrue);

    v11 = await harness.readV11State();
    expect(v11.initialSyncDone, isTrue);
    expect(v11.completedInitialSyncTypes, {'preference', 'persona'});
    final peerInfo =
        v11.outbox.firstWhere((e) => e.entityType == 'peer_info').envelope;
    expect(peerInfo.payload['initial_sync_done'], isTrue);

    // Now PC persona enabled update applies.
    expect(
      await harness.handler.apply(earlyPcPersona, _ctx()),
      SyncDispatchOutcome.applied,
    );
    expect(harness.characters['curador']!.enabled, isFalse);
  });
}
