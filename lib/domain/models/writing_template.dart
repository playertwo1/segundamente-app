/// How a writing template is applied when the capture composer already has text.
enum WritingTemplateApplyMode {
  replace,
  append,
}

/// A reusable local journal writing template (built-in or user-authored).
class WritingTemplate {
  const WritingTemplate({
    required this.id,
    required this.name,
    required this.content,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final String content;
  final bool isBuiltIn;

  WritingTemplate copyWith({
    String? id,
    String? name,
    String? content,
    bool? isBuiltIn,
  }) {
    return WritingTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      content: content ?? this.content,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'content': content,
      };

  static WritingTemplate? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final content = raw['content'];
    if (id is! String || name is! String || content is! String) {
      return null;
    }
    final trimmedId = id.trim();
    final trimmedName = name.trim();
    final trimmedContent = content.trim();
    if (trimmedId.isEmpty || trimmedName.isEmpty || trimmedContent.isEmpty) {
      return null;
    }
    return WritingTemplate(
      id: trimmedId,
      name: trimmedName,
      content: content,
      isBuiltIn: false,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is WritingTemplate &&
            other.id == id &&
            other.name == name &&
            other.content == content &&
            other.isBuiltIn == isBuiltIn;
  }

  @override
  int get hashCode => Object.hash(id, name, content, isBuiltIn);
}

/// Applies [templateContent] to [existingText] according to [mode].
///
/// When [existingText] is blank, the template content is returned directly
/// regardless of [mode].
String applyWritingTemplate({
  required String existingText,
  required String templateContent,
  required WritingTemplateApplyMode mode,
}) {
  if (existingText.trim().isEmpty || mode == WritingTemplateApplyMode.replace) {
    return templateContent;
  }
  return '${existingText.trimRight()}\n\n$templateContent';
}
