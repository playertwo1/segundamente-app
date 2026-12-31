import 'dart:convert';

import 'package:memex/l10n/app_localizations_ext.dart';

/// One finished action of the assistant, as the summary needs to see it.
typedef AgentWorkStep = ({String toolName, String args});

enum _Subject { records, notes, tasks }

/// Says in plain words what the assistant did: "Li 2 notas e 1 registro".
///
/// Only actions with a known meaning are counted, and each file once, however
/// many times it was opened. Returns null when none of them is known, so the
/// caller can fall back to the number of actions.
String? describeAgentWork(Iterable<AgentWorkStep> steps, AgentChatCopy copy) {
  final read = <_Subject, Set<String>>{};
  final saved = <_Subject, Set<String>>{};
  var searched = false;
  var unnamed = 0;

  void add(Map<_Subject, Set<String>> into, _Subject subject, String? name) =>
      (into[subject] ??= {}).add(name ?? '#${unnamed++}');

  for (final step in steps) {
    final args = _decode(step.args);
    switch (step.toolName.toLowerCase()) {
      case 'read':
      case 'batchread':
        for (final path in _paths(args)) {
          // A pattern does not say how many files it opened.
          if (path.contains(RegExp(r'[*?\[{]'))) {
            searched = true;
          } else if (_subjectOf(path) case final subject?) {
            add(read, subject, path);
          }
        }
      case 'inspect_timeline_card':
      case 'get_card_metadata':
        add(read, _Subject.records, _factId(args));
      case 'write':
      case 'edit':
        for (final path in _paths(args)) {
          if (_subjectOf(path) case final subject?) add(saved, subject, path);
        }
      case 'save_timeline_card':
        add(saved, _Subject.records, _factId(args));
      case 'create_todo_proposal':
        add(saved, _Subject.tasks, null);
      case 'grep':
      case 'glob':
      case 'search_timeline_cards':
        searched = true;
    }
  }

  final parts = [
    if (read.isNotEmpty)
      copy.workRead(_count(read, copy))
    else if (searched)
      copy.workSearched,
    if (saved[_Subject.tasks] case final tasks?)
      copy.workProposed(copy.workTasks(tasks.length)),
    if (saved.keys.any((subject) => subject != _Subject.tasks))
      copy.workSaved(
        _count({...saved}..remove(_Subject.tasks), copy),
      ),
  ];
  if (parts.isEmpty) return null;
  final text = parts.join(', ');
  return text[0].toUpperCase() + text.substring(1);
}

String _count(Map<_Subject, Set<String>> found, AgentChatCopy copy) => [
      if (found[_Subject.records] case final names?)
        copy.workRecords(names.length),
      if (found[_Subject.notes] case final names?) copy.workNotes(names.length),
    ].join(copy.workAnd);

_Subject? _subjectOf(String path) {
  final folders = path.split('/').toSet();
  if (folders.contains('PKM')) return _Subject.notes;
  if (folders.contains('Cards') || folders.contains('Facts')) {
    return _Subject.records;
  }
  return null;
}

Object? _decode(String args) {
  try {
    return jsonDecode(args);
  } on FormatException {
    return null;
  }
}

String? _factId(Object? args) =>
    args is Map ? args['fact_id']?.toString() : null;

Iterable<String> _paths(Object? args) sync* {
  if (args is! Map) return;
  for (final key in const ['file_path', 'path', 'file_patterns']) {
    final value = args[key];
    if (value is String) yield value;
    if (value is List) yield* value.whereType<String>();
  }
}
