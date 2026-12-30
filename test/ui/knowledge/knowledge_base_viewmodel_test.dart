import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/knowledge/view_models/knowledge_base_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  test('loads guide candidates from the existing Resources listing', () async {
    final router = _FakeRouter();
    final viewModel = KnowledgeBaseViewModel(router: router);
    addTearDown(viewModel.dispose);

    await viewModel.fetchData();

    expect(router.listedPaths, [null, 'Resources']);
    expect(viewModel.resourcesFiles.single['path'], 'Resources/Guia.md');
  });

  test('uses countLumenNotes instead of fetchLumenNotes in fetchData',
      () async {
    final router = _FakeRouter(lumenCountResult: const Ok(7));
    final viewModel = KnowledgeBaseViewModel(router: router);
    addTearDown(viewModel.dispose);

    await viewModel.fetchData();

    expect(router.countLumenNotesCalls, 1);
    expect(router.fetchLumenNotesCalls, 0);
    expect(viewModel.lumenNotesCount, 7);
  });

  test('falls back to 0 when countLumenNotes fails', () async {
    final router = _FakeRouter(
      lumenCountResult: Error(StateError('disk error')),
    );
    final viewModel = KnowledgeBaseViewModel(router: router);
    addTearDown(viewModel.dispose);

    await viewModel.fetchData();

    expect(router.countLumenNotesCalls, 1);
    expect(viewModel.lumenNotesCount, 0);
  });

  test('loads pinned files and toggles pin state', () async {
    final router = _FakeRouter(
      initialPinned: [
        {
          'name': 'Pinned.md',
          'path': 'Projects/Pinned.md',
          'is_directory': false,
        },
      ],
    );
    final viewModel = KnowledgeBaseViewModel(router: router);
    addTearDown(viewModel.dispose);

    await viewModel.fetchData();
    expect(viewModel.isPinned('Projects/Pinned.md'), isTrue);
    expect(viewModel.isPinned(r'Projects\Pinned.md'), isTrue);

    final target = {
      'name': 'Note.md',
      'path': 'Resources/Note.md',
      'is_directory': false,
    };
    await viewModel.togglePin(target);
    expect(viewModel.isPinned('Resources/Note.md'), isTrue);
    expect(viewModel.pinnedFiles.first['path'], 'Resources/Note.md');

    await viewModel.togglePin(target);
    expect(viewModel.isPinned('Resources/Note.md'), isFalse);
    expect(viewModel.pinnedFiles.map((f) => f['path']), ['Projects/Pinned.md']);
  });

  test('normalizePkmFileKey normalizes separators and leading dot-slash', () {
    expect(
        normalizePkmFileKey(r' ./Projects\Roadmap.md '), 'Projects/Roadmap.md');
    expect(normalizePkmFileKey('././Areas/Health.md'), 'Areas/Health.md');
  });

  test('refreshPinnedFiles updates pinnedFiles without clearing other data',
      () async {
    final router = _FakeRouter();
    final viewModel = KnowledgeBaseViewModel(router: router);
    addTearDown(viewModel.dispose);

    await viewModel.fetchData();
    expect(viewModel.pinnedFiles, isEmpty);

    await router.setPkmFilePinned('Resources/Guia.md', pinned: true);
    await viewModel.refreshPinnedFiles();

    expect(viewModel.pinnedFiles.map((f) => f['path']), ['Resources/Guia.md']);
    expect(viewModel.resourcesFiles.single['path'], 'Resources/Guia.md');
  });
}

class _FakeRouter implements MemexRouter {
  _FakeRouter({
    this.lumenCountResult = const Ok(0),
    List<Map<String, dynamic>>? initialPinned,
  }) : pinned = List<Map<String, dynamic>>.from(initialPinned ?? const []);

  final Result<int> lumenCountResult;
  int countLumenNotesCalls = 0;
  int fetchLumenNotesCalls = 0;
  final List<Map<String, dynamic>> pinned;
  final listedPaths = <String?>[];

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<Map<String, dynamic>>> listPkmDirectory({String? path}) async {
    listedPaths.add(path);
    return Ok({
      'items': path == null
          ? [
              {'name': 'Resources', 'path': 'Resources', 'is_directory': true},
            ]
          : [
              {
                'name': 'Guia.md',
                'path': 'Resources/Guia.md',
                'is_directory': false,
              },
            ],
    });
  }

  @override
  Future<Result<Map<String, int>>> countPkmItems(List<String> paths) async =>
      const Ok({});

  @override
  Future<Result<List<Map<String, dynamic>>>> getRecentPkmFiles({
    int limit = 10,
  }) async =>
      const Ok([]);

  @override
  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async =>
      Ok(List<Map<String, dynamic>>.from(pinned));

  @override
  Future<Result<List<String>>> setPkmFilePinned(
    String relativePath, {
    required bool pinned,
  }) async {
    if (pinned) {
      this.pinned.removeWhere((item) => item['path'] == relativePath);
      this.pinned.insert(0, {
        'name': relativePath.split('/').last,
        'path': relativePath,
        'is_directory': false,
      });
    } else {
      this.pinned.removeWhere((item) => item['path'] == relativePath);
    }
    return Ok(this.pinned.map((item) => item['path'] as String).toList());
  }

  @override
  Future<Result<int>> countLumenNotes() async {
    countLumenNotesCalls++;
    return lumenCountResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #fetchLumenNotes) {
      fetchLumenNotesCalls++;
    }
    return super.noSuchMethod(invocation);
  }
}
