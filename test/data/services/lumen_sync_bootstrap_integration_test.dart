import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memex/data/repositories/todo_repository.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_mailbox_client.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/lumen_sync_bootstrap.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/data/services/preference_sync_handler.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'u_f12_06h_test';
const _phoneDeviceId = '11111111-1111-4111-8111-111111111111';
const _pcDeviceId = 'pc-lumen-06h';

LumenPairing _makePairing(String seed) {
  String bytes(String label, int length) => encodeBase64UrlNoPad(
        sha256.convert(utf8.encode('$seed:$label')).bytes.take(length).toList(),
      );
  return LumenPairing.parseUri(
    'coucou://pair?v=1&host=192.168.1.99&port=4433'
    '&fp=${sha256.convert(utf8.encode('$seed:fp'))}'
    '&token=pairingtoken123456&name=Lumen-Test'
    '&relay=${Uri.encodeComponent('wss://relay.example.com')}'
    '&room=${bytes('room', LumenPairing.roomBytes)}'
    '&key=${bytes('key', LumenPairing.keyBytes)}'
    '&access=${bytes('access', LumenPairing.accessBytes)}',
    now: DateTime.utc(2026, 12, 25),
  );
}

class _MemorySecretStore implements LumenSecretStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _RelayMessage {
  _RelayMessage(this.seq, this.id, this.body);
  final int seq;
  final String id;
  final Uint8List body;
}

class _FakeRelay {
  _FakeRelay(this.pairing)
      : _key = LumenRelayCrypto.deriveFromBase64Url(pairing.key).kMailbox;

  final LumenPairing pairing;
  final Uint8List _key;
  final List<_RelayMessage> toPhoneQueue = [];
  final List<Map<String, dynamic>> postedByPhone = [];
  final Set<String> _postedMsgIds = {};
  int _toPhoneSeq = 0;
  int _toPcSeq = 0;
  int pendingPcCount = 0;
  bool failRevoke = false;
  int revokeCalls = 0;

  void enqueueFromPc(Map<String, dynamic> envelope, {String? msgId}) {
    final sealed = LumenRelayCrypto.sealMailboxEnvelope(
      kMailbox: _key,
      room: pairing.room,
      to: LumenMailboxRole.phone,
      envelope: envelope,
    );
    final seq = ++_toPhoneSeq;
    toPhoneQueue.add(
      _RelayMessage(
        seq,
        msgId ?? envelope['mutation_id'] as String? ?? 'pc-$seq',
        sealed,
      ),
    );
  }

  MockClient client() => MockClient((request) async {
        final action = '${request.method} ${request.url.pathSegments.last}';
        switch (action) {
          case 'POST revoke':
            revokeCalls++;
            if (failRevoke) {
              return http.Response('{}', 500);
            }
            return http.Response('{"revoked":true}', 200);
          case 'POST messages':
            final id = request.headers['X-Lumen-Msg-Id']!;
            final isNew = _postedMsgIds.add(id);
            if (isNew) {
              final opened = LumenRelayCrypto.openMailboxMap(
                kMailbox: _key,
                room: pairing.room,
                to: LumenMailboxRole.pc,
                body: request.bodyBytes,
              );
              postedByPhone.add(opened);
              _toPcSeq++;
            }
            return http.Response(
              jsonEncode({'seq': _toPcSeq, 'duplicate': !isNew, 'id': id}),
              isNew ? 201 : 200,
            );
          case 'GET messages':
            final after =
                int.parse(request.url.queryParameters['after'] ?? '0');
            final pending = toPhoneQueue.where((m) => m.seq > after).toList();
            return http.Response(
              jsonEncode({
                'messages': [
                  for (final m in pending.take(100))
                    {
                      'seq': m.seq,
                      'id': m.id,
                      'createdAt': 1766700000000 + m.seq,
                      'sizeBytes': m.body.length,
                      'payloadB64': base64Encode(m.body),
                    },
                ],
                'latestSeq': _toPhoneSeq,
                'pendingCount': pending.length,
              }),
              200,
            );
          case 'POST ack':
            final upto = (jsonDecode(request.body) as Map)['uptoSeq'] as int;
            final before = toPhoneQueue.length;
            toPhoneQueue.removeWhere((m) => m.seq <= upto);
            return http.Response(
              jsonEncode({
                'ackedUpto': upto,
                'deleted': before - toPhoneQueue.length,
                'remaining': toPhoneQueue.length,
              }),
              200,
            );
          case 'GET stats':
            return http.Response(
              jsonEncode({
                'pendingPc': pendingPcCount,
                'pendingPhone': toPhoneQueue.length,
                'storedBytes': 0,
                'revoked': false,
              }),
              200,
            );
        }
        return http.Response('{}', 404);
      });
}

Map<String, dynamic> _pcEnv({
  required String mutationId,
  required String entityType,
  required String entityId,
  int baseVersion = 0,
  int newVersion = 1,
  String updatedAt = '2026-12-25T12:00:00.000Z',
  required Map<String, dynamic> payload,
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': entityType,
      'entity_id': entityId,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': payload,
    };

Map<String, dynamic> _pcPeerInfo({
  int version = 1,
  List<String> entityTypes = const [
    'task',
    'preference',
    'persona',
    'note',
    'note_comment',
  ],
  bool chunks = true,
}) =>
    _pcEnv(
      mutationId: 'pc-peer-$version',
      entityType: 'peer_info',
      entityId: _pcDeviceId,
      newVersion: version,
      payload: {
        'id': _pcDeviceId,
        'app': 'lumen',
        'app_version': '1.2.0',
        'entity_types': entityTypes,
        'chunks': chunks,
        'initial_sync_done': true,
        'version': version,
        'deleted_at': null,
      },
    );

class _FakePathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _FakePathProvider(this.root);
  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getApplicationSupportPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;

  @override
  Future<String?> getExternalStoragePath() async => root;
}

void _mockPathProviderChannel(String rootPath) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async {
      switch (call.method) {
        case 'getTemporaryDirectory':
        case 'getApplicationDocumentsDirectory':
        case 'getApplicationSupportDirectory':
        case 'getExternalStorageDirectory':
          return rootPath;
        case 'getExternalStorageDirectories':
          return <String>[rootPath];
      }
      return null;
    },
  );
}

void _clearPathProviderChannelMock() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    null,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late FileSystemService files;
  late _MemorySecretStore secrets;
  late DateTime clock;
  late int uuidCounter;
  late TodoShortcutSettings shortcuts;
  late CommentSettings commentSettings;
  late Map<String, CharacterModel> characters;
  late PathProviderPlatform originalPathProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.saveUser(_userId);
    tempDir = await Directory.systemTemp.createTemp('lumen_bootstrap_int_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProvider(tempDir.path);
    _mockPathProviderChannel(tempDir.path);
    await FileSystemService.init(tempDir.path);
    files = FileSystemService.instance;
    secrets = _MemorySecretStore();
    clock = DateTime.utc(2026, 12, 25, 12, 0, 0);
    uuidCounter = 0;
    shortcuts = TodoShortcutSettings.defaults;
    commentSettings = const CommentSettings(
      showInsightText: true,
      enableCharacterComment: true,
      maxCommentCharacters: 4,
    );
    characters = {
      'socio_tecnico': CharacterModel(
        id: 'socio_tecnico',
        name: 'Sócio Técnico',
        tags: const ['dev'],
        persona: 'Direto e prático.',
        enabled: true,
        avatar: 'asset://characters/socio_tecnico.png',
        isPrimaryCompanion: true,
      ),
      'revisor_chato': CharacterModel(
        id: 'revisor_chato',
        name: 'Revisor',
        tags: const ['qa'],
        persona: 'Detalhista.',
        enabled: false,
      ),
    };
  });

  tearDown(() async {
    BackupService.onAfterRestoreUnlinkOverride = null;
    // Closing may still open the lazy database, so the path mocks go last.
    await AppDatabase.closeCurrent();
    _clearPathProviderChannelMock();
    PathProviderPlatform.instance = originalPathProvider;
    for (var attempt = 0;; attempt++) {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        break;
      } on PathAccessException {
        // On Windows SQLite can hold the database file for a moment after close.
        if (attempt >= 50) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  String nextUuid() => 'mut-boot-${(++uuidCounter).toString().padLeft(4, '0')}';

  Future<void> savePairing(LumenPairing pairing) async {
    await secrets.write(
      LumenPairingService.pairingStorageKey,
      jsonEncode(pairing.toJson()),
    );
    await secrets.write(
      LumenPairingService.deviceIdStorageKey,
      _phoneDeviceId,
    );
  }

  LumenSyncBundle makeBundle({
    required _FakeRelay relay,
    Future<void> Function(String userId, String deviceId, String roomDigest)?
        beforePersonaInitialSync,
    bool wireCharacterServiceHooks = false,
    String appVersion = '1.0.35',
  }) {
    final pairingService = LumenPairingService(
      secretStore: secrets,
      httpClient: relay.client(),
    );
    return createLumenSyncBundle(
      pairingService: pairingService,
      mailboxClient: LumenMailboxClient(httpClient: relay.client()),
      fileService: files,
      now: () => clock,
      uuidGenerator: nextUuid,
      loadTodoShortcuts: () async => shortcuts,
      saveTodoShortcuts: (next) async => shortcuts = next,
      loadCommentSettings: (_) async => commentSettings,
      saveCommentSettings: (_, next) async => commentSettings = next,
      loadAllCharacters: (_) async => characters.values.toList(),
      loadCharacter: (_, id) async => characters[id],
      setCharacterEnabled: (_, id, enabled) async {
        final existing = characters[id];
        if (existing == null) return false;
        characters[id] = existing.copyWith(enabled: enabled);
        return true;
      },
      appVersion: appVersion,
      autoSyncEnabled: false,
      wireCharacterServiceHooks: wireCharacterServiceHooks,
      beforePersonaInitialSyncForTesting: beforePersonaInitialSync,
    );
  }

  test(
      '1. initial sync sends preference and persona (with tombstones) BEFORE peer_info(initial_sync_done=true), once',
      () async {
    final pairing = _makePairing('initial-order');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    relay.enqueueFromPc(_pcPeerInfo());

    final bundle = makeBundle(relay: relay, appVersion: '1.0.35');
    // Record a persona tombstone before pairing sync.
    await bundle.personaHandler.recordLocalTombstone(
      userId: _userId,
      characterId: 'persona_removida',
    );

    await bundle.syncService.syncNow(userId: _userId);

    final types = [for (final e in relay.postedByPhone) e['entity_type']];
    final peerInfoIndices = [
      for (var i = 0; i < relay.postedByPhone.length; i++)
        if (relay.postedByPhone[i]['entity_type'] == 'peer_info' &&
            relay.postedByPhone[i]['payload']['initial_sync_done'] == true)
          i,
    ];
    expect(peerInfoIndices, hasLength(1));
    final doneIndex = peerInfoIndices.single;

    // Both preference records and all personas (2 live + 1 tombstone) arrived before initial_sync_done=true.
    final beforeDone = relay.postedByPhone.sublist(0, doneIndex);
    final prefIds = [
      for (final e in beforeDone)
        if (e['entity_type'] == 'preference') e['entity_id'],
    ];
    final personaIds = [
      for (final e in beforeDone)
        if (e['entity_type'] == 'persona') e['entity_id'],
    ];
    expect(prefIds, containsAll(['todo.shortcuts', 'comment.settings']));
    expect(
      personaIds,
      containsAll(['socio_tecnico', 'revisor_chato', 'persona_removida']),
    );
    expect(
      types.last,
      'peer_info',
    );
    final finalPeer = relay.postedByPhone.last;
    expect(finalPeer['payload']['app_version'], '1.0.35');
    expect(finalPeer['payload']['chunks'], isTrue);
    expect(finalPeer['payload']['initial_sync_done'], isTrue);
    expect(
      finalPeer['payload']['entity_types'],
      containsAll(['task', 'preference', 'persona', 'note', 'note_comment']),
    );

    // Second sync does NOT resend initial sync or peer_info.
    final countAfterFirst = relay.postedByPhone.length;
    await bundle.syncService.syncNow(userId: _userId);
    expect(relay.postedByPhone.length, countAfterFirst);
  });

  test(
      '2. failure between preference and persona does NOT mark initial_sync_done and retries cleanly without duplicates',
      () async {
    final pairing = _makePairing('mid-failure');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    relay.enqueueFromPc(_pcPeerInfo());

    var shouldFail = true;
    final bundle = makeBundle(
      relay: relay,
      beforePersonaInitialSync: (_, __, ___) async {
        if (shouldFail) {
          throw StateError('simulated persona read failure');
        }
      },
    );

    await bundle.syncService.syncNow(userId: _userId);

    // initialSyncDone MUST still be false and no peer_info(initial_sync_done=true) posted.
    final v11Mid = await bundle.syncService.loadV11State(userId: _userId);
    expect(v11Mid.initialSyncDone, isFalse);
    expect(
      relay.postedByPhone.where(
        (e) =>
            e['entity_type'] == 'peer_info' &&
            e['payload']['initial_sync_done'] == true,
      ),
      isEmpty,
    );

    // Retry succeeds: preferences are NOT duplicated, personas go out, THEN initial_sync_done=true.
    shouldFail = false;
    await bundle.syncService.syncNow(userId: _userId);

    final v11After = await bundle.syncService.loadV11State(userId: _userId);
    expect(v11After.initialSyncDone, isTrue);

    final prefIds = [
      for (final e in relay.postedByPhone)
        if (e['entity_type'] == 'preference') e['entity_id'],
    ];
    expect(prefIds.where((id) => id == 'todo.shortcuts'), hasLength(1));
    expect(prefIds.where((id) => id == 'comment.settings'), hasLength(1));

    final personaIds = [
      for (final e in relay.postedByPhone)
        if (e['entity_type'] == 'persona') e['entity_id'],
    ];
    expect(personaIds, containsAll(['socio_tecnico', 'revisor_chato']));
    expect(relay.postedByPhone.last['entity_type'], 'peer_info');
    expect(relay.postedByPhone.last['payload']['initial_sync_done'], isTrue);
  });

  test(
      '3. second pairing resets room states and re-runs initial sync preserving tombstones',
      () async {
    final pairingA = _makePairing('room-A');
    await savePairing(pairingA);
    final relayA = _FakeRelay(pairingA);
    relayA.enqueueFromPc(_pcPeerInfo());
    final bundleA = makeBundle(relay: relayA);
    await bundleA.personaHandler.recordLocalTombstone(
      userId: _userId,
      characterId: 'old_deleted',
    );
    await bundleA.syncService.syncNow(userId: _userId);
    expect(
      relayA.postedByPhone.last['payload']['initial_sync_done'],
      isTrue,
    );

    // Pair with room B.
    final pairingB = _makePairing('room-B');
    await savePairing(pairingB);
    final relayB = _FakeRelay(pairingB);
    relayB.enqueueFromPc(_pcPeerInfo());
    final bundleB = makeBundle(relay: relayB);
    await bundleB.syncService.syncNow(userId: _userId);

    final typesB = [for (final e in relayB.postedByPhone) e['entity_type']];
    expect(typesB, contains('preference'));
    expect(typesB, contains('persona'));
    expect(
      relayB.postedByPhone.any(
        (e) =>
            e['entity_type'] == 'persona' &&
            e['entity_id'] == 'old_deleted' &&
            e['payload']['deleted_at'] != null,
      ),
      isTrue,
    );
    expect(relayB.postedByPhone.last['entity_type'], 'peer_info');
    expect(relayB.postedByPhone.last['payload']['initial_sync_done'], isTrue);
  });

  test(
      '3b. after pairing again, note edits restart at version 1 and owner replies are resent',
      () async {
    Map<String, dynamic> noteEnv(
            String mutationId, int version, String title) =>
        _pcEnv(
          mutationId: mutationId,
          entityType: 'note',
          entityId: 'note-repair',
          baseVersion: version - 1,
          newVersion: version,
          payload: {
            'id': 'note-repair',
            'title': title,
            'title_edited': true,
            'start': 1766664000000,
            'end': null,
            'start_local': '2026-12-25 09:00',
            'app': null,
            'status': 'ready',
            'speakers': const [],
            'lines': const [],
            'summary': null,
            'key_points': const [],
            'todos': const [],
            'version': version,
            'deleted_at': null,
          },
        );

    final pairingA = _makePairing('repair-A');
    await savePairing(pairingA);
    final relayA = _FakeRelay(pairingA);
    relayA.enqueueFromPc(_pcPeerInfo());
    relayA.enqueueFromPc(noteEnv('pc-note-v7', 7, 'Antes'));
    final bundleA = makeBundle(relay: relayA);
    await bundleA.syncService.syncNow(userId: _userId);
    expect((await bundleA.listNotes(_userId)).single.title, 'Antes');

    final reply = await bundleA.replyToNote(
      userId: _userId,
      noteId: 'note-repair',
      content: 'Resposta sintética',
    );
    final removed = await bundleA.replyToNote(
      userId: _userId,
      noteId: 'note-repair',
      content: 'Resposta apagada',
    );
    await bundleA.deleteNoteComment(
      userId: _userId,
      noteId: 'note-repair',
      commentId: removed.id,
    );

    // The replies above never left: the owner paired again first.
    final pairingB = _makePairing('repair-B');
    await savePairing(pairingB);
    final relayB = _FakeRelay(pairingB);
    relayB.enqueueFromPc(_pcPeerInfo());
    relayB.enqueueFromPc(noteEnv('pc-note-v1', 1, 'Depois'));
    final bundleB = makeBundle(relay: relayB);
    await bundleB.syncService.syncNow(userId: _userId);

    expect((await bundleB.listNotes(_userId)).single.title, 'Depois');
    final sent = {
      for (final e in relayB.postedByPhone)
        if (e['entity_type'] == 'note_comment')
          e['entity_id'] as String: e['payload']['deleted_at'] != null,
    };
    expect(sent, {reply.id: false, removed.id: true});
  });

  test(
      '4. edited persona generates one envelope; received enabled change produces NO echo',
      () async {
    final pairing = _makePairing('persona-no-echo');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    relay.enqueueFromPc(_pcPeerInfo());

    final bundle = makeBundle(relay: relay, wireCharacterServiceHooks: true);
    addTearDown(() {
      CharacterService.instance.onCharacterChanged = null;
      CharacterService.instance.onCharacterDeleted = null;
      CharacterService.instance.loadTombstonedIds = null;
    });

    // Complete initial sync.
    await bundle.syncService.syncNow(userId: _userId);
    relay.postedByPhone.clear();

    // Local edit creates exactly one persona envelope.
    final created = await CharacterService.instance.createCharacter(
      userId: _userId,
      characterData: {
        'name': 'Mentora Local',
        'tags': ['foco'],
        'persona': 'Ajuda a priorizar.',
        'enabled': true,
      },
    );
    await bundle.syncService.syncNow(userId: _userId);
    expect(
      relay.postedByPhone.where(
        (e) => e['entity_type'] == 'persona' && e['entity_id'] == created.id,
      ),
      hasLength(1),
    );
    relay.postedByPhone.clear();

    // Receive remote enabled=false from Lumen for the same persona via real CharacterService (notifySync: false).
    final realBundle = createLumenSyncBundle(
      pairingService: LumenPairingService(
        secretStore: secrets,
        httpClient: relay.client(),
      ),
      mailboxClient: LumenMailboxClient(httpClient: relay.client()),
      fileService: files,
      now: () => clock,
      uuidGenerator: nextUuid,
      autoSyncEnabled: false,
      wireCharacterServiceHooks: true,
    );
    relay.enqueueFromPc(
      _pcEnv(
        mutationId: 'pc-disable-persona',
        entityType: 'persona',
        entityId: created.id,
        baseVersion: 1,
        newVersion: 2,
        updatedAt: '2026-12-25T13:00:00.000Z',
        payload: {
          'id': created.id,
          'name': 'Ignored Remote Name',
          'persona': 'Ignored Remote Persona',
          'tags': ['ignored'],
          'enabled': false,
          'avatar': null,
          'is_primary_companion': false,
          'interest_filter': null,
          'first_message': null,
          'system_prompt_override': null,
          'post_history_instructions': null,
          'mes_example': null,
          'version': 2,
          'deleted_at': null,
        },
      ),
    );
    await realBundle.syncService.syncNow(userId: _userId);

    final updatedLocal = await CharacterService.instance.getCharacter(
      _userId,
      created.id,
      returnPlaceholder: false,
    );
    expect(updatedLocal, isNotNull);
    expect(updatedLocal!.enabled, isFalse);
    expect(updatedLocal.name, 'Mentora Local');
    // MUST NOT echo back to relay!
    expect(
      relay.postedByPhone.where((e) => e['entity_type'] == 'persona'),
      isEmpty,
    );
  });

  test(
      '5. orphan comment waits until its note arrives, then appears when note is stored',
      () async {
    final pairing = _makePairing('orphan-comment');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    relay.enqueueFromPc(_pcPeerInfo());
    final bundle = makeBundle(relay: relay);

    // Send comment BEFORE note.
    relay.enqueueFromPc(
      _pcEnv(
        mutationId: 'pc-cmt-before-note',
        entityType: 'note_comment',
        entityId: 'cmt-orphan-1',
        payload: {
          'id': 'cmt-orphan-1',
          'note_id': 'note-arrives-later',
          'character_id': 'socio_tecnico',
          'character_name': 'Sócio Técnico',
          'author_kind': 'persona',
          'content': 'Chegou antes da nota.',
          'reply_to_id': null,
          'created_at': '2026-12-25T12:05:00.123Z',
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    await bundle.syncService.syncNow(userId: _userId);
    expect(await bundle.listNotes(_userId), isEmpty);
    expect(
      await bundle.noteCommentHandler.pendingOrphanCount(_userId),
      1,
    );

    // Now send the note.
    relay.enqueueFromPc(
      _pcEnv(
        mutationId: 'pc-note-arrives',
        entityType: 'note',
        entityId: 'note-arrives-later',
        payload: {
          'id': 'note-arrives-later',
          'title': 'Reunião semanal',
          'title_edited': false,
          'start': 1766664000000,
          'end': 1766665800000,
          'start_local': '2026-12-25 09:00',
          'app': 'Meet',
          'status': 'ready',
          'speakers': const [],
          'lines': const [],
          'summary': 'Resumo sintético.',
          'key_points': const ['Ponto A'],
          'todos': const [],
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    await bundle.syncService.syncNow(userId: _userId);

    final notes = await bundle.listNotes(_userId);
    expect(notes.map((n) => n.id), ['note-arrives-later']);
    final comments = await bundle.listCommentsForNote(
      _userId,
      'note-arrives-later',
    );
    expect(comments.map((c) => c.id), ['cmt-orphan-1']);
    expect(
      await bundle.noteCommentHandler.pendingOrphanCount(_userId),
      0,
    );
  });

  test(
      '6. old peer without peer_info receives ONLY task and peer_info(initial_sync_done=false)',
      () async {
    final pairing = _makePairing('old-peer');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final bundle = makeBundle(relay: relay);
    final todos = TodoService(
      fileService: files,
      syncService: bundle.syncService,
    );
    await todos.add(userId: _userId, id: 'task-old-1', text: 'Tarefa v1');

    await bundle.syncService.syncNow(userId: _userId);

    final types = [for (final e in relay.postedByPhone) e['entity_type']];
    expect(types, ['task', 'peer_info']);
    expect(relay.postedByPhone.last['payload']['initial_sync_done'], isFalse);
  });

  test(
      '7. backup restore unlinks pairing, tolerates revoke failure, and keeps persona tombstones; failed restore keeps pairing',
      () async {
    final pairing = _makePairing('backup-unlink');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    relay.enqueueFromPc(_pcPeerInfo());
    final bundle = makeBundle(relay: relay);
    await bundle.personaHandler.recordLocalTombstone(
      userId: _userId,
      characterId: 'kept_tombstone',
    );
    await bundle.syncService.syncNow(userId: _userId);

    BackupService.onAfterRestoreUnlinkOverride = bundle.resetAfterRestore;

    final backupDir = Directory(p.join(tempDir.path, 'OutBackups'));
    final backupPath = await BackupService.createBackup(
      outputDirectory: backupDir.path,
    );

    // Failed restore MUST NOT unlink pairing.
    await expectLater(
      BackupService.restoreBackup(
        backupPath,
        createSafetySnapshot: false,
        onProgress: (stage) {
          if (stage == BackupProgressStage.rebuildingCache) {
            throw StateError('simulated restore failure');
          }
        },
      ),
      throwsStateError,
    );
    expect((await bundle.pairingService.loadStatus()).isPaired, isTrue);
    expect(relay.revokeCalls, 0);

    // Remote revoke failure MUST NOT fail successful restore.
    relay.failRevoke = true;
    final ok = await BackupService.restoreBackup(
      backupPath,
      createSafetySnapshot: false,
    );
    expect(ok, isTrue);
    expect(relay.revokeCalls, 1);
    expect((await bundle.pairingService.loadStatus()).isPaired, isFalse);

    final v11 = await bundle.syncService.loadV11State(userId: _userId);
    expect(v11.pairedRoom, isNull);
    expect(v11.initialSyncDone, isFalse);

    final prefState = await bundle.preferenceHandler.loadState(_userId);
    expect(prefState.pairedRoom, isNull);
    expect(prefState.initialSyncSent, isFalse);

    final personaState = await bundle.personaHandler.loadState(_userId);
    expect(personaState.pairedRoom, isNull);
    expect(personaState.initialSyncSent, isFalse);
    expect(personaState.hasTombstone('kept_tombstone'), isTrue);

    // Check tampered backup path also does not unlink.
    final corrupted = Archive();
    final corruptPath = p.join(tempDir.path, 'corrupt.memex');
    await File(corruptPath).writeAsBytes(ZipEncoder().encode(corrupted));
    await savePairing(pairing);
    await expectLater(
      BackupService.restoreBackup(corruptPath, createSafetySnapshot: false),
      throwsA(anything),
    );
    expect((await bundle.pairingService.loadStatus()).isPaired, isTrue);
  });

  test(
      '8. reconcileDeliveredOnZeroPending preserves chunk metadata and shares one new mutation_id across all parts',
      () {
    final now = DateTime.utc(2026, 12, 25, 12, 0, 0);
    final oldPosted = now.subtract(const Duration(days: 31));
    final chunkMeta0 = {'index': 0, 'count': 2, 'sha256': 'abc123'};
    final chunkMeta1 = {'index': 1, 'count': 2, 'sha256': 'abc123'};

    final state = SyncV11State(
      inFlight: [
        SyncV11InFlightEntry(
          envelope: SyncEnvelope(
            contractVersion: 1,
            mutationId: 'old-chunk-mut',
            deviceId: _phoneDeviceId,
            originRole: 'phone',
            entityType: 'note',
            entityId: 'note-chunked-1',
            baseVersion: 0,
            newVersion: 1,
            updatedAt: oldPosted.toIso8601String(),
            payload: const {'part': 'AAAA'},
            chunk: chunkMeta0,
          ),
          postedAtMs: oldPosted.millisecondsSinceEpoch,
          estimatedBytes: 120,
        ),
        SyncV11InFlightEntry(
          envelope: SyncEnvelope(
            contractVersion: 1,
            mutationId: 'old-chunk-mut',
            deviceId: _phoneDeviceId,
            originRole: 'phone',
            entityType: 'note',
            entityId: 'note-chunked-1',
            baseVersion: 0,
            newVersion: 1,
            updatedAt: oldPosted.toIso8601String(),
            payload: const {'part': 'BBBB'},
            chunk: chunkMeta1,
          ),
          postedAtMs: oldPosted.millisecondsSinceEpoch,
          estimatedBytes: 120,
        ),
      ],
    );

    var seq = 0;
    final requeued = state.reconcileDeliveredOnZeroPending(
      nowMs: now.millisecondsSinceEpoch,
      nowIso: now.toIso8601String(),
      uuidGenerator: () => 'new-mut-${++seq}',
    );

    expect(requeued, 2);
    expect(state.inFlight, isEmpty);
    expect(state.outbox, hasLength(2));
    expect(state.outbox[0].envelope.chunk, equals(chunkMeta0));
    expect(state.outbox[1].envelope.chunk, equals(chunkMeta1));
    expect(state.outbox[0].mutationId, 'new-mut-1');
    expect(state.outbox[1].mutationId, 'new-mut-1');
    expect(seq, 1);
  });

  test(
      '9. LWW tie-break uses greater version when updated_at and device_id are equal',
      () {
    const ts = '2026-12-25T12:00:00.000Z';
    const prefCurrent = PreferenceSyncRecord(
      version: 2,
      updatedAt: ts,
      deviceId: _pcDeviceId,
    );
    expect(
      PreferenceSyncHandler.incomingWinsLww(
        incomingUpdatedAt: ts,
        incomingDeviceId: _pcDeviceId,
        current: prefCurrent,
        incomingVersion: 3,
      ),
      isTrue,
    );
    expect(
      PreferenceSyncHandler.incomingWinsLww(
        incomingUpdatedAt: ts,
        incomingDeviceId: _pcDeviceId,
        current: prefCurrent,
        incomingVersion: 2,
      ),
      isFalse,
    );
    expect(
      PreferenceSyncHandler.incomingWinsLww(
        incomingUpdatedAt: ts,
        incomingDeviceId: _pcDeviceId,
        current: prefCurrent,
        incomingVersion: 1,
      ),
      isFalse,
    );

    const personaCurrent = PersonaSyncRecord(
      version: 4,
      enabledUpdatedAt: ts,
      enabledDeviceId: _pcDeviceId,
    );
    expect(
      PersonaSyncHandler.incomingEnabledWinsLww(
        incomingUpdatedAt: ts,
        incomingDeviceId: _pcDeviceId,
        current: personaCurrent,
        incomingVersion: 5,
      ),
      isTrue,
    );
    expect(
      PersonaSyncHandler.incomingEnabledWinsLww(
        incomingUpdatedAt: ts,
        incomingDeviceId: _pcDeviceId,
        current: personaCurrent,
        incomingVersion: 4,
      ),
      isFalse,
    );
  });

  test(
      '10. TodoRepository.saveShortcutSettings saves locally even if sync hook throws, and forwards when ok',
      () async {
    final received = <TodoShortcutSettings>[];
    final repo = TodoRepository(
      onShortcutSettingsSaved: (_, s) async {
        received.add(s);
        throw StateError('simulated sync error');
      },
    );
    final updated = TodoShortcutSettings.defaults.copyWith(
      defaultAlertMinutes: 30,
    );
    final result = await repo.saveShortcutSettings(updated);
    expect(result.isOk, isTrue);
    expect(received, hasLength(1));
    expect(
      (await UserStorage.getTodoShortcutSettings()).defaultAlertMinutes,
      30,
    );
  });
}
