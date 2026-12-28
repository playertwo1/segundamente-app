import 'dart:async';

import 'package:flutter/material.dart';
import 'package:memex/data/services/writing_template_service.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';

/// Page for browsing built-in writing templates and creating, editing, or
/// deleting custom templates persisted locally.
///
/// When [onSelectTemplate] is provided (e.g., when opened from
/// `FloatingCaptureScreen`), tapping a template card selects it and pops back.
class WritingTemplatesPage extends StatefulWidget {
  const WritingTemplatesPage({
    super.key,
    this.service,
    this.onSelectTemplate,
  });

  final WritingTemplateService? service;
  final ValueChanged<WritingTemplate>? onSelectTemplate;

  @override
  State<WritingTemplatesPage> createState() => _WritingTemplatesPageState();
}

class _WritingTemplatesPageState extends State<WritingTemplatesPage> {
  static final _logger = getLogger('WritingTemplatesPage');

  late final WritingTemplateService _service =
      widget.service ?? WritingTemplateService.instance;

  List<WritingTemplate> _customTemplates = const <WritingTemplate>[];
  List<WritingTemplate> _builtInTemplates = const <WritingTemplate>[];
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceChanged);
    unawaited(_loadTemplates());
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    if (!mounted) return;
    unawaited(_loadTemplates());
  }

  Future<void> _loadTemplates() async {
    final custom = await _service.loadCustomTemplates();
    final builtIn = _service.builtInTemplates();
    if (!mounted) return;
    setState(() {
      _customTemplates = custom;
      _builtInTemplates = builtIn;
      _loading = false;
    });
  }

  void _clearErrorMessage() {
    if (_errorMessage == null || !mounted) return;
    setState(() {
      _errorMessage = null;
    });
  }

  Future<void> _openEditor({WritingTemplate? existing}) async {
    _clearErrorMessage();
    await showDialog<bool>(
      context: context,
      builder: (_) => _WritingTemplateEditorDialog(
        existing: existing,
        onSave: (title, body) async {
          if (existing == null) {
            await _service.createTemplate(title: title, body: body);
          } else {
            await _service.updateTemplate(
              existing.copyWith(title: title, body: body),
            );
          }
        },
      ),
    );
  }

  Future<void> _confirmDelete(WritingTemplate template) async {
    _clearErrorMessage();
    final l10n = UserStorage.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          l10n.writingTemplateDeleteConfirmTitle,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          l10n.writingTemplateDeleteConfirmMessage,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('writing_template_confirm_delete'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _service.deleteTemplate(template.id);
    } catch (error, stackTrace) {
      _logger.warning('Failed to delete writing template', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _errorMessage = UserStorage.l10n.deleteFailed(error.toString());
      });
    }
  }

  void _handleSelect(WritingTemplate template) {
    final callback = widget.onSelectTemplate;
    if (callback == null) return;
    Navigator.of(context).pop();
    callback(template);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return EditorialScaffold(
      title: l10n.writingTemplatesTitle,
      subtitle: l10n.writingTemplatesDescription,
      actions: [
        IconButton(
          key: const ValueKey('writing_templates_add_action'),
          tooltip: l10n.writingTemplatesNew,
          onPressed: () => _openEditor(),
          icon: const Icon(
            Icons.add,
            color: AppColors.primary,
          ),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                if (_errorMessage != null) ...[
                  _buildErrorBanner(_errorMessage!, l10n.close),
                  const SizedBox(height: 12),
                ],
                _buildSectionHeader(l10n.writingTemplatesCustomSection),
                const SizedBox(height: 8),
                if (_customTemplates.isEmpty)
                  _buildEmptyCustomCard(l10n)
                else
                  for (final template in _customTemplates) ...[
                    _buildTemplateCard(template),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 16),
                _buildSectionHeader(l10n.writingTemplatesBuiltInSection),
                const SizedBox(height: 8),
                for (final template in _builtInTemplates) ...[
                  _buildTemplateCard(template),
                  const SizedBox(height: 10),
                ],
              ],
            ),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton.icon(
          key: const ValueKey('writing_templates_new_button'),
          onPressed: () => _openEditor(),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          icon: const Icon(Icons.add, size: 18),
          label: Text(l10n.writingTemplatesNew),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message, String dismissTooltip) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('writing_templates_error_banner'),
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        decoration: BoxDecoration(
          color: AppColors.dangerSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.dangerBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline,
              size: 18,
              color: AppColors.danger,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.danger,
                  height: 1.35,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('writing_templates_error_dismiss'),
              tooltip: dismissTooltip,
              onPressed: _clearErrorMessage,
              icon: const Icon(
                Icons.close,
                size: 18,
                color: AppColors.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Semantics(
      header: true,
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildEmptyCustomCard(dynamic l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Text(
        l10n.writingTemplatesEmptyCustom,
        style: const TextStyle(
          fontSize: 14,
          color: AppColors.textSecondary,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _buildTemplateCard(WritingTemplate template) {
    final l10n = UserStorage.l10n;
    final preview = template.body
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .take(2)
        .join(' · ');

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.divider),
      ),
      child: InkWell(
        key: ValueKey('writing_template_card_${template.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: widget.onSelectTemplate != null
            ? () => _handleSelect(template)
            : (template.isBuiltIn
                ? null
                : () => _openEditor(existing: template)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            template.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (template.isBuiltIn) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.iconBgLight,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              l10n.writingTemplatesBuiltInBadge,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (!template.isBuiltIn) ...[
                IconButton(
                  key: ValueKey('writing_template_edit_${template.id}'),
                  tooltip: l10n.writingTemplatesEdit,
                  onPressed: () => _openEditor(existing: template),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
                IconButton(
                  key: ValueKey('writing_template_delete_${template.id}'),
                  tooltip: l10n.writingTemplatesDelete,
                  onPressed: () => _confirmDelete(template),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WritingTemplateEditorDialog extends StatefulWidget {
  const _WritingTemplateEditorDialog({
    required this.onSave,
    this.existing,
  });

  final WritingTemplate? existing;
  final Future<void> Function(String title, String body) onSave;

  @override
  State<_WritingTemplateEditorDialog> createState() =>
      _WritingTemplateEditorDialogState();
}

class _WritingTemplateEditorDialogState
    extends State<_WritingTemplateEditorDialog> {
  static final _logger = getLogger('WritingTemplatesPage');

  late final TextEditingController _titleController =
      TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _bodyController =
      TextEditingController(text: widget.existing?.body ?? '');
  String? _validationError;
  String? _saveError;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  bool _confirmingDiscard = false;

  String get _initialTitle => (widget.existing?.title ?? '').trim();
  String get _initialBody => (widget.existing?.body ?? '').trim();

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  bool _computeHasUnsavedChanges() {
    return _titleController.text.trim() != _initialTitle ||
        _bodyController.text.trim() != _initialBody;
  }

  void _onFieldChanged() {
    final isDirty = _computeHasUnsavedChanges();
    if (isDirty != _hasUnsavedChanges ||
        _validationError != null ||
        _saveError != null) {
      setState(() {
        _hasUnsavedChanges = isDirty;
        _validationError = null;
        _saveError = null;
      });
    }
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if (title.isEmpty || body.isEmpty) {
      setState(() {
        _validationError = UserStorage.l10n.writingTemplateValidationEmpty;
        _saveError = null;
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _validationError = null;
      _saveError = null;
    });

    try {
      await widget.onSave(title, body);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      _logger.warning('Failed to save writing template', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = UserStorage.l10n.saveFailed(error.toString());
      });
    }
  }

  Future<void> _confirmDiscardAndPop() async {
    if (_isSaving || _confirmingDiscard) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop(false);
      return;
    }
    _confirmingDiscard = true;
    try {
      final l10n = UserStorage.l10n;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            l10n.writingTemplateDiscardConfirmTitle,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
          content: Text(
            l10n.writingTemplateDiscardConfirmMessage,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              key: const ValueKey('writing_template_discard_keep'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              key: const ValueKey('writing_template_discard_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: Text(l10n.discardButton),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        Navigator.of(context).pop(false);
      }
    } finally {
      _confirmingDiscard = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return PopScope<bool>(
      canPop: !_isSaving && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmDiscardAndPop());
      },
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          widget.existing == null
              ? l10n.writingTemplatesNew
              : l10n.writingTemplatesEdit,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('writing_template_title_field'),
                controller: _titleController,
                enabled: !_isSaving,
                autofocus: true,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _onFieldChanged(),
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: l10n.writingTemplateTitleLabel,
                  hintText: l10n.writingTemplateTitleHint,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('writing_template_body_field'),
                controller: _bodyController,
                enabled: !_isSaving,
                minLines: 4,
                maxLines: 8,
                onChanged: (_) => _onFieldChanged(),
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: l10n.writingTemplateBodyLabel,
                  hintText: l10n.writingTemplateBodyHint,
                  alignLabelWithHint: true,
                ),
              ),
              if (_validationError != null) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _validationError!,
                    key: const ValueKey('writing_template_validation_error'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              if (_saveError != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: const ValueKey('writing_template_save_error'),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.dangerBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.error_outline,
                            size: 16,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _saveError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.danger,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('writing_template_cancel_button'),
            onPressed:
                _isSaving ? null : () => unawaited(_confirmDiscardAndPop()),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('writing_template_save_button'),
            onPressed: _isSaving ? null : () => unawaited(_submit()),
            child: _isSaving
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          key: ValueKey('writing_template_save_progress'),
                          strokeWidth: 2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(l10n.floatingCaptureSave),
                    ],
                  )
                : Text(l10n.floatingCaptureSave),
          ),
        ],
      ),
    );
  }
}
