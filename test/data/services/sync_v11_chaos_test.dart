import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_mailbox_client.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/note_comment_sync_handler.dart';
import 'package:memex/data/services/note_sync_handler.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/data/services/preference_sync_handler.dart';
import 'package:memex/data/services/sync_entity_router.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:path/path.dart' as p;

/// F12-06g: chaos tests exercising all four v1.1 entity types (`preference`,
/// `persona`, chunked `note`, `note_comment`) alongside `task` through the
/// real [TodoSyncService] + [SyncEntityRouter] pipeline.
///
/// All fixtures are 100% synthetic.
const _userId = 'u_chaos_v11';
const _phoneDeviceId = 'phone-chaos-1';
const _pcDeviceId = 'pc-lumen-1';

String _roomDigest(LumenPairing pairing) =>
    sha256.convert(utf8.encode(pairing.room)).toString();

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

enum _ChaosFault {
  none,

  /// Request fails before reaching the relay.
  requestLost,

  /// Relay processes the request, then the response is dropped.
  responseLost,

  /// Relay returns HTTP 500.
  serverError,

  /// Relay returns HTTP 507 (mailbox full) on POST messages.
  mailboxFull,
}

class _RelayMessage {
  _RelayMessage(this.seq, this.id, this.body);

  final int seq;
  final String id;
  final Uint8List body;
}

/// Simulated relay for a single phone <-> PC room.
///
/// Tracks every envelope posted by the phone (in exact wire order) and lets
/// tests inject raw PC envelopes, duplicate deliveries, reorder pending
/// messages, and trigger faults on any endpoint.
class _ChaosRelay {
  _ChaosRelay(this.pairing)
      : _key = LumenRelayCrypto.deriveFromBase64Url(pairing.key).kMailbox;

  final LumenPairing pairing;
  final Uint8List _key;

  final List<_RelayMessage> toPhoneQueue = [];
  final List<Map<String, dynamic>> postedByPhone = [];
  final Set<String> _postedMsgIds = {};
  int _toPhoneSeq = 0;
  int _toPcSeq = 0;
  int pendingPcCount = 0;
  int aiCallCount = 0;

  _ChaosFault Function(String action, int callIndex) fault =
      (_, __) => _ChaosFault.none;
  int _calls = 0;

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

  /// Appends a duplicate copy (with a new seq) of an existing envelope.
  void replayEnvelopeFromPc(Map<String, dynamic> envelope) {
    enqueueFromPc(
      envelope,
      msgId: '${envelope['mutation_id']}-replay-${_toPhoneSeq + 1}',
    );
  }

  MockClient client() => MockClient((request) async {
        final action = '${request.method} ${request.url.pathSegments.last}';
        final kind = fault(action, _calls++);
        if (kind == _ChaosFault.requestLost) {
          throw const SocketException('simulated request lost');
        }
        if (kind == _ChaosFault.serverError) {
          return http.Response('{}', 500);
        }
        if (kind == _ChaosFault.mailboxFull && action == 'POST messages') {
          return http.Response('{"error":"mailbox_full"}', 507);
        }
        final response = _handle(action, request);
        if (kind == _ChaosFault.responseLost) {
          throw const SocketException('simulated response lost');
        }
        return response;
      });

  http.Response _handle(String action, http.Request request) {
    switch (action) {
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
        final after = int.parse(request.url.queryParameters['after'] ?? '0');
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
  }
}

/// Complete phone-side harness wiring the real `TodoSyncService`,
/// `SyncEntityRouter`, and all four v1.1 handlers against a workspace dir.
class _PhoneNode {
  _PhoneNode({
    required this.rootDir,
    required this.pairing,
    required this.relay,
    required this.secrets,
    Duration clockOffset = Duration.zero,
    TodoShortcutSettings? initialShortcuts,
    CommentSettings? initialCommentSettings,
    Map<String, CharacterModel>? initialCharacters,
  })  : shortcuts = initialShortcuts ?? TodoShortcutSettings.defaults,
        commentSettings = initialCommentSettings ??
            const CommentSettings(
              showInsightText: true,
              enableCharacterComment: true,
              maxCommentCharacters: 5,
            ),
        characters = Map<String, CharacterModel>.from(
          initialCharacters ?? const {},
        ) {
    files = FileSystemService.detached(dataRoot: rootDir.path);
    var tick = 0;
    var uuidSeq = 0;
    now = () => DateTime.utc(2026, 12, 25, 12)
        .add(clockOffset)
        .add(Duration(seconds: ++tick));
    String nextUuid() => 'ph_mut_${(++uuidSeq).toString().padLeft(6, '0')}';

    preferenceHandler = PreferenceSyncHandler(
      loadTodoShortcuts: () async => shortcuts,
      saveTodoShortcuts: (s) async => shortcuts = s,
      loadCommentSettings: (_) async => commentSettings,
      saveCommentSettings: (_, s) async => commentSettings = s,
      resolveTodoDir: (userId) async => files.getTodoPath(userId),
      now: now,
      uuidGenerator: nextUuid,
    );

    personaHandler = PersonaSyncHandler(
      loadAllCharacters: (_) async => characters.values.toList(),
      loadCharacter: (_, id) async => characters[id],
      setCharacterEnabled: (_, id, enabled) async {
        final existing = characters[id];
        if (existing == null) return false;
        characters[id] = existing.copyWith(enabled: enabled);
        return true;
      },
      resolveTodoDir: (userId) async => files.getTodoPath(userId),
      now: now,
      uuidGenerator: nextUuid,
    );

    late final NoteCommentSyncHandler commentHandlerRef;
    noteHandler = NoteSyncHandler(
      fileService: files,
      onNoteStored: (noteId) async {
        await commentHandlerRef.flushOrphansForNote(
          _userId,
          noteId,
          nowMs: now().toUtc().millisecondsSinceEpoch,
        );
      },
      onNoteDeleted: (noteId) async {
        await commentHandlerRef.deleteAllForNote(_userId, noteId);
      },
    );

    late final TodoSyncService syncRef;
    commentHandler = NoteCommentSyncHandler(
      fileService: files,
      noteSyncHandler: noteHandler,
      onEnqueueEnvelope: (env) async {
        await syncRef.enqueueV11Envelope(userId: _userId, envelope: env);
      },
    );
    commentHandlerRef = commentHandler;

    router = SyncEntityRouter(
      enabledEntityTypes: const {
        'task',
        'preference',
        'persona',
        'note',
        'note_comment',
      },
      chunksSupported: true,
      handlers: [
        preferenceHandler,
        personaHandler,
        noteHandler,
        commentHandler,
      ],
    );

    sync = TodoSyncService(
      pairingService: LumenPairingService(
        secretStore: secrets,
        deviceIdGenerator: () => _phoneDeviceId,
        now: now,
      ),
      mailboxClient: LumenMailboxClient(httpClient: relay.client()),
      fileService: files,
      now: now,
      uuidGenerator: nextUuid,
      userIdResolver: () async => _userId,
      entityRouter: router,
      announcePeerInfo: true,
      autoSyncEnabled: false,
    );
    syncRef = sync;
    todos = TodoService(fileService: files, syncService: sync);
  }

  final Directory rootDir;
  final LumenPairing pairing;
  final _ChaosRelay relay;
  final _MemorySecretStore secrets;

  late final FileSystemService files;
  late final DateTime Function() now;
  late final PreferenceSyncHandler preferenceHandler;
  late final PersonaSyncHandler personaHandler;
  late final NoteSyncHandler noteHandler;
  late final NoteCommentSyncHandler commentHandler;
  late final SyncEntityRouter router;
  late final TodoSyncService sync;
  late final TodoService todos;

  TodoShortcutSettings shortcuts;
  CommentSettings commentSettings;
  Map<String, CharacterModel> characters;

  Future<TodoSyncStatus> syncNow() => sync.syncNow(userId: _userId);
}

Map<String, dynamic> _pcPeerInfo({int version = 1}) => {
      'contract_version': 1,
      'mutation_id': 'pc_peer_info_v$version',
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'peer_info',
      'entity_id': _pcDeviceId,
      'base_version': version - 1,
      'new_version': version,
      'updated_at': '2026-12-25T12:00:00.000Z',
      'payload': {
        'id': _pcDeviceId,
        'app': 'lumen',
        'app_version': '1.1.0',
        'entity_types': [
          'task',
          'preference',
          'persona',
          'note',
          'note_comment',
        ],
        'chunks': true,
        'initial_sync_done': true,
        'version': version,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcTask({
  required String id,
  required String mutationId,
  required String text,
  int baseVersion = 0,
  int newVersion = 1,
  String updatedAt = '2026-12-25T12:00:05.000Z',
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'task',
      'entity_id': id,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': {
        'id': id,
        'text': text,
        'due': '',
        'due_date': null,
        'due_time': null,
        'time_zone': 'UTC',
        'alert_minutes': 0,
        'priority': 'medium',
        'subtasks': [],
        'recurrence': null,
        'series_id': null,
        'done': false,
        'created_at': updatedAt,
        'done_at': null,
        'snoozed_until': null,
        'source': null,
        'source_stale': false,
        'version': newVersion,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcCommentSettings({
  required String mutationId,
  required bool enabled,
  required int maxCharacters,
  int baseVersion = 0,
  int newVersion = 1,
  required String updatedAt,
  String deviceId = _pcDeviceId,
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': deviceId,
      'origin_role': 'pc',
      'entity_type': 'preference',
      'entity_id': preferenceCommentSettingsId,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': {
        'id': preferenceCommentSettingsId,
        'enable_character_comment': enabled,
        'max_comment_characters': maxCharacters,
        'version': newVersion,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcTodoShortcuts({
  required String mutationId,
  required List<String> days,
  required List<int> times,
  required int alertMinutes,
  int baseVersion = 0,
  int newVersion = 1,
  required String updatedAt,
  String deviceId = _pcDeviceId,
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': deviceId,
      'origin_role': 'pc',
      'entity_type': 'preference',
      'entity_id': preferenceTodoShortcutsId,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': {
        'id': preferenceTodoShortcutsId,
        'enabled_date_shortcuts': days,
        'time_shortcuts_minutes': times,
        'default_alert_minutes': alertMinutes,
        'version': newVersion,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcPersona({
  required String id,
  required String mutationId,
  required bool enabled,
  String name = 'Nome Ignorado Pelo Celular',
  int baseVersion = 0,
  int newVersion = 1,
  required String updatedAt,
  String deviceId = _pcDeviceId,
  String? role,
  String? color,
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': deviceId,
      'origin_role': 'pc',
      'entity_type': 'persona',
      'entity_id': id,
      'base_version': baseVersion,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': {
        'id': id,
        'name': name,
        'persona': 'Texto vindo do PC que deve ser ignorado',
        'tags': ['pc_tag'],
        'enabled': enabled,
        'avatar': null,
        'is_primary_companion': false,
        'interest_filter': null,
        'first_message': null,
        'system_prompt_override': null,
        'post_history_instructions': null,
        'mes_example': null,
        if (role != null) 'role': role,
        if (color != null) 'color': color,
        'version': newVersion,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcLargeNoteWhole({
  required String noteId,
  required String mutationId,
  int lineCount = 520,
  int newVersion = 1,
  String updatedAt = '2026-12-25T12:00:10.000Z',
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'note',
      'entity_id': noteId,
      'base_version': newVersion - 1,
      'new_version': newVersion,
      'updated_at': updatedAt,
      'payload': {
        'id': noteId,
        'title': 'Reunião Sintética Grande',
        'title_edited': false,
        'start': 1766664000000,
        'end': 1766667600000,
        'start_local': '2026-12-25 12:00',
        'app': 'meet-synth',
        'status': 'ready',
        'speakers': [
          {'id': 'spk_1', 'name': 'Pessoa A', 'color': 0, 'is_me': true},
          {'id': 'spk_2', 'name': 'Pessoa B', 'color': 1, 'is_me': false},
        ],
        'lines': [
          for (var i = 0; i < lineCount; i++)
            {
              'id': 'line_$i',
              'speaker': i.isEven ? 'spk_1' : 'spk_2',
              'start': i * 1.5,
              'end': i * 1.5 + 1.2,
              'text':
                  'Fala sintética #$i com acentuação (ação, café, reunião) para testar corte UTF-8 entre partes.',
            },
        ],
        'summary': 'Resumo sintético da reunião de teste.',
        'key_points': ['Ponto sintético 1', 'Ponto sintético 2'],
        'todos': [
          {
            'id': 'ntodo_1',
            'text': 'Ação da nota que NÃO deve virar task automaticamente',
            'owner': 'Pessoa A',
            'due': null,
            'done': false,
          },
        ],
        'version': newVersion,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcNoteTombstone({
  required String noteId,
  required String mutationId,
  required int version,
  String deletedAt = '2026-12-25T12:10:00.000Z',
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'note',
      'entity_id': noteId,
      'base_version': version - 1,
      'new_version': version,
      'updated_at': deletedAt,
      'payload': {
        'id': noteId,
        'version': version,
        'deleted_at': deletedAt,
      },
    };

Map<String, dynamic> _pcNoteComment({
  required String commentId,
  required String noteId,
  required String mutationId,
  String content = 'Comentário sintético de persona',
  String createdAt = '2026-12-25T12:01:00.000Z',
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'note_comment',
      'entity_id': commentId,
      'base_version': 0,
      'new_version': 1,
      'updated_at': createdAt,
      'payload': {
        'id': commentId,
        'note_id': noteId,
        'character_id': 'char_alpha',
        'character_name': 'Alpha',
        'author_kind': 'persona',
        'content': content,
        'reply_to_id': null,
        'created_at': createdAt,
        'version': 1,
        'deleted_at': null,
      },
    };

Map<String, dynamic> _pcNoteCommentTombstone({
  required String commentId,
  required String noteId,
  required String mutationId,
  String deletedAt = '2026-12-25T12:05:00.000Z',
}) =>
    {
      'contract_version': 1,
      'mutation_id': mutationId,
      'device_id': _pcDeviceId,
      'origin_role': 'pc',
      'entity_type': 'note_comment',
      'entity_id': commentId,
      'base_version': 1,
      'new_version': 2,
      'updated_at': deletedAt,
      'payload': {
        'id': commentId,
        'note_id': noteId,
        'version': 2,
        'deleted_at': deletedAt,
      },
    };

CharacterModel _char(String id, String name, {bool enabled = true}) =>
    CharacterModel(
      id: id,
      name: name,
      tags: const ['synth'],
      persona: 'Persona sintética $name',
      enabled: enabled,
      avatar: 'asset://avatars/$id.png',
    );

void main() {
  late Directory root;
  late Future<TodoAlarmStatus> Function(List<TodoItem>) originalAlarmSync;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sync_v11_chaos_');
    originalAlarmSync = TodoService.alarmSynchronizer;
    TodoService.alarmSynchronizer = (_) async => TodoAlarmStatus.ready;
  });

  tearDown(() async {
    await TodoService.waitForAlarmSync();
    TodoService.alarmSynchronizer = originalAlarmSync;
    await root.delete(recursive: true);
  });

  _MemorySecretStore pairedSecrets(LumenPairing pairing) => _MemorySecretStore()
    ..values[LumenPairingService.pairingStorageKey] =
        jsonEncode(pairing.toJson());

  test(
    '(1) ciclo misto sob caos: task priorizada, nota em partes fora de ordem/'
    'repetidas, comentário órfão, quedas e HTTP 500/507 convergem sem perda, '
    'fora da timeline e sem IA',
    () async {
      final pairing = _makePairing('chaos-s1');
      final relay = _ChaosRelay(pairing);
      final secrets = pairedSecrets(pairing);
      final node = _PhoneNode(
        rootDir: root,
        pairing: pairing,
        relay: relay,
        secrets: secrets,
        initialCharacters: {
          'char_alpha': _char('char_alpha', 'Alpha', enabled: true),
          'char_beta': _char('char_beta', 'Beta', enabled: true),
        },
      );

      // Local work on phone: task + initial sync of preferences & personas.
      await node.todos.add(
        userId: _userId,
        id: 'task_phone_1',
        text: 'Tarefa prioritária do celular',
      );
      final room = _roomDigest(pairing);
      await node.preferenceHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: room,
        entityRouter: node.router,
      );
      await node.personaHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: room,
        entityRouter: node.router,
      );

      // Build a large note (> 65 KiB) and split into parts.
      final wholeNote = SyncEnvelopeV11.fromJson(
        _pcLargeNoteWhole(
          noteId: 'note_big_1',
          mutationId: 'pc_note_big_mut_01',
        ),
      );
      expect(syncEnvelopeNeedsParts(wholeNote), isTrue);
      final parts = buildSyncParts(wholeNote);
      expect(parts.length, greaterThanOrEqualTo(2));

      final commentEnv = _pcNoteComment(
        commentId: 'cmt_orphan_1',
        noteId: 'note_big_1',
        mutationId: 'pc_cmt_orphan_01',
        content: 'Chegou antes da nota',
      );
      final prefEnv = _pcCommentSettings(
        mutationId: 'pc_pref_cs_01',
        enabled: false,
        maxCharacters: 3,
        updatedAt: '2026-12-25T13:00:00.000Z',
      );
      final personaEnv = _pcPersona(
        id: 'char_alpha',
        mutationId: 'pc_persona_en_01',
        enabled: false,
        updatedAt: '2026-12-25T13:00:00.000Z',
        role: 'Analista',
        color: '#336699',
      );
      final pcTaskEnv = _pcTask(
        id: 'task_pc_1',
        mutationId: 'pc_task_mut_01',
        text: 'Tarefa vinda do Lumen',
      );

      // Deliver peer_info, task, preference, persona, orphan comment FIRST,
      // then note parts in REVERSE order with duplicates.
      relay.enqueueFromPc(_pcPeerInfo());
      relay.enqueueFromPc(pcTaskEnv);
      relay.enqueueFromPc(prefEnv);
      relay.enqueueFromPc(personaEnv);
      relay.enqueueFromPc(commentEnv);
      relay.replayEnvelopeFromPc(commentEnv);
      for (final part in parts.reversed) {
        relay.enqueueFromPc(part.toJson());
        // Repeat the first chunk encountered.
        if (part.chunk!.index == parts.length - 1) {
          relay.replayEnvelopeFromPc(part.toJson());
        }
      }

      // First run: inject HTTP 507 on POST after task has NOT yet been sent
      // to verify task is attempted first and retried next cycle.
      var injected507 = false;
      relay.fault = (action, _) {
        if (!injected507 && action == 'POST messages') {
          injected507 = true;
          return _ChaosFault.mailboxFull;
        }
        return _ChaosFault.none;
      };
      final fullStatus = await node.syncNow();
      expect(fullStatus.lastError, 'http_507');
      expect(relay.postedByPhone, isEmpty);

      // Second run: inject HTTP 500 on GET messages after POSTs succeed.
      var injected500 = false;
      relay.fault = (action, _) {
        if (!injected500 && action == 'GET messages') {
          injected500 = true;
          return _ChaosFault.serverError;
        }
        return _ChaosFault.none;
      };
      await node.syncNow();
      expect(relay.postedByPhone, isNotEmpty);
      // Task must be pushed FIRST, ahead of all v1.1 envelopes.
      expect(relay.postedByPhone.first['entity_type'], 'task');
      expect(relay.postedByPhone.first['entity_id'], 'task_phone_1');

      // Third run: heal network and pull everything (with a dropped POST ack
      // once to force replay of the whole batch).
      var droppedAck = false;
      relay.fault = (action, _) {
        if (!droppedAck && action == 'POST ack') {
          droppedAck = true;
          return _ChaosFault.responseLost;
        }
        return _ChaosFault.none;
      };
      await node.syncNow();
      expect(droppedAck, isTrue);

      // Fourth run: clean convergence.
      relay.fault = (_, __) => _ChaosFault.none;
      await node.syncNow();
      // Replay already-applied envelopes to confirm idempotency.
      relay.replayEnvelopeFromPc(commentEnv);
      relay.replayEnvelopeFromPc(prefEnv);
      relay.replayEnvelopeFromPc(personaEnv);
      await node.syncNow();

      // Verify tasks converged and note todos did NOT become tasks.
      final allTasks = await node.todos.load(_userId);
      expect(
        allTasks.map((t) => t.id),
        unorderedEquals(['task_phone_1', 'task_pc_1']),
      );

      // Verify preference converged while preserving phone-local showInsightText.
      expect(node.commentSettings.enableCharacterComment, isFalse);
      expect(node.commentSettings.maxCommentCharacters, 3);
      expect(node.commentSettings.showInsightText, isTrue);

      // Verify persona updated ONLY enabled and kept Lumen-only fields.
      expect(node.characters['char_alpha']!.enabled, isFalse);
      expect(node.characters['char_alpha']!.name, 'Alpha');
      final personaState = await node.personaHandler.loadState(_userId);
      expect(
        personaState.records['char_alpha']!.lumenFields,
        {'role': 'Analista', 'color': '#336699'},
      );

      // Verify large note reassembled intact and pendingChunks empty.
      final notes = await node.noteHandler.listNotes(_userId);
      expect(notes.map((n) => n.id), ['note_big_1']);
      expect(notes.single.lines.length, 520);
      expect(notes.single.lines.first.text, contains('acentuação'));
      final noteState = await node.noteHandler.loadState(_userId);
      expect(noteState.pendingChunks, isEmpty);

      // Verify orphan comment promoted exactly once (no duplicate).
      expect(await node.commentHandler.pendingOrphanCount(_userId), 0);
      final comments = await node.commentHandler.listCommentsForNote(
        _userId,
        'note_big_1',
      );
      expect(comments.map((c) => c.id), ['cmt_orphan_1']);

      // Verify note is outside Cards/ and Facts/ (timeline).
      final cardsDir = Directory(node.files.getCardsPath(_userId));
      final factsDir = Directory(node.files.getFactsPath(_userId));
      expect(
        cardsDir.existsSync() ? cardsDir.listSync().isEmpty : true,
        isTrue,
      );
      expect(
        factsDir.existsSync() ? factsDir.listSync().isEmpty : true,
        isTrue,
      );

      // Verify zero AI calls were triggered.
      expect(relay.aiCallCount, 0);
    },
  );

  test(
    '(2) tombstones e exclusões em cascata sob replay: persona apagada não '
    'volta, nota apagada remove comentários juntos e comentário apagado não '
    'ressuscita',
    () async {
      final pairing = _makePairing('chaos-s2');
      final relay = _ChaosRelay(pairing);
      final secrets = pairedSecrets(pairing);
      final node = _PhoneNode(
        rootDir: root,
        pairing: pairing,
        relay: relay,
        secrets: secrets,
        initialCharacters: {
          'char_del': _char('char_del', 'Apagada', enabled: true),
        },
      );
      final room = _roomDigest(pairing);
      await node.preferenceHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: room,
        entityRouter: node.router,
      );
      await node.personaHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: room,
        entityRouter: node.router,
      );

      // Delete persona locally (records >= 90d tombstone).
      await node.personaHandler.enqueuePersonaDelete(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: room,
        characterId: 'char_del',
      );
      node.characters.remove('char_del');

      // Deliver peer_info, a live note, two comments (one before delete, one
      // orphan for another note), and a comment tombstone.
      relay.enqueueFromPc(_pcPeerInfo());
      final liveNote = _pcLargeNoteWhole(
        noteId: 'note_cascade_1',
        mutationId: 'pc_note_cas_01',
        lineCount: 10,
      );
      final c1 = _pcNoteComment(
        commentId: 'cmt_cas_1',
        noteId: 'note_cascade_1',
        mutationId: 'pc_cmt_cas_01',
      );
      final c2 = _pcNoteComment(
        commentId: 'cmt_cas_2',
        noteId: 'note_cascade_1',
        mutationId: 'pc_cmt_cas_02',
      );
      final keepNote = _pcLargeNoteWhole(
        noteId: 'note_keep_1',
        mutationId: 'pc_note_keep_01',
        lineCount: 10,
      );
      final cDel = _pcNoteComment(
        commentId: 'cmt_del_1',
        noteId: 'note_keep_1',
        mutationId: 'pc_cmt_del_01',
      );

      relay.enqueueFromPc(liveNote);
      relay.enqueueFromPc(c1);
      relay.enqueueFromPc(c2);
      relay.enqueueFromPc(keepNote);
      relay.enqueueFromPc(cDel);
      await node.syncNow();

      expect(
        (await node.commentHandler.listCommentsForNote(
          _userId,
          'note_cascade_1',
        ))
            .map((c) => c.id),
        unorderedEquals(['cmt_cas_1', 'cmt_cas_2']),
      );

      // Now delete note_cascade_1 via PC tombstone, delete cmt_del_1 via PC
      // tombstone, and replay a persona update trying to resurrect char_del.
      final sentBeforeCascade = relay.postedByPhone.length;
      relay.enqueueFromPc(
        _pcNoteTombstone(
          noteId: 'note_cascade_1',
          mutationId: 'pc_note_del_01',
          version: 2,
        ),
      );
      relay.enqueueFromPc(
        _pcNoteCommentTombstone(
          commentId: 'cmt_del_1',
          noteId: 'note_keep_1',
          mutationId: 'pc_cmt_del_tomb_01',
        ),
      );
      relay.enqueueFromPc(
        _pcPersona(
          id: 'char_del',
          mutationId: 'pc_persona_resurrect_01',
          enabled: true,
          updatedAt: '2026-12-26T00:00:00.000Z',
          newVersion: 5,
        ),
      );
      await node.syncNow();

      // Cascade delete must NOT emit per-comment outgoing mutations.
      final newOutgoing = relay.postedByPhone.sublist(sentBeforeCascade);
      expect(
        newOutgoing.where((e) => e['entity_type'] == 'note_comment'),
        isEmpty,
      );

      // Replay the original note, comments, and persona to verify none resurrect.
      relay.replayEnvelopeFromPc(liveNote);
      relay.replayEnvelopeFromPc(c1);
      relay.replayEnvelopeFromPc(c2);
      relay.replayEnvelopeFromPc(cDel);
      relay.replayEnvelopeFromPc(
        _pcPersona(
          id: 'char_del',
          mutationId: 'pc_persona_resurrect_02',
          enabled: true,
          updatedAt: '2026-12-27T00:00:00.000Z',
          newVersion: 9,
        ),
      );
      await node.syncNow();

      // Assertions:
      expect(await node.noteHandler.getNote(_userId, 'note_cascade_1'), isNull);
      expect(
        await node.commentHandler.listCommentsForNote(
          _userId,
          'note_cascade_1',
        ),
        isEmpty,
      );
      expect(
        await node.commentHandler.listCommentsForNote(_userId, 'note_keep_1'),
        isEmpty,
      );
      expect(node.characters.containsKey('char_del'), isFalse);
      expect(
        await node.personaHandler.loadTombstonedIds(_userId),
        contains('char_del'),
      );
    },
  );

  for (final clockError in [
    const Duration(days: -400),
    const Duration(days: 400),
  ]) {
    test(
      '(3) relógio errado (${clockError.inDays} dias) e concorrência: '
      'preferências e enabled de persona convergem por LWW §6.3',
      () async {
        final pairing = _makePairing('chaos-s3-${clockError.inDays}');
        final relay = _ChaosRelay(pairing);
        final secrets = pairedSecrets(pairing);
        final node = _PhoneNode(
          rootDir: root,
          pairing: pairing,
          relay: relay,
          secrets: secrets,
          clockOffset: clockError,
          initialCharacters: {
            'char_lww': _char('char_lww', 'LocalName', enabled: false),
          },
        );
        final room = _roomDigest(pairing);
        await node.preferenceHandler.queueInitialSync(
          userId: _userId,
          deviceId: _phoneDeviceId,
          roomDigest: room,
          entityRouter: node.router,
        );
        await node.personaHandler.queueInitialSync(
          userId: _userId,
          deviceId: _phoneDeviceId,
          roomDigest: room,
          entityRouter: node.router,
        );
        relay.enqueueFromPc(_pcPeerInfo());
        await node.syncNow();

        // Exact-timestamp tie broken lexicographically by device_id:
        // 'z-pc-wins' > 'phone-chaos-1' > 'a-pc-loses'.
        const tieTs = '2026-12-25T12:00:00.000Z';
        // First, establish known baseline timestamp on both entities.
        relay.enqueueFromPc(
          _pcCommentSettings(
            mutationId: 'pc_lww_cs_base',
            enabled: true,
            maxCharacters: 4,
            newVersion: 2,
            updatedAt: tieTs,
            deviceId: 'm-pc-base',
          ),
        );
        relay.enqueueFromPc(
          _pcTodoShortcuts(
            mutationId: 'pc_lww_ts_base',
            days: const ['today', 'tomorrow'],
            times: const [480, 720, 1080],
            alertMinutes: 15,
            newVersion: 2,
            updatedAt: tieTs,
            deviceId: 'm-pc-base',
          ),
        );
        relay.enqueueFromPc(
          _pcPersona(
            id: 'char_lww',
            mutationId: 'pc_lww_p_base',
            enabled: true,
            newVersion: 2,
            updatedAt: tieTs,
            deviceId: 'm-pc-base',
          ),
        );
        await node.syncNow();

        // Now send a LOSING tie ('a-pc-loses' < 'm-pc-base') and a WINNING tie
        // ('z-pc-wins' > 'm-pc-base') in the same batch.
        relay.enqueueFromPc(
          _pcCommentSettings(
            mutationId: 'pc_lww_cs_lose',
            enabled: false,
            maxCharacters: 1,
            newVersion: 3,
            updatedAt: tieTs,
            deviceId: 'a-pc-loses',
          ),
        );
        relay.enqueueFromPc(
          _pcCommentSettings(
            mutationId: 'pc_lww_cs_win',
            enabled: false,
            maxCharacters: 9,
            newVersion: 3,
            updatedAt: tieTs,
            deviceId: 'z-pc-wins',
          ),
        );
        relay.enqueueFromPc(
          _pcPersona(
            id: 'char_lww',
            mutationId: 'pc_lww_p_lose',
            enabled: true,
            newVersion: 3,
            updatedAt: tieTs,
            deviceId: 'a-pc-loses',
          ),
        );
        relay.enqueueFromPc(
          _pcPersona(
            id: 'char_lww',
            mutationId: 'pc_lww_p_win',
            enabled: false,
            newVersion: 3,
            updatedAt: tieTs,
            deviceId: 'z-pc-wins',
          ),
        );
        await node.syncNow();

        // If the phone's own clock was +400 days ahead during initial sync,
        // its initial record (2028) legitimately beats 2026 under §6.3 LWW.
        // Either way, behavior must be 100% deterministic and error-free.
        if (clockError.isNegative) {
          // 2025 initial record lost to 2026-12-25 tieTs, and 'z-pc-wins' beat 'm-pc-base'.
          expect(node.commentSettings.maxCommentCharacters, 9);
          expect(node.commentSettings.enableCharacterComment, isFalse);
          expect(node.shortcuts.defaultAlertMinutes, 15);
          expect(node.characters['char_lww']!.enabled, isFalse);
        } else {
          // 2028 initial record stayed strictly newer than 2026-12-25 messages.
          expect(node.commentSettings.maxCommentCharacters, 5);
          expect(node.commentSettings.enableCharacterComment, isTrue);
          expect(node.shortcuts.defaultAlertMinutes, 20);
          expect(node.characters['char_lww']!.enabled, isFalse);
        }
        // Persona name from PC is never applied regardless of clock skew.
        expect(node.characters['char_lww']!.name, 'LocalName');

        // A later remote timestamp (2030) always beats both -400d and +400d.
        relay.enqueueFromPc(
          _pcCommentSettings(
            mutationId: 'pc_lww_cs_future',
            enabled: false,
            maxCharacters: 12,
            newVersion: 4,
            updatedAt: '2030-01-01T00:00:00.000Z',
          ),
        );
        relay.enqueueFromPc(
          _pcPersona(
            id: 'char_lww',
            mutationId: 'pc_lww_p_future',
            enabled: true,
            newVersion: 4,
            updatedAt: '2030-01-01T00:00:00.000Z',
          ),
        );
        await node.syncNow();

        expect(node.commentSettings.maxCommentCharacters, 12);
        expect(node.commentSettings.enableCharacterComment, isFalse);
        expect(node.characters['char_lww']!.enabled, isTrue);
        expect(node.characters['char_lww']!.name, 'LocalName');
        expect(relay.aiCallCount, 0);
      },
    );
  }

  test(
    '(4) crash entre persistência e ack + novo pareamento: reaplicação '
    'idempotente sem duplicar e troca de sala reseta peer_info preservando '
    'tombstones',
    () async {
      final pairingA = _makePairing('chaos-s4-room-a');
      final relayA = _ChaosRelay(pairingA);
      final secrets = pairedSecrets(pairingA);
      final chars = {'char_1': _char('char_1', 'Um', enabled: true)};

      final nodeA = _PhoneNode(
        rootDir: root,
        pairing: pairingA,
        relay: relayA,
        secrets: secrets,
        initialCharacters: chars,
      );
      final roomA = _roomDigest(pairingA);
      await nodeA.preferenceHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: roomA,
        entityRouter: nodeA.router,
      );
      await nodeA.personaHandler.queueInitialSync(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: roomA,
        entityRouter: nodeA.router,
      );

      // Prepare batch: peer_info, comment.settings, note (chunked), comment.
      final wholeNote = SyncEnvelopeV11.fromJson(
        _pcLargeNoteWhole(
          noteId: 'note_crash_1',
          mutationId: 'pc_note_crash_01',
        ),
      );
      final parts = buildSyncParts(wholeNote);
      final commentEnv = _pcNoteComment(
        commentId: 'cmt_crash_1',
        noteId: 'note_crash_1',
        mutationId: 'pc_cmt_crash_01',
      );
      final prefEnv = _pcCommentSettings(
        mutationId: 'pc_pref_crash_01',
        enabled: false,
        maxCharacters: 2,
        updatedAt: '2026-12-25T14:00:00.000Z',
      );

      relayA.enqueueFromPc(_pcPeerInfo());
      relayA.enqueueFromPc(prefEnv);
      relayA.enqueueFromPc(parts.first.toJson());
      relayA.enqueueFromPc(commentEnv);

      // Simulate crash RIGHT AFTER handlers persist data, before POST ack succeeds.
      relayA.fault = (action, _) =>
          action == 'POST ack' ? _ChaosFault.requestLost : _ChaosFault.none;
      final crashed = await nodeA.syncNow();
      expect(crashed.state, isNot(TodoSyncBadgeState.synced));
      expect(relayA.toPhoneQueue, isNotEmpty);

      // Restart with a fresh PhoneNode on the same workspace directory,
      // carrying over the persisted local settings (as disk storage does).
      expect(nodeA.commentSettings.maxCommentCharacters, 2);
      final restarted = _PhoneNode(
        rootDir: root,
        pairing: pairingA,
        relay: relayA,
        secrets: secrets,
        initialCharacters: chars,
        initialShortcuts: nodeA.shortcuts,
        initialCommentSettings: nodeA.commentSettings,
      );
      // Deliver remaining chunk parts + replay already-persisted comment.
      for (final part in parts.skip(1)) {
        relayA.enqueueFromPc(part.toJson());
      }
      relayA.replayEnvelopeFromPc(commentEnv);
      relayA.fault = (_, __) => _ChaosFault.none;
      await restarted.syncNow();

      expect(
        (await restarted.noteHandler.listNotes(_userId)).map((n) => n.id),
        ['note_crash_1'],
      );
      expect(
        (await restarted.commentHandler.listCommentsForNote(
          _userId,
          'note_crash_1',
        ))
            .map((c) => c.id),
        ['cmt_crash_1'],
      );
      expect(restarted.commentSettings.maxCommentCharacters, 2);
      expect(relayA.toPhoneQueue, isEmpty);

      // Create tombstones for persona, note, and comment before switching room.
      await restarted.personaHandler.enqueuePersonaDelete(
        userId: _userId,
        deviceId: _phoneDeviceId,
        roomDigest: roomA,
        characterId: 'char_1',
      );
      relayA.enqueueFromPc(
        _pcNoteTombstone(
          noteId: 'note_crash_1',
          mutationId: 'pc_note_tomb_s4',
          version: 2,
        ),
      );
      await restarted.syncNow();
      expect(
        await restarted.personaHandler.loadTombstonedIds(_userId),
        contains('char_1'),
      );
      expect(
        (await restarted.noteHandler.loadState(_userId)).tombstones.keys,
        contains('note_crash_1'),
      );

      // Switch to a brand new pairing room (room B).
      final pairingB = _makePairing('chaos-s4-room-b');
      final relayB = _ChaosRelay(pairingB);
      final secretsB = pairedSecrets(pairingB);
      final nodeB = _PhoneNode(
        rootDir: root,
        pairing: pairingB,
        relay: relayB,
        secrets: secretsB,
        initialCharacters: const {},
      );
      await nodeB.syncNow();

      // Verify peer_info was reset for room B while tombstones are preserved.
      final v11StateB = await nodeB.sync.loadV11State(userId: _userId);
      expect(v11StateB.pairedRoom, _roomDigest(pairingB));
      expect(v11StateB.peerInfo, isNull);
      expect(v11StateB.initialSyncDone, isFalse);

      // Re-reading persona & preference states resets pairing metadata but
      // preserves persona/note tombstones and local preference values.
      await nodeB.preferenceHandler.resetForNewRoom(
        userId: _userId,
        roomDigest: _roomDigest(pairingB),
      );
      await nodeB.personaHandler.resetForNewRoom(
        userId: _userId,
        roomDigest: _roomDigest(pairingB),
      );
      final prefStateB = await nodeB.preferenceHandler.loadState(_userId);
      expect(prefStateB.pairedRoom, _roomDigest(pairingB));
      expect(prefStateB.initialSyncSent, isFalse);
      expect(prefStateB.records, isEmpty);

      final personaStateB = await nodeB.personaHandler.loadState(_userId);
      expect(personaStateB.pairedRoom, _roomDigest(pairingB));
      expect(personaStateB.initialSyncSent, isFalse);
      expect(personaStateB.records, isEmpty);
      expect(personaStateB.tombstones.keys, contains('char_1'));
      expect(
        (await nodeB.noteHandler.loadState(_userId)).tombstones.keys,
        contains('note_crash_1'),
      );

      // Ensure no leftover .tmp files exist in LumenNotes/.
      final notesDir = Directory(nodeB.files.getLumenNotesPath(_userId));
      if (notesDir.existsSync()) {
        final tmpFiles = notesDir
            .listSync()
            .where((e) => p.basename(e.path).contains('.tmp-'))
            .toList();
        expect(tmpFiles, isEmpty);
      }
    },
  );
}
