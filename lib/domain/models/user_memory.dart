/// One thing the assistant remembers about the person: an item still in the
/// recent buffer, or one line of the long-term profile.
class UserMemoryEntry {
  const UserMemoryEntry({
    required this.text,
    this.section,
    this.memoryId,
    this.profileLine,
    this.createdAt,
    this.sourceRecordId,
    this.fromConversation = false,
    this.declared = false,
  });

  final String text;

  /// Heading of the profile it is under.
  final String? section;

  /// Set for an item of the recent buffer.
  final String? memoryId;

  /// The line exactly as stored, set for a line of the profile.
  final String? profileLine;

  final DateTime? createdAt;

  /// Record it came from. Null when it was not kept: never guessed.
  final String? sourceRecordId;

  /// Remembered during a conversation, with no record behind it.
  final bool fromConversation;

  /// Written or corrected by the person.
  final bool declared;

  bool get isRecent => profileLine == null;
}

/// The last time the profile was rewritten, with what was lost, what came in
/// and the memories that caused it. Waits for the person's choice.
class UserMemoryUpdate {
  const UserMemoryUpdate({
    required this.before,
    required this.after,
    required this.because,
    this.at,
  });

  final List<String> before;
  final List<String> after;
  final List<String> because;
  final DateTime? at;
}

/// Reviewable view of the stored memory (`memory.json`).
class UserMemory {
  const UserMemory({
    this.recent = const [],
    this.profile = const [],
    this.update,
  });

  factory UserMemory.fromJson(Map<String, dynamic> json) {
    final profile = json['archived_memory'] as String? ?? '';
    final origins = _map(json['profile_origins']);
    final declared = {..._strings(json['declared_lines'])};
    final entries = <UserMemoryEntry>[];
    String? section;
    for (final line in profile.split('\n')) {
      if (_heading.hasMatch(line)) {
        section = plainMemoryLine(line.replaceFirst(_heading, ''));
        continue;
      }
      final text = plainMemoryLine(line);
      if (text.isEmpty) continue;
      final origin = _map(origins[text]);
      entries.add(
        UserMemoryEntry(
          text: text,
          section: section,
          profileLine: line,
          createdAt: _date(origin['created_at']),
          sourceRecordId: _text(origin['source_fact_id']),
          fromConversation: _isConversation(origin['source_agent']),
          declared: declared.contains(text),
        ),
      );
    }

    final recent = [
      for (final item in _items(json['recent_buffer']).reversed)
        if (_text(item['content']) case final text?)
          UserMemoryEntry(
            text: text,
            section: _text(item['subject']),
            memoryId: _text(item['memory_id']) ?? '',
            createdAt: _date(item['created_at']),
            sourceRecordId: _text(item['source_fact_id']),
            fromConversation: _isConversation(item['source_agent']),
            declared: item['declared'] == true,
          ),
    ];

    return UserMemory(
      recent: recent,
      profile: entries,
      update: _update(json, profile),
    );
  }

  /// Newest first.
  final List<UserMemoryEntry> recent;
  final List<UserMemoryEntry> profile;
  final UserMemoryUpdate? update;

  bool get isEmpty => recent.isEmpty && profile.isEmpty;

  static UserMemoryUpdate? _update(Map<String, dynamic> json, String profile) {
    final review = _map(json['profile_review']);
    final previous = review['previous_profile'];
    if (previous is! String) return null;
    final old = memoryProfileLines(previous);
    final now = memoryProfileLines(profile);
    final before = [
      for (final line in old)
        if (!now.contains(line)) line,
    ];
    if (before.isEmpty) return null;
    return UserMemoryUpdate(
      at: _date(review['at']),
      before: before,
      after: [
        for (final line in now)
          if (!old.contains(line)) line,
      ],
      because: [
        for (final item in _items(review['because']))
          if (_text(item['content']) case final text?) text,
      ],
    );
  }

  static final _heading = RegExp(r'^\s*#{1,6}\s+');

  // These two read records in the background; any other agent was talking.
  static bool _isConversation(Object? agent) =>
      agent is String && agent != 'memory_agent' && agent != 'comment_agent';

  static Map<String, dynamic> _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  static List<Map<String, dynamic>> _items(Object? value) => [
        if (value is List)
          for (final item in value)
            if (item is Map) Map<String, dynamic>.from(item),
      ];

  static List<String> _strings(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

final _linePrefix = RegExp(r'^\s*(?:[-*+]\s+|\d+[.)]\s+)?');

/// Bullet or number at the start of a profile line, to keep when it changes.
String memoryLinePrefix(String line) => _linePrefix.stringMatch(line) ?? '';

/// A profile line without its Markdown marks.
String plainMemoryLine(String line) => line
    .replaceFirst(_linePrefix, '')
    .replaceAll(RegExp(r'\*\*|__|`'), '')
    .trim();

/// The memories in a profile, without headings or Markdown marks.
List<String> memoryProfileLines(String profile) => [
      for (final line in profile.split('\n'))
        if (!UserMemory._heading.hasMatch(line))
          if (plainMemoryLine(line) case final text when text.isNotEmpty) text,
    ];
