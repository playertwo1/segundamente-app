import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:memex/domain/models/user_memory.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/memory/view_models/memory_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

@visibleForTesting
String formatMemoryDate(DateTime date) =>
    DateFormat('dd/MM/yyyy').format(date.toLocal());

/// What the assistant remembers, one memory per line. Tapping a line opens
/// what can be done with it (DESIGN.md, Memória).
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key, required this.viewModel});

  final MemoryViewModel viewModel;

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  static const _updateId = 'update';

  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  /// The one open line.
  String? _openId;

  MemoryViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _vm.loadMemory();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => EditorialScaffold(
        title: UserStorage.l10n.memoryTitle,
        actions: [
          IconButton(
            key: const ValueKey('memory_add_action'),
            tooltip: UserStorage.l10n.memoryAdd,
            onPressed: _add,
            icon: const Icon(
              Icons.add,
              color: AppColors.primary,
            ),
          ),
        ],
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final l10n = UserStorage.l10n;
    final memory = _vm.memory;
    if (_vm.isLoading && memory == null) {
      return const Center(child: AgentLogoLoading());
    }
    if (_vm.loadFailed || memory == null) {
      return EditorialStateView(
        message: l10n.memoryLoadFailed,
        actionLabel: l10n.retry,
        onAction: _vm.loadMemory,
        onRefresh: _vm.loadMemory,
      );
    }
    if (memory.isEmpty && memory.update == null) {
      return EditorialStateView(
        message: l10n.memoryEmptyBody,
        actionLabel: l10n.memoryAdd,
        onAction: _add,
        onRefresh: _vm.loadMemory,
      );
    }

    final hasMemories = memory.recent.isNotEmpty || memory.profile.isNotEmpty;
    final normalizedQuery = _query.trim().toLowerCase();
    final isSearching = normalizedQuery.isNotEmpty;
    final recent = isSearching
        ? memory.recent.where((e) => _matches(e, normalizedQuery)).toList()
        : memory.recent;
    final profile = isSearching
        ? memory.profile.where((e) => _matches(e, normalizedQuery)).toList()
        : memory.profile;

    final rows = <Widget>[
      if (!isSearching && memory.update != null) _buildUpdate(memory.update!),
      if (recent.isNotEmpty) ...[
        EditorialSectionLabel(l10n.memoryRecentSection),
        for (final entry in recent) _buildEntry(entry),
      ],
      for (final (index, entry) in profile.indexed) ...[
        if (index == 0 || entry.section != profile[index - 1].section)
          EditorialSectionLabel(entry.section ?? l10n.longTermProfile),
        _buildEntry(entry),
      ],
      if (isSearching && recent.isEmpty && profile.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Text(
            l10n.memorySearchNoResults,
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textSecondary,
            ),
          ),
        ),
    ];

    final list = RefreshIndicator(
      onRefresh: _vm.loadMemory,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: rows.length,
        itemBuilder: (_, index) => rows[index],
      ),
    );

    if (!hasMemories) return list;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: _MemorySearchField(
            controller: _searchController,
            hint: l10n.memorySearchHint,
            clearTooltip: l10n.clearSearchTooltip,
            hasQuery: _query.isNotEmpty,
            onChanged: (value) => setState(() => _query = value),
            onClear: _clearSearch,
          ),
        ),
        Expanded(child: list),
      ],
    );
  }

  bool _matches(UserMemoryEntry entry, String query) {
    if (entry.text.toLowerCase().contains(query)) return true;
    final section = entry.section;
    return section != null && section.toLowerCase().contains(query);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  void _toggle(String id) =>
      setState(() => _openId = _openId == id ? null : id);

  Widget _buildEntry(UserMemoryEntry entry) {
    final l10n = UserStorage.l10n;
    final id = entry.isRecent
        ? 'recent_${entry.memoryId}'
        : 'profile_${entry.section}_${entry.text}';
    final open = _openId == id;
    final source = entry.sourceRecordId;
    return Column(
      key: ValueKey('memory_$id'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: open,
          child: EditorialRow(
            title: entry.text,
            subtitle: _origin(entry),
            divider: !open,
            onTap: () => _toggle(id),
          ),
        ),
        EditorialReveal(
          open: open,
          child: _Actions(
            children: [
              if (source != null)
                TextButton(
                  style: _Actions.textStyle(),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TimelineCardDetailScreen(cardId: source),
                    ),
                  ),
                  child: Text(l10n.memorySeeSource),
                ),
              TextButton(
                style: _Actions.textStyle(),
                onPressed: () => _correct(entry),
                child: Text(l10n.memoryCorrect),
              ),
              TextButton(
                style: _Actions.textStyle(AppColors.danger),
                onPressed: () => _forget(entry),
                child: Text(l10n.memoryForget),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Says only what is known: a summarized line has no record to point to.
  String _origin(UserMemoryEntry entry) {
    final l10n = UserStorage.l10n;
    final date = switch (entry.createdAt) {
      null => null,
      final value => formatMemoryDate(value),
    };
    final origin = switch ((entry.sourceRecordId, date)) {
      (_?, final date?) => l10n.memoryOriginRecord(date),
      (_?, null) => l10n.memoryOriginRecordNoDate,
      (null, final date?) => entry.fromConversation
          ? l10n.memoryOriginConversation(date)
          : l10n.memoryOriginLearned(date),
      (null, null) => l10n.memoryOriginProfile,
    };
    return [
      if (entry.isRecent && entry.section != null) entry.section!,
      if (entry.declared) l10n.memoryDeclared,
      if (!entry.declared || entry.sourceRecordId != null || date != null)
        origin,
    ].join(' · ');
  }

  Widget _buildUpdate(UserMemoryUpdate update) {
    final l10n = UserStorage.l10n;
    final open = _openId == _updateId;
    return Column(
      key: const ValueKey('memory_update'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: open,
          child: EditorialRow(
            title: l10n.memoryUpdateTitle,
            subtitle: l10n.memoryUpdateSummary(update.before.length),
            divider: !open,
            onTap: () => _toggle(_updateId),
          ),
        ),
        EditorialReveal(
          open: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _UpdatePart(l10n.memoryUpdateBefore, update.before, old: true),
              _UpdatePart(l10n.memoryUpdateAfter, update.after),
              _UpdatePart(l10n.memoryUpdateBecause, update.because),
              _Actions(
                children: [
                  FilledButton(
                    onPressed: () => _resolve(keepNew: true),
                    child: Text(l10n.memoryUpdateKeepNew),
                  ),
                  TextButton(
                    style: _Actions.textStyle(),
                    onPressed: () => _resolve(keepNew: false),
                    child: Text(l10n.memoryUpdateKeepOld),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _resolve({required bool keepNew}) async {
    final saved = await _vm.resolveUpdate(keepNew: keepNew);
    if (!mounted) return;
    if (!saved) return _showFailure();
    setState(() => _openId = null);
  }

  Future<void> _add() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _MemoryEditDialog(title: UserStorage.l10n.memoryAdd),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    final saved = await _vm.add(text);
    if (!mounted) return;
    if (!saved) return _showFailure();
    setState(() => _openId = null);
  }

  Future<void> _correct(UserMemoryEntry entry) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _MemoryEditDialog(
        title: UserStorage.l10n.memoryCorrect,
        initial: entry.text,
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    final saved = await _vm.correct(entry, text);
    if (!mounted) return;
    if (!saved) return _showFailure();
    setState(() => _openId = null);
  }

  Future<void> _forget(UserMemoryEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    final forgotten = await _vm.forget(entry);
    if (!mounted) return;
    if (forgotten == null) return _showFailure();
    setState(() => _openId = null);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(UserStorage.l10n.memoryForgotten),
          persist: false,
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: UserStorage.l10n.undoAction,
            onPressed: () async {
              final restored = await _vm.restore(forgotten);
              if (!restored && mounted) _showFailure();
            },
          ),
        ),
      );
  }

  void _showFailure() =>
      ToastHelper.showError(context, UserStorage.l10n.memoryChangeFailed);
}

class _Actions extends StatelessWidget {
  const _Actions({required this.children});

  final List<Widget> children;

  static ButtonStyle textStyle([Color color = AppColors.textPrimary]) =>
      TextButton.styleFrom(
        foregroundColor: color,
        minimumSize: const Size(48, 48),
      );

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: Wrap(spacing: 4, children: children),
      );
}

class _UpdatePart extends StatelessWidget {
  const _UpdatePart(this.label, this.lines, {this.old = false});

  final String label;
  final List<String> lines;
  final bool old;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                line,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.4,
                  color: old ? AppColors.textSecondary : AppColors.textPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MemorySearchField extends StatelessWidget {
  const _MemorySearchField({
    required this.controller,
    required this.hint,
    required this.clearTooltip,
    required this.hasQuery,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final String clearTooltip;
  final bool hasQuery;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const ValueKey('memory_search_field'),
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        prefixIcon: const Icon(
          Icons.search,
          color: AppColors.textSecondary,
        ),
        suffixIcon: hasQuery
            ? IconButton(
                key: const ValueKey('memory_search_clear'),
                tooltip: clearTooltip,
                onPressed: onClear,
                icon: const Icon(
                  Icons.close,
                  color: AppColors.textPrimary,
                ),
              )
            : null,
        filled: true,
        fillColor: HorizonteTokens.surfaceRaised,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        enabledBorder: _border(Colors.transparent),
        focusedBorder: _border(HorizonteTokens.copperSoft),
      ),
    );
  }

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: color, width: 2),
      );
}

/// Owns its controller, so it lives until the dialog is off the screen.
class _MemoryEditDialog extends StatefulWidget {
  const _MemoryEditDialog({required this.title, this.initial = ''});

  final String title;
  final String initial;

  @override
  State<_MemoryEditDialog> createState() => _MemoryEditDialogState();
}

class _MemoryEditDialogState extends State<_MemoryEditDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 1,
        maxLines: 6,
        decoration: InputDecoration(labelText: l10n.memoryContentHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
