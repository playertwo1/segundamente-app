import 'package:memex/utils/mention_parser.dart';

/// One speaker's part of a main-chat reply. [persona] is null for the central
/// Segunda Mente answer.
typedef PersonaReplySegment = ({String? persona, String text});

final RegExp _speakerLabel = RegExp(
  r'^[ \t]*(?:\*\*([^*\n:]{1,60}):\*\*|\*\*([^*\n:]{1,60})\*\*[ \t]*:)[ \t]*',
  multiLine: true,
);

/// Splits a main-chat reply at `**Persona:**` lines whose name is one of
/// [personaNames]. Any other bold label stays inside the surrounding text.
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
    final label = (match.group(1) ?? match.group(2))!.trim();
    final name = namesByKey[foldPtAscii(label)];
    if (name == null) continue;
    close(match.start);
    speaker = name;
    start = match.end;
  }
  close(text.length);
  return segments;
}
