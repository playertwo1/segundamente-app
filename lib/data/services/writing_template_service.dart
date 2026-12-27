import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/l10n/app_localizations_ext.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Local-only storage and provider for built-in and custom writing templates.
///
/// Built-in templates are localized offline via [AppLocalizations].
/// Custom templates are persisted as JSON in [SharedPreferences] with no
/// network or AI dependencies.
class WritingTemplateService extends ChangeNotifier {
  WritingTemplateService({
    Future<SharedPreferences> Function()? prefsProvider,
    String Function()? idGenerator,
    DateTime Function()? clock,
  })  : _prefsProvider = prefsProvider ?? SharedPreferences.getInstance,
        _idGenerator = idGenerator ?? const Uuid().v4,
        _clock = clock ?? DateTime.now;

  static final WritingTemplateService instance = WritingTemplateService();

  static final _logger = getLogger('WritingTemplateService');

  @visibleForTesting
  static const String storageKey = 'writing_templates_custom_v1';

  @visibleForTesting
  static const String legacyStorageKey = 'custom_writing_templates_v1';

  static const String morningCheckInId = 'builtin_morning_checkin';
  static const String dailyGratitudeId = 'builtin_daily_gratitude';
  static const String weeklyReviewId = 'builtin_weekly_review';
  static const String meetingNotesId = 'builtin_meeting_notes';

  static const Set<String> builtInIds = <String>{
    morningCheckInId,
    dailyGratitudeId,
    weeklyReviewId,
    meetingNotesId,
  };

  final Future<SharedPreferences> Function() _prefsProvider;
  final String Function() _idGenerator;
  final DateTime Function() _clock;

  /// Returns the curated localized built-in writing templates.
  List<WritingTemplate> builtInTemplates([AppLocalizationsExt? l10n]) {
    final loc = l10n ?? UserStorage.l10n;
    return <WritingTemplate>[
      WritingTemplate(
        id: morningCheckInId,
        title: loc.writingTemplateMorningCheckInTitle,
        body: loc.writingTemplateMorningCheckInBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: dailyGratitudeId,
        title: loc.writingTemplateDailyGratitudeTitle,
        body: loc.writingTemplateDailyGratitudeBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: weeklyReviewId,
        title: loc.writingTemplateWeeklyReviewTitle,
        body: loc.writingTemplateWeeklyReviewBody,
        isBuiltIn: true,
      ),
      WritingTemplate(
        id: meetingNotesId,
        title: loc.writingTemplateMeetingNotesTitle,
        body: loc.writingTemplateMeetingNotesBody,
        isBuiltIn: true,
      ),
    ];
  }

  /// Loads persisted custom templates from local preferences, migrating any
  /// legacy entries stored under [legacyStorageKey].
  Future<List<WritingTemplate>> loadCustomTemplates() async {
    try {
      final prefs = await _prefsProvider();
      final raw = prefs.getString(storageKey);
      final currentTemplates = raw != null && raw.trim().isNotEmpty
          ? _decodeTemplatesList(raw, sourceKey: storageKey) ??
              <WritingTemplate>[]
          : <WritingTemplate>[];

      final legacyRaw = prefs.getString(legacyStorageKey);
      if (legacyRaw == null) {
        return List<WritingTemplate>.unmodifiable(currentTemplates);
      }

      final legacyTemplates = legacyRaw.trim().isEmpty
          ? <WritingTemplate>[]
          : _decodeTemplatesList(legacyRaw, sourceKey: legacyStorageKey);
      if (legacyTemplates == null) {
        // Legacy JSON is corrupt; warning already logged. Keep current data.
        return List<WritingTemplate>.unmodifiable(currentTemplates);
      }

      final merged = List<WritingTemplate>.of(currentTemplates);
      final existingIds = <String>{for (final t in merged) t.id};
      var addedLegacy = false;
      for (final legacy in legacyTemplates) {
        if (existingIds.add(legacy.id)) {
          merged.add(legacy);
          addedLegacy = true;
        }
      }

      if (addedLegacy || (raw == null && merged.isNotEmpty)) {
        await _saveCustomTemplates(merged);
      }
      await prefs.remove(legacyStorageKey);
      return List<WritingTemplate>.unmodifiable(merged);
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to load custom writing templates',
        error,
        stackTrace,
      );
      return const <WritingTemplate>[];
    }
  }

  List<WritingTemplate>? _decodeTemplatesList(
    String raw, {
    required String sourceKey,
  }) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        _logger
            .warning('Stored custom templates JSON ($sourceKey) is not a list');
        return null;
      }
      final templates = <WritingTemplate>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final parsed = WritingTemplate.fromJson(item);
          if (parsed != null && !builtInIds.contains(parsed.id)) {
            templates.add(parsed);
          }
        } else if (item is Map) {
          final parsed =
              WritingTemplate.fromJson(Map<String, dynamic>.from(item));
          if (parsed != null && !builtInIds.contains(parsed.id)) {
            templates.add(parsed);
          }
        }
      }
      return templates;
    } catch (error, stackTrace) {
      _logger.warning(
        'Failed to decode custom writing templates ($sourceKey)',
        error,
        stackTrace,
      );
      return null;
    }
  }

  /// Loads custom templates followed by built-in templates.
  Future<List<WritingTemplate>> loadAllTemplates({
    AppLocalizationsExt? l10n,
  }) async {
    final custom = await loadCustomTemplates();
    final builtIn = builtInTemplates(l10n);
    return List<WritingTemplate>.unmodifiable(<WritingTemplate>[
      ...custom,
      ...builtIn,
    ]);
  }

  /// Creates and persists a new custom template.
  Future<WritingTemplate> createTemplate({
    required String title,
    required String body,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedBody = body.trim();
    if (trimmedTitle.isEmpty || trimmedBody.isEmpty) {
      throw ArgumentError('Template title and body must not be empty');
    }

    final existing = List<WritingTemplate>.of(await loadCustomTemplates());
    final created = WritingTemplate(
      id: 'custom_${_idGenerator()}',
      title: trimmedTitle,
      body: trimmedBody,
      isBuiltIn: false,
      updatedAt: _clock().toUtc(),
    );
    existing.insert(0, created);
    await _saveCustomTemplates(existing);
    notifyListeners();
    return created;
  }

  /// Updates an existing custom template.
  Future<WritingTemplate> updateTemplate(WritingTemplate template) async {
    if (template.isBuiltIn || builtInIds.contains(template.id)) {
      throw ArgumentError('Built-in templates cannot be modified');
    }
    final trimmedTitle = template.title.trim();
    final trimmedBody = template.body.trim();
    if (trimmedTitle.isEmpty || trimmedBody.isEmpty) {
      throw ArgumentError('Template title and body must not be empty');
    }

    final existing = List<WritingTemplate>.of(await loadCustomTemplates());
    final index = existing.indexWhere((item) => item.id == template.id);
    if (index == -1) {
      throw StateError('Template ${template.id} not found');
    }

    final updated = template.copyWith(
      title: trimmedTitle,
      body: trimmedBody,
      isBuiltIn: false,
      updatedAt: _clock().toUtc(),
    );
    existing[index] = updated;
    await _saveCustomTemplates(existing);
    notifyListeners();
    return updated;
  }

  /// Deletes a custom template by [id].
  Future<void> deleteTemplate(String id) async {
    if (builtInIds.contains(id)) {
      throw ArgumentError('Built-in templates cannot be deleted');
    }
    final existing = List<WritingTemplate>.of(await loadCustomTemplates());
    final before = existing.length;
    existing.removeWhere((item) => item.id == id);
    if (existing.length == before) return;
    await _saveCustomTemplates(existing);
    notifyListeners();
  }

  Future<void> _saveCustomTemplates(List<WritingTemplate> templates) async {
    final prefs = await _prefsProvider();
    final encoded = jsonEncode(
      templates.map((template) => template.toJson()).toList(growable: false),
    );
    final saved = await prefs.setString(storageKey, encoded);
    if (!saved) {
      throw StateError('Failed to persist writing templates');
    }
  }
}
