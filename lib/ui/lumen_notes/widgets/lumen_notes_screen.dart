import 'dart:async';

import 'package:flutter/material.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';

/// Read-only list of notes synced from Lumen (`CONTRATO-SYNC.md` §9.6).
class LumenNotesScreen extends StatefulWidget {
  final List<SyncNote>? notes;
  final Future<List<SyncNote>> Function()? loadNotes;
  final String title;

  const LumenNotesScreen({
    super.key,
    this.notes,
    this.loadNotes,
    this.title = 'Notas do Lumen',
  });

  @override
  State<LumenNotesScreen> createState() => _LumenNotesScreenState();
}

class _LumenNotesScreenState extends State<LumenNotesScreen> {
  Future<List<SyncNote>>? _notesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.notes == null && widget.loadNotes != null) {
      _notesFuture = widget.loadNotes!();
    }
  }

  @override
  void didUpdateWidget(covariant LumenNotesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadNotes != widget.loadNotes) {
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

  List<SyncNote> _sorted(List<SyncNote> raw) {
    final copy = [...raw];
    copy.sort((a, b) {
      final cmp = b.start.compareTo(a.start);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      body: widget.notes != null
          ? _buildList(context, _sorted(widget.notes!))
          : widget.loadNotes != null
              ? FutureBuilder<List<SyncNote>>(
                  future: _notesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Semantics(
                        liveRegion: true,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: colorScheme.primary,
                            semanticsLabel: 'Carregando notas do Lumen',
                          ),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Semantics(
                        liveRegion: true,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Não foi possível carregar as notas.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: colorScheme.error),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                  onPressed: _reloadNotes,
                                  child: const Text('Tentar novamente'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    return _buildList(
                        context, _sorted(snapshot.data ?? const []));
                  },
                )
              : _buildEmpty(context),
    );
  }

  Widget _buildList(BuildContext context, List<SyncNote> items) {
    final canRefresh = widget.loadNotes != null;
    final Widget content;
    if (items.isEmpty) {
      content = canRefresh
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
    } else {
      content = ListView.separated(
        physics: canRefresh ? const AlwaysScrollableScrollPhysics() : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final note = items[index];
          return _LumenNoteCard(
            note: note,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LumenNoteDetailScreen(note: note),
                ),
              );
            },
          );
        },
      );
    }
    if (canRefresh) {
      return RefreshIndicator(
        onRefresh: _reloadNotes,
        child: content,
      );
    }
    return content;
  }

  Widget _buildEmpty(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Nenhuma nota do Lumen sincronizada ainda.',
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
                note.title.trim().isEmpty ? 'Sem título' : note.title,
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
  final FutureOr<void> Function(String content, {String? replyToId})?
      onSendReply;
  final FutureOr<void> Function(SyncNoteComment comment)? onDeleteComment;

  const LumenNoteDetailScreen({
    super.key,
    required this.note,
    this.comments,
    this.onSendReply,
    this.onDeleteComment,
  });

  static String _formatSeconds(num seconds) {
    final total = seconds.floor().clamp(0, 86400 * 365);
    final mins = total ~/ 60;
    final secs = total % 60;
    final mStr = mins.toString().padLeft(2, '0');
    final sStr = secs.toString().padLeft(2, '0');
    return '$mStr:$sStr';
  }

  @override
  State<LumenNoteDetailScreen> createState() => _LumenNoteDetailScreenState();
}

class _LumenNoteDetailScreenState extends State<LumenNoteDetailScreen> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();
  SyncNoteComment? _replyToComment;
  bool _sending = false;
  String? _deletingCommentId;

  @override
  void dispose() {
    _replyController.dispose();
    _replyFocusNode.dispose();
    super.dispose();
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
        const SnackBar(
          content: Text(
            'Não foi possível enviar a resposta. Tente novamente.',
          ),
        ),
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
        title: const Text('Apagar comentário?'),
        content: const Text(
          'Este comentário será removido da nota.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Apagar'),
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
        const SnackBar(
          content: Text(
            'Não foi possível apagar o comentário. Tente novamente.',
          ),
        ),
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
    final showCommentsSection =
        widget.comments != null || widget.onSendReply != null;
    final threadedComments = widget.comments != null
        ? _buildCommentThreads(widget.comments!)
        : const <_ThreadedComment>[];

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Nota do Lumen'),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            note.title.trim().isEmpty ? 'Sem título' : note.title,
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
            const _SectionHeader(label: 'Resumo'),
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
            const _SectionHeader(label: 'Pontos-chave'),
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
            const _SectionHeader(label: 'Ações (só leitura)'),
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
                        label: todo.done ? 'Concluída' : 'Pendente',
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
            const _SectionHeader(label: 'Transcrição'),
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
            const _SectionHeader(label: 'Comentários'),
            const SizedBox(height: 8),
            if (threadedComments.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Nenhum comentário ainda.',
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
                          'Respondendo a ${_replyToComment!.characterName}',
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
                        tooltip: 'Cancelar resposta',
                        onPressed: () => setState(() => _replyToComment = null),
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
                        hintText: 'Escreva uma resposta...',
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
                    tooltip: 'Enviar resposta',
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
                  isUser ? 'Você' : 'Persona',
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
                      child: const Text('Responder'),
                    ),
                  if (onDelete != null)
                    IconButton(
                      onPressed: onDelete,
                      tooltip: 'Apagar comentário',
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
