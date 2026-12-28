import 'package:memex/utils/mention_parser.dart';

/// One speaker's part of a main-chat reply. [persona] is null for the central
/// Segunda Mente answer.
typedef PersonaReplySegment = ({String? persona, String text});

final RegExp _speakerLabel = RegExp(
  r'^[ \t]*(?:\*\*([^*\n:]{1,60}):\*\*|\*\*([^*\n:]{1,60})\*\*[ \t]*:'
  r'|([^*\n:]{1,60}):)[ \t]*',
  multiLine: true,
);

/// Splits a main-chat reply at `**Persona:**` lines whose name is one of
/// [personaNames], with or without the bold that models sometimes leave out. Any
/// other label stays inside the surrounding text.
List<PersonaReplySegment> splitPersonaReply(
  String text,
  Iterable<String> personaNames,
) {
  final namesByKey = {
    for (final name in personaNames)
      if (name.trim().isNotEmpty) foldPtAscii(name.trim()): name.trim(),
  };
  final segments = <PersonaReplySegment>[];
  String? speaker;
  var start = 0;

  void close(int end) {
    final part = text.substring(start, end).trim();
    if (part.isNotEmpty) segments.add((persona: speaker, text: part));
  }

  for (final match in _speakerLabel.allMatches(text)) {
    final label = (match.group(1) ?? match.group(2) ?? match.group(3))!.trim();
    final name = namesByKey[foldPtAscii(label)];
    if (name == null) continue;
    close(match.start);
    speaker = name;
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
  final invitedKeys = {for (final name in invitedList) foldPtAscii(name)};
  final segments = splitPersonaReply(text, [...personaNames, ...invitedList]);
  bool isInvited(PersonaReplySegment s) =>
      s.persona != null && invitedKeys.contains(foldPtAscii(s.persona!));
  if (segments.every((s) => s.persona == null || isInvited(s))) return text;

  final kept = [
    for (final s in segments)
      if (s.persona == null)
        s.text
      else if (isInvited(s))
        '**${s.persona}:** ${s.text}',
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
