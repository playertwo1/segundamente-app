import 'package:flutter/material.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_labels.dart';
import 'package:memex/ui/todo/widgets/todo_task_row.dart';
import 'package:memex/utils/user_storage.dart';

class TodoSearchScreen extends StatefulWidget {
  const TodoSearchScreen({
    super.key,
    required this.viewModel,
    required this.onEdit,
    required this.onDelete,
    required this.onCalendar,
    required this.onOpenSource,
  });

  final TodoViewModel viewModel;
  final Future<void> Function(TodoItem item) onEdit;
  final Future<void> Function(TodoItem item) onDelete;
  final Future<void> Function(TodoItem item) onCalendar;
  final void Function(TodoItem item) onOpenSource;

  @override
  State<TodoSearchScreen> createState() => _TodoSearchScreenState();
}

class _TodoSearchScreenState extends State<TodoSearchScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  TodoPriority? _priorityFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _action(TodoItem item, TodoTaskAction action) async {
    switch (action) {
      case TodoTaskAction.edit:
        await widget.onEdit(item);
      case TodoTaskAction.delete:
        await widget.onDelete(item);
      case TodoTaskAction.calendar:
        await widget.onCalendar(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.todoSearchResultsHeader),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('todo_search_priority_filter'),
            tooltip: l10n.todoFilter,
            icon: Icon(
              Icons.filter_list,
              color: _priorityFilter == null ? null : AppColors.primary,
            ),
            onSelected: (value) => setState(() {
              _priorityFilter = value == 'all'
                  ? null
                  : TodoPriority.values
                      .firstWhere((priority) => priority.name == value);
            }),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'all', child: Text(l10n.todoFilterAll)),
              for (final priority in TodoPriority.values)
                PopupMenuItem(
                  value: priority.name,
                  child: Text(
                    todoPriorityLabel(l10n, priority),
                    style: TextStyle(color: todoPriorityColor(priority)),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final results = widget.viewModel.searchResults(
            _query,
            priority: _priorityFilter,
          );
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  key: const ValueKey('todo_search'),
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.todoSearchHint,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('todo_search_clear'),
                            tooltip: l10n.todoFilterClear,
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              if (_priorityFilter case final priority?)
                Container(
                  key: const ValueKey('todo_search_active_filter_bar'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.filter_list,
                        size: 16,
                        color: todoPriorityColor(priority),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${l10n.todoPriorityLabel}: ${todoPriorityLabel(l10n, priority)}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('todo_search_clear_priority_filter'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(48, 48),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        onPressed: () => setState(() => _priorityFilter = null),
                        child: Text(l10n.todoFilterClear),
                      ),
                    ],
                  ),
                ),
              if (_query.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(l10n.todoSearchResultsCount(results.length)),
                  ),
                ),
              Expanded(
                child: _query.trim().isEmpty
                    ? Center(child: Text(l10n.todoSearchStart))
                    : results.isEmpty
                        ? Center(
                            child: Text(
                              l10n.todoNoResults,
                              key: const ValueKey('todo_search_empty'),
                            ),
                          )
                        : ListView(
                            key: const ValueKey('todo_search_results'),
                            children: [
                              for (final item in results)
                                TodoTaskRow(
                                  key: ValueKey('todo_row_${item.id}'),
                                  animated: false,
                                  showExplicitState: true,
                                  item: item,
                                  viewModel: widget.viewModel,
                                  onEdit: () => widget.onEdit(item),
                                  onDone: (_) =>
                                      widget.viewModel.toggleDone(item),
                                  onSubtask: (subtask) => widget.viewModel
                                      .toggleSubtask(item, subtask),
                                  onAction: (action) => _action(item, action),
                                  onOpenSource: () => widget.onOpenSource(item),
                                ),
                            ],
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}
