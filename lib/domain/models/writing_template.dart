/// How a writing template should be applied onto an existing capture draft.
enum TemplateApplyMode {
  /// Replaces the entire draft with the template body.
  replace,

  /// Appends the template body below the existing draft text.
  append,
}

/// Result of applying a [WritingTemplate] to a draft string.
class WritingTemplateApplication {
  const WritingTemplateApplication({
    required this.text,
    required this.cursorOffset,
  });

  final String text;
  final int cursorOffset;
}

/// A reusable writing template for structured journal entries.
///
/// Built-in templates are localized and read-only (`isBuiltIn == true`).
/// Custom templates are created by the user and persisted locally.
class WritingTemplate {
  const WritingTemplate({
    required this.id,
    required this.title,
    required this.body,
    this.isBuiltIn = false,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String body;
  final bool isBuiltIn;
  final DateTime? updatedAt;

  WritingTemplate copyWith({
    String? id,
    String? title,
    String? body,
    bool? isBuiltIn,
    DateTime? updatedAt,
  }) {
    return WritingTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Applies this template to [currentText] using [mode] and returns the
  /// resulting text together with a cursor offset positioned ready to write.
  WritingTemplateApplication applyTo(
    String currentText, {
    required TemplateApplyMode mode,
  }) {
    if (mode == TemplateApplyMode.replace || currentText.trim().isEmpty) {
      return WritingTemplateApplication(
        text: body,
        cursorOffset: computeCursorOffset(body),
      );
    }

    final prefix = '${currentText.trimRight()}\n\n';
    final combined = '$prefix$body';
    return WritingTemplateApplication(
      text: combined,
      cursorOffset: prefix.length + computeCursorOffset(body),
    );
  }

  /// Computes a convenient initial cursor offset inside [content].
  ///
  /// Places the cursor at the end of the first prompt line ending with `: ` or
  /// `- `, or at the end of [content] if no such prompt line is found.
  static int computeCursorOffset(String content) {
    var offset = 0;
    final lines = content.split('\n');
    for (final line in lines) {
      final lineEnd = offset + line.length;
      if (line.endsWith(': ') || line.endsWith(':** ') || line.endsWith('- ')) {
        return lineEnd;
      }
      offset = lineEnd + 1;
    }
    return content.length;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'body': body,
      if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    };
  }

  static WritingTemplate? fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final rawTitle = json['title'] ?? json['name'];
    final rawBody = json['body'] ?? json['content'];
    final id = rawId is String ? rawId.trim() : '';
    final title = rawTitle is String ? rawTitle.trim() : '';
    final body = rawBody is String ? rawBody : '';
    if (id.isEmpty || title.isEmpty || body.trim().isEmpty) {
      return null;
    }
    final rawUpdatedAt = json['updatedAt'];
    return WritingTemplate(
      id: id,
      title: title,
      body: body,
      isBuiltIn: false,
      updatedAt:
          rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WritingTemplate &&
        other.id == id &&
        other.title == title &&
        other.body == body &&
        other.isBuiltIn == isBuiltIn &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(id, title, body, isBuiltIn, updatedAt);
}
