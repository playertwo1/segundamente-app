// Format layer of sync contract v1.1 (docs/lumen/CONTRATO-SYNC.md, sections
// 5, 6 and 9). Pure Dart: it parses, validates and serializes. It stores,
// applies and sends nothing; callers decide that.
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const int syncContractVersion = 1;
const int syncMaxEnvelopeBytes = 65536;
const int syncChunkBytes = 45000;
const int syncMinChunkCount = 2;
const int syncMaxChunkCount = 64;

/// Every entity type this layer knows, including the v1 task.
const Set<String> syncEntityTypes = {
  'task',
  'peer_info',
  'preference',
  'persona',
  'note',
  'note_comment',
};

const String _todoShortcutsId = 'todo.shortcuts';
const String _commentSettingsId = 'comment.settings';
const Set<String> _dateShortcutNames = {
  'today',
  'tomorrow',
  'inThreeDays',
  'nextMonday',
};
const Set<String> _appNames = {'segundamente', 'lumen'};
const Set<String> _tombstoneTypes = {'persona', 'note', 'note_comment'};
const int _minutesPerDay = 1440;
const int _maxCommentCharacters = 15;
const String _assetPrefix = 'asset://';

final RegExp _mutationIdPattern = RegExp(r'^[A-Za-z0-9_-]{8,48}$');
final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');
final RegExp _startLocalPattern = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$');

/// An envelope or entity that must stay in quarantine instead of being
/// applied: unknown entity type, newer contract, or a `task` sent here.
class SyncUnsupportedEnvelope extends FormatException {
  const SyncUnsupportedEnvelope(super.message);
}

/// Parts that cannot be split, joined or sent (section 9.2).
class SyncChunkException extends FormatException {
  const SyncChunkException(super.message);
}

/// Holds what a payload carries beyond the modelled fields, so toPayload
/// gives back the JSON that was read.
abstract class _Extensible {
  _Extensible({required this.extra, required this.nullKeys});

  /// Keys this layer does not model, copied as read.
  final Map<String, dynamic> extra;

  /// Modelled keys present with a null value. Absent keys stay absent.
  final Set<String> nullKeys;

  Map<String, dynamic> _assemble(Map<String, Object?> known) {
    final out = <String, dynamic>{};
    known.forEach((key, value) {
      if (value != null || nullKeys.contains(key)) {
        out[key] = _copyJsonValue(value);
      }
    });
    out.addAll(_copyJsonMap(extra));
    return out;
  }
}

/// A decoded v1.1 entity. [toPayload] returns the payload it was read from.
sealed class SyncEntity extends _Extensible {
  SyncEntity({required super.extra, required super.nullKeys});

  String get entityType;
  String get id;
  int get version;

  Map<String, dynamic> toPayload();
}

/// Announces what a device can receive (9.1).
final class SyncPeerInfo extends SyncEntity {
  SyncPeerInfo._({
    required this.id,
    required this.app,
    required this.appVersion,
    required List<String> entityTypes,
    required this.chunks,
    required this.initialSyncDone,
    required this.version,
    required super.extra,
    required super.nullKeys,
  }) : entityTypes = List.unmodifiable(entityTypes);

  factory SyncPeerInfo.fromPayload(Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id', nonEmpty: true);
    final app = p.requireString('app');
    if (!_appNames.contains(app)) {
      throw const FormatException('app must be segundamente or lumen');
    }
    final appVersion = p.requireString('app_version');
    final entityTypes = p.requireStringList('entity_types');
    if (!entityTypes.contains('task')) {
      throw const FormatException('entity_types must include task');
    }
    final chunks = p.requireBool('chunks');
    final initialSyncDone = p.optionalBool('initial_sync_done');
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1);
    return SyncPeerInfo._(
      id: id,
      app: app,
      appVersion: appVersion,
      entityTypes: entityTypes,
      chunks: chunks,
      initialSyncDone: initialSyncDone,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final String app;
  final String appVersion;

  /// As received, including values this layer does not know.
  final List<String> entityTypes;
  final bool chunks;

  /// The phone sends true once its first `preference` and `persona` send is
  /// queued (9.3). Absent means false.
  final bool? initialSyncDone;
  @override
  final int version;

  @override
  String get entityType => 'peer_info';

  /// The entity types this app can apply; unknown values are ignored (9.1).
  Set<String> get supportedEntityTypes => {
        for (final type in entityTypes)
          if (syncEntityTypes.contains(type)) type,
      };

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'app': app,
        'app_version': appVersion,
        'entity_types': entityTypes,
        'chunks': chunks,
        'initial_sync_done': initialSyncDone,
        'version': version,
        'deleted_at': null,
      });
}

/// `preference` with id `todo.shortcuts` (9.4).
final class SyncTodoShortcutsPreference extends SyncEntity {
  SyncTodoShortcutsPreference._({
    required this.id,
    required List<String> enabledDateShortcuts,
    required List<int> timeShortcutsMinutes,
    required this.defaultAlertMinutes,
    required this.version,
    required super.extra,
    required super.nullKeys,
  })  : enabledDateShortcuts = List.unmodifiable(enabledDateShortcuts),
        timeShortcutsMinutes = List.unmodifiable(timeShortcutsMinutes);

  factory SyncTodoShortcutsPreference.fromPayload(
      Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id');
    if (id != _todoShortcutsId) {
      throw const FormatException('id must be todo.shortcuts');
    }
    final days = p.requireStringList('enabled_date_shortcuts');
    for (final day in days) {
      if (!_dateShortcutNames.contains(day)) {
        throw const FormatException('unknown date shortcut');
      }
    }
    final times = p.requireList('time_shortcuts_minutes');
    if (times.length != 3) {
      throw const FormatException('time_shortcuts_minutes needs 3 values');
    }
    final minutes = <int>[];
    for (final value in times) {
      if (value is! int || value < 0 || value >= _minutesPerDay) {
        throw const FormatException('time shortcut must be 0..1439');
      }
      minutes.add(value);
    }
    // Strictly ascending also rules out repeats.
    if (!(minutes[0] < minutes[1] && minutes[1] < minutes[2])) {
      throw const FormatException(
          'time_shortcuts_minutes must be distinct and ascending');
    }
    final alert = p.requireInt('default_alert_minutes', min: 0);
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1);
    return SyncTodoShortcutsPreference._(
      id: id,
      enabledDateShortcuts: days,
      timeShortcutsMinutes: minutes,
      defaultAlertMinutes: alert,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final List<String> enabledDateShortcuts;
  final List<int> timeShortcutsMinutes;
  final int defaultAlertMinutes;
  @override
  final int version;

  @override
  String get entityType => 'preference';

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'enabled_date_shortcuts': enabledDateShortcuts,
        'time_shortcuts_minutes': timeShortcutsMinutes,
        'default_alert_minutes': defaultAlertMinutes,
        'version': version,
        'deleted_at': null,
      });
}

/// `preference` with id `comment.settings` (9.4).
final class SyncCommentSettingsPreference extends SyncEntity {
  SyncCommentSettingsPreference._({
    required this.id,
    required this.enableCharacterComment,
    required this.maxCommentCharacters,
    required this.version,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncCommentSettingsPreference.fromPayload(
      Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id');
    if (id != _commentSettingsId) {
      throw const FormatException('id must be comment.settings');
    }
    final enable = p.requireBool('enable_character_comment');
    final max = p.requireInt(
      'max_comment_characters',
      min: 1,
      max: _maxCommentCharacters,
    );
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1);
    return SyncCommentSettingsPreference._(
      id: id,
      enableCharacterComment: enable,
      maxCommentCharacters: max,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final bool enableCharacterComment;

  /// Counts personas that comment, not letters (9.4).
  final int maxCommentCharacters;
  @override
  final int version;

  @override
  String get entityType => 'preference';

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'enable_character_comment': enableCharacterComment,
        'max_comment_characters': maxCommentCharacters,
        'version': version,
        'deleted_at': null,
      });
}

/// A live persona. The phone owns it; the Lumen only changes [enabled] (9.5).
final class SyncPersona extends SyncEntity {
  SyncPersona._({
    required this.id,
    required this.name,
    required this.persona,
    required List<String> tags,
    required this.enabled,
    required this.avatar,
    required this.isPrimaryCompanion,
    required this.interestFilter,
    required this.firstMessage,
    required this.systemPromptOverride,
    required this.postHistoryInstructions,
    required this.mesExample,
    required this.role,
    required this.identity,
    required this.userProfile,
    required this.rules,
    required this.color,
    required this.version,
    required super.extra,
    required super.nullKeys,
  }) : tags = List.unmodifiable(tags);

  factory SyncPersona.fromPayload(Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id', nonEmpty: true);
    final name = p.requireString('name');
    final persona = p.requireString('persona');
    final tags = p.requireStringList('tags');
    final enabled = p.requireBool('enabled');
    final isPrimaryCompanion = p.requireBool('is_primary_companion');
    final avatar = p.optionalString('avatar');
    if (avatar != null && !_isAssetRef(avatar)) {
      throw const FormatException('avatar must be asset:// or null');
    }
    final interestFilter = p.optionalString('interest_filter');
    final firstMessage = p.optionalString('first_message');
    final systemPromptOverride = p.optionalString('system_prompt_override');
    final postHistoryInstructions =
        p.optionalString('post_history_instructions');
    final mesExample = p.optionalString('mes_example');
    // Lumen-only fields: kept as they are, never interpreted here.
    final role = p.optionalString('role');
    final identity = p.optionalString('identity');
    final userProfile = p.optionalString('user_profile');
    final rules = p.optionalString('rules');
    final color = p.optionalString('color');
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1);
    return SyncPersona._(
      id: id,
      name: name,
      persona: persona,
      tags: tags,
      enabled: enabled,
      avatar: avatar,
      isPrimaryCompanion: isPrimaryCompanion,
      interestFilter: interestFilter,
      firstMessage: firstMessage,
      systemPromptOverride: systemPromptOverride,
      postHistoryInstructions: postHistoryInstructions,
      mesExample: mesExample,
      role: role,
      identity: identity,
      userProfile: userProfile,
      rules: rules,
      color: color,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final String name;
  final String persona;
  final List<String> tags;
  final bool enabled;
  final String? avatar;
  final bool isPrimaryCompanion;
  final String? interestFilter;
  final String? firstMessage;
  final String? systemPromptOverride;
  final String? postHistoryInstructions;
  final String? mesExample;
  final String? role;
  final String? identity;
  final String? userProfile;
  final String? rules;
  final String? color;
  @override
  final int version;

  @override
  String get entityType => 'persona';

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'name': name,
        'persona': persona,
        'tags': tags,
        'enabled': enabled,
        'avatar': avatar,
        'is_primary_companion': isPrimaryCompanion,
        'interest_filter': interestFilter,
        'first_message': firstMessage,
        'system_prompt_override': systemPromptOverride,
        'post_history_instructions': postHistoryInstructions,
        'mes_example': mesExample,
        'role': role,
        'identity': identity,
        'user_profile': userProfile,
        'rules': rules,
        'color': color,
        'version': version,
        'deleted_at': null,
      });
}

/// A live note. The Lumen is the source; the phone only reads it (9.6).
final class SyncNote extends SyncEntity {
  SyncNote._({
    required this.id,
    required this.title,
    required this.titleEdited,
    required this.start,
    required this.end,
    required this.startLocal,
    required this.app,
    required this.status,
    required List<SyncSpeaker> speakers,
    required List<SyncNoteLine> lines,
    required this.summary,
    required List<String> keyPoints,
    required List<SyncNoteTodo> todos,
    required this.version,
    required super.extra,
    required super.nullKeys,
  })  : speakers = List.unmodifiable(speakers),
        lines = List.unmodifiable(lines),
        keyPoints = List.unmodifiable(keyPoints),
        todos = List.unmodifiable(todos);

  factory SyncNote.fromPayload(Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id', nonEmpty: true);
    final title = p.requireString('title');
    final titleEdited = p.requireBool('title_edited');
    final start = p.requireInt('start', min: 0);
    final end = p.optionalInt('end', min: 0);
    final startLocal = p.requireString('start_local');
    // Old notes may lack the local time.
    if (startLocal.isNotEmpty && !_isLocalDateTime(startLocal)) {
      throw const FormatException('start_local must be AAAA-MM-DD HH:MM');
    }
    final app = p.optionalString('app');
    final status = p.requireString('status');
    if (status != 'ready') {
      throw const FormatException('only ready notes are sent');
    }
    final speakers = [
      for (final raw in p.requireList('speakers'))
        SyncSpeaker.fromJson(_asObject(raw)),
    ];
    final lines = [
      for (final raw in p.requireList('lines'))
        SyncNoteLine.fromJson(_asObject(raw)),
    ];
    final summary = p.optionalString('summary');
    final keyPoints = p.requireStringList('key_points');
    final todos = [
      for (final raw in p.requireList('todos'))
        SyncNoteTodo.fromJson(_asObject(raw)),
    ];
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1);
    return SyncNote._(
      id: id,
      title: title,
      titleEdited: titleEdited,
      start: start,
      end: end,
      startLocal: startLocal,
      app: app,
      status: status,
      speakers: speakers,
      lines: lines,
      summary: summary,
      keyPoints: keyPoints,
      todos: todos,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final String title;
  final bool titleEdited;

  /// Milliseconds since 1970.
  final int start;
  final int? end;
  final String startLocal;
  final String? app;
  final String status;
  final List<SyncSpeaker> speakers;
  final List<SyncNoteLine> lines;
  final String? summary;
  final List<String> keyPoints;
  final List<SyncNoteTodo> todos;
  @override
  final int version;

  @override
  String get entityType => 'note';

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'title': title,
        'title_edited': titleEdited,
        'start': start,
        'end': end,
        'start_local': startLocal,
        'app': app,
        'status': status,
        'speakers': [for (final s in speakers) s.toJson()],
        'lines': [for (final l in lines) l.toJson()],
        'summary': summary,
        'key_points': keyPoints,
        'todos': [for (final t in todos) t.toJson()],
        'version': version,
        'deleted_at': null,
      });
}

/// A speaker inside a note. Its unknown keys are kept like the top level's.
final class SyncSpeaker extends _Extensible {
  SyncSpeaker._({
    required this.id,
    required this.name,
    required this.color,
    required this.isMe,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncSpeaker.fromJson(Map<String, dynamic> json) {
    final p = _Payload(json);
    final id = p.requireString('id', nonEmpty: true);
    final name = p.requireString('name');
    final color = p.requireInt('color', min: 0);
    final isMe = p.requireBool('is_me');
    return SyncSpeaker._(
      id: id,
      name: name,
      color: color,
      isMe: isMe,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  final String id;
  final String name;

  /// Index into the app's palette.
  final int color;
  final bool isMe;

  Map<String, dynamic> toJson() => _assemble({
        'id': id,
        'name': name,
        'color': color,
        'is_me': isMe,
      });
}

/// A transcript line. Times are seconds, with fractions.
final class SyncNoteLine extends _Extensible {
  SyncNoteLine._({
    required this.id,
    required this.speaker,
    required this.start,
    required this.end,
    required this.text,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncNoteLine.fromJson(Map<String, dynamic> json) {
    final p = _Payload(json);
    final id = p.requireString('id', nonEmpty: true);
    final speaker = p.requireString('speaker');
    final start = p.requireNum('start');
    final end = p.requireNum('end');
    final text = p.requireString('text');
    return SyncNoteLine._(
      id: id,
      speaker: speaker,
      start: start,
      end: end,
      text: text,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  final String id;
  final String speaker;

  /// Kept as read (`int` or `double`), so the JSON round-trips exactly.
  final num start;
  final num end;
  final String text;

  Map<String, dynamic> toJson() => _assemble({
        'id': id,
        'speaker': speaker,
        'start': start,
        'end': end,
        'text': text,
      });
}

/// An action item inside a note. It does not become a task by itself (9.6).
final class SyncNoteTodo extends _Extensible {
  SyncNoteTodo._({
    required this.id,
    required this.text,
    required this.owner,
    required this.due,
    required this.done,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncNoteTodo.fromJson(Map<String, dynamic> json) {
    final p = _Payload(json);
    final id = p.requireString('id', nonEmpty: true);
    final text = p.requireString('text');
    final owner = p.optionalString('owner');
    final due = p.optionalString('due');
    final done = p.requireBool('done');
    return SyncNoteTodo._(
      id: id,
      text: text,
      owner: owner,
      due: due,
      done: done,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  final String id;
  final String text;
  final String? owner;
  final String? due;
  final bool done;

  Map<String, dynamic> toJson() => _assemble({
        'id': id,
        'text': text,
        'owner': owner,
        'due': due,
        'done': done,
      });
}

/// A comment on a note. The only edits are creating and deleting (9.7).
final class SyncNoteComment extends SyncEntity {
  SyncNoteComment._({
    required this.id,
    required this.noteId,
    required this.characterId,
    required this.characterName,
    required this.authorKind,
    required this.content,
    required this.replyToId,
    required this.createdAt,
    required this.version,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncNoteComment.fromPayload(Map<String, dynamic> payload) {
    final p = _Payload(payload);
    final id = p.requireString('id', nonEmpty: true);
    final noteId = p.requireString('note_id', nonEmpty: true);
    final characterId = p.requireString('character_id', nonEmpty: true);
    final characterName = p.requireString('character_name');
    final authorKind = p.requireString('author_kind');
    if (authorKind != 'persona' && authorKind != 'user') {
      // The old Lumen value "character" is rewritten to "persona" by the sender.
      throw FormatException('unknown author_kind: $authorKind');
    }
    final content = p.requireString('content');
    final replyToId = p.optionalString('reply_to_id');
    final createdAt = p.requireUtcIso('created_at');
    p.requireLive('deleted_at');
    final version = p.requireInt('version', min: 1, max: 1);
    return SyncNoteComment._(
      id: id,
      noteId: noteId,
      characterId: characterId,
      characterName: characterName,
      authorKind: authorKind,
      content: content,
      replyToId: replyToId,
      createdAt: createdAt,
      version: version,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String id;
  final String noteId;
  final String characterId;
  final String characterName;

  /// `persona` or `user`.
  final String authorKind;
  final String content;
  final String? replyToId;
  final String createdAt;
  @override
  final int version;

  @override
  String get entityType => 'note_comment';

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'note_id': noteId,
        'character_id': characterId,
        'character_name': characterName,
        'author_kind': authorKind,
        'content': content,
        'reply_to_id': replyToId,
        'created_at': createdAt,
        'version': version,
        'deleted_at': null,
      });
}

/// Short deletion record for a persona, note or note comment (9.3).
final class SyncTombstone extends SyncEntity {
  SyncTombstone._({
    required this.entityType,
    required this.id,
    required this.version,
    required this.deletedAt,
    required this.noteId,
    required super.extra,
    required super.nullKeys,
  });

  factory SyncTombstone.fromPayload(
      String entityType, Map<String, dynamic> payload) {
    if (!_tombstoneTypes.contains(entityType)) {
      throw FormatException('no tombstone for entity_type: $entityType');
    }
    final p = _Payload(payload);
    final id = p.requireString('id', nonEmpty: true);
    final version = p.requireInt('version', min: 1);
    final deletedAt = p.requireUtcIso('deleted_at');
    String? noteId;
    if (entityType == 'note_comment') {
      noteId = p.requireString('note_id', nonEmpty: true);
      if (version != 2) {
        throw const FormatException('a comment deletion has version 2');
      }
    }
    return SyncTombstone._(
      entityType: entityType,
      id: id,
      version: version,
      deletedAt: deletedAt,
      noteId: noteId,
      extra: p.extra,
      nullKeys: p.nullKeys,
    );
  }

  @override
  final String entityType;
  @override
  final String id;
  @override
  final int version;
  final String deletedAt;

  /// Set only for `note_comment`, whose tombstone names its note.
  final String? noteId;

  @override
  Map<String, dynamic> toPayload() => _assemble({
        'id': id,
        'version': version,
        'deleted_at': deletedAt,
        'note_id': noteId,
      });
}

/// Decodes a v1.1 payload into its type. Throws [SyncUnsupportedEnvelope] for
/// what must be quarantined, and [FormatException] for invalid values.
SyncEntity decodeSyncEntity(String entityType, Map<String, dynamic> payload) {
  switch (entityType) {
    case 'peer_info':
      return SyncPeerInfo.fromPayload(payload);
    case 'preference':
      return _decodePreference(payload);
    case 'persona':
    case 'note':
    case 'note_comment':
      if (payload['deleted_at'] != null) {
        return SyncTombstone.fromPayload(entityType, payload);
      }
      return switch (entityType) {
        'persona' => SyncPersona.fromPayload(payload),
        'note' => SyncNote.fromPayload(payload),
        _ => SyncNoteComment.fromPayload(payload),
      };
    case 'task':
      throw const SyncUnsupportedEnvelope(
          'task goes through the v1 TodoItem path');
    default:
      throw SyncUnsupportedEnvelope('unknown entity_type: $entityType');
  }
}

SyncEntity _decodePreference(Map<String, dynamic> payload) {
  final id = payload['id'];
  if (id is! String) {
    throw const FormatException('preference id must be text');
  }
  switch (id) {
    case _todoShortcutsId:
      return SyncTodoShortcutsPreference.fromPayload(payload);
    case _commentSettingsId:
      return SyncCommentSettingsPreference.fromPayload(payload);
    default:
      throw SyncUnsupportedEnvelope('unknown preference id: $id');
  }
}

/// Wire envelope (section 5). A part also has [chunk] (section 9.2).
final class SyncEnvelopeV11 {
  SyncEnvelopeV11._({
    required this.contractVersion,
    required this.mutationId,
    required this.deviceId,
    required this.originRole,
    required this.entityType,
    required this.entityId,
    required this.baseVersion,
    required this.newVersion,
    required this.updatedAt,
    required this.payload,
    required this.chunk,
  });

  factory SyncEnvelopeV11.fromJson(Map<String, dynamic> json) {
    final p = _Payload(json);
    final contractVersion = p.requireInt('contract_version', min: 1);
    final mutationId = p.requireString('mutation_id');
    if (!_mutationIdPattern.hasMatch(mutationId)) {
      throw const FormatException('mutation_id must match [A-Za-z0-9_-]{8,48}');
    }
    final deviceId = p.requireString('device_id', nonEmpty: true);
    final originRole = p.requireString('origin_role');
    if (originRole != 'pc' && originRole != 'phone') {
      throw const FormatException('origin_role must be pc or phone');
    }
    final entityType = p.requireString('entity_type', nonEmpty: true);
    final entityId = p.requireString('entity_id', nonEmpty: true);
    final baseVersion = p.requireInt('base_version', min: 0);
    final newVersion = p.requireInt('new_version', min: 1);
    if (newVersion <= baseVersion) {
      throw const FormatException(
          'new_version must be greater than base_version');
    }
    final updatedAt = p.requireUtcIso('updated_at');
    final payload = p.requireMap('payload');
    final chunkJson = p.optionalMap('chunk');
    // Unknown keys are ignored, so a newer app can add one (section 5).

    final SyncChunk? chunk;
    if (chunkJson == null) {
      if (payload['id'] != entityId) {
        throw const FormatException('payload.id must equal entity_id');
      }
      if (payload['version'] != newVersion) {
        throw const FormatException('payload.version must equal new_version');
      }
      chunk = null;
    } else {
      chunk = SyncChunk.fromJson(chunkJson);
      if (payload.length != 1 || payload['part'] is! String) {
        throw const FormatException('a part payload is exactly {"part": ...}');
      }
    }
    return SyncEnvelopeV11._(
      contractVersion: contractVersion,
      mutationId: mutationId,
      deviceId: deviceId,
      originRole: originRole,
      entityType: entityType,
      entityId: entityId,
      baseVersion: baseVersion,
      newVersion: newVersion,
      updatedAt: updatedAt,
      payload: payload,
      chunk: chunk,
    );
  }

  final int contractVersion;
  final String mutationId;
  final String deviceId;
  final String originRole;
  final String entityType;
  final String entityId;
  final int baseVersion;
  final int newVersion;
  final String updatedAt;

  /// The whole entity, or `{"part": base64}` when [chunk] is set.
  final Map<String, dynamic> payload;
  final SyncChunk? chunk;

  bool get isPart => chunk != null;

  Map<String, dynamic> toJson() => {
        ..._headerJson(),
        'payload': _copyJsonMap(payload),
        if (chunk case final part?) 'chunk': part.toJson(),
      };

  /// Decodes a whole envelope. Parts must be joined first.
  SyncEntity decodeEntity() {
    if (chunk != null) {
      throw const SyncChunkException('a part must be joined before decoding');
    }
    if (contractVersion != syncContractVersion) {
      throw SyncUnsupportedEnvelope(
          'contract_version $contractVersion is quarantined here');
    }
    final entity = decodeSyncEntity(entityType, payload);
    if (entity is SyncPeerInfo && entity.id != deviceId) {
      throw const FormatException('peer_info.id must be the sender device_id');
    }
    if (entity is SyncNoteComment &&
        entity.authorKind == 'persona' &&
        originRole != 'pc') {
      throw const FormatException('only the PC sends persona comments');
    }
    return entity;
  }

  Map<String, dynamic> _headerJson() => {
        'contract_version': contractVersion,
        'mutation_id': mutationId,
        'device_id': deviceId,
        'origin_role': originRole,
        'entity_type': entityType,
        'entity_id': entityId,
        'base_version': baseVersion,
        'new_version': newVersion,
        'updated_at': updatedAt,
      };
}

/// Position of a part inside its set (section 9.2).
final class SyncChunk {
  SyncChunk._(this.index, this.count, this.sha256Hex);

  factory SyncChunk.fromJson(Map<String, dynamic> json) {
    final p = _Payload(json);
    final index = p.requireInt('index', min: 0);
    final count = p.requireInt(
      'count',
      min: syncMinChunkCount,
      max: syncMaxChunkCount,
    );
    final sha = p.requireString('sha256');
    if (!_sha256Pattern.hasMatch(sha)) {
      throw const FormatException('sha256 must be 64 lowercase hex digits');
    }
    if (index >= count) {
      throw const FormatException('chunk.index must be below chunk.count');
    }
    return SyncChunk._(index, count, sha);
  }

  final int index;
  final int count;

  /// SHA-256 of the complete payload bytes, lowercase hex.
  final String sha256Hex;

  Map<String, dynamic> toJson() => {
        'index': index,
        'count': count,
        'sha256': sha256Hex,
      };
}

/// True when the whole envelope would not fit in one message (9.2).
bool syncEnvelopeNeedsParts(SyncEnvelopeV11 whole) =>
    utf8.encode(jsonEncode(whole.toJson())).length > syncMaxEnvelopeBytes;

/// Serializes a payload to UTF-8 JSON. The sender does this once and keeps
/// the bytes until the send ends (9.2, step 1).
Uint8List encodeSyncPayload(Map<String, dynamic> payload) =>
    Uint8List.fromList(utf8.encode(jsonEncode(payload)));

/// Cuts [bytes] into slices of at most [syncChunkBytes] (9.2, step 2). Cuts
/// are byte-based and may fall inside a UTF-8 character.
List<Uint8List> splitSyncBytes(Uint8List bytes) {
  final count = (bytes.length + syncChunkBytes - 1) ~/ syncChunkBytes;
  if (count < syncMinChunkCount) {
    throw const SyncChunkException(
        'payload fits in one envelope; send it whole');
  }
  if (count > syncMaxChunkCount) {
    throw SyncChunkException(
        'payload needs $count parts; the limit is $syncMaxChunkCount');
  }
  return [
    for (var start = 0; start < bytes.length; start += syncChunkBytes)
      Uint8List.sublistView(
        bytes,
        start,
        start + syncChunkBytes > bytes.length
            ? bytes.length
            : start + syncChunkBytes,
      ),
  ];
}

/// Builds the part envelopes of [whole] (9.2, step 3). Every part keeps the
/// header of [whole] and has the same mutation_id.
List<SyncEnvelopeV11> buildSyncParts(SyncEnvelopeV11 whole) {
  if (whole.chunk != null) {
    throw const SyncChunkException('a part cannot be split again');
  }
  final bytes = encodeSyncPayload(whole.payload);
  final slices = splitSyncBytes(bytes);
  final digest = sha256.convert(bytes).toString();
  return [
    for (var i = 0; i < slices.length; i++)
      SyncEnvelopeV11.fromJson({
        ...whole._headerJson(),
        'payload': {'part': base64.encode(slices[i])},
        'chunk': {'index': i, 'count': slices.length, 'sha256': digest},
      }),
  ];
}

/// Joins parts into the whole envelope (9.2). Input may be unordered and may
/// repeat parts.
///
/// Returns null while parts are missing; it never returns a partial set.
/// Throws [SyncChunkException] for parts that disagree, a wrong SHA-256, or
/// bad base64.
SyncEnvelopeV11? joinSyncParts(Iterable<SyncEnvelopeV11> parts) {
  final list = parts.toList(growable: false);
  if (list.isEmpty) return null;
  final head = list.first;
  final headChunk = head.chunk;
  if (headChunk == null) {
    throw const SyncChunkException('a whole envelope is not a part');
  }

  final byIndex = <int, SyncEnvelopeV11>{};
  for (final part in list) {
    final chunk = part.chunk;
    if (chunk == null) {
      throw const SyncChunkException('a whole envelope was mixed with parts');
    }
    if (jsonEncode(part._headerJson()) != jsonEncode(head._headerJson()) ||
        chunk.count != headChunk.count ||
        chunk.sha256Hex != headChunk.sha256Hex) {
      throw const SyncChunkException('parts from different sets');
    }
    final seen = byIndex[chunk.index];
    if (seen == null) {
      byIndex[chunk.index] = part;
    } else if (seen.payload['part'] != part.payload['part']) {
      throw SyncChunkException(
          'part ${chunk.index} repeated with different content');
    }
  }
  if (byIndex.length < headChunk.count) return null;

  final builder = BytesBuilder(copy: false);
  for (var i = 0; i < headChunk.count; i++) {
    builder.add(_partBytes(byIndex[i]!));
  }
  final bytes = builder.takeBytes();
  if (sha256.convert(bytes).toString() != headChunk.sha256Hex) {
    throw const SyncChunkException('sha256 does not match the joined bytes');
  }
  return SyncEnvelopeV11.fromJson({
    ...head._headerJson(),
    'payload': _decodeJsonObject(bytes),
  });
}

Uint8List _partBytes(SyncEnvelopeV11 part) {
  try {
    return base64.decode(part.payload['part'] as String);
  } on FormatException catch (e) {
    throw SyncChunkException(
        'part ${part.chunk?.index} is not base64: ${e.message}');
  }
}

Map<String, dynamic> _decodeJsonObject(Uint8List bytes) {
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is Map<String, dynamic>) return decoded;
  } on FormatException catch (e) {
    throw SyncChunkException('joined bytes are not UTF-8 JSON: ${e.message}');
  }
  throw const SyncChunkException('joined payload is not an object');
}

/// Reads a JSON object once, removing each modelled key as it is read. What is
/// left is unknown and goes to [extra].
class _Payload {
  _Payload(Map<String, dynamic> source) : _left = _copyJsonMap(source);

  final Map<String, dynamic> _left;
  final Set<String> _nullKeys = {};

  Map<String, dynamic> get extra => Map.unmodifiable(_left);
  Set<String> get nullKeys => Set.unmodifiable(_nullKeys);

  Object? _take(String key) {
    if (!_left.containsKey(key)) return null;
    final value = _left.remove(key);
    if (value == null) _nullKeys.add(key);
    return value;
  }

  String requireString(String key, {bool nonEmpty = false}) {
    final value = _take(key);
    if (value is! String || (nonEmpty && value.isEmpty)) {
      throw _invalid(key, 'must be text');
    }
    return value;
  }

  String? optionalString(String key) {
    final value = _take(key);
    if (value == null || value is String) return value as String?;
    throw _invalid(key, 'must be text or null');
  }

  int requireInt(String key, {required int min, int? max}) {
    final value = _take(key);
    if (value is! int) throw _invalid(key, 'must be an integer');
    return _checkRange(key, value, min, max);
  }

  int? optionalInt(String key, {required int min, int? max}) {
    final value = _take(key);
    if (value == null) return null;
    if (value is! int) throw _invalid(key, 'must be an integer or null');
    return _checkRange(key, value, min, max);
  }

  int _checkRange(String key, int value, int min, int? max) {
    if (value < min || (max != null && value > max)) {
      throw _invalid(key, 'must be from $min to ${max ?? 'any'}');
    }
    return value;
  }

  bool requireBool(String key) {
    final value = _take(key);
    if (value is! bool) throw _invalid(key, 'must be true or false');
    return value;
  }

  bool? optionalBool(String key) {
    final value = _take(key);
    if (value == null || value is bool) return value as bool?;
    throw _invalid(key, 'must be true, false or null');
  }

  num requireNum(String key) {
    final value = _take(key);
    if (value is! num) throw _invalid(key, 'must be a number');
    return value;
  }

  List<Object?> requireList(String key) {
    final value = _take(key);
    if (value is! List) throw _invalid(key, 'must be a list');
    return value;
  }

  List<String> requireStringList(String key) {
    final out = <String>[];
    for (final item in requireList(key)) {
      if (item is! String) throw _invalid(key, 'items must be text');
      out.add(item);
    }
    return out;
  }

  Map<String, dynamic> requireMap(String key) {
    final value = _take(key);
    if (value is! Map<String, dynamic>) {
      throw _invalid(key, 'must be an object');
    }
    return value;
  }

  Map<String, dynamic>? optionalMap(String key) {
    final value = _take(key);
    if (value == null) return null;
    if (value is! Map<String, dynamic>) {
      throw _invalid(key, 'must be an object or null');
    }
    return value;
  }

  String requireUtcIso(String key) {
    final value = requireString(key);
    if (!_isUtcIso(value)) {
      throw _invalid(key, 'must be ISO-8601 UTC ending in Z');
    }
    return value;
  }

  /// For `deleted_at` on live entities: present only as null.
  void requireLive(String key) {
    if (_take(key) != null) throw _invalid(key, 'must be null here');
  }

  FormatException _invalid(String key, String rule) =>
      FormatException('$key $rule');
}

Map<String, dynamic> _asObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  throw const FormatException('list item must be an object');
}

bool _isUtcIso(String value) =>
    value.endsWith('Z') && DateTime.tryParse(value) != null;

bool _isLocalDateTime(String value) =>
    _startLocalPattern.hasMatch(value) &&
    DateTime.tryParse(value.replaceFirst(' ', 'T')) != null;

bool _isAssetRef(String value) =>
    value.startsWith(_assetPrefix) && value.length > _assetPrefix.length;

Object? _copyJsonValue(Object? value) {
  if (value is Map) return _copyJsonMap(value);
  if (value is List) return [for (final item in value) _copyJsonValue(item)];
  return value;
}

Map<String, dynamic> _copyJsonMap(Map<dynamic, dynamic> source) => {
      for (final entry in source.entries)
        entry.key as String: _copyJsonValue(entry.value),
    };
