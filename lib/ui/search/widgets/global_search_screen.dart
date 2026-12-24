import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/search/view_models/global_search_viewmodel.dart';
import 'package:memex/utils/text_folding.dart';
import 'package:memex/utils/user_storage.dart';

/// "Buscar" (reference 16): recent searches, inline filters, results grouped
/// by type and the empty state. Opening a result is delegated so the screen
/// stays free of routing details.
class GlobalSearchScreen extends StatefulWidget {
  const GlobalSearchScreen({
    super.key,
    required this.viewModel,
    required this.onOpenCard,
    required this.onOpenFile,
    this.onOpenTodo,
  });

  final GlobalSearchViewModel viewModel;
  final void Function(TimelineCardModel card) onOpenCard;
  final void Function(String filePath) onOpenFile;
  final void Function(TodoItem todo)? onOpenTodo;

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _controller = TextEditingController();

  GlobalSearchViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setQuery(String value) {
    _controller.text = value;
    _controller.selection = TextSelection.collapsed(offset: value.length);
    _vm.submit(value);
  }

  void _clear() {
    _controller.clear();
    _vm.onQueryChanged('');
  }

  void _openTagPicker() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      builder: (sheetContext) {
        final l10n = UserStorage.l10n;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.65,
            ),
            child: ListenableBuilder(
              listenable: _vm,
              builder: (context, _) {
                final tags = _vm.availableTags;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.globalSearchFilterTagSheetTitle,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (_vm.selectedTags.isNotEmpty)
                            TextButton(
                              key: const ValueKey('search-tag-sheet-clear'),
                              onPressed: _vm.clearTags,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              child: Text(
                                l10n.globalSearchFilterClearAll,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: l10n.close,
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    if (tags.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          l10n.globalSearchFilterTagEmpty,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: tags.length,
                          itemBuilder: (context, index) {
                            final tag = tags[index];
                            final selected = _vm.isTagSelected(tag.name);
                            return EditorialRow(
                              key: ValueKey('search-tag-option-${tag.name}'),
                              leading: Icon(
                                Icons.tag,
                                size: 20,
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              title: tag.name,
                              titleColor: selected
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                              selected: selected,
                              onTap: () => _vm.toggleTag(tag.name),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        return EditorialScaffold(
          title: l10n.globalSearchTitle,
          titleStyle: HorizonteTokens.displayStyle(
            fontSize: 26,
            height: 1.2,
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _vm.onQueryChanged,
                  onSubmitted: _vm.submit,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: l10n.globalSearchHint,
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.textPrimary,
                    ),
                    suffixIcon: _vm.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: l10n.globalSearchClearQuery,
                            icon: const Icon(
                              Icons.close,
                              color: AppColors.textPrimary,
                            ),
                            onPressed: _clear,
                          ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    enabledBorder: _border(AppColors.textSecondary),
                    focusedBorder: _border(AppColors.primary),
                  ),
                ),
              ),
              _filterBar(),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(child: _content()),
            ],
          ),
        );
      },
    );
  }

  Widget _filterBar() {
    final l10n = UserStorage.l10n;
    final selectedTags = _vm.selectedTags;
    final tagLabel = selectedTags.isEmpty
        ? l10n.globalSearchFilterTags
        : selectedTags.length == 1
            ? '#${selectedTags.first}'
            : l10n.globalSearchFilterTagsCount(selectedTags.length);

    return Semantics(
      container: true,
      label: l10n.globalSearchFilterGroupSemantics,
      child: SizedBox(
        key: const ValueKey('global-search-filter-bar'),
        height: 48,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _SearchFilterChip(
                key: const ValueKey('search-filter-scope-all'),
                label: l10n.globalSearchFilterAll,
                selected: _vm.sourceScope == SearchSourceScope.all,
                onTap: () => _vm.setSourceScope(SearchSourceScope.all),
              ),
              const SizedBox(width: 8),
              _SearchFilterChip(
                key: const ValueKey('search-filter-scope-timeline'),
                label: l10n.globalSearchFilterTimeline,
                selected: _vm.sourceScope == SearchSourceScope.timeline,
                onTap: () => _vm.setSourceScope(
                  _vm.sourceScope == SearchSourceScope.timeline
                      ? SearchSourceScope.all
                      : SearchSourceScope.timeline,
                ),
              ),
              const SizedBox(width: 8),
              _SearchFilterChip(
                key: const ValueKey('search-filter-scope-knowledge'),
                label: l10n.globalSearchFilterKnowledge,
                selected: _vm.sourceScope == SearchSourceScope.knowledge,
                onTap: () => _vm.setSourceScope(
                  _vm.sourceScope == SearchSourceScope.knowledge
                      ? SearchSourceScope.all
                      : SearchSourceScope.knowledge,
                ),
              ),
              const SizedBox(width: 8),
              _SearchFilterChip(
                key: const ValueKey('search-filter-scope-todos'),
                label: l10n.navTasks,
                selected: _vm.sourceScope == SearchSourceScope.todos,
                onTap: () => _vm.setSourceScope(
                  _vm.sourceScope == SearchSourceScope.todos
                      ? SearchSourceScope.all
                      : SearchSourceScope.todos,
                ),
              ),
              if (_vm.sourceScope != SearchSourceScope.todos) ...[
                _filterDivider(),
                _SearchFilterChip(
                  key: const ValueKey('search-filter-media-photo'),
                  label: l10n.globalSearchFilterHasPhoto,
                  unselectedIcon: Icons.photo_outlined,
                  selected: _vm.hasPhoto,
                  onTap: _vm.toggleHasPhoto,
                ),
                const SizedBox(width: 8),
                _SearchFilterChip(
                  key: const ValueKey('search-filter-media-audio'),
                  label: l10n.globalSearchFilterHasAudio,
                  unselectedIcon: Icons.mic_none_outlined,
                  selected: _vm.hasAudio,
                  onTap: _vm.toggleHasAudio,
                ),
              ],
              _filterDivider(),
              _SearchFilterChip(
                key: const ValueKey('search-filter-date-last7Days'),
                label: l10n.globalSearchFilterLast7Days,
                selected: _vm.datePreset == SearchDatePreset.last7Days,
                onTap: () => _vm.toggleDatePreset(SearchDatePreset.last7Days),
              ),
              const SizedBox(width: 8),
              _SearchFilterChip(
                key: const ValueKey('search-filter-date-last30Days'),
                label: l10n.globalSearchFilterLast30Days,
                selected: _vm.datePreset == SearchDatePreset.last30Days,
                onTap: () => _vm.toggleDatePreset(SearchDatePreset.last30Days),
              ),
              const SizedBox(width: 8),
              _SearchFilterChip(
                key: const ValueKey('search-filter-date-thisYear'),
                label: l10n.globalSearchFilterThisYear,
                selected: _vm.datePreset == SearchDatePreset.thisYear,
                onTap: () => _vm.toggleDatePreset(SearchDatePreset.thisYear),
              ),
              if (_vm.sourceScope != SearchSourceScope.todos) ...[
                _filterDivider(),
                _SearchFilterChip(
                  key: const ValueKey('search-filter-tags'),
                  label: tagLabel,
                  unselectedIcon: Icons.label_outline,
                  trailingIcon: Icons.keyboard_arrow_down,
                  selected: selectedTags.isNotEmpty,
                  onTap: _openTagPicker,
                ),
              ],
              if (_vm.hasActiveFilters) ...[
                const SizedBox(width: 8),
                _SearchFilterChip(
                  key: const ValueKey('search-filter-clear-all'),
                  label: l10n.globalSearchFilterClearAll,
                  unselectedIcon: Icons.close,
                  selected: false,
                  isAction: true,
                  onTap: _vm.clearFilters,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterDivider() {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.divider,
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide(color: color),
      );

  Widget _content() {
    final l10n = UserStorage.l10n;
    if (!_vm.hasQuery) return _recents();
    if (_vm.searching && _vm.resultCount == 0) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_vm.noResults) return _empty();

    final q = _vm.query.trim();
    return ListView(
      key: const ValueKey('global-search-results'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.globalSearchResults,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    l10n.globalSearchCount(_vm.resultCount),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              if (_vm.hasActiveFilters)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.globalSearchFilterActiveCount(_vm.activeFilterCount),
                    key: const ValueKey('global-search-active-filter-count'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              if (_vm.hasCardMediaOrTagFilters &&
                  _vm.sourceScope != SearchSourceScope.timeline)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    l10n.globalSearchCardOnlyFiltersHint,
                    key: const ValueKey('global-search-card-only-filters-hint'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.divider),
        if (_vm.cards.isNotEmpty) ...[
          _group(Icons.layers_outlined, l10n.globalSearchGroupCards),
          for (final card in _vm.cards) _cardRow(card, q),
        ],
        if (_vm.todos.isNotEmpty) ...[
          _group(Icons.check_box_outlined, l10n.navTasks),
          for (final todo in _vm.todos) _todoRow(todo, q),
        ],
        if (_vm.files.isNotEmpty) ...[
          _group(Icons.menu_book_outlined, l10n.globalSearchGroupKnowledge),
          for (final file in _vm.files) _fileRow(file, q),
        ],
      ],
    );
  }

  Widget _group(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.textPrimary),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardRow(TimelineCardModel card, String q) {
    final raw = card.rawText?.trim() ?? '';
    final title = (card.title?.trim().isNotEmpty ?? false)
        ? card.title!.trim()
        : raw.split('\n').first;
    final stamp = DateFormat('dd/MM · HH:mm').format(card.timestamp.toLocal());
    return _ResultRow(
      key: ValueKey('search-card-${card.id}'),
      icon: Icons.article_outlined,
      title: title,
      query: q,
      subtitle: stamp,
      onTap: () {
        _vm.remember(q);
        widget.onOpenCard(card);
      },
    );
  }

  Widget _todoRow(TodoItem todo, String q) {
    final subtitleParts = <String>[
      if (todo.dueDate != null && todo.dueDate!.trim().isNotEmpty)
        todo.dueDate!.trim(),
      if (todo.dueTime != null && todo.dueTime!.trim().isNotEmpty)
        todo.dueTime!.trim(),
    ];
    final subtitle = subtitleParts.isNotEmpty
        ? subtitleParts.join(' · ')
        : (todo.due.trim().isNotEmpty ? todo.due.trim() : null);
    return _ResultRow(
      key: ValueKey('search-todo-${todo.id}'),
      icon: todo.done ? Icons.check_box_rounded : Icons.check_box_outlined,
      title: todo.text,
      query: q,
      subtitle: subtitle,
      onTap: () {
        _vm.remember(q);
        widget.onOpenTodo?.call(todo);
      },
    );
  }

  Widget _fileRow(Map<String, dynamic> file, String q) {
    final name = file['name'] as String? ?? '';
    final path = file['path'] as String? ?? '';
    return _ResultRow(
      key: ValueKey('search-file-$path'),
      icon: Icons.menu_book_outlined,
      title: name,
      query: q,
      subtitle: file['snippet'] as String?,
      onTap: () {
        _vm.remember(q);
        widget.onOpenFile(path);
      },
    );
  }

  Widget _recents() {
    final l10n = UserStorage.l10n;
    if (_vm.recents.isEmpty) return const SizedBox.shrink();
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Text(
            l10n.globalSearchRecent,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.divider),
        for (final recent in _vm.recents)
          EditorialRow(
            leading: const Icon(Icons.search),
            title: recent,
            trailing: const Icon(
              Icons.chevron_right,
              color: AppColors.textPrimary,
            ),
            onTap: () => _setQuery(recent),
          ),
        Center(
          child: TextButton(
            onPressed: _vm.clearRecents,
            style: TextButton.styleFrom(minimumSize: const Size(160, 48)),
            child: Text(
              l10n.globalSearchClearRecent,
              style: const TextStyle(color: AppColors.primary, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty() {
    final l10n = UserStorage.l10n;
    final filteredEmpty = _vm.hasActiveFilters;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      children: [
        const SizedBox(height: 56),
        const Icon(Icons.search, size: 72, color: AppColors.textPrimary),
        const SizedBox(height: 24),
        Text(
          l10n.globalSearchNoResults,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          filteredEmpty
              ? l10n.globalSearchFilterNoResultsHint
              : l10n.globalSearchNoResultsHint,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            key: filteredEmpty
                ? const ValueKey('search-empty-clear-filters')
                : null,
            onPressed: filteredEmpty ? _vm.clearFilters : _clear,
            style: TextButton.styleFrom(minimumSize: const Size(160, 48)),
            child: Text(
              filteredEmpty
                  ? l10n.globalSearchFilterClearFilters
                  : l10n.globalSearchClearQuery,
              style: const TextStyle(color: AppColors.primary, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchFilterChip extends StatelessWidget {
  const _SearchFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.unselectedIcon,
    this.trailingIcon,
    this.isAction = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? unselectedIcon;
  final IconData? trailingIcon;
  final bool isAction;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppColors.primary
        : isAction
            ? AppColors.divider
            : AppColors.controlBorder;
    final bgColor = selected
        ? AppColors.tagActiveBg
        : isAction
            ? AppColors.background
            : AppColors.surface;
    final fgColor =
        selected || isAction ? AppColors.primary : AppColors.textPrimary;
    final leadingIcon = selected ? Icons.check : unselectedIcon;

    return Semantics(
      button: true,
      selected: isAction ? null : selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leadingIcon != null) ...[
                      Icon(
                        leadingIcon,
                        size: 16,
                        color: selected || isAction
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: fgColor,
                      ),
                    ),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 4),
                      Icon(
                        trailingIcon,
                        size: 16,
                        color: selected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.icon,
    required this.title,
    required this.query,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String query;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: AppColors.textPrimary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _highlight(title, query),
                  if (subtitle != null && subtitle!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textPrimary),
          ],
        ),
      ),
    );
  }

  /// Title with the first occurrence of the query in amber (selection only).
  static Widget _highlight(String text, String query) {
    const base = TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary,
    );
    final foldedQuery = foldText(query.trim());
    final matchRange = foldedQuery.isEmpty
        ? null
        : foldTextWithMap(text).findFirstMatch(foldedQuery);
    if (matchRange == null || matchRange.start >= matchRange.end) {
      return Text(
        text,
        style: base,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: text.substring(0, matchRange.start)),
          TextSpan(
            text: text.substring(matchRange.start, matchRange.end),
            style: const TextStyle(color: AppColors.primary),
          ),
          TextSpan(text: text.substring(matchRange.end)),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
