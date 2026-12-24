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

/// Removes from [text] the paragraphs of personas other than [invited], who
/// is the only one speaking in this turn. Models copy labels from earlier
/// replies. If nothing else would remain, the first paragraph stays without its
/// label, so the answer is never lost.
String keepOnlyInvitedPersona(
  String text, {
  required String invited,
  required Iterable<String> personaNames,
}) {
  final key = foldPtAscii(invited.trim());
  final segments = splitPersonaReply(text, [...personaNames, invited]);
  bool isInvited(PersonaReplySegment s) =>
      s.persona != null && foldPtAscii(s.persona!) == key;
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
