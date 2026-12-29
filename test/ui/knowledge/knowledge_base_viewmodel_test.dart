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
}

class _FakeRouter implements MemexRouter {
  _FakeRouter({this.lumenCountResult = const Ok(0)});

  final Result<int> lumenCountResult;
  int countLumenNotesCalls = 0;
  int fetchLumenNotesCalls = 0;

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  final listedPaths = <String?>[];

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
