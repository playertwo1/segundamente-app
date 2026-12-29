import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/utils/mention_parser.dart';

/// One speaker's part of a main-chat reply. [persona] is null for the central
/// Segunda Mente answer. [replyTo] is the persona addressed by a label such as
/// `**Ana → Bia:**`, or null when the label names no other known persona.
typedef PersonaReplySegment = ({String? persona, String? replyTo, String text});

final RegExp _speakerLabel = RegExp(
  r'^[ \t]*(?:\*\*([^*\n:]{1,130}):\*\*|\*\*([^*\n:]{1,130})\*\*[ \t]*:'
  r'|([^*\n:]{1,130}):)[ \t]*',
  multiLine: true,
);

final RegExp _replyArrow = RegExp('→|->');

/// Names match without accents, case, repeated spaces or apostrophes: models
/// swap `'` for `’`, and prompts carry the name on a single line.
String _nameKey(String name) => foldPtAscii(name.trim())
    .replaceAll(RegExp("['’]"), '')
    .replaceAll(RegExp(r'\s+'), ' ');

/// The label that opens a persona's paragraph.
String personaLabel(String name, {String? replyTo}) =>
    replyTo == null ? '**$name:**' : '**$name → $replyTo:**';

/// Splits a main-chat reply at `**Persona:**` lines whose name is one of
/// [personaNames], with or without the bold that models sometimes leave out. Any
/// other label stays inside the surrounding text.
List<PersonaReplySegment> splitPersonaReply(
  String text,
  Iterable<String> personaNames,
) {
  final namesByKey = {
    for (final name in personaNames)
      if (name.trim().isNotEmpty) _nameKey(name): name.trim(),
  };
  final segments = <PersonaReplySegment>[];
  String? speaker;
  String? target;
  var start = 0;

  void close(int end) {
    final part = text.substring(start, end).trim();
    if (part.isNotEmpty) {
      segments.add((persona: speaker, replyTo: target, text: part));
    }
  }

  for (final match in _speakerLabel.allMatches(text)) {
    final label = (match.group(1) ?? match.group(2) ?? match.group(3))!.trim();
    final parts = label.split(_replyArrow);
    if (parts.length > 2) continue;
    final name = namesByKey[_nameKey(parts.first)];
    if (name == null) continue;
    final addressed =
        parts.length == 2 ? namesByKey[_nameKey(parts.last)] : null;
    // `Curador -> leitura: ...` is prose; only bold marks a label for sure.
    if (parts.length == 2 && addressed == null && match.group(3) != null) {
      continue;
    }
    close(match.start);
    speaker = name;
    target = addressed == name ? null : addressed;
    start = match.end;
  }
  close(text.length);
  return segments;
}

/// Removes from [text] the paragraphs of personas other than [invited]. Models
/// copy labels from earlier replies. If nothing else would remain, the first
/// paragraph stays without its label, so the answer is never lost.
String keepOnlyInvitedPersonas(
  String text, {
  required Iterable<String> invited,
  required Iterable<String> personaNames,
}) {
  final invitedList = [
    for (final name in invited)
      if (name.trim().isNotEmpty) name.trim(),
  ];
  final invitedKeys = {for (final name in invitedList) _nameKey(name)};
  final segments = splitPersonaReply(text, [...personaNames, ...invitedList]);
  bool isInvited(PersonaReplySegment s) =>
      s.persona != null && invitedKeys.contains(_nameKey(s.persona!));
  if (segments.every((s) => s.persona == null || isInvited(s))) return text;

  final kept = [
    for (final s in segments)
      if (s.persona == null)
        s.text
      else if (isInvited(s))
        '${personaLabel(s.persona!, replyTo: s.replyTo)} ${s.text}',
  ];
  return kept.isEmpty ? segments.first.text : kept.join('\n\n');
}

/// Removes from [text] the paragraphs of personas other than [invited], who
/// is the only one speaking in this turn.
String keepOnlyInvitedPersona(
  String text, {
  required String invited,
  required Iterable<String> personaNames,
}) =>
    keepOnlyInvitedPersonas(
      text,
      invited: [invited],
      personaNames: personaNames,
    );

/// Turns a finished reply into segments with stable authors. A target counts
/// only when that persona already spoke; a name shared by two personas keeps
/// the name and gets no ID.
List<DiscussionSegment> buildDiscussionSegments(
  String text,
  Iterable<({String id, String name})> personas,
) {
  final idsByKey = <String, Set<String>>{};
  for (final persona in personas) {
    idsByKey.putIfAbsent(_nameKey(persona.name), () => {}).add(persona.id);
  }
  final segments = <DiscussionSegment>[];
  final lastByName = <String, String>{};
  for (final part in splitPersonaReply(text, personas.map((p) => p.name))) {
    final id = 's${segments.length}';
    final name = part.persona;
    final ids = name == null ? null : idsByKey[_nameKey(name)];
    segments.add(
      DiscussionSegment(
        id: id,
        text: part.text,
        authorId: ids?.length == 1 ? ids!.first : null,
        authorName: name,
        replyTo: part.replyTo == null ? null : lastByName[part.replyTo],
      ),
    );
    if (name != null) lastByName[name] = id;
  }
  return segments;
}
