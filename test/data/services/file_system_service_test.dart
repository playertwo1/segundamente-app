import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'recent-pkm-test-user';
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  late Directory tempDir;
  late String pkmPath;

  Future<File> writePkmFile(
    String relativePath,
    String content, {
    DateTime? modified,
  }) async {
    final file = File(p.join(pkmPath, relativePath));
    await file.create(recursive: true);
    await file.writeAsString(content);
    if (modified != null) {
      file.setLastModifiedSync(modified);
    }
    return file;
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_recent_pkm_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });
    await FileSystemService.init(tempDir.path);
    pkmPath = FileSystemService.instance.getPkmPath(userId);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('FileSystemService.getRecentPkmFiles', () {
    test('returns empty list when PKM directory does not exist', () async {
      final result = await FileSystemService.instance.getRecentPkmFiles(userId);
      expect(result, isEmpty);
    });

    test('returns empty list when PKM directory is empty', () async {
      await Directory(pkmPath).create(recursive: true);

      final result = await FileSystemService.instance.getRecentPkmFiles(userId);
      expect(result, isEmpty);
    });

    test('returns empty list when limit is zero or negative', () async {
      await writePkmFile('note.md', '# Hello');

      expect(
        await FileSystemService.instance.getRecentPkmFiles(userId, limit: 0),
        isEmpty,
      );
      expect(
        await FileSystemService.instance.getRecentPkmFiles(userId, limit: -5),
        isEmpty,
      );
    });

    test(
      'excludes hidden dotfiles, hidden directories, non-markdown files, and symlinks',
      () async {
        final visibleFile = await writePkmFile(
          'Projects/visible.md',
          '# Visible',
          modified: DateTime.utc(2026, 6, 1, 12, 0),
        );
        await writePkmFile(
          'Projects/UPPER.MD',
          '# Uppercase ext',
          modified: DateTime.utc(2026, 6, 1, 11, 0),
        );
        await writePkmFile('.hidden.md', '# Hidden root file');
        await writePkmFile('Projects/.secret.md', '# Hidden nested file');
        await writePkmFile('.obsidian/workspace.md', '# Inside hidden dir');
        await writePkmFile('Projects/.archive/old.md', '# Nested hidden dir');
        await writePkmFile('Projects/notes.txt', 'Plain text');
        await writePkmFile('Projects/meta.json', '{}');
        await writePkmFile('Projects/image.png', 'png-bytes');
        await writePkmFile('Projects/no_extension', 'no ext');

        final linkPath = p.join(pkmPath, 'Projects', 'linked.md');
        await Link(linkPath).create(visibleFile.path);

        final result =
            await FileSystemService.instance.getRecentPkmFiles(userId);

        expect(result.map((e) => e['path']).toList(), [
          p.join('Projects', 'visible.md'),
          p.join('Projects', 'UPPER.MD'),
        ]);
      },
    );

    test('names the newest record cited in the file', () async {
      await writePkmFile(
        'cited.md',
        'A <!-- fact_id: 2026/01/20.md#ts_9 -->\n'
            'B <!-- fact_id: 2026/01/20.md#ts_10 -->\n'
            'C <!-- fact_id: 2025/12/31.md#ts_50 -->',
      );
      await writePkmFile('plain.md', 'No record here');

      final result = await FileSystemService.instance.getRecentPkmFiles(userId);
      final byName = {for (final file in result) file['name']: file};
      expect(byName['cited.md']!['latest_fact_id'], '2026/01/20.md#ts_10');
      expect(byName['plain.md']!.containsKey('latest_fact_id'), isFalse);
    });

    test(
      'orders results by modified descending, applies limit, and preserves schema',
      () async {
        final t1 = DateTime.utc(2026, 1, 1, 10, 0);
        final t2 = DateTime.utc(2026, 2, 1, 10, 0);
        final t3 = DateTime.utc(2026, 3, 1, 10, 0);
        final t4 = DateTime.utc(2026, 4, 1, 10, 0);

        await writePkmFile('oldest.md', 'a', modified: t1);
        await writePkmFile('Areas/middle.md', 'bb', modified: t2);
        await writePkmFile('Projects/Sub/newer.md', 'ccc', modified: t3);
        final newest = await writePkmFile(
          'Resources/newest.md',
          'dddd',
          modified: t4,
        );

        final result = await FileSystemService.instance
            .getRecentPkmFiles(userId, limit: 2);

        expect(result, hasLength(2));
        expect(result[0], {
          'name': 'newest.md',
          'path': p.join('Resources', 'newest.md'),
          'modified': newest.statSync().modified.millisecondsSinceEpoch,
          'size': 4,
          'isAiGenerated': false,
        });
        expect(result[1]['name'], 'newer.md');
        expect(result[1]['path'], p.join('Projects', 'Sub', 'newer.md'));
        expect(result[1]['size'], 3);
        expect(result[1]['isAiGenerated'], isFalse);
        expect(
          result[0]['modified'] as int,
          greaterThan(result[1]['modified'] as int),
        );
      },
    );
  });
}
