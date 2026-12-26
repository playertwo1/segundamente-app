import 'package:flutter/material.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';

/// Read-only list of notes synced from Lumen (`CONTRATO-SYNC.md` §9.6).
class LumenNotesScreen extends StatelessWidget {
  final List<SyncNote>? notes;
  final Future<List<SyncNote>> Function()? loadNotes;
  final String title;

  const LumenNotesScreen({
    super.key,
    this.notes,
    this.loadNotes,
    this.title = 'Notas do Lumen',
  });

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
        title: Text(title),
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      body: notes != null
          ? _buildList(context, _sorted(notes!))
          : loadNotes != null
              ? FutureBuilder<List<SyncNote>>(
                  future: loadNotes!(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: colorScheme.primary,
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Não foi possível carregar as notas.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: colorScheme.error),
                            textAlign: TextAlign.center,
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
    if (items.isEmpty) {
      return _buildEmpty(context);
    }
    return ListView.separated(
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

  Widget _buildEmpty(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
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

/// Read-only detail view for a single synced Lumen note.
class LumenNoteDetailScreen extends StatelessWidget {
  final SyncNote note;

  const LumenNoteDetailScreen({
    super.key,
    required this.note,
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
  Widget build(BuildContext context) {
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
                      Icon(
                        todo.done
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 20,
                        color: todo.done
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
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
                timestamp: _formatSeconds(line.start),
                text: line.text,
              ),
          ],
        ],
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
    return Text(
      label,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w600,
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
