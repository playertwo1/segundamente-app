import 'package:flutter/material.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/floating_chat/view_models/floating_capture_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

/// Modal bottom sheet for browsing built-in templates and creating, editing,
/// or deleting local custom writing templates.
class WritingTemplateManagerSheet extends StatelessWidget {
  const WritingTemplateManagerSheet({
    super.key,
    required this.viewModel,
  });

  final FloatingCaptureViewModel viewModel;

  /// Shows the sheet and returns a [WritingTemplate] if the user tapped one to
  /// insert into the capture composer.
  static Future<WritingTemplate?> show(
    BuildContext context, {
    required FloatingCaptureViewModel viewModel,
  }) {
    return showModalBottomSheet<WritingTemplate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: AppColors.divider, width: 0.5),
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => WritingTemplateManagerSheet(viewModel: viewModel),
    );
  }

  Future<void> _openEditor(
    BuildContext context, {
    WritingTemplate? existing,
  }) async {
    final result = await showDialog<({String name, String content})>(
      context: context,
      builder: (ctx) => _WritingTemplateEditorDialog(existing: existing),
    );
    if (result == null) return;
    if (existing == null) {
      await viewModel.createTemplate(
        name: result.name,
        content: result.content,
      );
    } else {
      await viewModel.updateTemplate(
        existing.copyWith(
          name: result.name,
          content: result.content,
        ),
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WritingTemplate template,
  ) async {
    final l10n = UserStorage.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(l10n.writingTemplateDeleteConfirmTitle),
        content: Text(l10n.writingTemplateDeleteConfirmMessage(template.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('writing_template_confirm_delete'),
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await viewModel.deleteTemplate(template.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            final builtIns = viewModel.builtInTemplates(l10n);
            final customs = viewModel.customTemplates;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.writingTemplatesTitle,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('writing_template_new_button'),
                        onPressed: () => _openEditor(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(l10n.writingTemplateCreate),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        _SectionHeader(
                            title: l10n.writingTemplatesCustomSection),
                        if (customs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              l10n.writingTemplatesEmptyCustom,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          )
                        else
                          for (final template in customs)
                            _TemplateTile(
                              template: template,
                              onTap: () => Navigator.of(context).pop(template),
                              onEdit: () =>
                                  _openEditor(context, existing: template),
                              onDelete: () => _confirmDelete(context, template),
                            ),
                        const SizedBox(height: 12),
                        _SectionHeader(
                          title: l10n.writingTemplatesBuiltInSection,
                        ),
                        for (final template in builtIns)
                          _TemplateTile(
                            template: template,
                            onTap: () => Navigator.of(context).pop(template),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.template,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final WritingTemplate template;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final preview = template.content.replaceAll('\n', ' ').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey('writing_template_tile_${template.id}'),
          onTap: onTap,
          contentPadding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          title: Text(
            template.name,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Text(
            preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          trailing: template.isBuiltIn
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('writing_template_edit_${template.id}'),
                      tooltip: l10n.writingTemplateEdit,
                      onPressed: onEdit,
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    IconButton(
                      key: ValueKey('writing_template_delete_${template.id}'),
                      tooltip: l10n.delete,
                      onPressed: onDelete,
                      constraints:
                          const BoxConstraints(minWidth: 48, minHeight: 48),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _WritingTemplateEditorDialog extends StatefulWidget {
  const _WritingTemplateEditorDialog({this.existing});

  final WritingTemplate? existing;

  @override
  State<_WritingTemplateEditorDialog> createState() =>
      _WritingTemplateEditorDialogState();
}

class _WritingTemplateEditorDialogState
    extends State<_WritingTemplateEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _contentController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _contentController =
        TextEditingController(text: widget.existing?.content ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.existing == null
            ? l10n.writingTemplateCreate
            : l10n.writingTemplateEdit,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('writing_template_name_field'),
              controller: _nameController,
              decoration: _inputDecoration(
                label: l10n.writingTemplateNameLabel,
                hint: l10n.writingTemplateNameHint,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('writing_template_content_field'),
              controller: _contentController,
              minLines: 4,
              maxLines: 8,
              decoration: _inputDecoration(
                label: l10n.writingTemplateContentLabel,
                hint: l10n.writingTemplateContentHint,
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.danger,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const ValueKey('writing_template_save_button'),
          onPressed: () {
            if (_nameController.text.trim().isEmpty ||
                _contentController.text.trim().isEmpty) {
              setState(() {
                _errorText = l10n.writingTemplateValidationRequired;
              });
              return;
            }
            Navigator.of(context).pop((
              name: _nameController.text,
              content: _contentController.text,
            ));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
