import 'package:memex/domain/models/todo_item.dart';

/// What the empty conversation can offer about the person's own day. Picked by
/// local rules only: opening the chat never calls the model.
enum ChatStarter { overdueTasks, planToday, reviewWeek, dayInRecords }

/// Up to three starters, the most urgent first. With nothing to talk about yet
/// the list is empty and only the question stays on screen.
List<ChatStarter> chatStartersFor({
  required List<TodoItem> todos,
  required bool hasRecordToday,
  required bool hasRecords,
  required DateTime now,
}) {
  final today = '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
  final open = [
    for (final todo in todos)
      if (!todo.done && todo.deletedAt == null) todo,
  ];
  return [
    if (open.any((t) => t.dueDate != null && t.dueDate!.compareTo(today) < 0))
      ChatStarter.overdueTasks,
    if (open.isNotEmpty) ChatStarter.planToday,
    if (hasRecordToday) ChatStarter.dayInRecords,
    if (hasRecords) ChatStarter.reviewWeek,
  ].take(3).toList();
}
