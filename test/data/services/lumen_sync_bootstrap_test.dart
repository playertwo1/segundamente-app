import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/conversation_turn_sync_handler.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/lumen_sync_bootstrap.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userId = 'u_bootstrap_f12_08';
const _deviceId = '11111111-1111-4111-8111-111111111111';

class _MemorySecretStore implements LumenSecretStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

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
    now: DateTime.utc(2026, 12, 28),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late FileSystemService files;
  late _MemorySecretStore secrets;
  late LumenPairingService pairingService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.saveUser(_userId);
    tempDir = await Directory.systemTemp.createTemp('lumen_bootstrap_unit_');
    await FileSystemService.init(tempDir.path);
    files = FileSystemService.instance;
    secrets = _MemorySecretStore();
    pairingService = LumenPairingService(secretStore: secrets);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> savePairing() async {
    await secrets.write(
      LumenPairingService.pairingStorageKey,
      jsonEncode(_makePairing('f12-08').toJson()),
    );
    await secrets.write(
      LumenPairingService.deviceIdStorageKey,
      _deviceId,
    );
  }

  test('lumenV11EnabledEntityTypes includes conversation_turn and memory_entry',
      () {
    expect(
      lumenV11EnabledEntityTypes,
      containsAll(['conversation_turn', 'memory_entry']),
    );
  });

  test('advertisedEntityTypes and router expose F12-08 handlers', () {
    final bundle = createLumenSyncBundle(
      pairingService: pairingService,
      fileService: files,
      autoSyncEnabled: false,
    );

    expect(
      bundle.entityRouter.advertisedEntityTypes(),
      containsAll(['conversation_turn', 'memory_entry']),
    );
    expect(
      bundle.entityRouter.handlerFor('conversation_turn'),
      same(bundle.conversationTurnHandler),
    );
    expect(
      bundle.entityRouter.handlerFor('memory_entry'),
      same(bundle.memoryEntryHandler),
    );
  });

  test('SyncEntityRouter dispatches conversation_turn and memory_entry',
      () async {
    final received = <SyncedConversationTurn>[];
    final bundle = createLumenSyncBundle(
      pairingService: pairingService,
      fileService: files,
      autoSyncEnabled: false,
      onConversationTurnReceived: received.add,
    );

    const ctx = SyncEntityHandlerContext(
      userId: _userId,
      deviceId: _deviceId,
      nowMs: 1766920000000,
      nowIso: '2026-12-28T12:00:00.000Z',
    );

    const turnId = '22222222-2222-4222-8222-222222222222';
    final turnOutcome =
        await bundle.entityRouter.handlerFor('conversation_turn')!.apply(
              const SyncEnvelope(
                contractVersion: 1,
                mutationId: 'mut-turn-0001',
                deviceId: 'pc-lumen',
                originRole: 'pc',
                entityType: 'conversation_turn',
                entityId: turnId,
                baseVersion: 0,
                newVersion: 1,
                updatedAt: '2026-12-28T12:00:00.000Z',
                payload: {
                  'id': turnId,
                  'thread_id': 'chat:socio_tecnico',
                  'character_id': 'socio_tecnico',
                  'sender': 'user',
                  'message_type': 'chat',
                  'content': 'Oi pelo Lumen',
                  'created_at': '2026-12-28T12:00:00.000Z',
                },
              ),
              ctx,
            );
    expect(turnOutcome, SyncDispatchOutcome.applied);
    expect(received.map((t) => t.id), [turnId]);
    final stored = await bundle.conversationTurnHandler
        .listTurnsForCharacter(_userId, 'socio_tecnico');
    expect(stored.map((t) => t.content), ['Oi pelo Lumen']);

    final memoryOutcome =
        await bundle.entityRouter.handlerFor('memory_entry')!.apply(
              const SyncEnvelope(
                contractVersion: 1,
                mutationId: 'mut-mem-0001',
                deviceId: 'pc-lumen',
                originRole: 'pc',
                entityType: 'memory_entry',
                entityId: 'socio_tecnico:pref',
                baseVersion: 0,
                newVersion: 1,
                updatedAt: '2026-12-28T12:00:00.000Z',
                payload: {
                  'id': 'socio_tecnico:pref',
                  'character_id': 'socio_tecnico',
                  'label': 'pref',
                  'content': 'Should be ignored from PC',
                  'salience': 0.8,
                  'created_at': '2026-12-28T12:00:00.000Z',
                  'updated_at': '2026-12-28T12:00:00.000Z',
                },
              ),
              ctx,
            );
    expect(memoryOutcome, SyncDispatchOutcome.ignored);
  });

  test('local helpers are no-ops when unpaired and enqueue when paired',
      () async {
    final bundle = createLumenSyncBundle(
      pairingService: pairingService,
      fileService: files,
      autoSyncEnabled: false,
    );

    // Unpaired: should not throw or enqueue.
    await bundle.handleLocalConversationTurn(
      userId: _userId,
      characterId: 'socio_tecnico',
      sender: 'user',
      content: 'Sem pareamento',
    );
    await bundle.handleLocalMemoryEntry(
      userId: _userId,
      characterId: 'socio_tecnico',
      label: 'tom',
      content: 'Direto',
    );
    await bundle.handleLocalMemoryDelete(
      userId: _userId,
      characterId: 'socio_tecnico',
      label: 'tom',
    );
    final unpairedState = await bundle.syncService.loadV11State(
      userId: _userId,
      files: files,
    );
    expect(unpairedState.outbox, isEmpty);

    // Paired: should enqueue all three envelopes.
    await savePairing();
    await bundle.handleLocalConversationTurn(
      userId: _userId,
      characterId: 'socio_tecnico',
      sender: 'user',
      content: 'Com pareamento',
      id: '33333333-3333-4333-8333-333333333333',
      createdAtIso: '2026-12-28T12:01:00.000Z',
    );
    await bundle.handleLocalMemoryEntry(
      userId: _userId,
      characterId: 'socio_tecnico',
      label: 'tom',
      content: 'Objetivo',
      updatedAtIso: '2026-12-28T12:02:00.000Z',
    );
    await bundle.handleLocalMemoryDelete(
      userId: _userId,
      characterId: 'socio_tecnico',
      label: 'antigo',
      deletedAtIso: '2026-12-28T12:03:00.000Z',
    );

    final pairedState = await bundle.syncService.loadV11State(
      userId: _userId,
      files: files,
    );
    expect(pairedState.outbox, hasLength(3));
    expect(
      pairedState.outbox.map((e) => e.envelope.entityType).toList(),
      ['conversation_turn', 'memory_entry', 'memory_entry'],
    );
    expect(pairedState.outbox[1].envelope.entityId, 'socio_tecnico:tom');
    expect(pairedState.outbox[2].envelope.entityId, 'socio_tecnico:antigo');
    expect(
      pairedState.outbox[2].envelope.payload['deleted_at'],
      '2026-12-28T12:03:00.000Z',
    );
  });
}
