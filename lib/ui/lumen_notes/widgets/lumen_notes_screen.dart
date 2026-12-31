import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/lumen_notes/lumen_note_utils.dart';
import 'package:memex/ui/lumen_notes/view_models/lumen_notes_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:share_plus/share_plus.dart';

export 'package:memex/ui/lumen_notes/lumen_note_utils.dart';

AppLocalizations _l10n(BuildContext context) =>
    AppLocalizations.of(context) ?? UserStorage.l10n;

/// Read-only list of notes synced from Lumen (`CONTRATO-SYNC.md` §9.6).
class LumenNotesScreen extends StatefulWidget {
  final LumenNotesViewModel? viewModel;
  final List<SyncNote>? notes;
  final Future<List<SyncNote>> Function()? loadNotes;
  final String? title;

  const LumenNotesScreen({
    super.key,
    this.viewModel,
    this.notes,
    this.loadNotes,
    this.title,
  });

  @override
  State<LumenNotesScreen> createState() => _LumenNotesScreenState();
}

class _LumenNotesScreenState extends State<LumenNotesScreen> {
  Future<List<SyncNote>>? _notesFuture;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedApp;

  @override
  void initState() {
    super.initState();
    final vm = widget.viewModel;
    if (vm != null) {
      unawaited(vm.loadNotes());
    } else if (widget.notes == null && widget.loadNotes != null) {
      _notesFuture = widget.loadNotes!();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedApp = null;
    });
  }

  @override
  void didUpdateWidget(covariant LumenNotesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final vm = widget.viewModel;
    if (vm != null) {
      if (vm != oldWidget.viewModel) unawaited(vm.loadNotes());
    } else if (oldWidget.loadNotes != widget.loadNotes) {
      _notesFuture = widget.notes == null ? widget.loadNotes?.call() : null;
    } else if (oldWidget.notes != null &&
        widget.notes == null &&
        widget.loadNotes != null &&
        _notesFuture == null) {
      _notesFuture = widget.loadNotes!();
    }
  }

  Future<void> _reloadNotes() async {
    final loader = widget.loadNotes;
    if (loader == null) return;
    final future = loader();
    setState(() {
      _notesFuture = future;
    });
    try {
      await future;
    } catch (_) {
      // Handled by FutureBuilder error state.
    }
  }

  Future<void> _refresh(LumenNotesViewModel vm) async {
    final synced = await vm.refresh();
    if (synced || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_l10n(context).lumenNotesSyncFailed)),
    );
  }

  List<SyncNote> _sorted(List<SyncNote> raw) {
    final copy = [...raw];
    copy.sort((a, b) {
      final cmp = b.start.compareTo(a.start);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  Future<void> _openNoteDetail(SyncNote note) async {
    final vm = widget.viewModel;
    if (vm == null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LumenNoteDetailScreen(note: note),
        ),
      );
      return;
    }

    unawaited(vm.loadComments(note.id));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListenableBuilder(
          listenable: vm,
          builder: (context, _) => LumenNoteDetailScreen(
            note: note,
            comments: vm.commentsFor(note.id),
            isLoadingComments: vm.isLoadingComments(note.id),
            commentsError: vm.commentErrorFor(note.id),
            onRetryLoadComments: () => vm.loadComments(note.id),
            onSendReply: (content, {replyToId}) async {
              final result = await vm.sendReply(
                noteId: note.id,
                content: content,
                replyToId: replyToId,
              );
              result.valueOrThrow;
            },
            onDeleteComment: (comment) async {
              final result = await vm.deleteComment(
                noteId: note.id,
                commentId: comment.id,
              );
              if (result.isError) {
                throw StateError('Comment was not deleted');
              }
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(widget.title ?? _l10n(context).lumenNotesTitle),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final vm = widget.viewModel;
    if (vm != null) {
      return ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          if (vm.isLoading && vm.notes.isEmpty) return _buildLoading(context);
          if (vm.errorMessage != null && vm.notes.isEmpty) {
            return _buildError(context, () => _refresh(vm));
          }
          return _buildList(
            context,
            vm.notes,
            onRefresh: () => _refresh(vm),
            errorBannerMessage: vm.errorMessage != null && vm.notes.isNotEmpty
                ? _l10n(context).lumenNotesLoadFailed
                : null,
            onRetryErrorBanner: () => _refresh(vm),
          );
        },
      );
    }
    final notes = widget.notes;
    if (notes != null) {
      return _buildList(
        context,
        _sorted(notes),
        onRefresh: widget.loadNotes != null ? _reloadNotes : null,
      );
    }
    if (widget.loadNotes == null) return _buildEmpty(context);
    return FutureBuilder<List<SyncNote>>(
      future: _notesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoading(context);
        }
        if (snapshot.hasError) return _buildError(context, _reloadNotes);
        return _buildList(
          context,
          _sorted(snapshot.data ?? const []),
          onRefresh: _reloadNotes,
        );
      },
    );
  }

  Widget _buildLoading(BuildContext context) => Semantics(
        liveRegion: true,
        child: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
            semanticsLabel: _l10n(context).lumenNotesLoading,
          ),
        ),
      );

  Widget _buildError(BuildContext context, Future<void> Function() onRetry) {
    final theme = Theme.of(context);
    final l10n = _l10n(context);
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.lumenNotesLoadFailed,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: onRetry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<SyncNote> items, {
    Future<void> Function()? onRefresh,
    String? errorBannerMessage,
    Future<void> Function()? onRetryErrorBanner,
  }) {
    final canRefresh = onRefresh != null;
    if (items.isEmpty) {
      final emptyContent = canRefresh
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmpty(context),
                ),
              ],
            )
          : _buildEmpty(context);
      return canRefresh
          ? RefreshIndicator(onRefresh: onRefresh, child: emptyContent)
          : emptyContent;
    }

    final availableApps = distinctLumenNoteApps(items);
    final effectiveApp =
        _selectedApp != null && availableApps.contains(_selectedApp)
            ? _selectedApp
            : null;
    final filtered = filterLumenNotes(
      items,
      query: _searchQuery,
      selectedApp: effectiveApp,
    );

    final Widget listContent;
    if (filtered.isEmpty) {
      listContent = canRefresh
          ? CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptySearch(context),
                ),
              ],
            )
          : _buildEmptySearch(context);
    } else {
      listContent = ListView.separated(
        physics: canRefresh ? const AlwaysScrollableScrollPhysics() : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: filtered.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final note = filtered[index];
          return _LumenNoteCard(
            note: note,
            onTap: () => _openNoteDetail(note),
          );
        },
      );
    }

    final scrollableArea = canRefresh
        ? RefreshIndicator(onRefresh: onRefresh, child: listContent)
        : listContent;

    return Column(
      children: [
        if (errorBannerMessage != null)
          _LumenErrorBanner(
            message: errorBannerMessage,
            onRetry: onRetryErrorBanner,
          ),
        _buildSearchBar(context, hasActiveFilter: effectiveApp != null),
        if (availableApps.length > 1)
          _buildAppFilterChips(
            context,
            availableApps: availableApps,
            selectedApp: effectiveApp,
          ),
        Expanded(child: scrollableArea),
      ],
    );
  }

  Widget _buildSearchBar(
    BuildContext context, {
    required bool hasActiveFilter,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = _l10n(context);
    final showClear = _searchQuery.isNotEmpty || hasActiveFilter;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: TextField(
        key: const ValueKey('lumen_notes_search_field'),
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: l10n.lumenNotesSearchHint,
          prefixIcon: Icon(
            Icons.search,
            color: colorScheme.onSurfaceVariant,
          ),
          suffixIcon: showClear
              ? IconButton(
                  key: const ValueKey('lumen_notes_search_clear'),
                  tooltip: l10n.lumenNotesSearchClear,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Icon(
                    Icons.close,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onPressed: _clearFilters,
                )
              : null,
          filled: true,
          fillColor: colorScheme.surfaceContainerLow,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
        ),
      ),
    );
  }

  Widget _buildAppFilterChips(
    BuildContext context, {
    required List<String> availableApps,
    required String? selectedApp,
  }) {
    final l10n = _l10n(context);
    return SizedBox(
      height: 48,
      child: ListView(
        key: const ValueKey('lumen_notes_app_filters'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(l10n.lumenNotesFilterAll),
              selected: selectedApp == null,
              onSelected: (_) => setState(() => _selectedApp = null),
            ),
          ),
          for (final app in availableApps)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(app),
                selected: selectedApp == app,
                onSelected: (selected) => setState(
                  () => _selectedApp = selected ? app : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptySearch(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = _l10n(context);
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.lumenNotesSearchEmpty,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const ValueKey('lumen_notes_clear_filters_button'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: _clearFilters,
                child: Text(l10n.lumenNotesClearFilters),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _l10n(context).lumenNotesEmpty,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _LumenNoteCard extends StatelessWidget {
  final SyncNote note;
  final VoidCallback onTap;

  const _LumenNoteCard({
    required this.note,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final metaParts = <String>[
      if (note.startLocal.isNotEmpty) note.startLocal,
      if (note.app != null && note.app!.trim().isNotEmpty) note.app!.trim(),
    ];
    final summary = note.summary?.trim();

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                note.title.trim().isEmpty
                    ? _l10n(context).lumenNoteUntitled
                    : note.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (metaParts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  metaParts.join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (summary != null && summary.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Read-only detail view for a single synced Lumen note, with optional
/// comment thread and owner reply composer (`CONTRATO-SYNC.md` §9.6, §9.7).
class LumenNoteDetailScreen extends StatefulWidget {
  final SyncNote note;
  final List<SyncNoteComment>? comments;
  final bool isLoadingComments;
  final String? commentsError;
  final FutureOr<void> Function()? onRetryLoadComments;
  final FutureOr<void> Function(String content, {String? replyToId})?
      onSendReply;
  final FutureOr<void> Function(SyncNoteComment comment)? onDeleteComment;
  final Future<void> Function(String markdown)? onCopyMarkdown;
  final Future<void> Function(String markdown, {String? subject})?
      onShareMarkdown;

  const LumenNoteDetailScreen({
    super.key,
    required this.note,
    this.comments,
    this.isLoadingComments = false,
    this.commentsError,
    this.onRetryLoadComments,
    this.onSendReply,
    this.onDeleteComment,
    this.onCopyMarkdown,
    this.onShareMarkdown,
  });

  static String _formatSeconds(num seconds) => formatLumenNoteSeconds(seconds);

  @override
  State<LumenNoteDetailScreen> createState() => _LumenNoteDetailScreenState();
}

class _LumenNoteDetailScreenState extends State<LumenNoteDetailScreen> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();
  SyncNoteComment? _replyToComment;
  bool _sending = false;
  bool _hasUnsavedReply = false;
  String? _deletingCommentId;

  @override
  void initState() {
    super.initState();
    _replyController.addListener(_onReplyChanged);
  }

  @override
  void dispose() {
    _replyController.removeListener(_onReplyChanged);
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
  }

  void _onReplyChanged() {
    final hasDraft = _replyController.text.trim().isNotEmpty;
    if (hasDraft != _hasUnsavedReply) {
      setState(() => _hasUnsavedReply = hasDraft);
    }
  }

  static Future<void> _defaultCopyMarkdown(String markdown) {
    return Clipboard.setData(ClipboardData(text: markdown));
  }

  static Future<void> _defaultShareMarkdown(
    String markdown, {
    String? subject,
  }) async {
    await Share.share(markdown, subject: subject);
  }

  Future<void> _copyMarkdown() async {
    final l10n = _l10n(context);
    final markdown = formatLumenNoteAsMarkdown(widget.note, l10n);
    try {
      final handler = widget.onCopyMarkdown ?? _defaultCopyMarkdown;
      await handler(markdown);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.lumenNoteCopied)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.lumenNoteCopyFailed)));
    }
  }

  Future<void> _shareMarkdown() async {
    final l10n = _l10n(context);
    final markdown = formatLumenNoteAsMarkdown(widget.note, l10n);
    final subject = widget.note.title.trim().isEmpty
        ? l10n.lumenNoteUntitled
        : widget.note.title.trim();
    try {
      final handler = widget.onShareMarkdown ?? _defaultShareMarkdown;
      await handler(markdown, subject: subject);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.lumenNoteShareFailed)));
    }
  }

  Future<bool> _confirmDiscardReply() async {
    final l10n = _l10n(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.lumenNoteDiscardReplyTitle),
        content: Text(l10n.lumenNoteDiscardReplyBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.lumenNoteKeepEditing),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.lumenNoteDiscardReplyAction),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _submitReply() async {
    final onSendReply = widget.onSendReply;
    if (onSendReply == null || _sending) return;
    final content = _replyController.text.trim();
    if (content.isEmpty) return;

    final replyToId = _replyToComment?.id;
    setState(() => _sending = true);
    try {
      await onSendReply(content, replyToId: replyToId);
      if (!mounted) return;
      _replyController.clear();
      setState(() => _replyToComment = null);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_l10n(context).lumenNoteReplyFailed)),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _confirmAndDeleteComment(SyncNoteComment comment) async {
    final onDeleteComment = widget.onDeleteComment;
    if (onDeleteComment == null || _deletingCommentId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_l10n(context).lumenNoteDeleteConfirmTitle),
        content: Text(_l10n(context).lumenNoteDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_l10n(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_l10n(context).lumenNoteDeleteAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingCommentId = comment.id);
    try {
      await onDeleteComment(comment);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_l10n(context).lumenNoteDeleteFailed)),
      );
    } finally {
      if (mounted) {
        setState(() => _deletingCommentId = null);
      }
    }
  }

  List<_ThreadedComment> _buildCommentThreads(List<SyncNoteComment> raw) {
    final sorted = [...raw]..sort((a, b) {
        final ta = DateTime.tryParse(a.createdAt)?.toUtc();
        final tb = DateTime.tryParse(b.createdAt)?.toUtc();
        if (ta != null && tb != null) {
          final cmp = ta.compareTo(tb);
          if (cmp != 0) return cmp;
        } else {
          final cmp = a.createdAt.compareTo(b.createdAt);
          if (cmp != 0) return cmp;
        }
        return a.id.compareTo(b.id);
      });

    final existingIds = {for (final c in sorted) c.id};
    final childrenByParent = <String, List<SyncNoteComment>>{};
    final roots = <SyncNoteComment>[];

    for (final comment in sorted) {
      final parentId = comment.replyToId;
      // Replies whose target comment no longer exists appear at top level (§9.7).
      if (parentId == null || !existingIds.contains(parentId)) {
        roots.add(comment);
      } else {
        childrenByParent.putIfAbsent(parentId, () => []).add(comment);
      }
    }

    final flattened = <_ThreadedComment>[];
    final visited = <String>{};

    void visit(SyncNoteComment comment, int depth) {
      if (!visited.add(comment.id)) return;
      flattened.add(_ThreadedComment(comment: comment, depth: depth));
      final children = childrenByParent[comment.id];
      if (children == null) return;
      for (final child in children) {
        visit(child, depth + 1);
      }
    }

    for (final root in roots) {
      visit(root, 0);
    }
    // Safety net for any cycle in malformed reply_to_id chains.
    for (final comment in sorted) {
      if (!visited.contains(comment.id)) {
        visit(comment, 0);
      }
    }
    return flattened;
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final speakerById = <String, SyncSpeaker>{
      for (final speaker in note.speakers) speaker.id: speaker,
    };
    final metaParts = <String>[
      if (note.startLocal.isNotEmpty) note.startLocal,
      if (note.app != null && note.app!.trim().isNotEmpty) note.app!.trim(),
    ];
    final summary = note.summary?.trim();
    final showCommentsSection = widget.comments != null ||
        widget.onSendReply != null ||
        widget.isLoadingComments ||
        widget.commentsError != null;
    final threadedComments = widget.comments != null
        ? _buildCommentThreads(widget.comments!)
        : const <_ThreadedComment>[];
    final l10n = _l10n(context);

    return PopScope(
      canPop: !_hasUnsavedReply,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await _confirmDiscardReply();
        if (!discard || !context.mounted) return;
        _replyController.clear();
        Navigator.of(context).pop(result);
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          title: Text(l10n.lumenNoteTitle),
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          actions: [
            IconButton(
              key: const ValueKey('lumen_note_copy_action'),
              tooltip: l10n.lumenNoteCopyMarkdown,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.copy_outlined),
              onPressed: _copyMarkdown,
            ),
            IconButton(
              key: const ValueKey('lumen_note_share_action'),
              tooltip: l10n.lumenNoteShareMarkdown,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.share_outlined),
              onPressed: _shareMarkdown,
            ),
          ],
        ),
        body: SelectionArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(
                note.title.trim().isEmpty
                    ? _l10n(context).lumenNoteUntitled
                    : note.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (metaParts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  metaParts.join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (summary != null && summary.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(label: _l10n(context).lumenNoteSummarySection),
                const SizedBox(height: 8),
                Text(
                  summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
              ],
              if (note.keyPoints.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(label: _l10n(context).lumenNoteKeyPointsSection),
                const SizedBox(height: 8),
                for (final point in note.keyPoints)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '• ',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            point,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (note.todos.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(label: _l10n(context).lumenNoteActionsSection),
                const SizedBox(height: 8),
                for (final todo in note.todos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            checked: todo.done,
                            readOnly: true,
                            label: todo.done
                                ? _l10n(context).lumenNoteTodoDone
                                : _l10n(context).lumenNoteTodoOpen,
                            child: Icon(
                              todo.done
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 20,
                              color: todo.done
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  todo.text,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurface,
                                    decoration: todo.done
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                if ((todo.owner != null &&
                                        todo.owner!.trim().isNotEmpty) ||
                                    (todo.due != null &&
                                        todo.due!.trim().isNotEmpty)) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if (todo.owner != null &&
                                          todo.owner!.trim().isNotEmpty)
                                        todo.owner!.trim(),
                                      if (todo.due != null &&
                                          todo.due!.trim().isNotEmpty)
                                        todo.due!.trim(),
                                    ].join(' · '),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              if (note.lines.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionHeader(
                    label: _l10n(context).lumenNoteTranscriptSection),
                const SizedBox(height: 8),
                for (final line in note.lines)
                  _TranscriptLineTile(
                    speakerName: speakerById[line.speaker]?.name,
                    timestamp: LumenNoteDetailScreen._formatSeconds(line.start),
                    text: line.text,
                  ),
              ],
              if (showCommentsSection) ...[
                const SizedBox(height: 24),
                _SectionHeader(label: _l10n(context).lumenNoteCommentsSection),
                const SizedBox(height: 8),
                if (widget.isLoadingComments && threadedComments.isEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.primary,
                              semanticsLabel: l10n.lumenNoteCommentsLoading,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.lumenNoteCommentsLoading,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (widget.commentsError != null &&
                    threadedComments.isEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: const ValueKey('lumen_note_comments_error_card'),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.lumenNoteCommentsLoadFailed,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                          if (widget.onRetryLoadComments != null) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              key: const ValueKey('lumen_note_comments_retry'),
                              style: TextButton.styleFrom(
                                foregroundColor: colorScheme.onErrorContainer,
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: () => widget.onRetryLoadComments!(),
                              child: Text(l10n.retry),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else if (threadedComments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      l10n.lumenNoteNoComments,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (final entry in threadedComments)
                    _CommentTile(
                      comment: entry.comment,
                      depth: entry.depth,
                      onReply: widget.onSendReply != null
                          ? () {
                              setState(() => _replyToComment = entry.comment);
                              _replyFocusNode.requestFocus();
                            }
                          : null,
                      onDelete: widget.onDeleteComment != null
                          ? (_deletingCommentId != null
                              ? null
                              : () => _confirmAndDeleteComment(entry.comment))
                          : null,
                    ),
                if (widget.onSendReply != null) ...[
                  const SizedBox(height: 8),
                  if (_replyToComment != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _l10n(context).lumenNoteReplyingTo(
                                  _replyToComment!.characterName),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.primary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              size: 18,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            tooltip: _l10n(context).lumenNoteCancelReply,
                            onPressed: () =>
                                setState(() => _replyToComment = null),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyController,
                          focusNode: _replyFocusNode,
                          enabled: !_sending,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submitReply(),
                          decoration: InputDecoration(
                            hintText: _l10n(context).lumenNoteReplyHint,
                            filled: true,
                            fillColor: colorScheme.surfaceContainerLow,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: colorScheme.outlineVariant,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _submitReply,
                        tooltip: _l10n(context).lumenNoteSendReply,
                        icon: _sending
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.send),
                        style: IconButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: colorScheme.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LumenErrorBanner extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;

  const _LumenErrorBanner({
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = _l10n(context);
    // With enlarged text the button takes its own line, so the message keeps
    // the full width.
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 18;
    final retry = onRetry == null
        ? null
        : TextButton(
            key: const ValueKey('lumen_notes_error_banner_retry'),
            style: TextButton.styleFrom(
              foregroundColor: colorScheme.onErrorContainer,
              minimumSize: const Size(48, 48),
            ),
            onPressed: onRetry,
            child: Text(l10n.retry),
          );

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('lumen_notes_error_banner'),
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                Icon(
                  Icons.error_outline,
                  color: colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
                if (retry != null && !stacked) ...[
                  const SizedBox(width: 8),
                  retry,
                ],
              ],
            ),
            if (retry != null && stacked) retry,
          ],
        ),
      ),
    );
  }
}

class _ThreadedComment {
  final SyncNoteComment comment;
  final int depth;

  const _ThreadedComment({required this.comment, required this.depth});
}

class _CommentTile extends StatelessWidget {
  final SyncNoteComment comment;
  final int depth;
  final VoidCallback? onReply;
  final VoidCallback? onDelete;

  const _CommentTile({
    required this.comment,
    required this.depth,
    this.onReply,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isUser = comment.authorKind == 'user';
    final leftIndent = depth > 0 ? (depth.clamp(1, 3) * 20.0) : 0.0;

    return Padding(
      padding: EdgeInsets.only(left: leftIndent, bottom: 8),
      child: Container(
        key: ValueKey('comment-${comment.id}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser
              ? colorScheme.primaryContainer
              : colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    comment.characterName,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: isUser
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  isUser
                      ? _l10n(context).lumenNoteAuthorYou
                      : _l10n(context).lumenNoteAuthorPersona,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isUser
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              comment.content,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUser
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurface,
              ),
            ),
            if (onReply != null || onDelete != null) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onReply != null)
                    TextButton(
                      onPressed: onReply,
                      style: TextButton.styleFrom(
                        foregroundColor: isUser
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.primary,
                        minimumSize: const Size(48, 48),
                      ),
                      child: Text(_l10n(context).lumenNoteReplyAction),
                    ),
                  if (onDelete != null)
                    IconButton(
                      onPressed: onDelete,
                      tooltip: _l10n(context).lumenNoteDeleteComment,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: isUser
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Text(
        label,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TranscriptLineTile extends StatelessWidget {
  final String? speakerName;
  final String timestamp;
  final String text;

  const _TranscriptLineTile({
    required this.speakerName,
    required this.timestamp,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasName = speakerName != null && speakerName!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (hasName) ...[
                Text(
                  speakerName!,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                timestamp,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
