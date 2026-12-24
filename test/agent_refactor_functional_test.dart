import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:memex/data/services/character_workspace_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/tavern_character_import_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test/test.dart';

Map<String, dynamic> _tavernCard(String name) => {
      'spec': 'chara_card_v2',
      'spec_version': '2.0',
      'data': {
        'name': name,
        'description': '$name description',
        'personality': 'Helpful and concise.',
        'scenario': 'A small import fixture.',
        'first_mes': 'Hello.',
        'tags': ['fixture'],
        'character_book': {
          'entries': [
            {
              'keys': ['fixture'],
              'content': '$name world entry',
              'enabled': true,
            },
          ],
        },
      },
    };

Future<String> _writeTavernJsonFixture(
  Directory dir,
  Map<String, dynamic> card,
) async {
  final file = File('${dir.path}/tavern_card.json');
  await file.writeAsString(jsonEncode(card));
  return file.path;
}

Future<String> _writeTavernPngFixture(
  Directory dir,
  Map<String, dynamic> card,
) async {
  final file = File('${dir.path}/tavern_card.png');
  await file.writeAsBytes(_buildTavernPngBytes(card));
  return file.path;
}

Uint8List _buildTavernPngBytes(Map<String, dynamic> card) {
  final encodedCard = base64.encode(utf8.encode(jsonEncode(card)));
  final textChunk = <int>[
    ...latin1.encode('chara'),
    0,
    ...latin1.encode(encodedCard),
  ];
  return Uint8List.fromList([
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    ..._pngChunk('tEXt', textChunk),
    ..._pngChunk('IEND', const []),
  ]);
}

List<int> _pngChunk(String type, List<int> data) {
  final length = data.length;
  return [
    (length >> 24) & 0xff,
    (length >> 16) & 0xff,
    (length >> 8) & 0xff,
    length & 0xff,
    ...ascii.encode(type),
    ...data,
    0,
    0,
    0,
    0,
  ];
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  group('Agent Refactor Functional Coverage', () {
    late Directory tempRoot;
    late String userId;
    late AppDatabase db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await UserStorage.initL10n();
      userId = 'refactor_eval_${DateTime.now().millisecondsSinceEpoch}';
      await UserStorage.saveUser(userId);
      tempRoot = await Directory.systemTemp.createTemp('memex_refactor_eval_');
      await FileSystemService.init(tempRoot.path);
      db = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(db);
      await db.searchDao.createFtsTables();
    });

    tearDown(() async {
      await db.close();
    });

    test('tavern import: json+png preview/import/conflict and invalid format',
        () async {
      final jsonPath = await _writeTavernJsonFixture(
        tempRoot,
        _tavernCard('Json Fixture'),
      );
      final pngPath = await _writeTavernPngFixture(
        tempRoot,
        _tavernCard('Png Fixture'),
      );

      final svc = TavernCharacterImportService.instance;

      final previewJson = await svc.previewFromFile(filePath: jsonPath);
      final previewPng = await svc.previewFromFile(filePath: pngPath);
      expect((previewJson['name'] as String).trim().isNotEmpty, isTrue);
      expect((previewPng['name'] as String).trim().isNotEmpty, isTrue);

      final createdJson = await svc.importFromFile(
        userId: userId,
        filePath: jsonPath,
      );
      expect(createdJson.name.trim().isNotEmpty, isTrue);

      final conflict = await svc.detectConflicts(
        userId: userId,
        filePath: jsonPath,
      );
      expect(conflict['has_conflict'], isTrue);

      final createdPng = await svc.importFromFile(
        userId: userId,
        filePath: pngPath,
      );
      expect(createdPng.persona.trim().isNotEmpty, isTrue);

      final jsonWorldEntries = await CharacterWorkspaceService.instance
          .loadUserProvidedWorldEntries(userId, createdJson.id);
      final pngWorldEntries = await CharacterWorkspaceService.instance
          .loadUserProvidedWorldEntries(userId, createdPng.id);
      expect(jsonWorldEntries.length + pngWorldEntries.length, greaterThan(0));

      final txt = File('${tempRoot.path}/bad_card.txt');
      await txt.writeAsString('not a card');
      expect(
        () => svc.previewFromFile(filePath: txt.path),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
