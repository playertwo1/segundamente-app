import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/use_cases/todo_notification_route.dart';
import 'package:memex/utils/result.dart';

enum CompleteTodoStatus {
  completed,
  alreadyCompleted,
  missing,
  loadFailed,
  writeFailed,
}

class CompleteTodoResult {
  const CompleteTodoResult(
    this.status, {
    this.item,
    this.error,
  });

  final CompleteTodoStatus status;
  final TodoItem? item;
  final Object? error;

  bool get succeeded => status == CompleteTodoStatus.completed;
}

/// Shared completion use case used by both the Todo UI and notification
/// actions so recurrence, alarms, offline storage, and sync share one path.
class CompleteTodoTask {
  const CompleteTodoTask({
    required MemexRouter router,
    Future<void> Function(String taskId)? cancelNotice,
  })  : _router = router,
        _cancelNotice = cancelNotice;

  final MemexRouter _router;
  final Future<void> Function(String taskId)? _cancelNotice;

  /// Explicitly marks [item] as done (`done: true`, never toggles).
  Future<CompleteTodoResult> markDone(TodoItem item) async {
    if (item.isTombstoned) {
      return const CompleteTodoResult(CompleteTodoStatus.missing);
    }
    if (item.done) {
      return CompleteTodoResult(
        CompleteTodoStatus.alreadyCompleted,
        item: item,
      );
    }
    final result = await _router.setTodoDone(id: item.id, done: true);
    return result.when(
      onOk: (_) async {
        try {
          await _cancelNotice?.call(item.id);
        } catch (_) {
          // Notification cleanup is best-effort after persistence succeeds.
        }
        return CompleteTodoResult(CompleteTodoStatus.completed, item: item);
      },
      onError: (error, _) => CompleteTodoResult(
        CompleteTodoStatus.writeFailed,
        item: item,
        error: error,
      ),
    );
  }

  /// Loads current tasks, resolves [taskId] strictly by ID, and marks it done.
  ///
  /// Missing, tombstoned, already-completed, or failed-load tasks never write
  /// anything and never cancel the tray notification.
  Future<CompleteTodoResult> completeById(String taskId) async {
    if (taskId.isEmpty) {
      return const CompleteTodoResult(CompleteTodoStatus.missing);
    }
    final loadResult = await _router.loadTodos();
    late final List<TodoItem> items;
    Object? loadError;
    loadResult.when(
      onOk: (loaded) => items = loaded,
      onError: (error, _) {
        loadError = error;
        items = const [];
      },
    );
    if (loadError != null) {
      return CompleteTodoResult(
        CompleteTodoStatus.loadFailed,
        error: loadError,
      );
    }
    final resolution = resolveTodoNotificationTask(
      taskId: taskId,
      items: items,
    );
    return switch (resolution.status) {
      TodoNotificationTaskStatus.open => await markDone(resolution.item!),
      TodoNotificationTaskStatus.alreadyCompleted => CompleteTodoResult(
          CompleteTodoStatus.alreadyCompleted,
          item: resolution.item,
        ),
      TodoNotificationTaskStatus.missing =>
        const CompleteTodoResult(CompleteTodoStatus.missing),
      TodoNotificationTaskStatus.loadFailed =>
        const CompleteTodoResult(CompleteTodoStatus.loadFailed),
    };
  }
}
