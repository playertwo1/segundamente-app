import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/memory_review/view_models/memory_review_viewmodel.dart';

MemoryReviewViewModel make(InMemoryMemoryReviewStore store) =>
    MemoryReviewViewModel(store: store, scopes: sampleMemoryScopes);

Future<MemoryReviewViewModel> loaded(InMemoryMemoryReviewStore store) async {
  final vm = make(store);
  await vm.load();
  return vm;
}

InMemoryMemoryReviewStore freshStore() =>
    InMemoryMemoryReviewStore(sampleMemoryReviewItems());

List<String> idsFor(MemoryReviewViewModel vm, String? persona) =>
    vm.itemsFor(persona).map((i) => i.id).toList();

void main() {
  test('items are grouped by scope, declared first', () async {
    final vm = await loaded(freshStore());
    expect(idsFor(vm, null).first, 'd1');
    expect(idsFor(vm, null), containsAll(['d1', 's1', 's2', 's3']));
    expect(idsFor(vm, 'aria'), ['d2']);
    expect(idsFor(vm, 'theo'), ['s4']);
  });

  test('a declared preference still wins after a restart', () async {
    final store = freshStore();
    var vm = await loaded(store);
    expect(vm.contextFor(null).active.map((i) => i.id), contains('d1'));
    expect(vm.contextFor(null).active.map((i) => i.id), isNot(contains('s1')));
    vm = await loaded(store); // "restart": a new view model over the same store
    expect(vm.contextFor(null).active.map((i) => i.id), contains('d1'));
    expect(vm.contextFor(null).active.map((i) => i.id), isNot(contains('s1')));
    expect(vm.contextFor(null).divergences.single.suggested.id, 's1');
  });

  test('accepting is the only way a suggestion becomes declared', () async {
    final vm = await loaded(freshStore());
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 's2').isDeclared, isFalse);
    await vm.accept('s2');
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 's2').isDeclared, isTrue);
  });

  test('a suggestion without evidence is shown but never usable', () async {
    final vm = await loaded(freshStore());
    final s3 = vm.itemsFor(null).firstWhere((i) => i.id == 's3');
    expect(vm.isUsable(s3), isFalse);
    expect(vm.contextFor(null).active.map((i) => i.id), isNot(contains('s3')));
  });

  test('a discarded item does not come back after reopening', () async {
    final store = freshStore();
    var vm = await loaded(store);
    await vm.discard('s2');
    expect(idsFor(vm, null), isNot(contains('s2')));
    vm = await loaded(store);
    expect(idsFor(vm, null), isNot(contains('s2')));
    expect(vm.contextFor(null).active.map((i) => i.id), isNot(contains('s2')));
  });

  test('revoking a declared item is reversible', () async {
    final store = freshStore();
    final vm = await loaded(store);
    await vm.discard('d1');
    expect(idsFor(vm, null), isNot(contains('d1')));
    expect(vm.canUndo, isTrue);
    await vm.undo();
    expect(idsFor(vm, null), contains('d1'));
    expect((await loaded(store)).itemsFor(null).map((i) => i.id), contains('d1'));
  });

  test('editing changes only a declared item and rejects empty text', () async {
    final vm = await loaded(freshStore());
    await vm.edit('d1', '  Prefer very short answers.  ');
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 'd1').text,
        'Prefer very short answers.');
    await vm.edit('d1', '   ');
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 'd1').text,
        'Prefer very short answers.');
    await vm.edit('s2', 'rewritten');
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 's2').text,
        'Usually plans the week on Sunday evening.');
  });

  test('using a suggestion instead replaces the declared item in one undo', () async {
    final vm = await loaded(freshStore());
    await vm.useSuggestionInstead('s1');
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 's1').isDeclared, isTrue);
    expect(idsFor(vm, null), isNot(contains('d1')));
    expect(vm.contextFor(null).divergences, isEmpty);
    await vm.undo();
    expect(idsFor(vm, null), contains('d1'));
    expect(vm.itemsFor(null).firstWhere((i) => i.id == 's1').isDeclared, isFalse);
  });

  test('removing a source makes its suggestions unusable, not deleted', () async {
    final vm = await loaded(freshStore());
    expect(vm.contextFor(null).active.map((i) => i.id), contains('s2'));
    await vm.removeSource('todo:sample-2');
    final s2 = vm.itemsFor(null).firstWhere((i) => i.id == 's2');
    expect(s2.sourceAuthorized, isFalse);
    expect(vm.contextFor(null).active.map((i) => i.id), isNot(contains('s2')));
  });
}
