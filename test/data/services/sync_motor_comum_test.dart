import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_mailbox_client.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/sync_v11_state_store.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _InMemorySecretStore implements LumenSecretStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _FakeRelayMsg {
  final int seq;
  final String? msgId;
  final int createdAtMs;
  final Uint8List bodyBytes;

  const _FakeRelayMsg({
    required this.seq,
    this.msgId,
    required this.createdAtMs,
    required this.bodyBytes,
  });
}

class _FakeRelay {
  final LumenPairing pairing;
  final String expectedJoinProof;
  final List<_FakeRelayMsg> toPcQueue = [];
  final List<_FakeRelayMsg> toPhoneQueue = [];
  final List<Map<String, dynamic>> postedOrder = [];
  final Set<String> seenPcMsgIds = {};

  int _nextPcSeq = 0;
  int _nextPhoneSeq = 0;
  int ackCount = 0;
  int? failPostWithStatus;
  String? failPostOnceForEntityType;
  bool failAckOnce = false;
  int? overridePendingPc;

  _FakeRelay(this.pairing)
      : expectedJoinProof =
            LumenRelayCrypto.deriveFromBase64Url(pairing.key).joinProof;

  Uint8List get kMailbox =>
      LumenRelayCrypto.deriveFromBase64Url(pairing.key).kMailbox;

  int enqueueFromPcMap(Map<String, dynamic> envelope) {
    final sealed = LumenRelayCrypto.sealMailboxEnvelope(
      kMailbox: kMailbox,
      room: pairing.room,
      to: LumenMailboxRole.phone,
      envelope: envelope,
    );
    _nextPhoneSeq++;
    toPhoneQueue.add(
      _FakeRelayMsg(
        seq: _nextPhoneSeq,
        msgId: envelope['mutation_id']?.toString(),
        createdAtMs: 1730000000000 + _nextPhoneSeq,
        bodyBytes: sealed,
      ),
    );
    return _nextPhoneSeq;
  }

  List<Map<String, dynamic>> consumePcQueue() {
    final decoded = [
      for (final msg in toPcQueue)
        LumenRelayCrypto.openMailboxMap(
          kMailbox: kMailbox,
          room: pairing.room,
          to: LumenMailboxRole.pc,
          body: msg.bodyBytes,
        ),
    ];
    toPcQueue.clear();
    return decoded;
  }

  MockClient createHttpClient() => MockClient((request) async {
        final auth = request.headers['Authorization'];
        final join = request.headers['X-Lumen-Join'];
        if (auth != 'Bearer ${pairing.access}' || join != expectedJoinProof) {
          return http.Response(jsonEncode({'error': 'unauthorized'}), 401);
        }
        final segments = request.url.pathSegments;
        final action = segments[3];

        if (request.method == 'POST' && action == 'messages') {
          if (failPostWithStatus != null) {
            return http.Response(
              jsonEncode({'error': 'injected'}),
              failPostWithStatus!,
            );
          }
          final map = LumenRelayCrypto.openMailboxMap(
            kMailbox: kMailbox,
            room: pairing.room,
            to: LumenMailboxRole.pc,
            body: request.bodyBytes,
          );
          if (failPostOnceForEntityType != null &&
              map['entity_type'] == failPostOnceForEntityType) {
            failPostOnceForEntityType = null;
            return http.Response(
              jsonEncode({'error': 'mailbox_full'}),
              507,
            );
          }
          final msgId = request.headers['X-Lumen-Msg-Id'] ?? '';
          if (seenPcMsgIds.contains(msgId)) {
            return http.Response(
              jsonEncode({'seq': _nextPcSeq, 'duplicate': true, 'id': msgId}),
              200,
            );
          }
          seenPcMsgIds.add(msgId);
          _nextPcSeq++;
          postedOrder.add(map);
          toPcQueue.add(
            _FakeRelayMsg(
              seq: _nextPcSeq,
              msgId: msgId,
              createdAtMs: 1730000000000 + _nextPcSeq,
              bodyBytes: request.bodyBytes,
            ),
          );
          return http.Response(
            jsonEncode({
              'seq': _nextPcSeq,
              'duplicate': false,
              'id': msgId,
            }),
            201,
          );
        }

        if (request.method == 'GET' && action == 'messages') {
          final after =
              int.tryParse(request.url.queryParameters['after'] ?? '0') ?? 0;
          final limit =
              int.tryParse(request.url.queryParameters['limit'] ?? '100') ??
                  100;
          final items = toPhoneQueue
              .where((m) => m.seq > after)
              .take(limit)
              .map(
                (m) => {
                  'seq': m.seq,
                  'id': m.msgId,
                  'createdAt': m.createdAtMs,
                  'sizeBytes': m.bodyBytes.length,
                  'payloadB64': base64Encode(m.bodyBytes),
                },
              )
              .toList();
          return http.Response(
            jsonEncode({
              'messages': items,
              'latestSeq': toPhoneQueue.isEmpty ? 0 : toPhoneQueue.last.seq,
              'pendingCount': toPhoneQueue.length,
              'freePlan': <String, dynamic>{},
            }),
            200,
          );
        }

        if (request.method == 'POST' && action == 'ack') {
          if (failAckOnce) {
            failAckOnce = false;
            return http.Response(
                jsonEncode({'error': 'crash_before_ack'}), 500);
          }
          ackCount++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final upto = (body['uptoSeq'] as num).toInt();
          toPhoneQueue.removeWhere((m) => m.seq <= upto);
          return http.Response(
            jsonEncode({
              'ackedUpto': upto,
              'deleted': 0,
              'remaining': toPhoneQueue.length,
            }),
            200,
          );
        }

        if (request.method == 'GET' && action == 'stats') {
          return http.Response(
            jsonEncode({
              'pendingPc': overridePendingPc ?? toPcQueue.length,
              'pendingPhone': toPhoneQueue.length,
              'storedBytes': 0,
              'revoked': false,
            }),
            200,
          );
        }

        return http.Response(jsonEncode({'error': 'not_found'}), 404);
      });
}

class _RecordingHandler implements SyncEntityHandler {
  @override
  final String entityType;
  final List<String> appliedIds = [];
  final List<String> appliedMutationIds = [];
  final Set<String> storedEntities = {};

  _RecordingHandler(this.entityType);

  @override
  Future<SyncDispatchOutcome> apply(
    SyncEnvelope envelope,
    SyncEntityHandlerContext context,
  ) async {
    storedEntities.add(envelope.entityId);
    appliedIds.add(envelope.entityId);
    appliedMutationIds.add(envelope.mutationId);
    return SyncDispatchOutcome.applied;
  }
}

LumenPairing _makePairing({String seed = 'motor-comum-room'}) {
  String b64Bytes(String s, int len) {
    final hash = sha256.convert(utf8.encode(s)).bytes;
    return encodeBase64UrlNoPad(hash.take(len).toList());
  }

  final room = b64Bytes(seed, LumenPairing.roomBytes);
  final key = b64Bytes('k-$seed', LumenPairing.keyBytes);
  final access = b64Bytes('a-$seed', LumenPairing.accessBytes);
  final fp = sha256.convert(utf8.encode(seed)).toString();
  final uri = 'coucou://pair?v=1&host=192.168.1.42&port=4433&fp=$fp'
      '&token=pairingtoken123456&name=Lumen-Test'
      '&relay=${Uri.encodeComponent('wss://relay.example.com')}'
      '&room=$room&key=$key&access=$access';
  return LumenPairing.parseUri(
    uri,
    now: DateTime.utc(2026, 12, 25, 12, 0),
  );
}

Map<String, dynamic> _pcEnv({
  required String mutationId,
  required String entityType,
  required String entityId,
  int baseVersion = 0,
  int newVersion = 1,
  String updatedAt = '2026-12-25T12:00:00Z',
  required Map<String, dynamic> payload,
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': 'dev-syn-pc-01',
      'origin_role': 'pc',
      'entity_type': entityType,
      'entity_id': entityId,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': payload,
    };

Map<String, dynamic> _peerInfoPayload({
  required int version,
  List<String> entityTypes = const ['task', 'preference'],
  bool chunks = false,
  bool initialSyncDone = false,
}) =>
    {
      'id': 'dev-syn-pc-01',
      'app': 'lumen',
      'app_version': '0.9.0',
      'entity_types': entityTypes,
      'chunks': chunks,
      'initial_sync_done': initialSyncDone,
      'version': version,
      'deleted_at': null,
    };

void main() {
  late Directory tempDir;
  late FileSystemService files;
  late _InMemorySecretStore secretStore;
  late LumenPairingService pairingService;
  late DateTime clock;
  late int uuidCounter;

  const userId = 'u_motor_comum';

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    tempDir = await Directory.systemTemp.createTemp('sync_motor_comum_');
    await FileSystemService.init(tempDir.path);
    files = FileSystemService.instance;
    secretStore = _InMemorySecretStore();
    pairingService = LumenPairingService(secretStore: secretStore);
    clock = DateTime.utc(2026, 12, 25, 12, 0, 0);
    uuidCounter = 0;
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String nextUuid() {
    uuidCounter++;
    return 'mut-syn-test-${uuidCounter.toString().padLeft(4, '0')}';
  }

  TodoSyncService createSync({
    required _FakeRelay relay,
    SyncEntityRouter? router,
    bool? announcePeerInfo,
  }) =>
      TodoSyncService(
        pairingService: pairingService,
        mailboxClient: LumenMailboxClient(httpClient: relay.createHttpClient()),
        fileService: files,
        now: () => clock,
        uuidGenerator: nextUuid,
        entityRouter: router,
        announcePeerInfo: announcePeerInfo,
        autoSyncEnabled: false,
      );

  Future<void> savePairing(
    LumenPairing pairing, {
    String deviceId = 'dev-syn-phone-01',
  }) async {
    await secretStore.write(
      LumenPairingService.pairingStorageKey,
      jsonEncode(pairing.toJson()),
    );
    await secretStore.write(
      LumenPairingService.deviceIdStorageKey,
      deviceId,
    );
  }

  test('(a) app novo ↔ app antigo sem peer_info: só task e peer_info saem',
      () async {
    final pairing = _makePairing();
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final prefHandler = _RecordingHandler('preference');
    final router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [prefHandler],
    );
    final sync = createSync(relay: relay, router: router);
    final todos = TodoService(fileService: files, syncService: sync);

    await todos.add(userId: userId, id: 't-1', text: 'Tarefa v1');
    await sync.enqueueV11Envelope(
      userId: userId,
      envelope: const SyncEnvelope(
        contractVersion: 1,
        mutationId: 'mut-pref-hold-1',
        deviceId: 'dev-syn-phone-01',
        originRole: 'phone',
        entityType: 'preference',
        entityId: 'comment.settings',
        baseVersion: 0,
        newVersion: 1,
        updatedAt: '2026-12-25T12:00:00Z',
        payload: {
          'id': 'comment.settings',
          'enable_character_comment': true,
          'max_comment_characters': 3,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );

    await sync.syncNow(userId: userId);
    final pushed = relay.consumePcQueue();
    final types = [for (final e in pushed) e['entity_type']];
    expect(types, contains('task'));
    expect(types, contains('peer_info'));
    expect(types, isNot(contains('preference')));

    // Confirm preference stays queued locally awaiting peer_info.
    final v11 = await sync.loadV11State(userId: userId);
    expect(v11.outbox.map((e) => e.entityType), ['preference']);

    // Now peer announces support for `preference`.
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-pc-peer-1',
        entityType: 'peer_info',
        entityId: 'dev-syn-pc-01',
        payload: _peerInfoPayload(
          version: 1,
          entityTypes: const ['task', 'preference'],
        ),
      ),
    );
    await sync.syncNow(userId: userId);
    final pushed2 = relay.consumePcQueue();
    expect(pushed2.map((e) => e['entity_type']), ['preference']);
  });

  test('(b) envio/recepção/versão/reset de peer_info', () async {
    final pairingA = _makePairing(seed: 'room-peer-info-A');
    await savePairing(pairingA);
    final relayA = _FakeRelay(pairingA);
    final prefHandler = _RecordingHandler('preference');
    final routerV1 = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [prefHandler],
    );
    final sync1 = createSync(relay: relayA, router: routerV1);

    // First sync sends peer_info v1.
    await sync1.syncNow(userId: userId);
    final first = relayA.consumePcQueue();
    expect(first, hasLength(1));
    expect(first.single['entity_type'], 'peer_info');
    expect(first.single['payload']['version'], 1);

    // Second sync with identical content does NOT resend peer_info.
    await sync1.syncNow(userId: userId);
    expect(relayA.consumePcQueue(), isEmpty);

    // Changing enabled types triggers peer_info v2.
    final personaHandler = _RecordingHandler('persona');
    final routerV2 = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference', 'persona'},
      chunksSupported: true,
      handlers: [prefHandler, personaHandler],
    );
    final sync2 = createSync(relay: relayA, router: routerV2);
    await sync2.syncNow(userId: userId);
    final second = relayA.consumePcQueue();
    expect(second, hasLength(1));
    expect(second.single['entity_type'], 'peer_info');
    expect(second.single['payload']['version'], 2);
    expect(second.single['payload']['chunks'], isTrue);
    expect(
      second.single['payload']['entity_types'],
      containsAll(['task', 'preference', 'persona']),
    );

    // Higher peer_info version wins; lower version is ignored.
    relayA.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-peer-v2',
        entityType: 'peer_info',
        entityId: 'dev-syn-pc-01',
        newVersion: 2,
        payload: _peerInfoPayload(
          version: 2,
          entityTypes: const ['task', 'preference', 'persona'],
          chunks: true,
        ),
      ),
    );
    relayA.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-peer-v1-old',
        entityType: 'peer_info',
        entityId: 'dev-syn-pc-01',
        newVersion: 1,
        payload: _peerInfoPayload(
          version: 1,
          entityTypes: const ['task'],
          chunks: false,
        ),
      ),
    );
    await sync2.syncNow(userId: userId);
    final storedPeer = await sync2.loadPeerInfo(userId: userId);
    expect(storedPeer, isNotNull);
    expect(storedPeer!.version, 2);
    expect(storedPeer.chunks, isTrue);

    // New pairing clears the previous peer_info.
    final pairingB = _makePairing(seed: 'room-peer-info-B');
    await savePairing(pairingB);
    final relayB = _FakeRelay(pairingB);
    final syncB = createSync(relay: relayB, router: routerV2);
    await syncB.syncNow(userId: userId);
    expect(await syncB.loadPeerInfo(userId: userId), isNull);
    final pushedB = relayB.consumePcQueue();
    expect(pushedB.single['entity_type'], 'peer_info');
    expect(pushedB.single['payload']['version'], 1);
  });

  test('(c) quarentena reaproveitada na ordem e bloqueio de replay posterior',
      () async {
    final pairing = _makePairing(seed: 'room-quarantine');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);

    // Old app (only `task` enabled) receives two `preference` envelopes.
    final oldSync = createSync(relay: relay);
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-pref-q-01',
        entityType: 'preference',
        entityId: 'comment.settings',
        newVersion: 1,
        payload: {
          'id': 'comment.settings',
          'enable_character_comment': true,
          'max_comment_characters': 2,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-pref-q-02',
        entityType: 'preference',
        entityId: 'todo.shortcuts',
        newVersion: 1,
        payload: {
          'id': 'todo.shortcuts',
          'enabled_date_shortcuts': ['today'],
          'time_shortcuts_minutes': [540, 840, 1080],
          'default_alert_minutes': 15,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    final oldStatus = await oldSync.syncNow(userId: userId);
    expect(oldStatus.quarantinedCount, 2);

    // Confirm mutation_ids were NOT marked applied while quarantined.
    final v1File = File(p.join(files.getTodoPath(userId), todoSyncFileName));
    final v1Json =
        jsonDecode(await v1File.readAsString()) as Map<String, dynamic>;
    final appliedWhileQuarantined = [
      for (final m in (v1Json['applied_mutations'] as List)) m['mutation_id'],
    ];
    expect(appliedWhileQuarantined, isNot(contains('mut-pref-q-01')));
    expect(appliedWhileQuarantined, isNot(contains('mut-pref-q-02')));

    // Updated app registers handler & enables `preference`.
    final handler = _RecordingHandler('preference');
    final newRouter = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [handler],
    );
    final newSync = createSync(relay: relay, router: newRouter);
    final newStatus = await newSync.syncNow(userId: userId);
    expect(newStatus.quarantinedCount, 0);
    expect(handler.appliedMutationIds, ['mut-pref-q-01', 'mut-pref-q-02']);

    // Replaying the same mutation_id is blocked.
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-pref-q-01',
        entityType: 'preference',
        entityId: 'comment.settings',
        newVersion: 1,
        payload: {
          'id': 'comment.settings',
          'enable_character_comment': false,
          'max_comment_characters': 1,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    await newSync.syncNow(userId: userId);
    expect(handler.appliedMutationIds, ['mut-pref-q-01', 'mut-pref-q-02']);
  });

  test('(d) crash entre gravar e ack reaplica sem duplicar nem perder',
      () async {
    final pairing = _makePairing(seed: 'room-crash-ack');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final handler = _RecordingHandler('preference');
    final router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [handler],
    );
    final sync = createSync(relay: relay, router: router);

    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-pref-crash-1',
        entityType: 'preference',
        entityId: 'comment.settings',
        payload: {
          'id': 'comment.settings',
          'enable_character_comment': true,
          'max_comment_characters': 4,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    relay.failAckOnce = true;

    // First cycle persists entity + applied_mutations, then fails on ack.
    final first = await sync.syncNow(userId: userId);
    expect(first.state, TodoSyncBadgeState.error);
    expect(handler.appliedMutationIds, ['mut-pref-crash-1']);
    expect(relay.toPhoneQueue, hasLength(1));

    // Second cycle re-pulls same envelope, skips duplicate, and acks cleanly.
    final second = await sync.syncNow(userId: userId);
    expect(second.state, isNot(TodoSyncBadgeState.error));
    expect(handler.appliedMutationIds, ['mut-pref-crash-1']);
    expect(relay.toPhoneQueue, isEmpty);
  });

  SyncEnvelope phoneEnv(
    String entityType,
    String entityId, {
    int version = 1,
    Map<String, dynamic> payload = const {},
  }) =>
      SyncEnvelope(
        contractVersion: 1,
        mutationId: 'mut-$entityType-$entityId-$version',
        deviceId: 'dev-syn-phone-01',
        originRole: 'phone',
        entityType: entityType,
        entityId: entityId,
        baseVersion: version - 1,
        newVersion: version,
        updatedAt: clock.toIso8601String(),
        payload: {'id': entityId, 'version': version, ...payload},
      );

  test('reenvio de 30 dias não ressuscita edição antiga já superada', () {
    SyncV11State stateWith(List<int> postedDaysAgo) => SyncV11State(
          inFlight: [
            for (final (i, days) in postedDaysAgo.indexed)
              SyncV11InFlightEntry(
                envelope: phoneEnv(
                  'preference',
                  'comment.settings',
                  version: i + 1,
                ),
                postedAtMs:
                    clock.subtract(Duration(days: days)).millisecondsSinceEpoch,
                estimatedBytes: 100,
              ),
          ],
        );
    List<int> requeuedVersions(SyncV11State state) {
      state.reconcileDeliveredOnZeroPending(
        nowMs: clock.millisecondsSinceEpoch,
        uuidGenerator: nextUuid,
      );
      expect(state.inFlight, isEmpty);
      return [for (final e in state.outbox) e.envelope.newVersion];
    }

    expect(requeuedVersions(stateWith([31, 1])), isEmpty);
    expect(requeuedVersions(stateWith([45, 31])), [2]);
  });

  test('envelope acima de 64 KiB não prende os que vêm atrás', () async {
    final pairing = _makePairing(seed: 'room-oversized');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final sync = createSync(
      relay: relay,
      router: SyncEntityRouter(
        enabledEntityTypes: const {'task', 'preference'},
        handlers: [_RecordingHandler('preference')],
      ),
    );
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-peer-oversized',
        entityType: 'peer_info',
        entityId: 'dev-syn-pc-01',
        payload: _peerInfoPayload(version: 1),
      ),
    );
    await sync.syncNow(userId: userId);
    relay.postedOrder.clear();

    await sync.enqueueV11Envelope(
      userId: userId,
      envelope: phoneEnv('preference', 'grande', payload: {'x': 'a' * 70000}),
    );
    await sync.enqueueV11Envelope(
      userId: userId,
      envelope: phoneEnv('preference', 'normal'),
    );
    await sync.syncNow(userId: userId);
    expect(relay.postedOrder.map((e) => e['entity_id']), ['normal']);
    expect((await sync.loadV11State(userId: userId)).outbox, isEmpty);
  });

  test('(e) prioridade de task, HTTP 507, limite 200/8MiB e prazo de 30 dias',
      () async {
    final pairing = _makePairing(seed: 'room-priority');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final prefHandler = _RecordingHandler('preference');
    final router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [prefHandler],
    );
    final sync = createSync(relay: relay, router: router);
    final todos = TodoService(fileService: files, syncService: sync);

    // Seed peer_info so preference is eligible to send.
    relay.enqueueFromPcMap(
      _pcEnv(
        mutationId: 'mut-peer-prio-1',
        entityType: 'peer_info',
        entityId: 'dev-syn-pc-01',
        payload: _peerInfoPayload(
          version: 1,
          entityTypes: const ['task', 'preference'],
        ),
      ),
    );
    await sync.syncNow(userId: userId);
    relay.postedOrder.clear();
    relay.consumePcQueue();

    // Queue a v1.1 envelope AND a task -> task MUST go first!
    await sync.enqueueV11Envelope(
      userId: userId,
      envelope: SyncEnvelope(
        contractVersion: 1,
        mutationId: 'mut-pref-prio-1',
        deviceId: 'dev-syn-phone-01',
        originRole: 'phone',
        entityType: 'preference',
        entityId: 'comment.settings',
        baseVersion: 0,
        newVersion: 1,
        updatedAt: clock.toIso8601String(),
        payload: {
          'id': 'comment.settings',
          'enable_character_comment': true,
          'max_comment_characters': 2,
          'version': 1,
          'deleted_at': null,
        },
      ),
    );
    await todos.add(userId: userId, id: 'task-prio-1', text: 'Urgente');

    // Inject HTTP 507 on preference -> task succeeds, preference stays queued.
    relay.failPostOnceForEntityType = 'preference';
    final status507 = await sync.syncNow(userId: userId);
    expect(status507.lastError, 'http_507');
    expect(relay.postedOrder.first['entity_type'], 'task');
    final after507 = await sync.loadV11State(userId: userId);
    expect(after507.outbox.map((e) => e.entityType), ['preference']);

    // Next sync delivers preference (simulate pendingPc > 0 first).
    relay.overridePendingPc = 1;
    await sync.syncNow(userId: userId);
    final inFlightState = await sync.loadV11State(userId: userId);
    expect(inFlightState.outbox, isEmpty);
    final prefInFlight =
        inFlightState.inFlight.singleWhere((e) => e.entityType == 'preference');
    final originalMutationId = prefInFlight.mutationId;

    // Advance 31 days and observe pendingPc == 0 -> NOT confirmed, re-queued with NEW mutation_id!
    clock = clock.add(const Duration(days: 31));
    relay.overridePendingPc = 0;
    await sync.syncNow(userId: userId);
    final afterExpiry = await sync.loadV11State(userId: userId);
    final prefRequeued =
        afterExpiry.outbox.singleWhere((e) => e.entityType == 'preference');
    expect(prefRequeued.mutationId, isNot(originalMutationId));
    expect(
      prefRequeued.envelope.updatedAt,
      prefInFlight.envelope.updatedAt,
      reason: 'a resend must not look newer than the edit itself',
    );

    // Verify 200 pending messages / 8 MiB cap checks directly.
    final capState = SyncV11State();
    for (var i = 0; i < syncV11MaxPendingMessages; i++) {
      capState.inFlight.add(
        SyncV11InFlightEntry(
          envelope: SyncEnvelope(
            contractVersion: 1,
            mutationId: 'mut-cap-$i',
            deviceId: 'dev-1',
            originRole: 'phone',
            entityType: 'preference',
            entityId: 'p-$i',
            baseVersion: 0,
            newVersion: 1,
            updatedAt: clock.toIso8601String(),
            payload: {'id': 'p-$i', 'version': 1},
          ),
          postedAtMs: clock.millisecondsSinceEpoch,
          estimatedBytes: 100,
        ),
      );
    }
    expect(capState.canSendNext(100), isFalse);

    final byteCapState = SyncV11State(
      inFlight: [
        SyncV11InFlightEntry(
          envelope: SyncEnvelope(
            contractVersion: 1,
            mutationId: 'mut-bytes-1',
            deviceId: 'dev-1',
            originRole: 'phone',
            entityType: 'note',
            entityId: 'n-1',
            baseVersion: 0,
            newVersion: 1,
            updatedAt: clock.toIso8601String(),
            payload: {'id': 'n-1', 'version': 1},
          ),
          postedAtMs: clock.millisecondsSinceEpoch,
          estimatedBytes: syncV11MaxPendingBytes - 10,
        ),
      ],
    );
    expect(byteCapState.canSendNext(11), isFalse);
    expect(byteCapState.canSendNext(10), isTrue);

    // Zero pending observed BEFORE 30 days confirms delivery cleanly.
    final deliveredState = SyncV11State(
      inFlight: [
        SyncV11InFlightEntry(
          envelope: SyncEnvelope(
            contractVersion: 1,
            mutationId: 'mut-ok-1',
            deviceId: 'dev-1',
            originRole: 'phone',
            entityType: 'preference',
            entityId: 'comment.settings',
            baseVersion: 0,
            newVersion: 1,
            updatedAt: clock.toIso8601String(),
            payload: {'id': 'comment.settings', 'version': 1},
          ),
          postedAtMs: clock.millisecondsSinceEpoch,
          estimatedBytes: 100,
        ),
      ],
    );
    final requeued = deliveredState.reconcileDeliveredOnZeroPending(
      nowMs: clock.add(const Duration(days: 29)).millisecondsSinceEpoch,
      uuidGenerator: nextUuid,
    );
    expect(requeued, 0);
    expect(deliveredState.inFlight, isEmpty);
    expect(deliveredState.outbox, isEmpty);
  });

  test(
      '(f) rollback: estado v1 das tarefas segue íntegro sem sync_v11_state.json',
      () async {
    final pairing = _makePairing(seed: 'room-rollback');
    await savePairing(pairing);
    final relay = _FakeRelay(pairing);
    final router = SyncEntityRouter(
      enabledEntityTypes: const {'task', 'preference'},
      handlers: [_RecordingHandler('preference')],
    );
    final syncV11 = createSync(relay: relay, router: router);
    final todos = TodoService(fileService: files, syncService: syncV11);

    await todos.add(userId: userId, id: 'task-rb-1', text: 'Fica intacta');
    final originalStatus = await syncV11.syncNow(userId: userId);
    relay.consumePcQueue();

    final todoDir = files.getTodoPath(userId);
    final v1File = File(p.join(todoDir, todoSyncFileName));
    final v11File = File(p.join(todoDir, syncV11StateFileName));
    expect(await v1File.exists(), isTrue);
    expect(await v11File.exists(), isTrue);

    // Simulate rollback by deleting sync_v11_state.json and opening a pure v1 service.
    await v11File.delete();
    final pureV1Sync = createSync(relay: relay);
    final status = await pureV1Sync.loadStatus(userId: userId);
    expect(status.paired, isTrue);
    expect(status.deviceId, originalStatus.deviceId);
    final items = await todos.load(userId);
    expect(items.map((t) => t.id), ['task-rb-1']);
  });
}
