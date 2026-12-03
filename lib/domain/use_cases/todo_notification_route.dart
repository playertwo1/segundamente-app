import 'package:memex/domain/models/todo_item.dart';

enum TodoNotificationSource {
  alarm,
  activeAssistant,
}

enum TodoNotificationActionKind {
  openTask,
  editTask,
  completeTask,
  snoozeAlarm,
  openAssistant,
}

/// Typed routing intent parsed from a Todo or Active Assistant notification
/// payload and its optional Android action button ID.
class TodoNotificationIntent {
  const TodoNotificationIntent._({
    required this.kind,
    required this.source,
    required this.rawPayload,
    this.taskId,
  });

  const TodoNotificationIntent.openTask(
    String id, {
    required TodoNotificationSource source,
    required String rawPayload,
  }) : this._(
          kind: TodoNotificationActionKind.openTask,
          source: source,
          rawPayload: rawPayload,
          taskId: id,
        );

  const TodoNotificationIntent.editTask(
    String id, {
    required TodoNotificationSource source,
    required String rawPayload,
  }) : this._(
          kind: TodoNotificationActionKind.editTask,
          source: source,
          rawPayload: rawPayload,
          taskId: id,
        );

  const TodoNotificationIntent.completeTask(
    String id, {
    required TodoNotificationSource source,
    required String rawPayload,
  }) : this._(
          kind: TodoNotificationActionKind.completeTask,
          source: source,
          rawPayload: rawPayload,
          taskId: id,
        );

  const TodoNotificationIntent.snoozeAlarm(
    String id, {
    required String rawPayload,
  }) : this._(
          kind: TodoNotificationActionKind.snoozeAlarm,
          source: TodoNotificationSource.alarm,
          rawPayload: rawPayload,
          taskId: id,
        );

  const TodoNotificationIntent.openAssistant(String rawPayload)
      : this._(
          kind: TodoNotificationActionKind.openAssistant,
          source: TodoNotificationSource.activeAssistant,
          rawPayload: rawPayload,
        );

  final TodoNotificationActionKind kind;
  final TodoNotificationSource source;
  final String rawPayload;
  final String? taskId;

  bool get opensTodoScreen =>
      kind == TodoNotificationActionKind.openTask ||
      kind == TodoNotificationActionKind.editTask ||
      kind == TodoNotificationActionKind.openAssistant;
}

/// Parses Todo alarm (`todoAlarm:`) and Active Assistant (`aa:`) notification
/// responses into a typed intent.
///
/// Summaries (`aa:briefing:`, `aa:assistant`) and persona suggestions
/// (`aa:suggestion:`) never map to completion or snooze actions.
TodoNotificationIntent? parseTodoNotificationIntent({
  required String? payload,
  String? actionId,
}) {
  if (payload == null || payload.isEmpty) return null;

  const alarmPrefix = 'todoAlarm:';
  if (payload.startsWith(alarmPrefix)) {
    final id = payload.substring(alarmPrefix.length);
    return switch (actionId) {
      null || 'open' => TodoNotificationIntent.openTask(
          id,
          source: TodoNotificationSource.alarm,
          rawPayload: payload,
        ),
      'edit' => TodoNotificationIntent.editTask(
          id,
          source: TodoNotificationSource.alarm,
          rawPayload: payload,
        ),
      'complete' => id.isEmpty
          ? null
          : TodoNotificationIntent.completeTask(
              id,
              source: TodoNotificationSource.alarm,
              rawPayload: payload,
            ),
      'snooze' => id.isEmpty
          ? null
          : TodoNotificationIntent.snoozeAlarm(id, rawPayload: payload),
      _ => null,
    };
  }

  const aaTaskPrefix = 'aa:task:';
  if (payload.startsWith(aaTaskPrefix)) {
    final id = payload.substring(aaTaskPrefix.length);
    if (id.isEmpty) {
      return switch (actionId) {
        null || 'open' || 'edit' => TodoNotificationIntent.openAssistant(payload),
        _ => null,
      };
    }
    return switch (actionId) {
      null || 'open' => TodoNotificationIntent.openTask(
          id,
          source: TodoNotificationSource.activeAssistant,
          rawPayload: payload,
        ),
      'edit' => TodoNotificationIntent.editTask(
          id,
          source: TodoNotificationSource.activeAssistant,
          rawPayload: payload,
        ),
      'complete' => TodoNotificationIntent.completeTask(
          id,
          source: TodoNotificationSource.activeAssistant,
          rawPayload: payload,
        ),
      _ => null,
    };
  }

  if (payload.startsWith('aa:')) {
    // Summaries, groups, and persona suggestions never complete a task.
    return switch (actionId) {
      null || 'open' => TodoNotificationIntent.openAssistant(payload),
      _ => null,
    };
  }

  return null;
}

enum TodoNotificationTaskStatus {
  open,
  alreadyCompleted,
  missing,
  loadFailed,
}

class TodoNotificationTaskResolution {
  const TodoNotificationTaskResolution._({
    required this.status,
    this.item,
  });

  const TodoNotificationTaskResolution.open(TodoItem item)
      : this._(status: TodoNotificationTaskStatus.open, item: item);

  const TodoNotificationTaskResolution.alreadyCompleted(TodoItem item)
      : this._(
          status: TodoNotificationTaskStatus.alreadyCompleted,
          item: item,
        );

  const TodoNotificationTaskResolution.missing()
      : this._(status: TodoNotificationTaskStatus.missing);

  const TodoNotificationTaskResolution.loadFailed()
      : this._(status: TodoNotificationTaskStatus.loadFailed);

  final TodoNotificationTaskStatus status;
  final TodoItem? item;
}

/// Resolves a task strictly by [taskId] from [items] after loading.
///
/// Never matches by title, position, active tab, or priority filter, and never
/// substitutes another task when the target is missing, tombstoned, or done.
TodoNotificationTaskResolution resolveTodoNotificationTask({
  required String taskId,
  required Iterable<TodoItem> items,
  String? loadError,
}) {
  if (taskId.isEmpty) {
    return const TodoNotificationTaskResolution.missing();
  }
  for (final item in items) {
    if (item.id == taskId) {
      if (item.isTombstoned) {
        return const TodoNotificationTaskResolution.missing();
      }
      if (item.done) {
        return TodoNotificationTaskResolution.alreadyCompleted(item);
      }
      return TodoNotificationTaskResolution.open(item);
    }
  }
  if (loadError != null) {
    return const TodoNotificationTaskResolution.loadFailed();
  }
  return const TodoNotificationTaskResolution.missing();
}
