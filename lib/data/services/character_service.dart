import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:synchronized/synchronized.dart';
import 'package:uuid/uuid.dart';
import 'package:yaml/yaml.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/data/services/avatar_media_service.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/default_character_text_v6.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/persona_sync_handler.dart';
import 'package:memex/l10n/app_localizations_ext_en.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:memex/utils/user_storage.dart';

import 'package:memex/utils/logger.dart';

class CharacterService {
  static final CharacterService _instance = CharacterService._();
  static CharacterService get instance => _instance;

  /// Bump this whenever new default characters need to be seeded to existing users.
  /// New users get all characters from l10n.defaultCharacters at once.
  static const int _currentSeedVersion = 7;
  static const String _seedVersionFile = '.characters_seed_version';

  /// Migrations: version -> list of character IDs to seed for existing users.
  /// Existing default characters are refreshed only when they still match
  /// known legacy seed text, so user-created characters are left alone.
  static const Map<int, List<String>> _migrations = {
    1: ['counselor'],
    4: _personalCharacterIds,
    6: ['memoria_projeto', 'observador_progresso', 'escuta_atenta'],
  };

  // Retired IDs stay here for the seed 5 portrait migration.
  static const List<String> _personalCharacterIds = [
    'socio_tecnico',
    'revisor_chato',
    'cobrador_prazo',
    'memoria_projeto',
    'advogado_diabo',
    'gerente_escopo',
    'parceiro_foco',
    'guardiao_energia',
    'diario_bordo',
    'calmo_crise',
    'provocador_criativo',
    'tradutor',
    'amigo_bar',
    'financas_burocracia',
    'curador',
    'facilitador_execucao',
    'observador_progresso',
    'escuta_atenta',
  ];

  /// The five original defaults were replaced in seed version 4. A file is
  /// removed only while its persona still has the original seed text, so a
  /// character the user edited stays.
  static const Map<String, List<String>> _retiredDefaultPersonaMarkers = {
    '2': ['mentor mais velho', 'older mentor the user trusts'],
    '3': ['tia familiar', 'familiar auntie'],
    '4': ['pessoa tranquila e contida', 'quiet, restrained person'],
    '5': ['amigo próximo do usuário', "user's familiar friend"],
    'counselor': ['ouvinte mais estável', 'steadier listener'],
    'diario_bordo': [
      'Organiza relatos em feito, travado e próximo passo',
      'Organizes a day into done, stuck and next step',
    ],
  };

  static const Map<String, List<String>> _legacyDefaultPersonaMarkers = {
    '2': ['智慧认可者', 'Wise Validator'],
    '3': ["喜欢用'哎呀'", 'unconditionally caring elder'],
    '4': ['求而不得', 'distant moonlight'],
    '5': ['帮亲不帮理', 'ride-or-die bestie'],
    'counselor': ['心理咨询师型陪伴者', 'psychological counselor-style companion'],
    'memoria_projeto': [
      'Recupera decisões, motivos e tentativas anteriores',
      'Retrieves earlier decisions, reasons and attempts',
    ],
  };

  final Logger _logger = getLogger('CharacterService');
  FileSystemService get _fileSystem => FileSystemService.instance;

  static const _uuid = Uuid();
  static const _personaSyncStateStore = PersonaSyncStateStore();

  /// Optional sync hooks wired by the app when persona sync is enabled.
  Future<void> Function(String userId, CharacterModel character)?
      onCharacterChanged;
  Future<void> Function(String userId, String characterId)? onCharacterDeleted;
  Future<Set<String>> Function(String userId)? loadTombstonedIds;

  /// Keeps two concurrent loads from migrating the same files at once.
  final Lock _migrationLock = Lock();

  CharacterService._();

  Future<Set<String>> _getTombstonedIds(String userId) async {
    final override = loadTombstonedIds;
    if (override != null) {
      return override(userId);
    }
    try {
      final todoDir = _fileSystem.getTodoPath(userId);
      final statePath = _personaSyncStateStore.filePathForTodoDir(todoDir);
      final file = File(statePath);
      if (!await file.exists()) return const {};
      // No file lock: this runs under [_migrationLock] while the persona sync
      // holds the file lock and waits for [_migrationLock]. Writes are atomic.
      final state = await _personaSyncStateStore.readOrInit(statePath);
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      return {
        for (final entry in state.tombstones.entries)
          if (!entry.value.isExpiredAt(nowMs)) entry.key,
      };
    } catch (e) {
      _logger.warning('Failed to read persona tombstones for $userId: $e');
      return const {};
    }
  }

  Future<PersonaTombstoneRecord?> _readTombstoneRecord(
    String userId,
    String characterId,
  ) async {
    try {
      final todoDir = _fileSystem.getTodoPath(userId);
      final statePath = _personaSyncStateStore.filePathForTodoDir(todoDir);
      final file = File(statePath);
      if (!await file.exists()) return null;
      final state = await _personaSyncStateStore.withLock(
        statePath,
        () => _personaSyncStateStore.readOrInit(statePath),
      );
      return state.tombstones[characterId];
    } catch (e) {
      _logger.warning(
        'Failed to inspect persona tombstone $characterId for $userId: $e',
      );
      return null;
    }
  }

  Future<void> _recordLocalDeletionTombstone(
    String userId,
    String characterId,
  ) async {
    try {
      final todoDir = _fileSystem.getTodoPath(userId);
      final statePath = _personaSyncStateStore.filePathForTodoDir(todoDir);
      final nowUtc = DateTime.now().toUtc();
      final nowIso = nowUtc.toIso8601String();
      final nowMs = nowUtc.millisecondsSinceEpoch;
      await _personaSyncStateStore.withLock(statePath, () async {
        final state = await _personaSyncStateStore.readOrInit(statePath);
        state.pruneExpiredTombstones(nowMs);
        final prevVersion = state.records[characterId]?.version ??
            state.tombstones[characterId]?.version ??
            1;
        state.tombstones[characterId] = PersonaTombstoneRecord(
          id: characterId,
          version: prevVersion + 1,
          deletedAt: nowIso,
        );
        state.records.remove(characterId);
        await _personaSyncStateStore.writeAtomic(statePath, state);
      });
    } catch (e) {
      _logger.warning('Failed to record persona tombstone $characterId: $e');
    }
  }

  /// Resolve relative media paths (avatar, chatBackground) to absolute.
  /// Absolute paths (legacy) and DiceBear seeds are returned as-is.
  CharacterModel _resolveMediaPaths(CharacterModel character) {
    final avatar = character.avatar;
    final bg = character.chatBackground;
    var resolved = character;
    if (avatar != null && avatar.isNotEmpty && isRelativeAvatarPath(avatar)) {
      final absolute = AvatarMediaService.resolveAvatarPath(
        avatar,
        fileSystemService: _fileSystem,
      );
      resolved = resolved.copyWith(avatar: absolute);
    }
    if (bg != null && bg.isNotEmpty && _isRelativeMediaPath(bg)) {
      final absolute = AvatarMediaService.resolveAvatarPath(
        bg,
        fileSystemService: _fileSystem,
      );
      resolved = resolved.copyWith(chatBackground: absolute);
    }
    return resolved;
  }

  /// Returns true if the path looks like a relative file path (image/media).
  static bool _isRelativeMediaPath(String path) {
    return AvatarMediaService.isRelativeImagePath(path);
  }

  /// Returns true if the avatar value looks like a relative file path
  /// (not a DiceBear seed, not already absolute).
  static bool isRelativeAvatarPath(String avatar) {
    return AvatarMediaService.isRelativeImagePath(avatar);
  }

  /// Get the Characters directory path for a user
  String getCharactersPath(String userId) {
    return p.join(_fileSystem.getWorkspacePath(userId), 'Characters');
  }

  /// Ensure Characters directory exists and create default characters if empty
  Future<String> _ensureCharactersDirectory(String userId) async {
    final charsPath = getCharactersPath(userId);
    final dir = Directory(charsPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    // Check if empty (ignore hidden files)
    final entities = await dir.list().toList();
    final visibleFiles = entities.where((e) {
      final name = p.basename(e.path);
      return !name.startsWith('.') && name.endsWith('.yaml');
    }).toList();

    if (visibleFiles.isEmpty) {
      await _createDefaultCharacters(userId, charsPath);
      await _writeSeedVersion(charsPath, _currentSeedVersion);
    } else {
      await _migrationLock.synchronized(
        () => _runMigrations(userId, charsPath),
      );
    }

    return charsPath;
  }

  /// Create default characters (skipping IDs with local tombstones).
  Future<void> _createDefaultCharacters(String userId, String charsPath) async {
    final defaultCharacters = UserStorage.l10n.defaultCharacters;
    final tombstonedIds = await _getTombstonedIds(userId);

    for (var charData in defaultCharacters) {
      final charId = charData['id'] as String;
      if (tombstonedIds.contains(charId)) continue;
      await _seedCharacterFromData(userId, charsPath, charId, charData);
    }
  }

  /// Build merged persona string from character data map.
  String _buildPersona(Map<String, dynamic> charData) {
    var persona = charData['persona'] as String;
    if (charData.containsKey('style_guide')) {
      persona += "\n\n## Voice\n${charData['style_guide']}";
    }
    return persona;
  }

  Map<String, dynamic> _buildDefaultCharacterYaml(
    Map<String, dynamic> charData,
  ) {
    return {
      "name": charData['name'],
      "tags": charData['tags'],
      "persona": _buildPersona(charData),
      "avatar": charData['avatar'],
      "enabled": true,
      if (charData['pkm_interest_filter'] != null)
        "interest_filter": charData['pkm_interest_filter'],
      if (charData['first_message'] != null)
        "first_message": charData['first_message'],
      if (charData['post_history_instructions'] != null)
        "post_history_instructions": charData['post_history_instructions'],
      if (charData['example_dialogue'] != null)
        "mes_example": charData['example_dialogue'],
    };
  }

  /// Seed a single character from its data map. Skips if file already exists
  /// or if the ID has a local deletion tombstone (`CONTRATO-SYNC.md` §9.5).
  Future<void> _seedCharacterFromData(
    String userId,
    String charsPath,
    String charId,
    Map<String, dynamic> charData,
  ) async {
    final tombstonedIds = await _getTombstonedIds(userId);
    if (tombstonedIds.contains(charId)) return;

    final charFile = p.join(charsPath, '$charId.yaml');
    if (await File(charFile).exists()) return;

    final charDict = _buildDefaultCharacterYaml(charData);

    try {
      await _fileSystem.writeYamlFile(charFile, charDict);
      _logger.info("Created default character $charId for user $userId");
    } catch (e) {
      _logger.severe("Failed to create character $charId for user $userId: $e");
    }
  }

  /// Seed a single character by ID if it doesn't exist. Looks up data from l10n defaults.
  Future<void> _seedCharacterById(
    String userId,
    String charsPath,
    String charId,
  ) async {
    final allDefaults = UserStorage.l10n.defaultCharacters;
    final charData = allDefaults.cast<Map<String, dynamic>?>().firstWhere(
          (c) => c!['id'] == charId,
          orElse: () => null,
        );
    if (charData == null) return;
    await _seedCharacterFromData(userId, charsPath, charId, charData);
  }

  /// Read the current seed version (0 if file doesn't exist).
  Future<int> _readSeedVersion(String charsPath) async {
    final file = File(p.join(charsPath, _seedVersionFile));
    if (!await file.exists()) return 0;
    try {
      return int.parse((await file.readAsString()).trim());
    } catch (_) {
      return 0;
    }
  }

  /// Write the seed version marker.
  Future<void> _writeSeedVersion(String charsPath, int version) async {
    try {
      final file = File(p.join(charsPath, _seedVersionFile));
      await file.writeAsString(version.toString());
    } catch (e) {
      _logger.warning('Failed to write seed version: $e');
    }
  }

  /// Run all pending migrations from current version to [_currentSeedVersion].
  Future<void> _runMigrations(String userId, String charsPath) async {
    final currentVersion = await _readSeedVersion(charsPath);
    if (currentVersion >= _currentSeedVersion) return;

    for (int v = currentVersion + 1; v <= _currentSeedVersion; v++) {
      final charIds = _migrations[v];
      if (charIds != null) {
        for (final charId in charIds) {
          await _seedCharacterById(userId, charsPath, charId);
        }
      }
      if (v == 2 || v == 3) {
        await _refreshLegacyDefaultCharacters(userId, charsPath);
      }
      if (v == 4) {
        await _removeRetiredDefaultCharacters(userId, charsPath);
      }
      if (v == 5) {
        await _useBundledPortraits(userId, charsPath);
      }
      if (v == 6) {
        await _refreshLegacyDefaultCharacters(userId, charsPath);
        await _removeRetiredDefaultCharacters(userId, charsPath);
      }
      if (v == 7) {
        await _updateUneditedDefaultTexts(userId, charsPath);
      }
    }

    await _writeSeedVersion(charsPath, _currentSeedVersion);
  }

  /// Seed 4 stored the id as a DiceBear seed. Swap it for the bundled
  /// portrait only while the avatar is still that seed, so a picture the user
  /// chose stays.
  Future<void> _useBundledPortraits(String userId, String charsPath) async {
    for (final id in _personalCharacterIds) {
      final charFile = File(p.join(charsPath, '$id.yaml'));
      if (!await charFile.exists()) continue;
      try {
        final doc = loadYaml(await charFile.readAsString());
        final charData = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
        if (charData['avatar'] != id) continue;
        charData['avatar'] = '${AvatarMediaService.bundledAssetPrefix}'
            'characters/$id.png';
        await _fileSystem.writeYamlFile(charFile.path, charData);
      } catch (e) {
        _logger.warning('Could not set portrait for $id: $e');
      }
    }
  }

  Future<void> _removeRetiredDefaultCharacters(
    String userId,
    String charsPath,
  ) async {
    for (final entry in _retiredDefaultPersonaMarkers.entries) {
      final charFile = File(p.join(charsPath, '${entry.key}.yaml'));
      if (!await charFile.exists()) continue;
      try {
        final doc = loadYaml(await charFile.readAsString());
        final charData = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
        final persona = charData['persona']?.toString() ?? '';
        final unedited = [
          ...entry.value,
          ...?_legacyDefaultPersonaMarkers[entry.key],
        ].any(persona.contains);
        if (!unedited) continue;
        await charFile.delete();
        _logger.info('Removed retired default ${entry.key} for user $userId');
      } catch (e) {
        _logger.warning('Could not retire default ${entry.key}: $e');
      }
    }
  }

  Future<void> _refreshLegacyDefaultCharacters(
    String userId,
    String charsPath,
  ) async {
    final defaultsById = {
      for (final data in UserStorage.l10n.defaultCharacters)
        data['id'] as String: data,
    };

    for (final entry in _legacyDefaultPersonaMarkers.entries) {
      final defaultData = defaultsById[entry.key];
      if (defaultData == null) continue;

      final charFile = File(p.join(charsPath, '${entry.key}.yaml'));
      if (!await charFile.exists()) continue;

      try {
        final content = await charFile.readAsString();
        final doc = loadYaml(content);
        final charData = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
        final persona = charData['persona']?.toString() ?? '';
        final looksLikeOldDefault = entry.value.any(
          (marker) => persona.contains(marker),
        );
        if (!looksLikeOldDefault) continue;

        final refreshed = _buildDefaultCharacterYaml(defaultData);
        refreshed['enabled'] = charData['enabled'] ?? true;
        if (charData.containsKey('is_primary_companion')) {
          refreshed['is_primary_companion'] = charData['is_primary_companion'];
        }
        if (charData['chat_background'] != null) {
          refreshed['chat_background'] = charData['chat_background'];
        }

        await _fileSystem.writeYamlFile(charFile.path, refreshed);
        _logger.info(
          'Refreshed legacy default character ${entry.key} for user $userId',
        );
      } catch (e) {
        _logger.warning(
          'Failed to refresh default character ${entry.key} for user $userId: $e',
        );
      }
    }
  }

  /// Seed 7 rewrote the default examples. Each text field is replaced only
  /// while it still equals a previously shipped default, using the new text of
  /// that same language. Everything else in the file is kept.
  Future<void> _updateUneditedDefaultTexts(
    String userId,
    String charsPath,
  ) async {
    final current = {
      'pt': AppLocalizationsExtPt().defaultCharacters,
      'en': AppLocalizationsExtEn().defaultCharacters,
    };

    for (final id in previousDefaultTextHashes['pt']!.keys) {
      final charFile = File(p.join(charsPath, '$id.yaml'));
      try {
        if (!await charFile.exists()) continue;
        final doc = loadYaml(await charFile.readAsString());
        final charData = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;
        final updated = Map<String, dynamic>.of(charData);

        for (final field in const ['persona', 'mes_example', 'first_message']) {
          final value = charData[field];
          if (value is! String) continue;
          final hash = sha256
              .convert(utf8.encode(value.replaceAll('\r\n', '\n').trimRight()))
              .toString();
          for (final MapEntry(key: language, value: hashes)
              in previousDefaultTextHashes.entries) {
            if (!hashes[id]![field]!.contains(hash)) continue;
            final data = current[language]!.firstWhere((c) => c['id'] == id);
            // The file may keep an older default name or one the user chose;
            // the new text must speak as that name.
            final name = charData['name']?.toString().trim() ?? '';
            final text = _buildDefaultCharacterYaml(data)[field] as String;
            updated[field] = name.isEmpty
                ? text
                : text.replaceAll(data['name'] as String, name);
          }
        }
        if (updated.keys.every((key) => updated[key] == charData[key])) {
          continue;
        }

        // Workspace docs first: if the app dies in between, the rerun still
        // updates the YAML and finds the docs already current.
        try {
          await CharacterWorkspaceService.instance.refreshUneditedDocs(
            userId,
            CharacterModel.fromJson({...charData, 'id': id}),
            CharacterModel.fromJson({...updated, 'id': id}),
          );
        } catch (e) {
          _logger.warning('Could not refresh workspace docs of $id: $e');
        }
        await _replaceYamlSafely(charFile, updated);
      } catch (e) {
        _logger.warning('Could not update default text of $id: $e');
      }
    }
  }

  /// Writes beside [file] and renames over it only if the new YAML reads back
  /// as [data], so a failed or lossy write leaves the original untouched.
  Future<void> _replaceYamlSafely(File file, Map<String, dynamic> data) async {
    final temporary = File('${file.path}.tmp');
    try {
      await _fileSystem.writeYamlFile(temporary.path, data);
      final written = loadYaml(await temporary.readAsString());
      if (jsonEncode(written) != jsonEncode(data)) {
        throw const FormatException('YAML would not round-trip');
      }
      await temporary.rename(file.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  /// Get all characters for a user
  Future<List<CharacterModel>> getAllCharacters(String userId) async {
    final charsPath = await _ensureCharactersDirectory(userId);
    final dir = Directory(charsPath);
    final characters = <CharacterModel>[];

    await for (final entity in dir.list()) {
      if (entity is File &&
          !p.basename(entity.path).startsWith('.') &&
          entity.path.endsWith('.yaml')) {
        try {
          final content = await entity.readAsString();
          final doc = loadYaml(content);
          final data = jsonDecode(jsonEncode(doc)); // Convert YamlMap to Map
          final charId = p.basenameWithoutExtension(entity.path);

          // Use CharacterModel.fromJson but handle id separately as it's not in the file sometimes or is filename
          // CharacterModel expects 'id' in json.
          data['id'] = charId;

          final character = CharacterModel.fromJson(data);
          characters.add(_resolveMediaPaths(character));
        } catch (e) {
          _logger.warning("Failed to load character from ${entity.path}: $e");
        }
      }
    }

    // Sort by ID to be consistent
    characters.sort((a, b) => a.id.compareTo(b.id));
    return characters;
  }

  /// Get specific character
  Future<CharacterModel?> getCharacter(
    String userId,
    String characterId, {
    bool returnPlaceholder = true,
  }) async {
    if (characterId == "0") {
      return CharacterModel(
        id: "0",
        name: "Segunda Mente",
        tags: [],
        persona: "",
        enabled: true,
      );
    }

    final charsPath = await _ensureCharactersDirectory(userId);
    var charFile = File(p.join(charsPath, '$characterId.yaml'));
    if (!await charFile.exists()) {
      _logger.warning("Character $characterId not found for user $userId");
      if (returnPlaceholder) {
        return CharacterModel(
          id: characterId,
          name: "[Deleted character]",
          tags: [],
          persona: "This character has been deleted",
          enabled: false,
          avatar: null,
        );
      }
      return null;
    }

    try {
      final content = await charFile.readAsString();
      final doc = loadYaml(content);
      final data = jsonDecode(jsonEncode(doc));
      data['id'] = characterId;

      final character = CharacterModel.fromJson(data);
      return _resolveMediaPaths(character);
    } catch (e) {
      _logger.severe("Failed to load character $characterId: $e");
      return null;
    }
  }

  /// Create new character (new phone-created personas use UUID v4 per §9.5;
  /// existing numeric IDs continue to work).
  Future<CharacterModel> createCharacter({
    required String userId,
    required Map<String, dynamic> characterData,
    bool notifySync = true,
  }) async {
    final charsPath = await _ensureCharactersDirectory(userId);

    final newId = _uuid.v4();

    final charFile = p.join(charsPath, '$newId.yaml');
    final charDict = {
      "name": characterData['name'] ?? "",
      "tags": characterData['tags'] ?? [],
      "persona": characterData['persona'] ?? "",
      "avatar": characterData['avatar'],
      "enabled": characterData['enabled'] ?? true,
      "memory": characterData['memory'] ?? [],
      if (characterData['interest_filter'] != null)
        "interest_filter": characterData['interest_filter'],
      if (characterData['first_message'] != null)
        "first_message": characterData['first_message'],
      if (characterData['system_prompt_override'] != null)
        "system_prompt_override": characterData['system_prompt_override'],
      if (characterData['post_history_instructions'] != null)
        "post_history_instructions": characterData['post_history_instructions'],
      if (characterData['mes_example'] != null)
        "mes_example": characterData['mes_example'],
      if (characterData['chat_background'] != null)
        "chat_background": characterData['chat_background'],
    };

    try {
      await _fileSystem.writeYamlFile(charFile, charDict);
      _logger.info("Created character $newId for user $userId");

      charDict['id'] = newId;
      AvatarMediaService.precacheDiceBearAvatar(charDict['avatar'] as String?);
      EventBusService.instance.emitEvent(
        CharacterUpdatedMessage(userId: userId, characterId: newId),
      );
      final created = _resolveMediaPaths(CharacterModel.fromJson(charDict));
      if (notifySync) {
        final callback = onCharacterChanged;
        if (callback != null) {
          await callback(userId, created);
        }
      }
      return created;
    } catch (e) {
      _logger.severe("Failed to create character for user $userId: $e");
      rethrow;
    }
  }

  /// Update existing character
  Future<CharacterModel?> updateCharacter({
    required String userId,
    required String characterId,
    required Map<String, dynamic> updates,
    bool notifySync = true,
  }) async {
    final charsPath = await _ensureCharactersDirectory(userId);
    var charFile = File(p.join(charsPath, '$characterId.yaml'));
    if (!await charFile.exists()) {
      _logger.warning("Character $characterId not found for user $userId");
      return null;
    }

    try {
      final content = await charFile.readAsString();
      final doc = loadYaml(content);
      final charData = jsonDecode(jsonEncode(doc)) as Map<String, dynamic>;

      // Update fields
      if (updates.containsKey('name')) {
        charData['name'] = updates['name'];
      }
      if (updates.containsKey('tags')) {
        charData['tags'] = updates['tags'];
      }
      if (updates.containsKey('persona')) {
        charData['persona'] = updates['persona'];
      }
      if (updates.containsKey('avatar')) {
        charData['avatar'] = updates['avatar'];
      }
      if (updates.containsKey('enabled')) {
        charData['enabled'] = updates['enabled'];
      }
      if (updates.containsKey('memory')) {
        charData['memory'] = updates['memory'];
      }
      if (updates.containsKey('is_primary_companion')) {
        charData['is_primary_companion'] = updates['is_primary_companion'];
      }
      if (updates.containsKey('interest_filter')) {
        charData['interest_filter'] = updates['interest_filter'];
      }
      if (updates.containsKey('first_message')) {
        if (updates['first_message'] == null) {
          charData.remove('first_message');
        } else {
          charData['first_message'] = updates['first_message'];
        }
      }
      if (updates.containsKey('system_prompt_override')) {
        if (updates['system_prompt_override'] == null) {
          charData.remove('system_prompt_override');
        } else {
          charData['system_prompt_override'] =
              updates['system_prompt_override'];
        }
      }
      if (updates.containsKey('post_history_instructions')) {
        if (updates['post_history_instructions'] == null) {
          charData.remove('post_history_instructions');
        } else {
          charData['post_history_instructions'] =
              updates['post_history_instructions'];
        }
      }
      if (updates.containsKey('mes_example')) {
        if (updates['mes_example'] == null) {
          charData.remove('mes_example');
        } else {
          charData['mes_example'] = updates['mes_example'];
        }
      }
      if (updates.containsKey('chat_background')) {
        if (updates['chat_background'] == null) {
          charData.remove('chat_background');
        } else {
          charData['chat_background'] = updates['chat_background'];
        }
      }

      // Remove legacy fields if they exist (merged into persona already by backend logic usually, but cleanup is good)
      charData.remove('style_guide');
      charData.remove('example_dialogue');
      charData.remove('pkm_interest_filter');

      await _fileSystem.writeYamlFile(charFile.path, charData);

      _logger.info("Updated character $characterId for user $userId");
      charData['id'] = characterId;
      AvatarMediaService.precacheDiceBearAvatar(charData['avatar'] as String?);
      EventBusService.instance.emitEvent(
        CharacterUpdatedMessage(userId: userId, characterId: characterId),
      );
      final updated = _resolveMediaPaths(CharacterModel.fromJson(charData));
      if (notifySync) {
        final callback = onCharacterChanged;
        if (callback != null) {
          await callback(userId, updated);
        }
      }
      return updated;
    } catch (e) {
      _logger.severe(
        "Failed to update character $characterId for user $userId: $e",
      );
      rethrow;
    }
  }

  /// Physically delete character and persist a short tombstone so default
  /// seeding never recreates it (`CONTRATO-SYNC.md` §9.3, §9.5).
  Future<bool> deleteCharacter(
    String userId,
    String characterId, {
    bool notifySync = true,
  }) async {
    final charsPath = await _ensureCharactersDirectory(userId);
    var charFile = File(p.join(charsPath, '$characterId.yaml'));
    if (!await charFile.exists()) {
      _logger.warning("Character $characterId not found for deletion");
      return false;
    }

    try {
      await charFile.delete();
      _logger.info(
        "Physically deleted character $characterId for user $userId",
      );
      final callback = notifySync ? onCharacterDeleted : null;
      if (callback != null) {
        final previousTombstone =
            await _readTombstoneRecord(userId, characterId);
        var callbackSucceeded = false;
        try {
          await callback(userId, characterId);
          callbackSucceeded = true;
        } catch (e) {
          _logger.warning(
            'onCharacterDeleted failed for $characterId, falling back to local tombstone: $e',
          );
        }
        final currentTombstone = callbackSucceeded
            ? await _readTombstoneRecord(userId, characterId)
            : null;
        final tombstoneWritten = currentTombstone != null &&
            (previousTombstone == null ||
                currentTombstone.version != previousTombstone.version ||
                currentTombstone.deletedAt != previousTombstone.deletedAt);
        if (!tombstoneWritten) {
          await _recordLocalDeletionTombstone(userId, characterId);
        }
      } else {
        await _recordLocalDeletionTombstone(userId, characterId);
      }
      EventBusService.instance.emitEvent(
        CharacterUpdatedMessage(userId: userId, characterId: characterId),
      );
      return true;
    } catch (e) {
      _logger.severe("Failed to delete character $characterId: $e");
      return false;
    }
  }

  /// Set character enabled status
  Future<bool> setCharacterEnabled(
    String userId,
    String characterId,
    bool enabled, {
    bool notifySync = true,
  }) async {
    final result = await updateCharacter(
      userId: userId,
      characterId: characterId,
      updates: {"enabled": enabled},
      notifySync: notifySync,
    );
    return result != null;
  }

  /// Set a character as the primary companion.
  /// Clears the flag on all other characters first.
  Future<bool> setPrimaryCompanion(String userId, String characterId) async {
    final characters = await getAllCharacters(userId);
    // Clear existing primary
    for (final char in characters) {
      if (char.isPrimaryCompanion && char.id != characterId) {
        await updateCharacter(
          userId: userId,
          characterId: char.id,
          updates: {'is_primary_companion': false},
        );
      }
    }
    // Set new primary
    final result = await updateCharacter(
      userId: userId,
      characterId: characterId,
      updates: {'is_primary_companion': true, 'enabled': true},
    );
    return result != null;
  }

  /// Get the user's primary companion character.
  /// Returns the first enabled character if none is explicitly set.
  Future<CharacterModel?> getPrimaryCompanion(String userId) async {
    final characters = await getAllCharacters(userId);
    final primary = characters.where((c) => c.isPrimaryCompanion).firstOrNull;
    if (primary != null) return primary;
    // Fallback: first enabled character
    return characters.where((c) => c.enabled).firstOrNull;
  }
}
