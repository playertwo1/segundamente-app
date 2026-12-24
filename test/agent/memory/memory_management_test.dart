import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/memory/memory_management.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:path/path.dart' as p;

class _FakeClient extends Fake implements LLMClient {}

class _UnreadableFile extends Fake implements File {
  @override
  Future<bool> exists() async => true;

  @override
  Future<Uint8List> readAsBytes() async =>
      throw const FileSystemException('Input/output error');
}

void main() {
  const userId = 'memory-user';
  late Directory root;
  late MemoryManagement memory;
  late File file;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('memex_memory_');
    await FileSystemService.init(root.path);
    memory = MemoryManagement(
      userId: userId,
      sourceAgent: 'test',
      client: _FakeClient(),
      modelConfig: ModelConfig(model: 'fake'),
    );
    file = File(p.join(
      FileSystemService.instance.getSystemPath(userId),
      'memory',
      'memory.json',
    ));
  });

  tearDown(() => root.delete(recursive: true));

  List<String> filesInFolder() => [
        for (final entity in file.parent.listSync()) p.basename(entity.path),
      ];

  test('appends keep earlier memories and leave no temporary file', () async {
    await memory.appendMemories(['Gosta de café']);
    await memory.appendMemories(['Trabalha de manhã']);

    final stored = jsonDecode(await file.readAsString()) as Map;
    expect(
      [for (final entry in stored['recent_buffer'] as List) entry['content']],
      ['Gosta de café', 'Trabalha de manhã'],
    );
    expect(filesInFolder(), ['memory.json']);
  });

  test('a read failure never overwrites the stored memory', () async {
    await memory.appendMemories(['Gosta de café']);
    final before = await file.readAsString();

    await IOOverrides.runZoned(
      () async {
        await expectLater(
          memory.appendMemories(['Outra']),
          throwsA(isA<FileSystemException>()),
        );
        expect(await memory.buildMemoryPrompt(), isEmpty);
      },
      createFile: (path) => p.basename(path) == 'memory.json'
          ? _UnreadableFile()
          : Zone.root.run(() => File(path)),
    );

    expect(await file.readAsString(), before);
  });

  test('damaged content is kept aside before starting over', () async {
    await file.parent.create(recursive: true);
    await file.writeAsString('{"archived_memory": "importan');

    await memory.appendMemories(['Gosta de café']);

    final kept = filesInFolder().singleWhere((n) => n.contains('.corrupt-'));
    expect(
      await File(p.join(file.parent.path, kept)).readAsString(),
      '{"archived_memory": "importan',
    );
    expect(await file.readAsString(), contains('Gosta de café'));
  });
}
