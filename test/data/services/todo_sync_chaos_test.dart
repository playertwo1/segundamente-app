import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/lumen_mailbox_client.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/data/services/lumen_relay_crypto.dart';
import 'package:memex/data/services/todo_service.dart';
import 'package:memex/data/services/todo_sync_service.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/domain/models/todo_alarm_status.dart';
import 'package:memex/domain/models/todo_item.dart';

/// F12-07: two complete devices talk through a mailbox whose network fails.
///
/// The second device stands in for Lumen. It runs this app's code, so these
/// tests prove the contract's rules converge, not that Lumen follows them.
const _userId = 'u1';

class _SecretStore implements LumenSecretStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

enum _Fault {
  none,

  /// The request never reaches the relay.
  requestLost,

  /// The relay does the work, but the answer never arrives.
  responseLost,

  serverError,
}

class _Message {
  _Message(this.seq, this.id, this.body);

  final int seq;
  final String id;
  final Uint8List body;
}

class _Inbox {
  final List<_Message> queue = [];
  final Set<String> seen = {};
  int seq = 0;
}

/// Mailbox with two inboxes. Both devices believe they are the phone, so what
/// one sends "to the PC" is sealed again for the other's phone inbox.
class _Relay {
  _Relay(this.pairing)
      : _key = LumenRelayCrypto.deriveFromBase64Url(pairing.key).kMailbox;

  final LumenPairing pairing;
  final Uint8List _key;
  final Map<String, _Inbox> _inboxes = {'a': _Inbox(), 'b': _Inbox()};

  _Inbox inboxOf(String device) => _inboxes[device]!;

  MockClient clientFor(String device, _Fault Function(String action) fault) =>
      MockClient((request) async {
        final action = '${request.method} ${request.url.pathSegments.last}';
        final kind = fault(action);
        if (kind == _Fault.requestLost) {
          throw const SocketException('request lost');
        }
        if (kind == _Fault.serverError) return http.Response('{}', 500);
        final response = _handle(device, action, request);
        if (kind == _Fault.responseLost) {
          throw const SocketException('response lost');
        }
        return response;
      });

  http.Response _handle(String device, String action, http.Request request) {
    final mine = inboxOf(device);
    final other = inboxOf(device == 'a' ? 'b' : 'a');
    switch (action) {
      case 'POST messages':
        final id = request.headers['X-Lumen-Msg-Id']!;
        final isNew = other.seen.add(id);
        if (isNew) {
          final envelope = LumenRelayCrypto.openMailboxMap(
            kMailbox: _key,
            room: pairing.room,
            to: LumenMailboxRole.pc,
            body: request.bodyBytes,
          );
          other.queue.add(_Message(++other.seq, id, _seal(envelope)));
        }
        return http.Response(
          jsonEncode({'seq': other.seq, 'duplicate': !isNew, 'id': id}),
          isNew ? 201 : 200,
        );
      case 'GET messages':
        final after = int.parse(request.url.queryParameters['after'] ?? '0');
        final pending = mine.queue.where((m) => m.seq > after).toList();
        return http.Response(
          jsonEncode({
            'messages': [
              for (final m in pending.take(100))
                {
                  'seq': m.seq,
                  'id': m.id,
                  'createdAt': 1730000000000 + m.seq,
                  'sizeBytes': m.body.length,
                  'payloadB64': base64Encode(m.body),
                },
            ],
            'latestSeq': mine.seq,
            'pendingCount': pending.length,
          }),
          200,
        );
      case 'POST ack':
        final upto = (jsonDecode(request.body) as Map)['uptoSeq'] as int;
        final before = mine.queue.length;
        mine.queue.removeWhere((m) => m.seq <= upto);
        return http.Response(
          jsonEncode({
            'ackedUpto': upto,
            'deleted': before - mine.queue.length,
            'remaining': mine.queue.length,
          }),
          200,
        );
      case 'GET stats':
        return http.Response(
          jsonEncode({
            'pendingPc': other.queue.length,
            'pendingPhone': mine.queue.length,
            'storedBytes': 0,
            'revoked': false,
          }),
          200,
        );
    }
    return http.Response('{}', 404);
  }

  Uint8List _seal(Map<String, dynamic> envelope) =>
      LumenRelayCrypto.sealMailboxEnvelope(
        kMailbox: _key,
        room: pairing.room,
        to: LumenMailboxRole.phone,
        envelope: envelope,
      );

  /// Delivers again, with a new sequence, a message still in the inbox.
  void duplicateLast(String device) {
    final inbox = inboxOf(device);
    if (inbox.queue.isEmpty) return;
    final last = inbox.queue.last;
    inbox.queue.add(_Message(++inbox.seq, last.id, last.body));
  }
}

class _Device {
  _Device(this.name, this.relay, Directory root, Duration clockError) {
    final files = FileSystemService.detached(dataRoot: root.path);
    final secrets = _SecretStore()
      ..values[LumenPairingService.pairingStorageKey] =
          jsonEncode(relay.pairing.toJson());
    var ticks = 0;
    var ids = 0;
    DateTime now() => DateTime.utc(2026, 12, 24, 12)
        .add(clockError)
        .add(Duration(seconds: ++ticks));
    sync = TodoSyncService(
      pairingService: LumenPairingService(
        secretStore: secrets,
        deviceIdGenerator: () => 'device-$name',
        now: now,
      ),
      mailboxClient: LumenMailboxClient(
        httpClient: relay.clientFor(name, (action) => fault(action)),
      ),
      fileService: files,
      now: now,
      uuidGenerator: () => 'mut-$name-${++ids}',
      userIdResolver: () async => _userId,
      autoSyncEnabled: false,
    );
    todos = TodoService(fileService: files, syncService: sync);
  }

  final String name;
  final _Relay relay;
  late final TodoSyncService sync;
  late final TodoService todos;
  _Fault Function(String action) fault = (_) => _Fault.none;

  Future<TodoSyncStatus> syncNow() => sync.syncNow(userId: _userId);

  Future<List<TodoItem>> all() => todos.load(_userId, includeDeleted: true);

  Future<TodoItem> item(String id) async =>
      (await all()).singleWhere((t) => t.id == id);

  Future<void> editText(String id, String text) =>
      todos.edit(userId: _userId, id: id, text: text, due: '');
}

LumenPairing _pairing() {
  String bytes(String seed, int length) => encodeBase64UrlNoPad(
      sha256.convert(utf8.encode(seed)).bytes.take(length).toList());
  return LumenPairing.parseUri(
    'coucou://pair?v=1&host=192.168.1.42&port=4433'
    '&fp=${sha256.convert(utf8.encode('chaos'))}'
    '&token=pairingtoken123456&name=PC-Teste'
    '&relay=${Uri.encodeComponent('wss://relay.example.com')}'
    '&room=${bytes('room', LumenPairing.roomBytes)}'
    '&key=${bytes('key', LumenPairing.keyBytes)}'
    '&access=${bytes('access', LumenPairing.accessBytes)}',
    now: DateTime.utc(2026, 12, 24),
  );
}

/// What both devices must agree on. The version is left out: section 6.3 of
/// the contract sends nothing when only it differs.
String _content(List<TodoItem> items) {
  final sorted = [...items]..sort((a, b) => a.id.compareTo(b.id));
  return const JsonEncoder.withIndent(' ').convert([
    for (final item in sorted)
      SyncEnvelope.itemToWirePayload(item)..remove('version'),
  ]);
}

void main() {
  late Directory root;
  late Future<TodoAlarmStatus> Function(List<TodoItem>) originalAlarmSync;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('todo_sync_chaos_');
    originalAlarmSync = TodoService.alarmSynchronizer;
    TodoService.alarmSynchronizer = (_) async => TodoAlarmStatus.ready;
  });

  tearDown(() async {
    await TodoService.waitForAlarmSync();
    TodoService.alarmSynchronizer = originalAlarmSync;
    await root.delete(recursive: true);
  });

  (_Device, _Device, _Relay) pair({
    String run = 'run',
    Duration errorA = Duration.zero,
    Duration errorB = Duration.zero,
  }) {
    final relay = _Relay(_pairing());
    _Device device(String name, Duration error) => _Device(
          name,
          relay,
          Directory('${root.path}/$run-$name')..createSync(recursive: true),
          error,
        );
    return (device('a', errorA), device('b', errorB), relay);
  }

  /// Heals the network and syncs in turns until nothing is waiting. Failing to
  /// settle means the devices keep answering each other forever.
  Future<void> settle(_Device a, _Device b, _Relay relay, String label) async {
    a.fault = b.fault = (_) => _Fault.none;
    for (var round = 0; round < 12; round++) {
      final first = await a.syncNow();
      final second = await b.syncNow();
      if (first.pendingOutbox == 0 &&
          second.pendingOutbox == 0 &&
          relay.inboxOf('a').queue.isEmpty &&
          relay.inboxOf('b').queue.isEmpty) {
        return;
      }
    }
    fail('$label: devices did not settle');
  }

  for (final action in ['POST messages', 'GET messages', 'POST ack']) {
    test('answer lost on $action neither loses nor repeats the task', () async {
      final (a, b, relay) = pair();
      await a.todos.add(userId: _userId, id: 't1', text: 'Comprar pão');
      await b.todos.add(userId: _userId, id: 't2', text: 'Regar plantas');

      var dropped = false;
      _Fault once(String current) {
        if (dropped || current != action) return _Fault.none;
        dropped = true;
        return _Fault.responseLost;
      }

      await b.syncNow();
      a.fault = once;
      final broken = await a.syncNow();
      expect(dropped, isTrue);
      expect(broken.state, isNot(TodoSyncBadgeState.synced));

      await settle(a, b, relay, action);
      expect((await a.all()).map((t) => t.id), unorderedEquals(['t1', 't2']));
      expect(_content(await a.all()), _content(await b.all()));
    });
  }

  test('T02: offline work is shown as pending until the network returns',
      () async {
    final (a, b, relay) = pair();
    a.fault = (_) => _Fault.requestLost;
    await a.todos.add(userId: _userId, id: 't1', text: 'Sem internet');

    final offline = await a.syncNow();
    expect(offline.state, TodoSyncBadgeState.offline);
    expect(offline.pendingOutbox, 1);
    expect(offline.isItemSynced('t1'), isFalse);

    a.fault = (_) => _Fault.none;
    expect((await a.syncNow()).state, TodoSyncBadgeState.waitingPc);
    await b.syncNow();
    expect((await a.syncNow()).state, TodoSyncBadgeState.synced);
    await settle(a, b, relay, 'T02');
    expect((await b.item('t1')).text, 'Sem internet');
  });

  for (final error in [const Duration(days: -400), const Duration(days: 400)]) {
    group('clock wrong by ${error.inDays} days', () {
      test('a later edit still wins over an older one', () async {
        final (a, b, relay) = pair(errorA: error);
        await b.todos.add(userId: _userId, id: 't1', text: 'Primeira');
        await settle(a, b, relay, 'create');
        await a.editText('t1', 'Segunda');
        await settle(a, b, relay, 'edit a');
        await b.editText('t1', 'Terceira');
        await settle(a, b, relay, 'edit b');

        expect((await a.item('t1')).text, 'Terceira');
        expect((await b.item('t1')).text, 'Terceira');
      });

      test('T07: both texts of a simultaneous edit stay visible', () async {
        final (a, b, relay) = pair(errorA: error);
        await a.todos.add(userId: _userId, id: 't1', text: 'Original');
        await settle(a, b, relay, 'create');
        await a.editText('t1', 'Texto do celular');
        await b.editText('t1', 'Texto do PC');
        await settle(a, b, relay, 'conflict');

        expect((await a.item('t1')).text, (await b.item('t1')).text);
        for (final device in [a, b]) {
          final conflict = (await device.syncNow()).conflicts.single;
          expect(
            {conflict.localText, conflict.remoteText},
            {'Texto do celular', 'Texto do PC'},
            reason: device.name,
          );
        }

        await a.sync.resolveConflict(
          userId: _userId,
          conflictId: 't1:text',
          keepLocal: true,
        );
        await settle(a, b, relay, 'resolve');
        for (final device in [a, b]) {
          expect((await device.item('t1')).text, 'Texto do celular');
          expect((await device.syncNow()).conflicts, isEmpty);
        }
      });

      test('T08: a task deleted offline does not come back', () async {
        final (a, b, relay) = pair(errorA: error);
        await a.todos.add(userId: _userId, id: 't1', text: 'Apagar');
        await settle(a, b, relay, 'create');
        await a.todos.remove(userId: _userId, id: 't1');
        await b.editText('t1', 'Editada no PC');
        await settle(a, b, relay, 'delete');

        expect(await a.todos.load(_userId), isEmpty);
        expect(await b.todos.load(_userId), isEmpty);
      });
    });
  }

  for (var seed = 0; seed < 10; seed++) {
    test('random work over a failing network converges, seed $seed', () async {
      const faults = [
        _Fault.none,
        _Fault.none,
        _Fault.requestLost,
        _Fault.responseLost,
        _Fault.serverError,
      ];
      final random = Random(seed);
      final (a, b, relay) = pair(
        run: '$seed',
        errorA: Duration(hours: random.nextInt(2000) - 1000),
        errorB: Duration(hours: random.nextInt(2000) - 1000),
      );
      _Fault anyFault(String _) => faults[random.nextInt(faults.length)];
      a.fault = b.fault = anyFault;

      final created = <String>{};
      final removed = <String>{};
      final completed = <String>{};
      for (var step = 0; step < 24; step++) {
        final device = random.nextBool() ? a : b;
        final open = await device.todos.load(_userId);
        final roll = random.nextInt(10);
        if (roll < 4) {
          await device.syncNow();
          if (random.nextInt(4) == 0) relay.duplicateLast(device.name);
        } else if (roll < 6 || open.isEmpty) {
          final id = 'task-$seed-$step';
          created.add(id);
          await device.todos.add(userId: _userId, id: id, text: 'Nova $step');
        } else {
          final id = open[random.nextInt(open.length)].id;
          if (roll < 8) {
            await device.editText(id, 'Editada $step em ${device.name}');
          } else if (roll == 8) {
            completed.add(id);
            await device.todos.setDone(userId: _userId, id: id, done: true);
          } else {
            removed.add(id);
            await device.todos.remove(userId: _userId, id: id);
          }
        }
      }

      await settle(a, b, relay, 'seed $seed');
      final itemsA = await a.all();
      final itemsB = await b.all();
      expect(_content(itemsA), _content(itemsB), reason: 'seed $seed');
      expect(
        itemsA.map((t) => t.id).toList()..sort(),
        created.toList()..sort(),
        reason: 'seed $seed: lost or repeated task',
      );
      expect(
        {
          for (final t in itemsA)
            if (t.deletedAt != null) t.id
        },
        removed,
        reason: 'seed $seed: deletion lost',
      );
      expect(
        {
          for (final t in itemsA)
            if (t.done) t.id
        },
        completed,
        reason: 'seed $seed: completion lost',
      );
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
