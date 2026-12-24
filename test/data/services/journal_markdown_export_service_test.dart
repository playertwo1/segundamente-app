import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/journal_markdown_export_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaml/yaml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late FileSystemService fs;
  const userId = 'markdown-export-user';

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'language': 'pt',
      'openai_api_key': 'sk-secret-must-never-export',
    });
    await UserStorage.initL10n();
    await UserStorage.saveUser(userId);

    tempDir = await Directory.systemTemp.createTemp('memex_md_export_');
    fs = FileSystemService.detached(dataRoot: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> writeFile(String relativeToWorkspace, String content) async {
    final fullPath = p.join(fs.getWorkspacePath(userId), relativeToWorkspace);
    final file = File(fullPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  Future<void> writeBytes(String relativeToWorkspace, List<int> bytes) async {
    final fullPath = p.join(fs.getWorkspacePath(userId), relativeToWorkspace);
    final file = File(fullPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  test(
    'exports entries, knowledge notes, and referenced assets with YAML frontmatter and Portuguese diacritics',
    () async {
      await writeFile(
        'Cards/2026/05/15_ts_1.yaml',
        '''
fact_id: "2026/05/15.md#ts_1"
timestamp: 1778855400
status: "completed"
title: "Café da manhã em São Paulo"
address: "Padaria Coração, São Paulo"
tags:
  - "café"
  - "memória"
  - "ação"
fact: |
  Anotação matinal com pão de queijo e reflexão sobre atenção.
  ![Foto da mesa](fs://foto_cafe.jpg)
assets:
  - "![image](fs://foto_cafe.jpg)"
  - "[audio](fs://nota_voz.m4a)"
ui_configs: []
''',
      );

      // Deleted card must not be exported.
      await writeFile(
        'Cards/2026/05/15_ts_2.yaml',
        '''
fact_id: "2026/05/15.md#ts_2"
timestamp: 1778859000
status: "completed"
title: "Entrada removida"
deleted: true
fact: "Não deve aparecer no arquivo."
tags: []
ui_configs: []
''',
      );

      // Nested PKM knowledge note referencing an asset.
      await writeFile(
        'PKM/Projetos/plano_acao.md',
        '''
# Plano de Ação

Revisão de metas em São Paulo com referência visual: ![Esquema](fs://diagrama.png)
''',
      );

      // Top-level PKM knowledge note.
      await writeFile(
        'PKM/resumo.md',
        '''
# Resumo

Imagem reutilizada: ![Café](fs://foto_cafe.jpg)
''',
      );

      // Hidden PKM file must be ignored.
      await writeFile('PKM/.hidden_note.md', 'segredo oculto');

      // Media assets: 3 referenced, 1 unreferenced.
      await writeBytes('Facts/assets/foto_cafe.jpg', [0xFF, 0xD8, 0xFF, 0xE0]);
      await writeBytes('Facts/assets/nota_voz.m4a', [0x00, 0x00, 0x00, 0x20]);
      await writeBytes('Facts/assets/diagrama.png', [0x89, 0x50, 0x4E, 0x47]);
      await writeBytes('Facts/assets/nao_usado.jpg', [0x01, 0x02, 0x03]);

      // Internal/sensitive workspace files that must be excluded.
      await writeFile('_System/secrets.json', '{"apiKey":"sk-top-secret"}');
      await writeFile('_UserSettings/config.yaml', 'token: secret-token');
      await writeFile('ChatSessions/session1.jsonl', '{"role":"user"}');
      await writeFile('Backups/old.memex', 'binary-backup');
      await File(p.join(tempDir.path, 'memex_local_$userId.sqlite'))
          .writeAsBytes([1, 2, 3, 4]);

      final outputDir = Directory(p.join(tempDir.path, 'exports'));
      final stages = <JournalMarkdownExportProgressStage>[];
      final result = await JournalMarkdownExportService.exportArchive(
        userId: userId,
        fileSystemService: fs,
        outputDirectory: outputDir.path,
        exportedAt: DateTime(2026, 5, 16, 9, 30, 0),
        onProgress: stages.add,
      );

      expect(
        stages,
        [
          JournalMarkdownExportProgressStage.scanningEntries,
          JournalMarkdownExportProgressStage.scanningKnowledge,
          JournalMarkdownExportProgressStage.packingArchive,
        ],
      );
      expect(result.entryCount, 1);
      expect(result.knowledgeCount, 2);
      expect(result.assetCount, 3);
      expect(result.sizeBytes, greaterThan(0));
      expect(
        p.basename(result.archivePath),
        'segunda_mente_markdown_2026-05-16T09-30-00.zip',
      );

      final archive = ZipDecoder().decodeBytes(
        await File(result.archivePath).readAsBytes(),
      );
      final fileNames = archive.files.map((f) => f.name).toSet();

      expect(
        fileNames,
        unorderedEquals([
          'entries/2026-05-15_ts_1.md',
          'knowledge/Projetos/plano_acao.md',
          'knowledge/resumo.md',
          'assets/foto_cafe.jpg',
          'assets/nota_voz.m4a',
          'assets/diagrama.png',
        ]),
      );

      // Verify no internal/sensitive files or unreferenced assets leaked.
      expect(
        fileNames.any(
          (name) =>
              name.endsWith('.sqlite') ||
              name.contains('settings.json') ||
              name.contains('_System') ||
              name.contains('_UserSettings') ||
              name.contains('ChatSessions') ||
              name.contains('Backups') ||
              name.contains('nao_usado.jpg') ||
              name.contains('.hidden_note.md'),
        ),
        isFalse,
      );

      // Verify entry YAML frontmatter, diacritics, and relative media links.
      final entryFile = archive.files.firstWhere(
        (f) => f.name == 'entries/2026-05-15_ts_1.md',
      );
      final entryMarkdown = utf8.decode(entryFile.content as List<int>);
      final frontmatterMatch = RegExp(
        r'^---\n([\s\S]*?)\n---\n',
      ).firstMatch(entryMarkdown);
      expect(frontmatterMatch, isNotNull);

      final frontmatter = loadYaml(frontmatterMatch!.group(1)!) as YamlMap;
      expect(frontmatter['title'], 'Café da manhã em São Paulo');
      expect(frontmatter['location'], 'Padaria Coração, São Paulo');
      expect(frontmatter['fact_id'], '2026/05/15.md#ts_1');
      expect(
        (frontmatter['tags'] as YamlList).cast<String>(),
        ['café', 'memória', 'ação'],
      );
      expect(DateTime.tryParse(frontmatter['date'] as String), isNotNull);

      expect(entryMarkdown, contains('# Café da manhã em São Paulo'));
      expect(
        entryMarkdown,
        contains(
            'Anotação matinal com pão de queijo e reflexão sobre atenção.'),
      );
      expect(
        entryMarkdown,
        contains('![Foto da mesa](../assets/foto_cafe.jpg)'),
      );
      expect(entryMarkdown, contains('[audio](../assets/nota_voz.m4a)'));
      expect(entryMarkdown, isNot(contains('fs://')));
      // Deduplicated: foto_cafe.jpg already linked in body should appear once.
      expect(
        RegExp(r'\.\./assets/foto_cafe\.jpg').allMatches(entryMarkdown).length,
        1,
      );

      // Verify nested and top-level knowledge notes compute correct relative asset paths.
      final nestedKnowledge = utf8.decode(
        archive.files
            .firstWhere((f) => f.name == 'knowledge/Projetos/plano_acao.md')
            .content as List<int>,
      );
      expect(
        nestedKnowledge,
        contains('![Esquema](../../assets/diagrama.png)'),
      );
      expect(nestedKnowledge, contains('Plano de Ação'));
      expect(nestedKnowledge, isNot(contains('fs://')));

      final rootKnowledge = utf8.decode(
        archive.files.firstWhere((f) => f.name == 'knowledge/resumo.md').content
            as List<int>,
      );
      expect(rootKnowledge, contains('![Café](../assets/foto_cafe.jpg)'));
      expect(rootKnowledge, isNot(contains('fs://')));
    },
  );

  test(
    'throws EmptyJournalExportException and creates no zip when workspace has no entries or notes',
    () async {
      // Only a deleted card exists.
      await writeFile(
        'Cards/2026/05/15_ts_1.yaml',
        '''
fact_id: "2026/05/15.md#ts_1"
timestamp: 1778855400
status: "completed"
deleted: true
fact: "Deleted"
tags: []
ui_configs: []
''',
      );

      final outputDir = Directory(p.join(tempDir.path, 'empty_exports'));

      await expectLater(
        () => JournalMarkdownExportService.exportArchive(
          userId: userId,
          fileSystemService: fs,
          outputDirectory: outputDir.path,
        ),
        throwsA(isA<EmptyJournalExportException>()),
      );

      final files = await outputDir.list().toList();
      expect(files, isEmpty);
    },
  );

  test(
    'skips malformed cards with wrong field types and exports remaining valid entries',
    () async {
      await writeFile(
        'Cards/2026/05/15_ts_valid.yaml',
        '''
fact_id: "2026/05/15.md#ts_valid"
timestamp: 1778855400
status: "completed"
title: "Valid entry"
fact: "Valid body content."
tags:
  - "journal"
ui_configs: []
''',
      );

      // Malformed timestamp (string instead of int)
      await writeFile(
        'Cards/2026/05/15_ts_bad_ts.yaml',
        '''
fact_id: "2026/05/15.md#ts_bad_ts"
timestamp: "not-a-number"
status: "completed"
title: "Corrupt timestamp"
fact: "Should be skipped."
tags: []
ui_configs: []
''',
      );

      // Malformed deleted field (string instead of bool)
      await writeFile(
        'Cards/2026/05/15_ts_bad_deleted.yaml',
        '''
fact_id: "2026/05/15.md#ts_bad_deleted"
timestamp: 1778856000
status: "completed"
deleted: "yes"
title: "Corrupt deleted"
fact: "Should be skipped."
tags: []
ui_configs: []
''',
      );

      final outputDir = Directory(p.join(tempDir.path, 'resilient_exports'));
      final result = await JournalMarkdownExportService.exportArchive(
        userId: userId,
        fileSystemService: fs,
        outputDirectory: outputDir.path,
        exportedAt: DateTime(2026, 5, 16, 10, 0, 0),
      );

      expect(result.entryCount, 1);
      final archive = ZipDecoder().decodeBytes(
        await File(result.archivePath).readAsBytes(),
      );
      final entryFiles =
          archive.files.where((f) => f.name.startsWith('entries/')).toList();
      expect(entryFiles.length, 1);
      final content = utf8.decode(entryFiles.first.content as List<int>);
      expect(content, contains('Valid entry'));
      expect(content, contains('Valid body content.'));
    },
  );
}
