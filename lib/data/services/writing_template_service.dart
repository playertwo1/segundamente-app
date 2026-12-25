import 'dart:convert';

import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local, deterministic storage for built-in and user-authored writing
/// templates. Uses [SharedPreferences] only — zero network or LLM calls.
class WritingTemplateService {
  WritingTemplateService({
    Future<SharedPreferences> Function()? prefsProvider,
    DateTime Function()? now,
  })  : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
        _now = now ?? DateTime.now;

  static final _logger = getLogger('WritingTemplateService');

  /// SharedPreferences key storing the JSON array of custom templates.
  static const String storageKey = 'custom_writing_templates_v1';

  final Future<SharedPreferences> Function() _prefsProvider;
  final DateTime Function() _now;
  int _idCounter = 0;

  /// Localized built-in writing templates available offline by default.
  List<WritingTemplate> builtInTemplates(AppLocalizations l10n) {
    return <WritingTemplate>[
      WritingTemplate(
        id: 'built_in_morning_check_in',
        name: l10n.writingTemplateMorningCheckInName,
        content: l10n.writingTemplateMorningCheckInBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: 'built_in_daily_gratitude',
        name: l10n.writingTemplateDailyGratitudeName,
        content: l10n.writingTemplateDailyGratitudeBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: 'built_in_weekly_review',
        name: l10n.writingTemplateWeeklyReviewName,
        content: l10n.writingTemplateWeeklyReviewBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: 'built_in_meeting_notes',
        name: l10n.writingTemplateMeetingNotesName,
        content: l10n.writingTemplateMeetingNotesBody,
        isBuiltIn: true,
      ),
    ];
  }

  /// Loads all user-authored templates persisted in local preferences.
  Future<List<WritingTemplate>> loadCustomTemplates() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.trim().isEmpty) return const <WritingTemplate>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <WritingTemplate>[];
      final templates = <WritingTemplate>[];
      for (final item in decoded) {
        final parsed = WritingTemplate.fromJson(item);
        if (parsed != null) templates.add(parsed);
      }
      return templates;
    } catch (error, stackTrace) {
      _logger.warning(
          'Could not load custom writing templates', error, stackTrace);
      return const <WritingTemplate>[];
    }
  }

  /// Loads built-in templates followed by user-authored custom templates.
  Future<List<WritingTemplate>> loadAllTemplates(AppLocalizations l10n) async {
    final custom = await loadCustomTemplates();
    return <WritingTemplate>[
      ...builtInTemplates(l10n),
      ...custom,
    ];
  }

  /// Creates and persists a new custom writing template.
  Future<WritingTemplate> createCustomTemplate({
    required String name,
    required String content,
  }) async {
    final trimmedName = name.trim();
    final trimmedContent = content.trim();
    if (trimmedName.isEmpty || trimmedContent.isEmpty) {
      throw ArgumentError('Template name and content must not be empty.');
    }
    final existing = await loadCustomTemplates();
    final id = 'custom_${_now().microsecondsSinceEpoch}_${_idCounter++}';
    final created = WritingTemplate(
      id: id,
      name: trimmedName,
      content: content.trimRight(),
      isBuiltIn: false,
    );
    await _saveCustomTemplates(<WritingTemplate>[...existing, created]);
    return created;
  }

  /// Updates an existing custom writing template by [template.id].
  Future<WritingTemplate> updateCustomTemplate(WritingTemplate template) async {
    if (template.isBuiltIn) {
      throw ArgumentError('Built-in writing templates cannot be edited.');
    }
    final trimmedName = template.name.trim();
    final trimmedContent = template.content.trim();
    if (trimmedName.isEmpty || trimmedContent.isEmpty) {
      throw ArgumentError('Template name and content must not be empty.');
    }
    final existing = await loadCustomTemplates();
    final index = existing.indexWhere((t) => t.id == template.id);
    if (index < 0) {
      throw StateError('Writing template not found: ${template.id}');
    }
    final updated = template.copyWith(
      name: trimmedName,
      content: template.content.trimRight(),
      isBuiltIn: false,
    );
    final next = List<WritingTemplate>.of(existing);
    next[index] = updated;
    await _saveCustomTemplates(next);
    return updated;
  }

  /// Deletes a custom writing template by [id].
  Future<void> deleteCustomTemplate(String id) async {
    final existing = await loadCustomTemplates();
    final next = existing.where((t) => t.id != id).toList();
    if (next.length == existing.length) return;
    await _saveCustomTemplates(next);
  }

  Future<void> _saveCustomTemplates(List<WritingTemplate> templates) async {
    final prefs = await _prefsProvider();
    final payload = jsonEncode(templates.map((t) => t.toJson()).toList());
    await prefs.setString(storageKey, payload);
  }
}
