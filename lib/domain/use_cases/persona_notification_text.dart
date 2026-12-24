/// Turns a chat message into the plain text an Android notification can show.
///
/// Notifications do not render Markdown, so markers and link targets would
/// appear as noise. The "view source" link is dropped: tapping the
/// notification already opens the conversation.
abstract final class PersonaNotificationText {
  static final _internalLink = RegExp(r'\[[^\]]*\]\(memex://[^)]*\)');
  static final _link = RegExp(r'!?\[([^\]]*)\]\([^)]*\)');
  static final _lineMarker =
      RegExp(r'^[ \t]*(?:#{1,6}|>)[ \t]+', multiLine: true);
  static final _bullet = RegExp(r'^[ \t]*[-*][ \t]+', multiLine: true);
  static final _emphasis = RegExp(r'\*\*|__|~~|`');
  static final _singleAsterisk = RegExp(r'\*([^*\n]+)\*');
  static final _blankLines = RegExp(r'\n\s*\n+');

  static String fromMessage(String content) => content
      .replaceAll(_internalLink, '')
      .replaceAllMapped(_link, (match) => match[1]!)
      .replaceAll(_lineMarker, '')
      .replaceAll(_bullet, '• ')
      .replaceAll(_emphasis, '')
      .replaceAllMapped(_singleAsterisk, (match) => match[1]!)
      .replaceAll(_blankLines, '\n')
      .trim();
}
