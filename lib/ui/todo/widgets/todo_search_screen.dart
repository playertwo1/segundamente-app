import 'package:flutter/material.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_filter_widgets.dart';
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _action(TodoItem item, TodoTaskAction action) async {
    switch (action) {
      case TodoTaskAction.edit:
        await widget.onEdit(item);
      case TodoTaskAction.planToday:
        await widget.viewModel.togglePlannedForToday(item);
      case TodoTaskAction.delete:
        await widget.onDelete(item);
      case TodoTaskAction.calendar:
        await widget.onCalendar(item);
    }
  }

  void _clearQuery() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    const searchBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: AppColors.controlBorder),
    );
    const focusedSearchBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: HorizonteTokens.copper, width: 1.5),
    );
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final priority = widget.viewModel.priorityFilter;
        final hasQuery = _query.trim().isNotEmpty;
        final hasActiveSearch = hasQuery || priority != null;
        final results = widget.viewModel.searchResults(_query);
        final filterSummary =
            priority != null ? todoPriorityFilterSummary(l10n, priority) : null;
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        return Scaffold(
          backgroundColor: HorizonteTokens.bg,
          appBar: AppBar(
            backgroundColor: HorizonteTokens.bg,
            surfaceTintColor: Colors.transparent,
            title: Text(
              l10n.todoSearchResultsHeader,
              style: HorizonteTokens.displayStyle(fontSize: 22),
            ),
            actions: [
              TodoPriorityFilterButton(
                key: const ValueKey('todo_search_priority_filter'),
                l10n: l10n,
                selected: priority,
                onSelected: widget.viewModel.setPriorityFilter,
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  key: const ValueKey('todo_search'),
                  controller: _searchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.todoSearchHint,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: searchBorder,
                    enabledBorder: searchBorder,
                    focusedBorder: focusedSearchBorder,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            key: const ValueKey('todo_search_clear'),
                            tooltip: l10n.clearSearchTooltip,
                            icon: const Icon(Icons.close),
                            onPressed: _clearQuery,
                          ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              if (filterSummary != null)
                TodoActiveFilterBar(
                  key: const ValueKey('todo_search_active_filter_bar'),
                  clearButtonKey:
                      const ValueKey('todo_search_clear_priority_filter'),
                  l10n: l10n,
                  summary: filterSummary,
                  priority: priority,
                  onClear: () => widget.viewModel.setPriorityFilter(null),
                ),
              if (hasActiveSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Semantics(
                      liveRegion: true,
                      child: AnimatedSwitcher(
                        duration: disableAnimations
                            ? Duration.zero
                            : HorizonteTokens.tabDuration,
                        child: Text(
                          l10n.todoSearchResultsCount(results.length),
                          key: ValueKey(results.length),
                          style: const TextStyle(color: HorizonteTokens.muted),
                        ),
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: !hasActiveSearch
                    ? _emptySearchStart(l10n)
                    : results.isEmpty
                        ? _emptySearchResults(
                            l10n,
                            filterSummary,
                            hasQuery: hasQuery,
                          )
                        : ListView(
                            key: const ValueKey('todo_search_results'),
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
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
          ),
        );
      },
    );
  }

  Widget _scrollableEmptyState({required Widget child}) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
          ),
          child: Center(child: child),
        ),
      ),
    );
  }

  Widget _emptySearchStart(AppLocalizations l10n) {
    return _scrollableEmptyState(
      child: Text(
        l10n.todoSearchStart,
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _emptySearchResults(
    AppLocalizations l10n,
    String? filterSummary, {
    required bool hasQuery,
  }) {
    final message = filterSummary == null
        ? l10n.todoNoResults
        : l10n.todoFilterEmptyDetail(filterSummary);
    return _scrollableEmptyState(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            key: const ValueKey('todo_search_empty'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (filterSummary != null)
                TextButton.icon(
                  key: const ValueKey('todo_search_empty_clear_filter'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => widget.viewModel.setPriorityFilter(null),
                  icon: const Icon(Icons.filter_list_off),
                  label: Text(l10n.todoFilterClear),
                ),
              if (hasQuery)
                TextButton.icon(
                  key: const ValueKey('todo_search_empty_clear_query'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: _clearQuery,
                  icon: const Icon(Icons.close),
                  label: Text(l10n.clearSearchTooltip),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
