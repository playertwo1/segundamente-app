import 'dart:convert';
import 'dart:io';

import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/memory/memory_management.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/user_memory_store.dart';
import 'package:memex/domain/models/user_memory.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// Answers every summary with [profile] and keeps the prompt it received.
class _FakeClient extends Fake implements LLMClient {
  String profile = '';
  String prompt = '';

  @override
  Future<ModelMessage> generate(
    List<LLMMessage> messages, {
    List<Tool>? tools,
    ToolChoice? toolChoice,
    required ModelConfig modelConfig,
    bool? jsonOutput,
    CancelToken? cancelToken,
  }) async {
    prompt =
        ((messages.single as UserMessage).contents.single as TextPart).text;
    return ModelMessage(textOutput: profile, model: 'fake');
  }
}

void main() {
  const userId = 'memory-user';
  const profile = '## Identidade\n- **Cidade:** Recife\n- Toma café\n\n'
      '## Interesses\n1. Fotografia';
  late Directory root;
  late File file;
  late UserMemoryStore store;
  late _FakeClient client;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    root = await Directory.systemTemp.createTemp('memex_user_memory_');
    await FileSystemService.init(root.path);
    store = UserMemoryStore(userId: userId);
    client = _FakeClient();
    file = File(p.join(
      FileSystemService.instance.getSystemPath(userId),
      'memory',
      'memory.json',
    ));
    await file.parent.create(recursive: true);
  });

  tearDown(() => root.delete(recursive: true));

  Future<void> seed(Map<String, dynamic> memory) =>
      file.writeAsString(jsonEncode(memory));
  Future<Map<String, dynamic>> stored() async =>
      jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  Future<UserMemory> read() async => UserMemory.fromJson(await stored());
  List<String> texts(List<UserMemoryEntry> entries) =>
      [for (final entry in entries) entry.text];

  MemoryManagement agent({int threshold = 10, String name = 'memory_agent'}) =>
      MemoryManagement(
        userId: userId,
        sourceAgent: name,
        client: client,
        modelConfig: ModelConfig(model: 'fake'),
        recentBufferThreshold: threshold,
      );

  test('the profile is read as one memory per line, under its heading',
      () async {
    await seed({'archived_memory': profile, 'recent_buffer': []});
    final memory = await read();
    expect(
      [for (final entry in memory.profile) (entry.section, entry.text)],
      [
        ('Identidade', 'Cidade: Recife'),
        ('Identidade', 'Toma café'),
        ('Interesses', 'Fotografia'),
      ],
    );
    expect(memory.profile.first.sourceRecordId, isNull);
  });

  test('correcting a line changes only it and marks it as declared', () async {
    await seed({'archived_memory': profile, 'recent_buffer': []});
    await store.correct((await read()).profile.last, 'Fotografia\n de rua');

    expect(
      (await stored())['archived_memory'],
      profile.replaceFirst('1. Fotografia', '1. Fotografia de rua'),
    );
    expect((await read()).profile.last.declared, isTrue);
  });

  test('forgetting removes the memory from disk, and it can be put back',
      () async {
    await seed({'archived_memory': profile, 'recent_buffer': []});
    final forgotten = await store.forget((await read()).profile[1]);
    expect(await file.readAsString(), isNot(contains('Toma café')));

    await store.restore(forgotten);
    expect((await stored())['archived_memory'], profile);
  });

  test('a recent memory is corrected, forgotten and restored in place',
      () async {
    await agent().appendMemories(
      ['Gosta de chá', 'Corre de manhã', 'Tem um gato'],
      sources: [null, '2026/01/20.md#ts_5', null],
    );
    var memory = await read();
    expect(memory.recent[1].sourceRecordId, '2026/01/20.md#ts_5');

    await store.correct(memory.recent[1], 'Corre à noite');
    memory = await read();
    expect(memory.recent[1].declared, isTrue);
    expect(memory.recent[1].sourceRecordId, '2026/01/20.md#ts_5');

    final forgotten = await store.forget(memory.recent[1]);
    expect(texts((await read()).recent), ['Tem um gato', 'Gosta de chá']);
    await store.restore(forgotten);
    expect(
      texts((await read()).recent),
      ['Tem um gato', 'Corre à noite', 'Gosta de chá'],
    );
  });

  test('a memory that changed meanwhile is not overwritten', () async {
    await seed({'archived_memory': profile, 'recent_buffer': []});
    final old = (await read()).profile[1];
    await store.correct(old, 'Toma chá');
    final before = (await stored())['archived_memory'];

    await expectLater(
      store.correct(old, 'Toma água'),
      throwsA(isA<UserMemoryChangedException>()),
    );
    await expectLater(
      store.forget(old),
      throwsA(isA<UserMemoryChangedException>()),
    );
    expect((await stored())['archived_memory'], before);
  });

  group('when the profile is rewritten', () {
    setUp(() async {
      await seed({'archived_memory': profile, 'recent_buffer': []});
      client.profile = '## Identidade\n- **Cidade:** Olinda\n- Toma café\n'
          '- Tem um gato';
      await agent(threshold: 1).appendMemories(
        ['Mudou para Olinda', 'Tem um gato'],
        sources: ['2026/01/20.md#ts_5', '2026/01/21.md#ts_1'],
      );
    });

    test('the old, the new and the reason wait for a choice', () async {
      final memory = await read();
      expect(memory.recent, isEmpty);
      final update = memory.update!;
      expect(update.before, ['Cidade: Recife', 'Fotografia']);
      expect(update.after, ['Cidade: Olinda', 'Tem um gato']);
      expect(update.because, ['Mudou para Olinda', 'Tem um gato']);
    });

    test('a line kept word for word keeps its record', () async {
      final byText = {
        for (final entry in (await read()).profile) entry.text: entry,
      };
      expect(byText['Tem um gato']!.sourceRecordId, '2026/01/21.md#ts_1');
      expect(byText['Cidade: Olinda']!.sourceRecordId, isNull);
    });

    test('keeping the new one only closes the review', () async {
      final before = (await stored())['archived_memory'];
      await store.resolveUpdate(keepNew: true);
      expect((await read()).update, isNull);
      expect((await stored())['archived_memory'], before);
    });

    test('going back restores the old and loses nothing learned', () async {
      await store.resolveUpdate(keepNew: false);
      final memory = await read();
      expect(memory.update, isNull);
      expect(texts(memory.profile), [
        'Cidade: Recife',
        'Toma café',
        'Fotografia',
        'Mudou para Olinda',
        'Tem um gato',
      ]);
      expect(memory.profile[3].sourceRecordId, '2026/01/20.md#ts_5');
    });

    test('an update not looked at yet keeps the oldest profile', () async {
      client.profile = '## Identidade\n- Mora em Olinda';
      await agent(threshold: 1).appendMemories(['A', 'B']);
      final update = (await read()).update!;
      expect(update.before, ['Cidade: Recife', 'Toma café', 'Fotografia']);
      expect(update.because, hasLength(4));
    });

    test('forgetting leaves no copy in the review', () async {
      final entry = (await read())
          .profile
          .singleWhere((entry) => entry.text == 'Tem um gato');
      await store.forget(entry);
      expect(await file.readAsString(), isNot(contains('Tem um gato')));
    });
  });

  test('a new summary cannot drop what the person wrote', () async {
    await seed({'archived_memory': profile, 'recent_buffer': []});
    await store.correct((await read()).profile[1], 'Não toma café');
    client.profile = '## Identidade\n- Mora no Recife';
    await agent(threshold: 1).appendMemories(['A', 'B']);

    expect(client.prompt, contains('- Não toma café'));
    final last = (await read()).profile.last;
    expect(last.text, 'Não toma café');
    expect(last.declared, isTrue);
  });

  test('the memory tool stores only records it was given', () async {
    Future<void> run(Set<String> ids, List<String> said) async {
      final tool =
          agent().buildMemoryManagementTools(sourceFactIds: ids).single;
      await Function.apply(tool.executable!, [
        ['Um', 'Dois'],
        said,
      ]);
    }

    await run({'a', 'b'}, ['b', 'inventado']);
    await run({'a', 'b'}, ['a']); // Cannot be matched to two memories.
    expect(
      [
        for (final entry in (await read()).recent.reversed) entry.sourceRecordId
      ],
      ['b', null, null, null],
    );
  });

  test('without records the tool asks for memories only', () {
    final tool = agent().buildMemoryManagementTools().single;
    expect((tool.parameters['properties'] as Map).keys, ['memories']);
  });

  group('adding a declared memory', () {
    test('persists a trimmed declared entry with sequential id and UTC time',
        () async {
      await store.add('  Prefers   dark\nmode  ');
      await store.add('Allergic to peanuts');

      final raw = await stored();
      expect(raw['next_mem_id'], 103);
      final buffer =
          (raw['recent_buffer'] as List).cast<Map<String, dynamic>>();
      expect(buffer, hasLength(2));
      expect(buffer[0]['memory_id'], 'mem_101');
      expect(buffer[0]['content'], 'Prefers dark mode');
      expect(buffer[0]['declared'], isTrue);
      expect(buffer[0]['created_at'], endsWith('Z'));
      expect(DateTime.parse(buffer[0]['created_at'] as String).isUtc, isTrue);
      expect(buffer[1]['memory_id'], 'mem_102');
      expect(buffer[1]['content'], 'Allergic to peanuts');
      expect(buffer[1]['declared'], isTrue);

      final memory = await read();
      expect(
          texts(memory.recent), ['Allergic to peanuts', 'Prefers dark mode']);
      expect(memory.recent.every((e) => e.declared), isTrue);
    });

    test('rejects whitespace-only input without writing memory.json', () async {
      expect(await file.exists(), isFalse);
      await store.add('   \n\t  ');
      expect(await file.exists(), isFalse);

      await seed({'archived_memory': profile, 'recent_buffer': []});
      final before = await file.readAsString();
      await store.add('   ');
      expect(await file.readAsString(), before);
    });

    test('survives profile summarization even when the summary drops it',
        () async {
      await seed({'archived_memory': profile, 'recent_buffer': []});
      await store.add('Prefere reuniões pela manhã');
      client.profile = '## Identidade\n- Mora no Recife';

      await agent(threshold: 1).appendMemories(['Mora no Recife']);

      final memory = await read();
      expect(memory.recent, isEmpty);
      final kept = memory.profile
          .singleWhere((e) => e.text == 'Prefere reuniões pela manhã');
      expect(kept.declared, isTrue);
    });
  });
}
