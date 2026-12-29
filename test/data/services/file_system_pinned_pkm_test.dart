import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late FileSystemService fs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_pinned_pkm_');
    await FileSystemService.init(tempDir.path);
    fs = FileSystemService.instance;
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> createPkmFile(String userId, String relPath,
      {String content = '# Note'}) async {
    final full = p.join(
      fs.getPkmPath(userId),
      p.joinAll(relPath.split('/')),
    );
    final file = File(full);
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
    return file;
  }

  test('persists pinned and unpinned documents per account', () async {
    await createPkmFile('user_a', 'Projects/alpha.md');
    await createPkmFile('user_a', 'Resources/beta.md');
    await createPkmFile('user_b', 'Projects/alpha.md');

    await fs.setPkmFilePinned('user_a', 'Projects/alpha.md', pinned: true);
    await fs.setPkmFilePinned('user_a', r'Resources\beta.md', pinned: true);

    expect(
      await fs.readPinnedPkmFilePaths('user_a'),
      ['Resources/beta.md', 'Projects/alpha.md'],
    );
    // Account isolation: user_b has no pinned files.
    expect(await fs.readPinnedPkmFilePaths('user_b'), isEmpty);

    final pinnedMeta = await fs.getPinnedPkmFiles('user_a');
    expect(
      pinnedMeta.map((item) => item['path']),
      ['Resources/beta.md', 'Projects/alpha.md'],
    );
    expect(pinnedMeta.first['name'], 'beta.md');

    await fs.setPkmFilePinned('user_a', 'Resources/beta.md', pinned: false);
    expect(await fs.readPinnedPkmFilePaths('user_a'), ['Projects/alpha.md']);
  });

  test('prunes moved, removed, duplicate, and invalid paths safely', () async {
    final kept = await createPkmFile('user_a', 'Areas/kept.md');
    final moved = await createPkmFile('user_a', 'Areas/old.md');

    await fs.setPkmFilePinned('user_a', 'Areas/kept.md', pinned: true);
    await fs.setPkmFilePinned('user_a', 'Areas/old.md', pinned: true);

    // Simulate file removal / move.
    await moved.delete();

    // Inject traversal and duplicate entries directly into disk JSON.
    final configFile = File(fs.getPinnedPkmFilesPath('user_a'));
    await configFile.writeAsString(
      jsonEncode([
        'Areas/old.md',
        '../secret.md',
        'Areas/kept.md',
        'Areas/kept.md',
        42,
      ]),
    );

    expect(await kept.exists(), isTrue);
    final paths = await fs.readPinnedPkmFilePaths('user_a');
    expect(paths, ['Areas/kept.md']);

    // Verify stale entries were also pruned from the persisted JSON file.
    final persisted = jsonDecode(await configFile.readAsString()) as List;
    expect(persisted, ['Areas/kept.md']);
  });

  test('ignores corrupted JSON and rejects path traversal on pin', () async {
    await createPkmFile('user_a', 'Notes/ok.md');
    final configFile = File(fs.getPinnedPkmFilesPath('user_a'));
    await configFile.parent.create(recursive: true);
    await configFile.writeAsString('{not valid json');

    expect(await fs.readPinnedPkmFilePaths('user_a'), isEmpty);

    await fs.setPkmFilePinned('user_a', '../outside.md', pinned: true);
    expect(await fs.readPinnedPkmFilePaths('user_a'), isEmpty);

    await fs.setPkmFilePinned('user_a', 'Notes/missing.md', pinned: true);
    expect(await fs.readPinnedPkmFilePaths('user_a'), isEmpty);
  });
}
