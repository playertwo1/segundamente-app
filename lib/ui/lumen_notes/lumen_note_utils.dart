import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/utils/text_folding.dart';

/// Formats a transcript timestamp in seconds as `MM:SS`.
String formatLumenNoteSeconds(num seconds) {
  final total = seconds.floor().clamp(0, 86400 * 365);
  final mins = total ~/ 60;
  final secs = total % 60;
  final mStr = mins.toString().padLeft(2, '0');
  final sStr = secs.toString().padLeft(2, '0');
  return '$mStr:$sStr';
}

/// Returns whether [note] matches [rawQuery] using case- and accent-insensitive
/// substring search across title, summary, key points, action items, speakers,
/// and transcript lines.
bool matchesLumenNoteQuery(SyncNote note, String rawQuery) {
  final foldedQuery = foldText(rawQuery.trim());
  if (foldedQuery.isEmpty) return true;

  if (foldText(note.title).contains(foldedQuery)) return true;

  final summary = note.summary;
  if (summary != null && foldText(summary).contains(foldedQuery)) {
    return true;
  }

  for (final point in note.keyPoints) {
    if (foldText(point).contains(foldedQuery)) return true;
  }

  for (final todo in note.todos) {
    if (foldText(todo.text).contains(foldedQuery)) return true;
    final owner = todo.owner;
    if (owner != null && foldText(owner).contains(foldedQuery)) return true;
    final due = todo.due;
    if (due != null && foldText(due).contains(foldedQuery)) return true;
  }

  for (final speaker in note.speakers) {
    if (foldText(speaker.name).contains(foldedQuery)) return true;
  }

  for (final line in note.lines) {
    if (foldText(line.text).contains(foldedQuery)) return true;
  }

  return false;
}

/// Returns distinct non-empty trimmed `note.app` values sorted alphabetically
/// (case-insensitively).
List<String> distinctLumenNoteApps(List<SyncNote> notes) {
  final apps = <String>{};
  for (final note in notes) {
    final trimmed = note.app?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      apps.add(trimmed);
    }
  }
  final sorted = apps.toList()
    ..sort((a, b) {
      final cmp = foldText(a).compareTo(foldText(b));
      return cmp != 0 ? cmp : a.compareTo(b);
    });
  return sorted;
}

/// Filters [notes] by optional [selectedApp] and accent-folded [query] while
/// preserving the input chronological order.
List<SyncNote> filterLumenNotes(
  List<SyncNote> notes, {
  String query = '',
  String? selectedApp,
}) {
  final normalizedApp = selectedApp?.trim();
  final hasAppFilter = normalizedApp != null && normalizedApp.isNotEmpty;
  final hasQuery = query.trim().isNotEmpty;
  if (!hasAppFilter && !hasQuery) return notes;

  return [
    for (final note in notes)
      if ((!hasAppFilter || note.app?.trim() == normalizedApp) &&
          (!hasQuery || matchesLumenNoteQuery(note, query)))
        note,
  ];
}

/// Formats a [SyncNote] as clean Markdown, omitting any empty sections.
String formatLumenNoteAsMarkdown(SyncNote note, AppLocalizations l10n) {
  final title =
      note.title.trim().isEmpty ? l10n.lumenNoteUntitled : note.title.trim();
  final sections = <String>[];

  final headerLines = <String>['# $title'];
  final metaParts = <String>[
    if (note.startLocal.trim().isNotEmpty) note.startLocal.trim(),
    if (note.app != null && note.app!.trim().isNotEmpty) note.app!.trim(),
  ];
  if (metaParts.isNotEmpty) {
    headerLines.add(metaParts.join(' · '));
  }
  sections.add(headerLines.join('\n'));

  final summary = note.summary?.trim();
  if (summary != null && summary.isNotEmpty) {
    sections.add('## ${l10n.lumenNoteSummarySection}\n\n$summary');
  }

  final keyPoints = [
    for (final point in note.keyPoints)
      if (point.trim().isNotEmpty) '- ${point.trim()}',
  ];
  if (keyPoints.isNotEmpty) {
    sections.add(
      '## ${l10n.lumenNoteKeyPointsSection}\n\n${keyPoints.join('\n')}',
    );
  }

  if (note.todos.isNotEmpty) {
    final todoLines = <String>[];
    for (final todo in note.todos) {
      final checkbox = todo.done ? '[x]' : '[ ]';
      final meta = <String>[
        if (todo.owner != null && todo.owner!.trim().isNotEmpty)
          todo.owner!.trim(),
        if (todo.due != null && todo.due!.trim().isNotEmpty) todo.due!.trim(),
      ];
      final suffix = meta.isEmpty ? '' : ' (${meta.join(' · ')})';
      todoLines.add('- $checkbox ${todo.text.trim()}$suffix');
    }
    sections.add(
      '## ${l10n.lumenNoteActionsSection}\n\n${todoLines.join('\n')}',
    );
  }

  if (note.lines.isNotEmpty) {
    final speakerById = <String, SyncSpeaker>{
      for (final speaker in note.speakers) speaker.id: speaker,
    };
    final transcriptLines = <String>[];
    for (final line in note.lines) {
      final timestamp = formatLumenNoteSeconds(line.start);
      final speakerName = speakerById[line.speaker]?.name.trim();
      final hasSpeaker = speakerName != null && speakerName.isNotEmpty;
      if (hasSpeaker) {
        transcriptLines.add('- **$speakerName** ($timestamp): ${line.text}');
      } else {
        transcriptLines.add('- ($timestamp) ${line.text}');
      }
    }
    sections.add(
      '## ${l10n.lumenNoteTranscriptSection}\n\n${transcriptLines.join('\n')}',
    );
  }

  return sections.join('\n\n');
}
