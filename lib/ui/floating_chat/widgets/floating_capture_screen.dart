import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/services/floating_chat_service.dart';
import 'package:memex/domain/models/floating_chat_mode.dart';
import 'package:memex/domain/models/writing_template.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/content_notice.dart';
import 'package:memex/ui/floating_chat/floating_chat_host.dart';
import 'package:memex/ui/floating_chat/view_models/floating_capture_viewmodel.dart';
import 'package:memex/ui/floating_chat/widgets/writing_template_manager_sheet.dart';
import 'package:memex/utils/user_storage.dart';

/// The compact capture sheet over the home screen (F15-04): Anotar, Foto or
/// Colar. Only the Guardar tap saves; Fechar, the backdrop and system back
/// discard. Closing returns to the screen below, as the chat sheet does.
class FloatingCaptureScreen extends StatefulWidget {
  const FloatingCaptureScreen({
    super.key,
    required this.viewModel,
    this.service,
  });

  final FloatingCaptureViewModel viewModel;
  final FloatingChatService? service;

  @override
  State<FloatingCaptureScreen> createState() => _FloatingCaptureScreenState();
}

class _FloatingCaptureScreenState extends State<FloatingCaptureScreen> {
  final TextEditingController _text = TextEditingController();

  FloatingCaptureViewModel get _vm => widget.viewModel;

  FloatingChatService get _service =>
      widget.service ?? FloatingChatService.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_vm.loadTemplates());
    // Colar reads the clipboard once the sheet is on screen (it has focus).
    if (_vm.mode == FloatingChatMode.paste) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _paste();
        if (_text.text.trim().isEmpty) {
          await _restoreDraft();
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreDraft());
    }
  }

  Future<void> _restoreDraft() async {
    final draft = await _vm.loadDraft();
    if (!mounted || draft == null || draft.isEmpty) return;
    if (_text.text.trim().isEmpty) {
      _text.text = draft;
      _text.selection = TextSelection.collapsed(offset: draft.length);
    }
  }

  @override
  void dispose() {
    unawaited(_vm.flushDraft());
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = await _vm.paste();
    if (text != null && mounted) _text.text = text;
  }

  Future<void> _onTemplateSelected(WritingTemplate template) async {
    if (_vm.saving) return;
    WritingTemplateApplyMode? mode = WritingTemplateApplyMode.replace;
    if (_text.text.trim().isNotEmpty) {
      mode = await _promptTemplateApplyMode();
      if (mode == null || !mounted) return;
    }
    final nextText = _vm.applyTemplate(_text.text, template, mode);
    _text.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    _vm.scheduleDraftSave(nextText);
  }

  Future<WritingTemplateApplyMode?> _promptTemplateApplyMode() {
    final l10n = UserStorage.l10n;
    return showDialog<WritingTemplateApplyMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(l10n.writingTemplateApplyTitle),
        content: Text(l10n.writingTemplateApplyMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('writing_template_apply_replace'),
            onPressed: () =>
                Navigator.of(ctx).pop(WritingTemplateApplyMode.replace),
            child: Text(l10n.writingTemplateReplace),
          ),
          FilledButton(
            key: const ValueKey('writing_template_apply_append'),
            onPressed: () =>
                Navigator.of(ctx).pop(WritingTemplateApplyMode.append),
            child: Text(l10n.writingTemplateAppend),
          ),
        ],
      ),
    );
  }

  Future<void> _openTemplateManager() async {
    if (_vm.saving) return;
    final picked = await WritingTemplateManagerSheet.show(
      context,
      viewModel: _vm,
    );
    if (picked != null && mounted) {
      await _onTemplateSelected(picked);
    }
  }

  Future<void> _save() async {
    final saved = await _vm.save(_text.text);
    if (saved && mounted) await closeFloatingSheet(context, _service);
  }

  Future<void> _close() async {
    if (_vm.saving) return;
    if (_text.text.trim().isNotEmpty) {
      await _vm.saveDraft(_text.text);
    } else {
      await _vm.flushDraft();
    }
    if (!mounted) return;
    return closeFloatingSheet(context, _service);
  }

  String _title() {
    final l10n = UserStorage.l10n;
    return switch (_vm.mode) {
      FloatingChatMode.photo => l10n.floatingCapturePhotoTitle,
      FloatingChatMode.paste => l10n.floatingCapturePasteTitle,
      _ => l10n.floatingCaptureNoteTitle,
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _close,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: () {},
              child: _buildSheet(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([_vm, _text]),
      builder: (context, _) {
        final canSave = _vm.canSave(_text.text) && !_vm.saving;
        return Material(
          color: AppColors.surface,
          shape: const RoundedRectangleBorder(
            side: BorderSide(color: AppColors.divider, width: 0.5),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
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
                  Text(
                    _title(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_vm.mode == FloatingChatMode.photo && _vm.image == null)
                    _buildPhotoChoice(),
                  if (_vm.image != null) _buildImagePreview(_vm.image!),
                  if (_vm.mode != FloatingChatMode.photo ||
                      _vm.image != null) ...[
                    _buildTemplateChipBar(),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _text,
                      enabled: !_vm.saving,
                      autofocus: _vm.mode == FloatingChatMode.note,
                      minLines: 1,
                      maxLines: 4,
                      onChanged: (value) => _vm.scheduleDraftSave(value),
                      decoration: InputDecoration(
                        hintText: _vm.mode == FloatingChatMode.photo
                            ? l10n.floatingCapturePhotoTextHint
                            : l10n.floatingCaptureTextHint,
                      ),
                    ),
                  ],
                  if (_vm.restoredDraft != null &&
                      _text.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      key: const Key('floating_capture_draft_banner'),
                      children: [
                        const Icon(
                          Icons.restore_rounded,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            l10n.horizonteCaptureDraftPreserved,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('floating_capture_discard_draft'),
                          onPressed: _vm.saving
                              ? null
                              : () async {
                                  _text.clear();
                                  await _vm.clearDraft();
                                },
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: Text(
                            l10n.delete,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_vm.clipboardEmpty && _text.text.trim().isEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.floatingCapturePasteEmpty,
                      style: const TextStyle(color: AppColors.warning),
                    ),
                  ],
                  if (_vm.saveFailed) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.floatingCaptureSaveFailed,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const ContentNoticeCaption(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      TextButton(
                        onPressed: _vm.saving ? null : _close,
                        style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48)),
                        child: Text(l10n.close),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: canSave ? _save : null,
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(88, 48)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_vm.saving) ...[
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Text(l10n.floatingCaptureSave),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTemplateChipBar() {
    final l10n = UserStorage.l10n;
    final templates = _vm.allTemplates(l10n);
    return SizedBox(
      key: const ValueKey('floating_capture_template_bar'),
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: templates.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final template = templates[index];
                return Center(
                  child: ActionChip(
                    key: ValueKey('floating_capture_template_${template.id}'),
                    onPressed:
                        _vm.saving ? null : () => _onTemplateSelected(template),
                    backgroundColor: AppColors.background,
                    side: const BorderSide(color: AppColors.controlBorder),
                    label: Text(
                      template.name,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: const ValueKey('floating_capture_manage_templates'),
            tooltip: l10n.writingTemplatesManage,
            onPressed: _vm.saving ? null : _openTemplateManager,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(
              Icons.tune_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Foto before a pick: the camera or the gallery, as the attachments do.
  Widget _buildPhotoChoice() {
    final l10n = UserStorage.l10n;
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
    );
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed:
                _vm.saving ? null : () => _vm.pickPhoto(ImageSource.camera),
            style: style,
            icon: const Icon(Icons.photo_camera_outlined, size: 18),
            label: Text(l10n.floatingCaptureCamera),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed:
                _vm.saving ? null : () => _vm.pickPhoto(ImageSource.gallery),
            style: style,
            icon: const Icon(Icons.photo_library_outlined, size: 18),
            label: Text(l10n.floatingCaptureGallery),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview(XFile image) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(image.path),
            width: double.infinity,
            height: 160,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(
              height: 160,
              child: Center(
                child: Icon(Icons.broken_image_outlined,
                    color: AppColors.textTertiary),
              ),
            ),
          ),
        ),
        Positioned(
          top: 4,
          right: 4,
          child: IconButton(
            key: const ValueKey('floating_capture_clear_image'),
            tooltip: UserStorage.l10n.delete,
            onPressed: _vm.saving ? null : _vm.clearImage,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.background.withValues(alpha: 0.75),
              minimumSize: const Size(48, 48),
            ),
            icon: const Icon(
              Icons.close,
              size: 18,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
