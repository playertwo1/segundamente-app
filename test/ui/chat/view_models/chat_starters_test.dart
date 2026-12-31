import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/ui/chat/view_models/chat_starters.dart';

void main() {
  final now = DateTime(2026, 3, 5, 14);
  TodoItem todo({String? due, bool done = false, String? deletedAt}) =>
      TodoItem(
        id: '$due$done$deletedAt',
        text: 'Task',
        due: '',
        dueDate: due,
        done: done,
        createdAt: '2026-01-01T00:00:00Z',
        deletedAt: deletedAt,
      );
  List<ChatStarter> starters(
    List<TodoItem> todos, {
    bool today = false,
    bool records = false,
  }) =>
      chatStartersFor(
        todos: todos,
        hasRecordToday: today,
        hasRecords: records,
        now: now,
      );

  test('nothing about the day, nothing to offer', () {
    expect(starters([]), isEmpty);
    expect(
      starters([
        todo(due: '2026-03-01', done: true),
        todo(due: '2026-03-01', deletedAt: '2026-03-02T00:00:00Z'),
      ]),
      isEmpty,
    );
  });

  test('a task due today is open but not overdue', () {
    expect(starters([todo(due: '2026-03-05')]), [ChatStarter.planToday]);
    expect(
      starters([todo(due: '2026-03-04')]),
      [ChatStarter.overdueTasks, ChatStarter.planToday],
    );
  });

  test('offers at most three', () {
    expect(starters([todo(due: '2025-12-31')], today: true, records: true), [
      ChatStarter.overdueTasks,
      ChatStarter.planToday,
      ChatStarter.dayInRecords,
    ]);
  });
}
