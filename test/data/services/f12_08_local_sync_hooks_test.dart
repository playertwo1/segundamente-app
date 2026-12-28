import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/memory/memory_management.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/conversation_turn_sync_handler.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/lumen_sync_bootstrap.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/persona_chat_test_harness.dart';

const _userId = 'u_f12_08_hooks';
const _deviceId = '22222222-2222-4222-8222-222222222222';

class _FakeClient extends Fake implements LLMClient {}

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
    tempDir = await Directory.systemTemp.createTemp('f12_08_hooks_test_');
    await FileSystemService.init(tempDir.path);
    files = FileSystemService.instance;
    secrets = _MemorySecretStore();
    pairingService = LumenPairingService(secretStore: secrets);
  });

  tearDown(() async {
    PersonaChatService.instance.onConversationTurnSaved = null;
    MemoryManagement.onMemoryEntrySaved = null;
    MemoryManagement.onMemoryEntryDeleted = null;
    CharacterWorkspaceService.instance.onMemoryEntrySaved = null;
    CharacterWorkspaceService.instance.onMemoryEntryDeleted = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> savePairing() async {
    await secrets.write(
      LumenPairingService.pairingStorageKey,
      jsonEncode(_makePairing('f12-08-hooks').toJson()),
    );
    await secrets.write(LumenPairingService.deviceIdStorageKey, _deviceId);
  }

  test(
      'PersonaChatService notifies hook for user, persona and action messages and ignores hook errors',
      () async {
    final harness = await PersonaChatTestHarness.create(userId: _userId);
    addTearDown(harness.dispose);
    final events = <Map<String, dynamic>>[];

    harness.service.onConversationTurnSaved = ({
      required String userId,
      required String characterId,
      required String sender,
      String messageType = 'chat',
      required String content,
      String? id,
      String? createdAtIso,
    }) async {
      events.add({
        'userId': userId,
        'characterId': characterId,
        'sender': sender,
        'messageType': messageType,
        'content': content,
      });
    };

    await harness.service.addUserMessage('luna', 'Oi');
    await harness.service.addCharacterMessage('luna', 'Ola!');
    await harness.service.addActionMessage('luna', '*acena*');
    await Future<void>.delayed(Duration.zero);

    expect(events, hasLength(3));
    expect(events[0], {
      'userId': _userId,
      'characterId': 'luna',
      'sender': 'user',
      'messageType': 'chat',
      'content': 'Oi',
    });
    expect(events[1], {
      'userId': _userId,
      'characterId': 'luna',
      'sender': 'persona',
      'messageType': 'chat',
      'content': 'Ola!',
    });
    expect(events[2], {
      'userId': _userId,
      'characterId': 'luna',
      'sender': 'persona',
      'messageType': 'action',
      'content': '*acena*',
    });

    // Throwing hook must never break local persistence.
    harness.service.onConversationTurnSaved = ({
      required String userId,
      required String characterId,
      required String sender,
      String messageType = 'chat',
      required String content,
      String? id,
      String? createdAtIso,
    }) {
      throw StateError('boom');
    };

    final id = await harness.service.addUserMessage('luna', 'Continua aqui');
    expect(id, greaterThan(0));
    final saved = await harness.service.getMessages('luna');
    expect(saved.first.content, 'Continua aqui');
  });

  test(
      'MemoryManagement.appendMemories notifies onMemoryEntrySaved and never fails local save on error',
      () async {
    final saved = <Map<String, dynamic>>[];
    MemoryManagement.onMemoryEntrySaved = ({
      required String userId,
      String? characterId,
      required String label,
      required String content,
      double salience = 1.0,
      String? createdAtIso,
      String? updatedAtIso,
    }) async {
      saved.add({
        'userId': userId,
        'characterId': characterId,
        'label': label,
        'content': content,
      });
    };

    final manager = MemoryManagement(
      userId: _userId,
      sourceAgent: 'test',
      client: _FakeClient(),
      modelConfig: ModelConfig(model: 'fake'),
      fileSystem: files,
    );

    await manager.appendMemories(['Prefere cafe sem acucar']);
    await Future<void>.delayed(Duration.zero);

    expect(saved, hasLength(1));
    expect(saved.single['userId'], _userId);
    expect(saved.single['characterId'], isNull);
    expect(saved.single['label'], 'mem_101');
    expect(saved.single['content'], 'Prefere cafe sem acucar');

    MemoryManagement.onMemoryEntrySaved = ({
      required String userId,
      String? characterId,
      required String label,
      required String content,
      double salience = 1.0,
      String? createdAtIso,
      String? updatedAtIso,
    }) {
      throw StateError('sync unavailable');
    };

    final result = await manager.appendMemories(['Trabalha de manha']);
    expect(result, contains('mem_102'));
  });

  test(
      'CharacterWorkspaceService.replaceUserProvidedMemoryEntries emits save and delete hooks safely',
      () async {
    final workspace = CharacterWorkspaceService(fileSystem: files);
    final saved = <Map<String, dynamic>>[];
    final deleted = <Map<String, dynamic>>[];

    workspace.onMemoryEntrySaved = ({
      required String userId,
      String? characterId,
      required String label,
      required String content,
      double salience = 1.0,
      String? createdAtIso,
      String? updatedAtIso,
    }) async {
      saved.add({
        'characterId': characterId,
        'label': label,
        'content': content,
      });
    };
    workspace.onMemoryEntryDeleted = ({
      required String userId,
      String? characterId,
      required String label,
      String? deletedAtIso,
    }) async {
      deleted.add({'characterId': characterId, 'label': label});
    };

    await workspace.replaceUserProvidedMemoryEntries(_userId, 'socio', [
      {'label': 'tom', 'content': 'Direto'},
      {'label': 'foco', 'content': 'Flutter'},
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(saved, [
      {'characterId': 'socio', 'label': 'tom', 'content': 'Direto'},
      {'characterId': 'socio', 'label': 'foco', 'content': 'Flutter'},
    ]);
    expect(deleted, isEmpty);

    saved.clear();
    await workspace.replaceUserProvidedMemoryEntries(_userId, 'socio', [
      {'label': 'tom', 'content': 'Objetivo'},
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(saved, [
      {'characterId': 'socio', 'label': 'tom', 'content': 'Objetivo'},
    ]);
    expect(deleted, [
      {'characterId': 'socio', 'label': 'foco'},
    ]);
  });

  test(
      'createLumenSyncBundle wires hooks and incoming conversation_turn does not trigger LLM',
      () async {
    await savePairing();
    final received = <SyncedConversationTurn>[];
    final bundle = createLumenSyncBundle(
      pairingService: pairingService,
      fileService: files,
      autoSyncEnabled: false,
      wireConversationAndMemoryHooks: true,
      onConversationTurnReceived: received.add,
    );

    expect(PersonaChatService.instance.onConversationTurnSaved, isNotNull);
    expect(MemoryManagement.onMemoryEntrySaved, isNotNull);
    expect(MemoryManagement.onMemoryEntryDeleted, isNotNull);
    expect(CharacterWorkspaceService.instance.onMemoryEntrySaved, isNotNull);
    expect(CharacterWorkspaceService.instance.onMemoryEntryDeleted, isNotNull);

    // Trigger wired memory hooks directly and verify outbox enqueue.
    await MemoryManagement.onMemoryEntrySaved!(
      userId: _userId,
      label: 'mem_101',
      content: 'Gosta de respostas curtas',
    );
    await MemoryManagement.onMemoryEntryDeleted!(
      userId: _userId,
      label: 'mem_100',
    );
    await PersonaChatService.instance.onConversationTurnSaved!(
      userId: _userId,
      characterId: 'socio',
      sender: 'user',
      content: 'Bom dia',
      id: '33333333-3333-4333-8333-333333333333',
      createdAtIso: '2026-12-28T15:00:00.000Z',
    );

    final state = await bundle.syncService.loadV11State(
      userId: _userId,
      files: files,
    );
    expect(state.outbox, hasLength(3));
    expect(state.outbox.map((e) => e.envelope.entityType).toList(), [
      'memory_entry',
      'memory_entry',
      'conversation_turn',
    ]);

    // Receiving a conversation_turn from Lumen only stores locally and notifies callback.
    final outcome = await bundle.conversationTurnHandler.apply(
      SyncEnvelope(
        contractVersion: 1,
        mutationId: 'm_incoming_turn_0000001',
        deviceId: '44444444-4444-4444-8444-444444444444',
        originRole: 'desktop',
        entityType: 'conversation_turn',
        entityId: '55555555-5555-4555-8555-555555555555',
        baseVersion: 0,
        newVersion: 1,
        updatedAt: '2026-12-28T15:05:00.000Z',
        payload: {
          'id': '55555555-5555-4555-8555-555555555555',
          'thread_id': 'chat:socio',
          'character_id': 'socio',
          'sender': 'user',
          'message_type': 'chat',
          'content': 'Mensagem vinda do Lumen',
          'created_at': '2026-12-28T15:05:00.000Z',
        },
      ),
      SyncEntityHandlerContext(
        userId: _userId,
        deviceId: _deviceId,
        nowMs: DateTime.utc(2026, 12, 28, 15, 5).millisecondsSinceEpoch,
        nowIso: '2026-12-28T15:05:00.000Z',
      ),
    );
    expect(outcome, SyncDispatchOutcome.applied);
    expect(received, hasLength(1));
    expect(received.single.content, 'Mensagem vinda do Lumen');
  });
}
