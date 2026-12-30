import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:logging/logging.dart';
import 'package:memex/domain/models/character_editor.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/ui/character/view_models/character_edit_viewmodel.dart';
import 'package:memex/ui/character/widgets/persona_daily_message_settings_card.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/avatar_picker.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/local_image.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';

@visibleForTesting
String characterImageImportFailureMessage(String? errorMessage) =>
    UserStorage.l10n.operationFailed(
      errorMessage ?? UserStorage.l10n.unknownError,
    );

/// AI character config screen. Receives [viewModel] from parent (Compass-style).
class CharacterConfigScreen extends StatefulWidget {
  const CharacterConfigScreen({super.key, required this.viewModel});

  final CharacterViewModel viewModel;

  @override
  State<CharacterConfigScreen> createState() => _CharacterConfigScreenState();
}

class _CharacterConfigScreenState extends State<CharacterConfigScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _scheduleLoad();
  }

  // The route builder creates a fresh ViewModel whenever it rebuilds (e.g.
  // after returning from the editor); it starts empty, so load it too.
  @override
  void didUpdateWidget(CharacterConfigScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) _scheduleLoad();
  }

  void _scheduleLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final succeeded = await widget.viewModel.loadCharacters();
      if (!succeeded && mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.loadCharacterFailed(
            widget.viewModel.errorMessage ?? UserStorage.l10n.unknownError,
          ),
        );
      }
    });
  }

  Future<void> _toggleCharacterEnabled(
      CharacterViewModel vm, CharacterModel character, bool enabled) async {
    final succeeded = await vm.setCharacterEnabled(character, enabled);
    if (!mounted) return;
    if (succeeded) {
      ToastHelper.showSuccess(context,
          enabled ? UserStorage.l10n.enabled : UserStorage.l10n.disabled);
    } else {
      ToastHelper.showError(
        context,
        UserStorage.l10n.operationFailed(
          vm.errorMessage ?? UserStorage.l10n.unknownError,
        ),
      );
    }
  }

  Future<void> _showAddCharacterDialog(CharacterViewModel vm) async {
    final result = await context.push(AppRoutes.characterEdit);
    if (result == true && mounted) vm.loadCharacters();
  }

  Future<void> _showEditCharacterDialog(
      CharacterViewModel vm, CharacterModel character) async {
    final result = await context.push(
      AppRoutes.characterEdit,
      extra: character,
    );
    if (result == true && mounted) vm.loadCharacters();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return EditorialScaffold(
          title: l10n.personasMenu,
          actions: [
            IconButton(
              icon: const Icon(Icons.download_rounded, size: 24),
              onPressed: () async {
                final result = await context.push(AppRoutes.tavernImport);
                if (result != null && mounted) vm.loadCharacters();
              },
              tooltip: l10n.importCharacterCard,
            ),
            IconButton(
              icon: const Icon(Icons.add, size: 24),
              onPressed: () => _showAddCharacterDialog(vm),
              tooltip: l10n.addCharacter,
            ),
          ],
          body: vm.isLoading && vm.characters.isEmpty
              ? const Center(child: AgentLogoLoading())
              : vm.characters.isEmpty
                  ? EditorialStateView(
                      message:
                          '${l10n.noCharacters}. ${l10n.personasEmptyBody}',
                      actionLabel: l10n.addCharacter,
                      onAction: () => _showAddCharacterDialog(vm),
                    )
                  : _buildPersonas(vm),
        );
      },
    );
  }

  /// One persona at a time; the portraits below switch between them.
  Widget _buildPersonas(CharacterViewModel vm) {
    final l10n = UserStorage.l10n;
    final index = _selectedIndex.clamp(0, vm.characters.length - 1);
    final selected = vm.characters[index];
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : HorizonteTokens.tabDuration,
                child: _buildPersona(selected),
              ),
              const SizedBox(height: 16),
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.personaJoinsConversations,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    value: selected.enabled,
                    onChanged: (enabled) =>
                        _toggleCharacterEnabled(vm, selected, enabled),
                    activeThumbColor: AppColors.onPrimary,
                    activeTrackColor: AppColors.primary,
                    inactiveThumbColor: AppColors.textPrimary,
                    inactiveTrackColor: AppColors.divider,
                  ),
                ),
              ),
              const Divider(
                height: 1,
                indent: 20,
                endIndent: 20,
                color: AppColors.divider,
              ),
              EditorialRow(
                key: const ValueKey('persona_edit_row'),
                title: l10n.personaEdit,
                trailing: const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                onTap: () => _showEditCharacterDialog(vm, selected),
              ),
              EditorialRow(
                key: const ValueKey('persona_daily_entry_row'),
                title: l10n.personaDailyTitle,
                subtitle: l10n.personaDailyDesc,
                trailing: const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                onTap: () => _openDailyMessageSettings(vm),
              ),
            ],
          ),
        ),
        if (vm.characters.length > 1)
          Container(
            key: const ValueKey('persona_wheel_section'),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: PersonaWheel(
              semanticLabel: l10n.personaChoose,
              names: vm.characters.map((c) => c.name).toList(growable: false),
              selectedIndex: index,
              onSelect: (index) => setState(() => _selectedIndex = index),
              portraitBuilder: (index, size) => CharacterAvatar(
                avatar: vm.characters[index].avatar,
                name: vm.characters[index].name,
                size: size,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPersona(CharacterModel character) {
    // Something she would say, when the persona has an opening line.
    final phrase = character.firstMessage?.trim().split('\n').first ?? '';
    return Padding(
      key: ValueKey('persona_${character.id}'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ExcludeSemantics(
              child: CharacterAvatar(
                avatar: character.avatar,
                name: character.name,
                size: 144,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              character.name,
              textAlign: TextAlign.center,
              style: HorizonteTokens.displayStyle(fontSize: 28, height: 1.15),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            character.tags.isNotEmpty
                ? character.tags.join(', ')
                : UserStorage.l10n.noTags,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          if (phrase.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              phrase,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: HorizonteTokens.displayStyle(fontSize: 19, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDailyMessageSettings(CharacterViewModel vm) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 16, bottom: 16),
          child: PersonaDailyMessageSettingsCard(characters: vm.characters),
        ),
      ),
    );
  }
}

/// Character edit page (create / edit)
class CharacterEditPage extends StatefulWidget {
  const CharacterEditPage({super.key, required this.viewModel});

  final CharacterEditViewModel viewModel;

  @override
  State<CharacterEditPage> createState() => _CharacterEditPageState();
}

class _CharacterEditPageState extends State<CharacterEditPage> {
  final Logger _logger = getLogger('CharacterEditPage');
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _tagsController = TextEditingController();
  final _interestFilterController = TextEditingController();
  final _personaController = TextEditingController();
  final _firstMessageController = TextEditingController();
  final _systemPromptController = TextEditingController();
  final _postHistoryController = TextEditingController();
  final _mesExampleController = TextEditingController();
  bool _allowImmediatePop = false;

  String _avatarValueForSave = '';
  String _avatarPreview = '';
  bool _hasPickedAvatar = false;
  String? _chatBackgroundValue;
  String? _chatBackgroundPreview;

  CharacterModel? get _character => widget.viewModel.character;
  List<Map<String, dynamic>> get _worldEntries => widget.viewModel.worldEntries;
  List<Map<String, dynamic>> get _memoryEntries =>
      widget.viewModel.memoryEntries;

  @override
  void initState() {
    super.initState();
    if (_character != null) {
      _nameController.text = _character!.name;
      _tagsController.text = _character!.tags.join(', ');
      _interestFilterController.text = _character!.interestFilter ?? '';
      _personaController.text = _character!.persona;
      _firstMessageController.text = _character!.firstMessage ?? '';
      _systemPromptController.text = _character!.systemPromptOverride ?? '';
      _postHistoryController.text = _character!.postHistoryInstructions ?? '';
      _mesExampleController.text = _character!.mesExample ?? '';
      _avatarValueForSave = _character!.avatar ?? '';
      _avatarPreview = _character!.avatar ?? '';
      _hasPickedAvatar =
          _character!.avatar != null && _character!.avatar!.isNotEmpty;
      _chatBackgroundValue = _character!.chatBackground;
      _chatBackgroundPreview = _character!.chatBackground;
      unawaited(_loadCharacterData());
    }
    if (_avatarValueForSave.isEmpty) {
      _avatarValueForSave = 'companion_${_nameController.text}';
    }
    if (_avatarPreview.isEmpty) {
      _avatarPreview = _avatarValueForSave;
    }
    _nameController.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    // Only auto-derive avatar from name if user hasn't explicitly picked one
    if (!_hasPickedAvatar) {
      final seed = 'companion_${_nameController.text}';
      setState(() {
        _avatarValueForSave = seed;
        _avatarPreview = seed;
      });
    }
  }

  Future<void> _loadCharacterData() async {
    final succeeded = await widget.viewModel.load();
    if (!succeeded && mounted) {
      ToastHelper.showError(
        context,
        UserStorage.l10n.loadCharacterFailed(
          widget.viewModel.errorMessage ?? UserStorage.l10n.unknownError,
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _tagsController.dispose();
    _interestFilterController.dispose();
    _personaController.dispose();
    _firstMessageController.dispose();
    _systemPromptController.dispose();
    _postHistoryController.dispose();
    _mesExampleController.dispose();
    super.dispose();
  }

  void _pickAvatar() async {
    final picked = await showAvatarPicker(
      context,
      _avatarPreview,
      onPickGallery: _pickImageFromGallery,
    );
    if (picked != null && mounted) {
      setState(() {
        _avatarValueForSave = picked;
        if (!isImageAvatar(picked)) {
          _avatarPreview = picked;
        }
        _hasPickedAvatar = true;
      });
    }
  }

  Future<String?> _pickImageFromGallery() async {
    try {
      final pickedPath = await pickAvatarImageFromGallery();
      if (pickedPath == null) return null;

      final imported = await widget.viewModel.importImage(pickedPath);
      if (imported == null) {
        if (mounted) {
          ToastHelper.showError(
            context,
            characterImageImportFailureMessage(widget.viewModel.errorMessage),
          );
        }
        return null;
      }
      if (!mounted) return null;
      setState(() {
        _avatarPreview = imported.absolutePath;
      });
      return imported.relativePath;
    } catch (e) {
      _logger.warning('Failed to pick avatar image: $e');
      if (mounted) {
        ToastHelper.showError(
            context, UserStorage.l10n.operationFailed(e.toString()));
      }
      return null;
    }
  }

  Future<void> _pickChatBackground() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
      );
      if (picked == null) return;

      final imported = await widget.viewModel.importImage(picked.path);
      if (imported == null) {
        if (mounted) {
          ToastHelper.showError(
            context,
            characterImageImportFailureMessage(widget.viewModel.errorMessage),
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _chatBackgroundValue = imported.relativePath;
        _chatBackgroundPreview = imported.absolutePath;
      });
    } catch (e) {
      _logger.warning('Failed to pick chat background: $e');
      if (mounted) {
        ToastHelper.showError(
            context, UserStorage.l10n.operationFailed(e.toString()));
      }
    }
  }

  void _removeChatBackground() {
    setState(() {
      _chatBackgroundValue = null;
      _chatBackgroundPreview = null;
    });
  }

  Widget _buildChatBackgroundPicker() {
    final preview = _chatBackgroundPreview;
    final hasBackground =
        preview != null && preview.isNotEmpty && File(preview).existsSync();

    return Stack(
      children: [
        Semantics(
          button: true,
          label: UserStorage.l10n.chooseChatBackgroundImage,
          child: GestureDetector(
            key: const ValueKey('character_chat_background_picker'),
            onTap: _pickChatBackground,
            child: ExcludeSemantics(
              child: Container(
                width: double.infinity,
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                  image: hasBackground
                      ? DecorationImage(
                          image: LocalImage.provider(preview),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: hasBackground
                    ? null
                    : Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.add_photo_alternate_outlined,
                                size: 32, color: AppColors.textTertiary),
                            const SizedBox(height: 8),
                            Text(
                              UserStorage.l10n.chooseChatBackgroundImage,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
        if (hasBackground)
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              key: const ValueKey('character_remove_chat_background'),
              onPressed: _removeChatBackground,
              tooltip: UserStorage.l10n.removeImageTooltip,
              constraints: const BoxConstraints(
                minWidth: 48,
                minHeight: 48,
              ),
              padding: EdgeInsets.zero,
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  size: 16,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final tags = _tagsController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    final succeeded = await widget.viewModel.save(
      CharacterDraft(
        characterId: _character?.id,
        name: _nameController.text,
        tags: tags,
        interestFilter: _interestFilterController.text,
        persona: _personaController.text,
        enabled: _character?.enabled ?? true,
        avatar: _avatarValueForSave.isEmpty ? null : _avatarValueForSave,
        firstMessage: _firstMessageController.text,
        systemPromptOverride: _systemPromptController.text,
        postHistoryInstructions: _postHistoryController.text,
        mesExample: _mesExampleController.text,
        chatBackground: _chatBackgroundValue,
        worldEntries: _worldEntries,
        memoryEntries: _memoryEntries,
      ),
    );
    if (!mounted) return;
    if (!succeeded) {
      ToastHelper.showError(
        context,
        UserStorage.l10n.saveFailed(
          widget.viewModel.errorMessage ?? UserStorage.l10n.unknownError,
        ),
      );
      return;
    }

    _allowImmediatePop = true;
    ToastHelper.showSuccess(
      context,
      _character == null
          ? UserStorage.l10n.createSuccess
          : UserStorage.l10n.updateSuccess,
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final l10n = UserStorage.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(l10n.confirmDelete),
        content: Text(l10n.confirmDeleteCharacter(_character!.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final succeeded = await widget.viewModel.delete();
    if (!mounted) return;
    if (!succeeded) {
      ToastHelper.showError(
        context,
        l10n.deleteFailed(widget.viewModel.errorMessage ?? l10n.unknownError),
      );
      return;
    }
    // Rebuilds PopScope first, so leaving does not ask about unsaved changes.
    setState(() => _allowImmediatePop = true);
    ToastHelper.showSuccess(context, l10n.deleteSuccess);
    Navigator.of(context).pop(true);
  }

  Future<bool> _showDiscardDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.discardChangesTitle),
        content: Text(UserStorage.l10n.discardChangesMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(UserStorage.l10n.discardButton),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _handleBackNavigation() async {
    if (_allowImmediatePop) {
      Navigator.of(context).pop();
      return;
    }

    final shouldPop = await _showDiscardDialog();
    if (shouldPop && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowImmediatePop,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showDiscardDialog();
        if (shouldPop && context.mounted) {
          _allowImmediatePop = true;
          Navigator.of(context).pop(result);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.cardBackground,
        appBar: AppBar(
          title: Text(
            _character == null
                ? UserStorage.l10n.newCharacter
                : UserStorage.l10n.editCharacter,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          centerTitle: true,
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          elevation: 0,
          leading: AppBackButton(onTap: _handleBackNavigation),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: ListenableBuilder(
                listenable: widget.viewModel,
                builder: (_, __) => TextButton(
                  onPressed: widget.viewModel.isSaving ? null : _save,
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: widget.viewModel.isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          UserStorage.l10n.save,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                key: const ValueKey('character_role_limits_banner'),
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HorizonteTokens.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: HorizonteTokens.divider),
                ),
                child: Text(
                  (Localizations.maybeLocaleOf(context)?.languageCode ?? 'pt')
                          .toLowerCase()
                          .startsWith('pt')
                      ? 'Estilo e tom não concedem acesso automático a ferramentas ou dados.'
                      : 'Style and tone do not grant automatic access to tools or data.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
              // Avatar — tap to change
              Center(
                child: Semantics(
                  button: true,
                  label: UserStorage.l10n.chooseAvatar,
                  child: GestureDetector(
                    key: const ValueKey('character_avatar_picker'),
                    onTap: _pickAvatar,
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                width: 2.5,
                              ),
                            ),
                            child: CharacterAvatar(
                              key: ValueKey(_avatarPreview),
                              avatar: _avatarPreview.isEmpty
                                  ? null
                                  : _avatarPreview,
                              name: _nameController.text,
                              size: 82,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.edit,
                                  size: 13, color: AppColors.textTertiary),
                              const SizedBox(width: 4),
                              Text(
                                UserStorage.l10n.chooseAvatar,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.characterName),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                decoration:
                    _buildInputDecoration(UserStorage.l10n.characterNameHint),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return UserStorage.l10n.pleaseEnterCharacterName;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.tagsLabel),
              const SizedBox(height: 8),
              TextFormField(
                controller: _tagsController,
                style: const TextStyle(fontSize: 16),
                decoration: _buildInputDecoration(UserStorage.l10n.tagsHint),
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.characterInterestFilterLabel),
              const SizedBox(height: 8),
              _buildMultilineField(
                key: const ValueKey('character_interest_filter'),
                controller: _interestFilterController,
                hint: UserStorage.l10n.characterInterestFilterHint,
                minLines: 2,
              ),
              const SizedBox(height: 24),
              // Chat background image picker
              _buildLabel(UserStorage.l10n.chatBackground),
              const SizedBox(height: 8),
              _buildChatBackgroundPicker(),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.characterPersonaLabel),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.divider),
                ),
                child: TextFormField(
                  controller: _personaController,
                  decoration: InputDecoration(
                    hintText: UserStorage.l10n.characterPersonaHint,
                    hintStyle: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(20),
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: null,
                  minLines: 15,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return UserStorage.l10n.pleaseEnterCharacterPersona;
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.firstMessageLabel),
              const SizedBox(height: 8),
              _buildMultilineField(
                controller: _firstMessageController,
                hint: UserStorage.l10n.firstMessageHint,
                minLines: 3,
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.systemPromptOverrideLabel),
              const SizedBox(height: 8),
              _buildMultilineField(
                controller: _systemPromptController,
                hint: UserStorage.l10n.systemPromptOverrideHint,
                minLines: 4,
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.postHistoryInstructionsLabel),
              const SizedBox(height: 8),
              _buildMultilineField(
                controller: _postHistoryController,
                hint: UserStorage.l10n.postHistoryInstructionsHint,
                minLines: 3,
              ),
              const SizedBox(height: 24),
              _buildLabel(UserStorage.l10n.mesExampleLabel),
              const SizedBox(height: 8),
              _buildMultilineField(
                controller: _mesExampleController,
                hint: UserStorage.l10n.mesExampleHint,
                minLines: 4,
              ),
              const SizedBox(height: 32),
              // --- World Book Section ---
              _buildSectionHeader(
                title: UserStorage.l10n.worldBookTitle,
                subtitle: UserStorage.l10n.worldBookSubtitle,
                onAdd: _addWorldEntry,
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: widget.viewModel,
                builder: (_, __) => Column(
                  children: _worldEntries
                      .asMap()
                      .entries
                      .map((e) => _buildWorldEntryTile(e.key, e.value))
                      .toList(),
                ),
              ),
              const SizedBox(height: 24),
              // --- Character Memory Section ---
              _buildSectionHeader(
                title: UserStorage.l10n.characterMemoryTitle,
                subtitle: UserStorage.l10n.characterMemorySubtitle,
                onAdd: _addMemoryEntry,
              ),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: widget.viewModel,
                builder: (_, __) => Column(
                  children: _memoryEntries
                      .asMap()
                      .entries
                      .map((e) => _buildMemoryEntryTile(e.key, e.value))
                      .toList(),
                ),
              ),
              const SizedBox(height: 32),
              if (_character != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ListenableBuilder(
                    listenable: widget.viewModel,
                    builder: (_, __) => TextButton.icon(
                      key: const ValueKey('character_delete'),
                      onPressed: widget.viewModel.isDeleting ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      label: Text(UserStorage.l10n.personaDelete),
                    ),
                  ),
                ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // World Book & Memory entry management
  // ---------------------------------------------------------------------------

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required VoidCallback onAdd,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline, size: 22),
          color: AppColors.primary,
          onPressed: onAdd,
          tooltip: UserStorage.l10n.addTooltip,
        ),
      ],
    );
  }

  void _addWorldEntry() {
    _showWorldEntryDialog(null, null);
  }

  void _addMemoryEntry() {
    _showMemoryEntryDialog(null, null);
  }

  Widget _buildWorldEntryTile(int index, Map<String, dynamic> entry) {
    final keys = ((entry['keys'] as List?) ?? []).join(', ');
    final comment = (entry['comment'] as String?) ?? '';
    final content = (entry['content'] as String?) ?? '';
    final enabled = entry['enabled'] != false;
    final constant = entry['constant'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: enabled ? AppColors.background : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: constant
              ? AppColors.primary.withValues(alpha: 0.3)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (constant)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(UserStorage.l10n.constantBadge,
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.primary)),
                ),
              Expanded(
                child: Text(
                  comment.isNotEmpty
                      ? comment
                      : (keys.isNotEmpty
                          ? keys
                          : UserStorage.l10n.worldEntryFallbackName(index + 1)),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: enabled
                        ? AppColors.textPrimary
                        : AppColors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => _showWorldEntryDialog(index, entry),
                tooltip: UserStorage.l10n.editWorldEntry,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: AppColors.textTertiary,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () => widget.viewModel.removeWorldEntry(index),
                tooltip: UserStorage.l10n.delete,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: AppColors.textTertiary,
              ),
            ],
          ),
          if (keys.isNotEmpty && comment.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              UserStorage.l10n.keywordsPrefix(keys),
              style:
                  const TextStyle(fontSize: 11, color: AppColors.textTertiary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (content.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              content,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary, height: 1.4),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMemoryEntryTile(int index, Map<String, dynamic> entry) {
    final label = (entry['label'] as String?) ?? '';
    final content = (entry['content'] as String?) ?? '';
    final salience = (entry['salience'] as num?)?.toDouble() ?? 0.5;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.isNotEmpty
                      ? label
                      : UserStorage.l10n.memoryFallbackName(index + 1),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${(salience * 100).round()}%',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textTertiary),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => _showMemoryEntryDialog(index, entry),
                tooltip: UserStorage.l10n.editMemory,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: AppColors.textTertiary,
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () => widget.viewModel.removeMemoryEntry(index),
                tooltip: UserStorage.l10n.delete,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                color: AppColors.textTertiary,
              ),
            ],
          ),
          if (content.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              content,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary, height: 1.4),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showWorldEntryDialog(
      int? index, Map<String, dynamic>? existing) async {
    final keysCtrl = TextEditingController(
        text: ((existing?['keys'] as List?) ?? []).join(', '));
    final commentCtrl =
        TextEditingController(text: existing?['comment'] as String? ?? '');
    final contentCtrl =
        TextEditingController(text: existing?['content'] as String? ?? '');
    bool constant = existing?['constant'] == true;
    bool enabled = existing?['enabled'] != false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(index == null
              ? UserStorage.l10n.addWorldEntry
              : UserStorage.l10n.editWorldEntry),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: commentCtrl,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.commentTitleLabel,
                    hintText: UserStorage.l10n.entryDescriptionHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keysCtrl,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.triggerKeywordsLabel,
                    hintText: UserStorage.l10n.triggerKeywordsHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentCtrl,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.contentLabel,
                    hintText: UserStorage.l10n.worldEntryContentHint,
                  ),
                  maxLines: 5,
                  minLines: 3,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        title: Text(UserStorage.l10n.constantBadge,
                            style: const TextStyle(fontSize: 13)),
                        value: constant,
                        onChanged: (v) =>
                            setDialogState(() => constant = v ?? false),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                    Expanded(
                      child: CheckboxListTile(
                        title: Text(UserStorage.l10n.enabledCheckbox,
                            style: const TextStyle(fontSize: 13)),
                        value: enabled,
                        onChanged: (v) =>
                            setDialogState(() => enabled = v ?? true),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(UserStorage.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                final keys = keysCtrl.text
                    .split(',')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                Navigator.pop(ctx, {
                  'uid': existing?['uid'] ??
                      existing?['id'] ??
                      'entry_${DateTime.now().microsecondsSinceEpoch}',
                  'keys': keys,
                  'comment': commentCtrl.text.trim(),
                  'content': contentCtrl.text.trim(),
                  'constant': constant,
                  'enabled': enabled,
                });
              },
              child: Text(UserStorage.l10n.save),
            ),
          ],
        ),
      ),
    );

    if (result != null && mounted) {
      widget.viewModel.upsertWorldEntry(index, result);
    }
  }

  Future<void> _showMemoryEntryDialog(
      int? index, Map<String, dynamic>? existing) async {
    final labelCtrl =
        TextEditingController(text: existing?['label'] as String? ?? '');
    final contentCtrl =
        TextEditingController(text: existing?['content'] as String? ?? '');
    double salience = (existing?['salience'] as num?)?.toDouble() ?? 0.5;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(index == null
              ? UserStorage.l10n.addMemory
              : UserStorage.l10n.editMemory),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.memoryLabelField,
                    hintText: UserStorage.l10n.memoryLabelHint,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contentCtrl,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.contentLabel,
                    hintText: UserStorage.l10n.memoryContentHint,
                  ),
                  maxLines: 5,
                  minLines: 3,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(UserStorage.l10n.salienceLabel,
                        style: const TextStyle(fontSize: 13)),
                    Expanded(
                      child: Slider(
                        value: salience,
                        min: 0,
                        max: 1,
                        divisions: 10,
                        label: '${(salience * 100).round()}%',
                        onChanged: (v) => setDialogState(() => salience = v),
                      ),
                    ),
                    Text('${(salience * 100).round()}%',
                        style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(UserStorage.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                if (labelCtrl.text.trim().isEmpty) {
                  ToastHelper.showError(
                      ctx, UserStorage.l10n.labelCannotBeEmpty);
                  return;
                }
                Navigator.pop(ctx, {
                  'label': labelCtrl.text.trim(),
                  'content': contentCtrl.text.trim(),
                  'salience': salience,
                  'updated_at': DateTime.now().toIso8601String(),
                });
              },
              child: Text(UserStorage.l10n.save),
            ),
          ],
        ),
      ),
    );

    if (result != null && mounted) {
      widget.viewModel.upsertMemoryEntry(index, result);
    }
  }

  // ---------------------------------------------------------------------------
  // Common UI helpers
  // ---------------------------------------------------------------------------

  Widget _buildMultilineField({
    Key? key,
    required TextEditingController controller,
    required String hint,
    int minLines = 3,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: TextFormField(
        key: key,
        controller: controller,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
            color: AppColors.textTertiary,
            fontSize: 14,
            height: 1.5,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(20),
        ),
        style: const TextStyle(
          fontSize: 15,
          height: 1.6,
          color: AppColors.textSecondary,
        ),
        maxLines: null,
        minLines: minLines,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
    );
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    );
  }
}
