import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';

// Canonical examples of section 9 of the sync contract. The Lumen keeps an
// identical copy of this file.
const _examplesPath = 'docs/lumen/contrato-sync-v1.1.json';
const _partsMutationId = 'mut-syn-v11-009';

const _section5Keys = {
  'contract_version',
  'mutation_id',
  'device_id',
  'origin_role',
  'entity_type',
  'entity_id',
  'base_version',
  'new_version',
  'updated_at',
  'payload',
};

const _expectedTypes = <String, Type>{
  'mut-syn-v11-001': SyncPeerInfo,
  'mut-syn-v11-002': SyncPeerInfo,
  'mut-syn-v11-003': SyncTodoShortcutsPreference,
  'mut-syn-v11-004': SyncCommentSettingsPreference,
  'mut-syn-v11-005': SyncPersona,
  'mut-syn-v11-006': SyncPersona,
  'mut-syn-v11-007': SyncTombstone,
  'mut-syn-v11-008': SyncNote,
  'mut-syn-v11-010': SyncNoteComment,
  'mut-syn-v11-011': SyncNoteComment,
  'mut-syn-v11-012': SyncTombstone,
  'mut-syn-v11-013': SyncTombstone,
};

void main() {
  final examples = _loadExamples();

  Map<String, dynamic> envelopeOf(String mutationId) =>
      _clone(examples.firstWhere((e) => e['mutation_id'] == mutationId));
  Map<String, dynamic> payloadOf(String mutationId) =>
      envelopeOf(mutationId)['payload'] as Map<String, dynamic>;

  group('canonical examples', () {
    test('there are 14 envelopes, two of them parts', () {
      expect(examples, hasLength(14));
      expect(examples.where((e) => e.containsKey('chunk')), hasLength(2));
    });

    test('each envelope has the section 5 keys, plus chunk only in parts', () {
      for (final example in examples) {
        final isPart = example['mutation_id'] == _partsMutationId;
        expect(
          example.keys.toSet(),
          isPart ? {..._section5Keys, 'chunk'} : _section5Keys,
        );
      }
    });

    test('every envelope parses and round-trips unchanged', () {
      for (final example in examples) {
        final envelope = SyncEnvelopeV11.fromJson(example);
        expect(envelope.toJson(), equals(example));
        expect(envelope.isPart, example.containsKey('chunk'));
      }
    });

    test('mutation_id and entity_id are coherent', () {
      final ids = <String>{};
      for (final example in examples) {
        final envelope = SyncEnvelopeV11.fromJson(example);
        expect(envelope.mutationId, matches(r'^[A-Za-z0-9_-]{8,48}$'));
        ids.add(envelope.mutationId);
        if (!envelope.isPart) {
          expect(envelope.entityId, envelope.payload['id']);
          expect(envelope.newVersion, envelope.payload['version']);
        }
      }
      // 14 envelopes, 13 mutations: only the two parts share one.
      expect(ids, hasLength(13));
    });

    test('whole envelopes decode to their type and give back the payload', () {
      var decoded = 0;
      for (final example in examples.where((e) => !e.containsKey('chunk'))) {
        final envelope = SyncEnvelopeV11.fromJson(example);
        final entity = envelope.decodeEntity();

        expect(entity.runtimeType, _expectedTypes[envelope.mutationId]);
        expect(entity.entityType, envelope.entityType);
        expect(entity.id, envelope.entityId);
        expect(entity.version, envelope.newVersion);
        expect(entity.toPayload(), equals(example['payload']));
        decoded++;
      }
      expect(decoded, _expectedTypes.length);
    });

    test('the decoded fields are the ones in the examples', () {
      final peer = decodeSyncEntity('peer_info', payloadOf('mut-syn-v11-001'))
          as SyncPeerInfo;
      expect(peer.app, 'lumen');
      expect(peer.chunks, isTrue);
      expect(peer.supportedEntityTypes,
          {'task', 'preference', 'persona', 'note_comment'});

      final note =
          decodeSyncEntity('note', payloadOf('mut-syn-v11-008')) as SyncNote;
      expect(note.speakers.map((s) => s.id), ['s1', 's2']);
      expect(note.lines.last.end, 6.25);
      expect(note.todos.single.owner, 'Eu');
      expect(note.todos.single.due, isNull);
      expect(note.end! - note.start, 1800000);

      final removed =
          decodeSyncEntity('note_comment', payloadOf('mut-syn-v11-012'))
              as SyncTombstone;
      expect(removed.noteId, 'note-syn-001');
      expect(removed.deletedAt, '2027-01-10T13:20:00Z');
    });
  });

  group('parts', () {
    List<Map<String, dynamic>> rawParts() => [
          for (final e in examples)
            if (e['mutation_id'] == _partsMutationId) _clone(e),
        ];
    List<SyncEnvelopeV11> parts() =>
        rawParts().map(SyncEnvelopeV11.fromJson).toList();

    test('the note in two parts joins in both orders', () {
      final [first, second] = parts();

      final joined = joinSyncParts([first, second]);
      final reversed = joinSyncParts([second, first]);

      expect(joined, isNotNull);
      expect(reversed!.toJson(), equals(joined!.toJson()));
      expect(joined.isPart, isFalse);
      final note = joined.decodeEntity() as SyncNote;
      expect(note.id, 'note-syn-002');
      // The first part ends in the middle of this title's first accent.
      expect(note.title, startsWith('Nota em partes — ação'));
      expect(note.lines, hasLength(2));
    });

    test('a repeated part is ignored', () {
      final [first, second] = parts();

      final expected = joinSyncParts([first, second])!.toJson();

      expect(joinSyncParts([first, first, second])!.toJson(), expected);
      expect(joinSyncParts([second, first, second])!.toJson(), expected);
    });

    test('an incomplete set is never joined', () {
      final [first, second] = parts();

      expect(joinSyncParts(const []), isNull);
      expect(joinSyncParts([first]), isNull);
      expect(joinSyncParts([second, second]), isNull);
    });

    test('a part cannot be decoded before joining', () {
      expect(() => parts().first.decodeEntity(), _throwsChunk);
    });

    test('a wrong sha256 is refused', () {
      final bad = [
        for (final raw in rawParts())
          SyncEnvelopeV11.fromJson(_tamper(raw, sha: '0' * 64)),
      ];
      expect(() => joinSyncParts(bad), _throwsChunk);
    });

    test('a count or sha256 that diverges between parts is refused', () {
      final [first, _] = parts();
      final second = rawParts().last;

      for (final changed in [
        _tamper(second, count: 3),
        _tamper(second, sha: 'a' * 64),
      ]) {
        expect(
          () => joinSyncParts([first, SyncEnvelopeV11.fromJson(changed)]),
          _throwsChunk,
        );
      }
    });

    test('a repeated index with other content is refused', () {
      final [first, second] = parts();
      final other = SyncEnvelopeV11.fromJson(
          _tamper(rawParts().first, part: base64.encode(utf8.encode('x'))));

      expect(() => joinSyncParts([first, other, second]), _throwsChunk);
    });

    test('bad base64 is refused', () {
      final [first, _] = parts();
      final bad = SyncEnvelopeV11.fromJson(
          _tamper(rawParts().last, part: 'not base64!'));

      expect(() => joinSyncParts([first, bad]), _throwsChunk);
    });

    test('the part count must be from 2 to 64', () {
      final raw = rawParts().first;
      for (final count in [0, 1, 65]) {
        expect(
          () => SyncEnvelopeV11.fromJson(_tamper(raw, count: count)),
          throwsFormatException,
          reason: 'count $count',
        );
      }
      expect(
          SyncEnvelopeV11.fromJson(_tamper(raw, count: 64)).chunk!.count, 64);
    });

    test('splitting keeps to 64 parts and never makes a single one', () {
      expect(
        splitSyncBytes(Uint8List(syncMaxChunkCount * syncChunkBytes)),
        hasLength(syncMaxChunkCount),
      );
      expect(
        () => splitSyncBytes(Uint8List(syncMaxChunkCount * syncChunkBytes + 1)),
        _throwsChunk,
      );
      expect(() => splitSyncBytes(Uint8List(syncChunkBytes)), _throwsChunk);
      expect(
        splitSyncBytes(Uint8List(syncChunkBytes + 1)).map((s) => s.length),
        [syncChunkBytes, 1],
      );
    });

    test('a note above 64 KiB splits into parts that fit and joins back', () {
      final whole = SyncEnvelopeV11.fromJson(
          _noteEnvelope(_syntheticNote(lineText: 'x' * 70000)));
      expect(syncEnvelopeNeedsParts(whole), isTrue);

      final split = buildSyncParts(whole);

      expect(split, hasLength(2));
      for (final part in split) {
        expect(part.mutationId, whole.mutationId);
        expect(
          utf8.encode(jsonEncode(part.toJson())).length,
          lessThanOrEqualTo(syncMaxEnvelopeBytes),
        );
      }
      final joined = joinSyncParts(split.reversed)!;
      expect(joined.toJson(), equals(whole.toJson()));
      expect(joined.decodeEntity(), isA<SyncNote>());
    });

    test('a cut that falls inside a multibyte character still joins', () {
      Map<String, dynamic>? note;
      for (var pad = 0; pad < 4 && note == null; pad++) {
        final candidate =
            _syntheticNote(lineText: '${'a' * pad}${'ã' * 30000}');
        final bytes = encodeSyncPayload(candidate);
        // 10xxxxxx is a UTF-8 continuation byte.
        if ((bytes[syncChunkBytes] & 0xC0) == 0x80) note = candidate;
      }
      expect(note, isNotNull, reason: 'no cut fell inside a character');

      final whole = SyncEnvelopeV11.fromJson(_noteEnvelope(note!));
      final joined = joinSyncParts(buildSyncParts(whole))!;

      expect(joined.toJson(), equals(whole.toJson()));
    });

    test('a small whole envelope does not need parts', () {
      final whole = SyncEnvelopeV11.fromJson(envelopeOf('mut-syn-v11-008'));
      expect(syncEnvelopeNeedsParts(whole), isFalse);
      expect(() => buildSyncParts(whole), _throwsChunk);
    });
  });

  group('invalid values are refused', () {
    void refused(String type, Map<String, dynamic> payload) => expect(
          () => decodeSyncEntity(type, payload),
          throwsFormatException,
          reason: '$type $payload',
        );
    void accepted(String type, Map<String, dynamic> payload) =>
        expect(decodeSyncEntity(type, payload).toPayload(), equals(payload));

    test('max_comment_characters is from 1 to 15', () {
      final base = payloadOf('mut-syn-v11-004');
      for (final value in [0, 16, 2.5, '4']) {
        refused('preference', {...base, 'max_comment_characters': value});
      }
      for (final value in [1, 15]) {
        accepted('preference', {...base, 'max_comment_characters': value});
      }
    });

    test('time shortcuts are 3 distinct ascending minutes of a day', () {
      final base = payloadOf('mut-syn-v11-003');
      for (final times in [
        [540, 840],
        [540, 840, 1200, 1300],
        [540, 540, 1200],
        [840, 540, 1200],
        [540, 840, 1440],
        [-1, 840, 1200],
      ]) {
        refused('preference', {...base, 'time_shortcuts_minutes': times});
      }
      accepted('preference', {
        ...base,
        'time_shortcuts_minutes': [0, 1, 1439],
      });
    });

    test('other preference values', () {
      final shortcuts = payloadOf('mut-syn-v11-003');
      refused('preference', {
        ...shortcuts,
        'enabled_date_shortcuts': ['weekly'],
      });
      accepted(
          'preference', {...shortcuts, 'enabled_date_shortcuts': <String>[]});
      refused('preference', {...shortcuts, 'default_alert_minutes': -1});
      refused(
          'preference', {...shortcuts, 'deleted_at': '2027-01-10T13:00:00Z'});
      refused('preference', {
        ...payloadOf('mut-syn-v11-004'),
        'enable_character_comment': 'yes',
      });
    });

    test('a persona avatar is asset:// or null', () {
      final base = payloadOf('mut-syn-v11-005');
      for (final avatar in ['fs://x.png', 'https://x/y.png', 'asset://', 123]) {
        refused('persona', {...base, 'avatar': avatar});
      }
      accepted('persona', {...base, 'avatar': null});
      accepted('persona', {...base}..remove('avatar'));
    });

    test('persona enabled is always explicit', () {
      final base = payloadOf('mut-syn-v11-005');
      refused('persona', {...base}..remove('enabled'));
      refused('persona', {...base, 'tags': 'produto'});
    });

    test('only ready notes, with well-formed fields', () {
      final base = payloadOf('mut-syn-v11-008');
      refused('note', {...base, 'status': 'draft'});
      refused('note', {...base, 'start_local': '2027-01-10T09:00'});
      accepted('note', {...base, 'start_local': ''});
      refused('note', {...base, 'title': null});
      refused('note', {
        ...base,
        'speakers': [
          {'id': 's1', 'name': 'Eu', 'color': -1, 'is_me': true},
        ],
      });
      refused('note', {
        ...base,
        'lines': ['texto'],
      });
    });

    test('author_kind is persona or user, and a live comment is version 1', () {
      final base = payloadOf('mut-syn-v11-010');
      for (final kind in ['character', 'robot', '']) {
        refused('note_comment', {...base, 'author_kind': kind});
      }
      refused('note_comment', {...base, 'version': 2});
      refused('note_comment', {...base, 'created_at': '2027-01-10T13:02:00'});
    });

    test('a comment tombstone names its note and has version 2', () {
      final base = payloadOf('mut-syn-v11-012');
      refused('note_comment', {...base}..remove('note_id'));
      refused('note_comment', {...base, 'version': 1});
      refused('note_comment', {...base, 'deleted_at': 'ontem'});
    });

    test('peer_info lists task, names a known app and is never deleted', () {
      final base = payloadOf('mut-syn-v11-001');
      refused('peer_info', {
        ...base,
        'entity_types': ['preference'],
      });
      refused('peer_info', {...base, 'app': 'outro'});
      refused('peer_info', {...base, 'deleted_at': '2027-01-10T13:00:00Z'});
      accepted('peer_info', {
        ...base,
        'entity_types': ['task', 'tipo_do_futuro'],
      });
    });

    test('what must be quarantined is told apart', () {
      final quarantined = throwsA(isA<SyncUnsupportedEnvelope>());
      expect(() => decodeSyncEntity('memory_entry', {}), quarantined);
      expect(() => decodeSyncEntity('task', {}), quarantined);
      expect(
        () => decodeSyncEntity('preference', {'id': 'outra.chave'}),
        quarantined,
      );
      final newer = SyncEnvelopeV11.fromJson(
          {...envelopeOf('mut-syn-v11-004'), 'contract_version': 2});
      expect(newer.decodeEntity, quarantined);
    });

    test('envelope rules of section 5', () {
      final base = envelopeOf('mut-syn-v11-004');
      for (final changed in <Map<String, dynamic>>[
        {...base, 'origin_role': 'tablet'},
        {...base, 'mutation_id': 'curto'},
        {...base, 'mutation_id': 'mut com espaco'},
        {...base, 'new_version': 1},
        {...base, 'entity_id': 'todo.shortcuts'},
        {...base, 'updated_at': '2027-01-10T12:03:00'},
        {...base}..remove('device_id'),
      ]) {
        expect(
          () => SyncEnvelopeV11.fromJson(changed),
          throwsFormatException,
          reason: '$changed',
        );
      }
    });

    test('an unknown envelope key is ignored, so a newer app can add one', () {
      final base = envelopeOf('mut-syn-v11-004');
      final read = SyncEnvelopeV11.fromJson({...base, 'future_key': 1});
      expect(read.toJson(), base);
    });

    test('peer_info keeps the optional end of the first send', () {
      final base = payloadOf('mut-syn-v11-002');
      final done = {...base, 'initial_sync_done': true};
      final read = decodeSyncEntity('peer_info', done) as SyncPeerInfo;
      expect(read.initialSyncDone, isTrue);
      expect(read.toPayload(), done);
      final absent = decodeSyncEntity('peer_info', base) as SyncPeerInfo;
      expect(absent.initialSyncDone, isNull);
      refused('peer_info', {...base, 'initial_sync_done': 'sim'});
    });

    test('a part payload carries only part', () {
      final raw = envelopeOf(_partsMutationId);
      (raw['payload'] as Map<String, dynamic>)['id'] = 'note-syn-002';

      expect(() => SyncEnvelopeV11.fromJson(raw), throwsFormatException);
    });

    test('envelope and payload must agree on the sender', () {
      final otherDevice = SyncEnvelopeV11.fromJson(
          {...envelopeOf('mut-syn-v11-001'), 'device_id': 'dev-syn-pc-02'});
      expect(otherDevice.decodeEntity, throwsFormatException);

      final phonePersonaComment = SyncEnvelopeV11.fromJson(
          {...envelopeOf('mut-syn-v11-010'), 'origin_role': 'phone'});
      expect(phonePersonaComment.decodeEntity, throwsFormatException);
    });
  });

  group('unknown and optional fields', () {
    test('unknown fields are kept at the top level and inside lists', () {
      final note = payloadOf('mut-syn-v11-008')
        ..['campo_novo'] = {
          'lista': [1, null],
        };
      ((note['speakers'] as List).first as Map)['apelido'] = 'EU';
      ((note['lines'] as List).first as Map)['confianca'] = 0.9;
      ((note['todos'] as List).first as Map)['nota'] = null;

      expect(decodeSyncEntity('note', note).toPayload(), equals(note));

      final persona = {...payloadOf('mut-syn-v11-005'), 'campo_novo': true};
      expect(decodeSyncEntity('persona', persona).toPayload(), equals(persona));

      final tombstone = {...payloadOf('mut-syn-v11-007'), 'motivo': 'teste'};
      expect(
        decodeSyncEntity('persona', tombstone).toPayload(),
        equals(tombstone),
      );
    });

    test('absent optional fields stay absent, and null stays null', () {
      final full = payloadOf('mut-syn-v11-005');
      final trimmed = {...full}
        ..remove('mes_example')
        ..remove('interest_filter');

      final out = decodeSyncEntity('persona', trimmed).toPayload();

      expect(out, equals(trimmed));
      expect(out.containsKey('mes_example'), isFalse);
      expect(out.containsKey('role'), isFalse);
      expect(out.containsKey('system_prompt_override'), isTrue);
      expect(out['system_prompt_override'], isNull);
    });

    test('the decoded value does not share maps with its input or output', () {
      final payload = payloadOf('mut-syn-v11-003')..['extra'] = <String>['a'];
      final entity = decodeSyncEntity('preference', payload);

      (payload['extra'] as List).add('b');
      (entity.toPayload()['extra'] as List).add('c');

      expect(entity.toPayload()['extra'], ['a']);
    });
  });

  group('payloads read by the current models', () {
    test('TodoShortcutSettings reads todo.shortcuts', () {
      final settings =
          TodoShortcutSettings.fromJson(payloadOf('mut-syn-v11-003'));

      expect(settings.enabledDateShortcuts, {
        TodoDateShortcut.today,
        TodoDateShortcut.tomorrow,
        TodoDateShortcut.nextMonday,
      });
      expect(settings.timeShortcutsMinutes, [540, 840, 1200]);
      expect(settings.defaultAlertMinutes, 20);
    });

    test('CharacterModel reads a persona without losing its fields', () {
      for (final mutationId in ['mut-syn-v11-005', 'mut-syn-v11-006']) {
        final payload = payloadOf(mutationId);
        final model = CharacterModel.fromJson(payload);
        final json = model.toJson();

        for (final key in json.keys) {
          if (payload.containsKey(key)) {
            expect(json[key], equals(payload[key]), reason: key);
          }
        }
        expect(model.id, 'socio_tecnico');
        expect(model.tags, ['produto', 'decisão']);
        expect(model.avatar, 'asset://characters/socio_tecnico.png');
        expect(model.isPrimaryCompanion, isTrue);
        expect(model.interestFilter, 'Decisões técnicas.');
        expect(model.firstMessage, 'O que está na mesa hoje?');
      }
    });
  });
}

final _throwsChunk = throwsA(isA<SyncChunkException>());

List<Map<String, dynamic>> _loadExamples() {
  final list = jsonDecode(File(_examplesPath).readAsStringSync()) as List;
  return list.cast<Map<String, dynamic>>();
}

Map<String, dynamic> _clone(Map<String, dynamic> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

Map<String, dynamic> _tamper(
  Map<String, dynamic> envelope, {
  String? sha,
  int? count,
  String? part,
}) {
  final copy = _clone(envelope);
  final chunk = copy['chunk'] as Map<String, dynamic>;
  if (sha != null) chunk['sha256'] = sha;
  if (count != null) chunk['count'] = count;
  if (part != null) (copy['payload'] as Map)['part'] = part;
  return copy;
}

Map<String, dynamic> _syntheticNote({required String lineText}) => {
      'id': 'note-syn-big',
      'title': 'Nota sintética grande',
      'title_edited': false,
      'start': 1799582400000,
      'end': null,
      'start_local': '2027-01-10 09:00',
      'app': null,
      'status': 'ready',
      'speakers': [
        {'id': 's1', 'name': 'Eu', 'color': 0, 'is_me': true},
      ],
      'lines': [
        {'id': 'l1', 'speaker': 's1', 'start': 0, 'end': 2.5, 'text': lineText},
      ],
      'summary': null,
      'key_points': <String>[],
      'todos': <Map<String, dynamic>>[],
      'version': 1,
      'deleted_at': null,
    };

Map<String, dynamic> _noteEnvelope(Map<String, dynamic> payload) => {
      'contract_version': 1,
      'mutation_id': 'mut-syn-v11-big',
      'device_id': 'dev-syn-pc-01',
      'origin_role': 'pc',
      'entity_type': 'note',
      'entity_id': payload['id'],
      'base_version': 0,
      'new_version': 1,
      'updated_at': '2027-01-10T14:00:00Z',
      'payload': payload,
    };
