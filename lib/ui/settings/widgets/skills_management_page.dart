import 'dart:io';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:memex/utils/safe_archive_path.dart';
import 'package:path/path.dart' as path;

import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// Skills directory browser & downloader.
/// Root is `_UserSettings/skills/` under the user workspace.
class SkillsManagementPage extends StatefulWidget {
  const SkillsManagementPage({super.key});

  @override
  State<SkillsManagementPage> createState() => _SkillsManagementPageState();
}

class _SkillsManagementPageState extends State<SkillsManagementPage> {
  final List<String> _pathStack = [];
  List<FileSystemEntity> _entries = [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _skillsRoot;

  bool get _hasWorkspace => _skillsRoot != null && _pathStack.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final userId = await UserStorage.getUserId();
      if (userId == null || userId.isEmpty) {
        if (mounted) {
          setState(() {
            _entries = [];
            _errorMessage = UserStorage.l10n.skillsUserNotFound;
            _isLoading = false;
          });
        }
        return;
      }
      final settingsPath =
          FileSystemService.instance.getUserSettingsPath(userId);
      final root = path.join(settingsPath, 'skills');
      final dir = Directory(root);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _skillsRoot = root;
      _pathStack
        ..clear()
        ..add(root);
      await _loadEntries();
    } catch (_) {
      if (mounted) {
        setState(() {
          _entries = [];
          _errorMessage = UserStorage.l10n.skillsDirectoryLoadFailed;
          _isLoading = false;
        });
      }
    }
  }

  String get _currentDir => _pathStack.last;

  Future<void> _loadEntries() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    final target = _currentDir;
    // A slow listing must not fill the folder opened after it.
    bool isCurrent() => mounted && target == _currentDir;
    try {
      final dir = Directory(target);
      final list = await dir.list().toList();
      list.sort((a, b) {
        final aIsDir = a is Directory;
        final bIsDir = b is Directory;
        if (aIsDir != bIsDir) return aIsDir ? -1 : 1;
        return path.basename(a.path).compareTo(path.basename(b.path));
      });
      if (isCurrent()) {
        setState(() {
          _entries = list;
          _errorMessage = null;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (isCurrent()) {
        setState(() {
          _entries = [];
          _errorMessage = UserStorage.l10n.skillsDirectoryLoadFailed;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _retryLoad() async {
    if (!_hasWorkspace) {
      await _init();
    } else {
      await _loadEntries();
    }
  }

  void _enterDirectory(String dirPath) {
    _pathStack.add(dirPath);
    _loadEntries();
  }

  bool get _canGoBack => _pathStack.length > 1;

  void _goBack() {
    if (!_canGoBack) return;
    _pathStack.removeLast();
    _loadEntries();
  }

  String get _displayPath {
    if (_skillsRoot == null) return '';
    final rel = path.relative(_currentDir, from: _skillsRoot!);
    return rel == '.' ? '/' : '/$rel';
  }

  // ── Delete ──────────────────────────────────────────────────────────────

  Future<void> _deleteEntry(FileSystemEntity entity) async {
    final l10n = UserStorage.l10n;
    final name = path.basename(entity.path);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(l10n.deleteConfirm),
        content: Text(l10n.deleteConfirmMessage(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.deleteConfirm,
                style: const TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await entity.delete(recursive: true);
      if (mounted) {
        ToastHelper.showSuccess(context, l10n.deleteSuccess);
      }
      await _loadEntries();
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, l10n.deleteFailed(e));
      }
    }
  }

  // ── New Folder ──────────────────────────────────────────────────────────

  Future<void> _showNewFolderDialog() async {
    final l10n = UserStorage.l10n;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: l10n.newFolder,
        labelText: l10n.folderName,
        autofocus: true,
        cancelLabel: l10n.cancel,
        confirmLabel: l10n.confirm,
        validator: (v) => _validateName(v, l10n),
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await Directory(path.join(_currentDir, name)).create(recursive: true);
      if (mounted) ToastHelper.showSuccess(context, l10n.createSuccess);
      await _loadEntries();
    } catch (e) {
      if (mounted) ToastHelper.showError(context, l10n.createFailed(e));
    }
  }

  // ── New File ────────────────────────────────────────────────────────────

  Future<void> _showNewFileDialog() async {
    final l10n = UserStorage.l10n;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: l10n.newFile,
        labelText: l10n.fileName,
        autofocus: true,
        cancelLabel: l10n.cancel,
        confirmLabel: l10n.confirm,
        validator: (v) => _validateName(v, l10n),
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final filePath = path.join(_currentDir, name);
      await File(filePath).create(recursive: true);
      if (mounted) ToastHelper.showSuccess(context, l10n.createSuccess);
      await _loadEntries();
      // Open the newly created file for editing.
      if (mounted) _openFileEditor(filePath);
    } catch (e) {
      if (mounted) ToastHelper.showError(context, l10n.createFailed(e));
    }
  }

  String? _validateName(String? v, dynamic l10n) {
    if (v == null || v.trim().isEmpty) return l10n.nameRequired;
    if (v.contains('/') || v.contains('..')) return l10n.nameInvalid;
    return null;
  }

  // ── File View / Edit ────────────────────────────────────────────────────

  void _openFileEditor(String filePath) {
    final displayPath = _skillsRoot == null
        ? '/${path.basename(filePath)}'
        : '/${path.relative(filePath, from: _skillsRoot!)}';
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FileEditorPage(
          filePath: filePath,
          displayPath: displayPath,
        ),
      ),
    );
  }

  // ── Download ────────────────────────────────────────────────────────────

  Future<void> _showDownloadDialog() async {
    final l10n = UserStorage.l10n;
    final url = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: l10n.downloadSkill,
        description: l10n.downloadToCurrentDir(_displayPath),
        hintText: l10n.urlHint,
        labelText: 'URL',
        cancelLabel: l10n.cancel,
        confirmLabel: l10n.confirm,
        validator: (v) {
          if (v == null || v.trim().isEmpty) return l10n.invalidUrl;
          final uri = Uri.tryParse(v.trim());
          if (uri == null || !uri.hasScheme) return l10n.invalidUrl;
          return null;
        },
      ),
    );
    if (url == null || url.isEmpty) return;
    await _downloadAndExtract(url);
  }

  Future<void> _downloadAndExtract(String url) async {
    final l10n = UserStorage.l10n;
    showDialog(
      context: context,
      barrierDismissible: false,
      // Back must not close it: the end of the download pops this dialog.
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.cardBackground,
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Expanded(child: Text(l10n.downloading)),
            ],
          ),
        ),
      ),
    );

    try {
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      final response = await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data!;
      final archive = ZipDecoder().decodeBytes(bytes);

      // Detect whether all entries share a common top-level directory.
      final commonRoot = _detectCommonRoot(archive);
      String extractBase = _currentDir;

      if (commonRoot == null) {
        // No common root in zip — create a wrapper directory.
        final folderName = _deriveZipName(url, response.headers);
        extractBase = safeArchivePath(_currentDir, folderName);
        await Directory(extractBase).create(recursive: true);
      }

      // Check every entry before writing any of them.
      final targets = {
        for (final file in archive)
          file: safeArchivePath(extractBase, file.name),
      };
      for (final MapEntry(key: file, value: filePath) in targets.entries) {
        if (file.isFile) {
          final outFile = File(filePath);
          await outFile.parent.create(recursive: true);
          await outFile.writeAsBytes(file.content as List<int>);
        } else {
          await Directory(filePath).create(recursive: true);
        }
      }

      if (mounted) {
        Navigator.pop(context);
        ToastHelper.showSuccess(context, l10n.downloadSuccess);
      }
      await _loadEntries();
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ToastHelper.showError(context, l10n.downloadFailed(e));
      }
    }
  }

  /// Returns the common top-level directory name if all archive entries share
  /// one (e.g. `my-skill`), or null if entries are at the root level.
  String? _detectCommonRoot(Archive archive) {
    String? commonRoot;
    for (final file in archive) {
      var name = file.name;
      // Strip trailing slash for directory entries.
      if (name.endsWith('/')) name = name.substring(0, name.length - 1);
      final slashIdx = name.indexOf('/');
      // A top-level entry with no sub-path (e.g. the root dir itself) — skip.
      if (slashIdx < 0) continue;
      final topDir = name.substring(0, slashIdx);
      if (commonRoot == null) {
        commonRoot = topDir;
      } else if (topDir != commonRoot) {
        return null;
      }
    }
    return commonRoot;
  }

  /// Derive folder name from the HTTP response, mimicking how macOS Archive
  /// Utility names the wrapper directory: use the zip filename from the
  /// Content-Disposition header, strip `.zip`.
  String _deriveZipName(String url, Headers headers) {
    // 1. Content-Disposition header — the authoritative source.
    final cd = headers.value('content-disposition');
    if (cd != null) {
      final match = RegExp(r'filename[*]?=["\s]*([^";]+)').firstMatch(cd);
      if (match != null) {
        var name = match.group(1)!.trim();
        if (name.toLowerCase().endsWith('.zip')) {
          name = name.substring(0, name.length - 4);
        }
        if (name.isNotEmpty) return name;
      }
    }

    // 2. URL last path segment if it looks like a .zip filename.
    final uri = Uri.tryParse(url);
    if (uri != null) {
      final lastSeg = uri.pathSegments.lastOrNull ?? '';
      if (lastSeg.toLowerCase().endsWith('.zip')) {
        return lastSeg.substring(0, lastSeg.length - 4);
      }
    }

    // 3. Fallback.
    return 'skill';
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: _canGoBack ? AppBackButton(onTap: _goBack) : null,
          title: Text(
            l10n.skillsManagement,
            style: HorizonteTokens.displayStyle(fontSize: 22),
          ),
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          actions: [
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: l10n.newFolder,
              onPressed: _hasWorkspace ? _showNewFolderDialog : null,
            ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.note_add_outlined),
              tooltip: l10n.newFile,
              onPressed: _hasWorkspace ? _showNewFileDialog : null,
            ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.download),
              tooltip: l10n.downloadSkill,
              onPressed: _hasWorkspace ? _showDownloadDialog : null,
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Breadcrumb path bar
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.divider, width: 0.5),
                  bottom: BorderSide(color: AppColors.divider, width: 0.5),
                ),
              ),
              child: Text(
                _displayPath,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: AgentLogoLoading())
                  : _errorMessage != null
                      ? EditorialStateView(
                          message: _errorMessage!,
                          actionLabel: l10n.retry,
                          onAction: _retryLoad,
                        )
                      : _entries.isEmpty
                          ? EditorialStateView(
                              message: l10n.skillsManagementEmpty,
                            )
                          : ListView.builder(
                              itemCount: _entries.length,
                              itemBuilder: (context, index) {
                                final entity = _entries[index];
                                final isDir = entity is Directory;
                                final name = path.basename(entity.path);
                                return ListTile(
                                  leading: Icon(
                                    isDir
                                        ? Icons.folder
                                        : Icons.insert_drive_file,
                                    color: isDir
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                  title: Text(name),
                                  trailing: IconButton(
                                    tooltip: UserStorage.l10n.delete,
                                    icon: const Icon(Icons.delete,
                                        size: 20, color: AppColors.danger),
                                    onPressed: () => _deleteEntry(entity),
                                  ),
                                  onTap: isDir
                                      ? () => _enterDirectory(entity.path)
                                      : () => _openFileEditor(entity.path),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.labelText,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.validator,
    this.description,
    this.hintText,
    this.autofocus = false,
  });

  final String title;
  final String? description;
  final String? hintText;
  final String labelText;
  final bool autofocus;
  final String cancelLabel;
  final String confirmLabel;
  final FormFieldValidator<String> validator;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      controller: _controller,
      autofocus: widget.autofocus,
      decoration: InputDecoration(
        hintText: widget.hintText,
        labelText: widget.labelText,
        border: const OutlineInputBorder(),
      ),
      validator: widget.validator,
    );

    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.cardBackground,
      title: Text(widget.title),
      content: Form(
        key: _formKey,
        child: widget.description == null
            ? field
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.description!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  field,
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.cancelLabel),
        ),
        TextButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, _controller.text.trim());
            }
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// File editor page (view & edit)
// ─────────────────────────────────────────────────────────────────────────────

class _FileEditorPage extends StatefulWidget {
  final String filePath;
  final String? displayPath;
  const _FileEditorPage({required this.filePath, this.displayPath});

  @override
  State<_FileEditorPage> createState() => _FileEditorPageState();
}

class _FileEditorPageState extends State<_FileEditorPage> {
  late final TextEditingController _contentCtrl;
  String _originalContent = '';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasChanges = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _contentCtrl = TextEditingController();
    _loadFile();
  }

  Future<void> _loadFile() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final content = await File(widget.filePath).readAsString();
      if (!mounted) return;
      _originalContent = content;
      _contentCtrl.text = content;
      setState(() {
        _hasChanges = false;
        _loadError = null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = UserStorage.l10n.skillsFileLoadFailed;
        _isLoading = false;
      });
    }
  }

  Future<void> _save() async {
    if (_isSaving || !_hasChanges || _loadError != null) return;
    final l10n = UserStorage.l10n;
    setState(() => _isSaving = true);
    try {
      final text = _contentCtrl.text;
      await File(widget.filePath).writeAsString(text);
      if (!mounted) return;
      setState(() {
        _originalContent = text;
        _hasChanges = false;
        _isSaving = false;
      });
      ToastHelper.showSuccess(context, l10n.saveSuccess);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ToastHelper.showError(context, l10n.saveFailed(e));
    }
  }

  Future<bool> _showDiscardDialog() async {
    final l10n = UserStorage.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(l10n.discardChangesTitle),
        content: Text(l10n.discardChangesMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.discardButton,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final fileName = path.basename(widget.filePath);
    final pathLabel = widget.displayPath ?? '/$fileName';
    final canSave =
        !_isLoading && _loadError == null && _hasChanges && !_isSaving;
    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showDiscardDialog();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: AppBackButton(
            onTap: () => Navigator.maybePop(context),
          ),
          title: Text(fileName, overflow: TextOverflow.ellipsis),
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          actions: [
            if (_hasChanges)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    l10n.skillsUnsavedLabel,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ),
              ),
            TextButton(
              onPressed: canSave ? _save : null,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                disabledForegroundColor: AppColors.textTertiary,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(l10n.save),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(color: AppColors.divider, width: 0.5),
                  bottom: BorderSide(color: AppColors.divider, width: 0.5),
                ),
              ),
              child: Text(
                pathLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                      color: AppColors.textSecondary,
                    ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: AgentLogoLoading())
                  : _loadError != null
                      ? EditorialStateView(
                          message: _loadError!,
                          actionLabel: l10n.retry,
                          onAction: _loadFile,
                        )
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: TextField(
                            controller: _contentCtrl,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              border: const OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: AppColors.divider),
                              ),
                              enabledBorder: const OutlineInputBorder(
                                borderSide:
                                    BorderSide(color: AppColors.divider),
                              ),
                              focusedBorder: const OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: AppColors.controlBorder,
                                ),
                              ),
                              labelText: l10n.fileContent,
                              labelStyle: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                              alignLabelWithHint: true,
                            ),
                            onChanged: (value) {
                              final dirty = value != _originalContent;
                              if (dirty != _hasChanges) {
                                setState(() => _hasChanges = dirty);
                              }
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
