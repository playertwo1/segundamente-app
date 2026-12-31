import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'dart:ui' show PlatformDispatcher;

import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_task_executor.dart';
import 'package:memex/data/services/media_service.dart';
import 'package:memex/data/services/onboarding_service.dart';
import 'package:memex/main.dart'
    show rootNavigatorKey, rootShellKey, runExternalBackupRestoreFlow;
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/workspace_teardown_error.dart';

import 'package:memex/ui/settings/widgets/backup_restore_confirm_dialog.dart';
import 'package:memex/ui/settings/widgets/data_storage_page.dart';
import 'package:memex/ui/settings/widgets/ai_service_setup_page.dart';
import 'package:memex/ui/core/widgets/avatar_picker.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/language_picker.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_landscape_banner.dart';

/// User setup screen. Shown when user opens app for the first time or no local userId.
class UserSetupScreen extends StatefulWidget {
  final VoidCallback onUserCreated;
  final Future<void> Function(String backupFilePath)? onRestoreBackupFile;
  final Future<String?> Function()? pickBackupFile;
  final Future<BackupFileInfo> Function(String path)? inspectBackup;
  final Future<bool> Function(
    String path, {
    BackupProgressCallback? onProgress,
  })? restoreBackup;
  final VoidCallback? onResetRootShell;

  const UserSetupScreen({
    super.key,
    required this.onUserCreated,
    this.onRestoreBackupFile,
    this.pickBackupFile,
    this.inspectBackup,
    this.restoreBackup,
    this.onResetRootShell,
  });

  @override
  State<UserSetupScreen> createState() => _UserSetupScreenState();
}

class _UserSetupScreenState extends State<UserSetupScreen> {
  final MemexRouter _memexRouter = MemexRouter();
  final _formKey = GlobalKey<FormState>();
  final _userIdController = TextEditingController();
  bool _isSubmitting = false;
  bool _isRestoringBackup = false;
  String _selectedLocaleTag = 'en';
  String _selectedAvatar = UserStorage.defaultAvatarSeed;
  String? _pendingAvatarImagePath;
  bool _hasPickedAvatar = false;

  @override
  void initState() {
    super.initState();
    _detectSystemLanguage();
    _loadExistingUserId();
    _loadExistingAvatar();
    _userIdController.addListener(_onNicknameChanged);
  }

  @override
  void dispose() {
    _userIdController.removeListener(_onNicknameChanged);
    _userIdController.dispose();
    super.dispose();
  }

  void _onNicknameChanged() {
    // Auto-update avatar seed to match nickname if user hasn't explicitly picked one
    if (!_hasPickedAvatar && _userIdController.text.trim().isNotEmpty) {
      setState(() => _selectedAvatar = _userIdController.text.trim());
    }
  }

  void _detectSystemLanguage() {
    final systemLocale = PlatformDispatcher.instance.locale;
    final localeTag = UserStorage.localeTag(
      UserStorage.resolveToSupportedLocale(systemLocale),
    );
    setState(() {
      _selectedLocaleTag = localeTag;
    });
    _applyLanguage(_selectedLocaleTag);
  }

  Future<void> _loadExistingUserId() async {
    final existingId = await UserStorage.getUserId();
    if (existingId != null && existingId.isNotEmpty && mounted) {
      _userIdController.text = existingId;
    }
  }

  Future<void> _loadExistingAvatar() async {
    final avatar = await _memexRouter.getUserAvatar();
    if (avatar != null && mounted) {
      setState(() {
        _selectedAvatar = avatar;
        _hasPickedAvatar = true;
      });
    }
  }

  Future<void> _applyLanguage(String localeTag) async {
    final locale = UserStorage.localeFromTag(localeTag);
    await UserStorage.setLocale(locale);
    if (mounted) setState(() {});
  }

  Future<void> _showLanguagePicker() async {
    final localeTag = await showLanguagePickerSheet(
      context: context,
      selectedLocaleTag: _selectedLocaleTag,
      title: UserStorage.l10n.chooseLanguage,
    );
    if (!mounted || localeTag == null || localeTag == _selectedLocaleTag) {
      return;
    }

    setState(() => _selectedLocaleTag = localeTag);
    await _applyLanguage(localeTag);
  }

  Future<void> _handleSubmit({bool skipAiSetup = false}) async {
    if (!_formKey.currentState!.validate()) return;

    final userId = _userIdController.text.trim();
    setState(() => _isSubmitting = true);

    try {
      await UserStorage.saveUser(userId);

      if (mounted) {
        setState(() => _isSubmitting = false);

        // Step 2 for first-time flow: configure storage before model config/home.
        // On Android, skip storage setup — only app storage is available.
        if (Platform.isIOS) {
          final completedStorageSetup = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => const DataStoragePage(onboardingMode: true),
            ),
          );
          if (!mounted || completedStorageSetup != true) {
            return;
          }
        }

        final avatarToSave = await _resolveAvatarForSave(userId);
        await _memexRouter.updateUserAvatar(avatarToSave);
        if (!mounted) return;

        if (!skipAiSetup) {
          final completedAiSetup = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => AiServiceSetupPage(
                onboardingMode: true,
                onComplete: () => Navigator.of(context).pop(true),
              ),
            ),
          );
          if (!mounted || completedAiSetup != true) {
            return;
          }
        }

        widget.onUserCreated();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ToastHelper.showError(context, e);
      }
    }
  }

  Future<void> _handleRestoreBackup() async {
    if (_isSubmitting || _isRestoringBackup) return;
    setState(() => _isRestoringBackup = true);

    try {
      final filePath = widget.pickBackupFile != null
          ? await widget.pickBackupFile!()
          : (await FilePicker.platform.pickFiles(type: FileType.any))
              ?.files
              .singleOrNull
              ?.path;
      if (!mounted || filePath == null || filePath.isEmpty) return;

      if (!BackupService.isSelectableBackupFile(filePath)) {
        ToastHelper.showError(context, UserStorage.l10n.invalidBackupFile);
        return;
      }

      if (widget.onRestoreBackupFile != null) {
        await widget.onRestoreBackupFile!(filePath);
        return;
      }

      final inspect = widget.inspectBackup ?? BackupService.inspectBackup;
      final backupInfo = await inspect(filePath);
      if (!mounted) return;

      final isFreshInstall = !(await UserStorage.hasUser());
      if (!mounted) return;

      final dialogContext = rootNavigatorKey.currentContext ?? context;
      if (!dialogContext.mounted) return;
      final confirmed = await showDialog<bool>(
        context: dialogContext,
        builder: (_) => BackupRestoreConfirmDialog(
          backupInfo: backupInfo,
          isFreshInstall: isFreshInstall,
        ),
      );
      if (confirmed != true || !mounted || !dialogContext.mounted) return;

      final restore = widget.restoreBackup ?? _memexRouter.restoreBackup;
      await runExternalBackupRestoreFlow(
        dialogContext: dialogContext,
        isMounted: () => mounted,
        restoreBackup: (onProgress) async {
          final ok = await restore(backupInfo.path, onProgress: onProgress);
          if (ok) {
            await OnboardingService.markOnboardingComplete();
          }
          return ok;
        },
        resetRootShell: widget.onResetRootShell ??
            () => rootShellKey.currentState?.resetAndRecheck(),
      );
    } catch (e) {
      if (mounted) {
        final errorMessage = e is ActiveTasksTimeoutException
            ? formatWorkspaceTeardownError(e)
            : UserStorage.l10n.restoreFailed(e);
        ToastHelper.showError(context, errorMessage);
      }
    } finally {
      if (mounted) {
        setState(() => _isRestoringBackup = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _isSubmitting || _isRestoringBackup;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),

                    // ── Horizonte Landscape (`01-12.png`) ──
                    const HorizonteLandscapeBanner(height: 112),
                    const SizedBox(height: 20),

                    // ── Avatar ──
                    Center(
                      child: GestureDetector(
                        onTap: isBusy ? null : _showAvatarPicker,
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.primary,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: AppColors.surface,
                                      shape: BoxShape.circle,
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: CharacterAvatar(
                                      avatar: _selectedAvatar,
                                      name: _userIdController.text.trim(),
                                      size: 90,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.background,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.edit,
                                      size: 14,
                                      color: AppColors.onPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              UserStorage.l10n.chooseAvatar,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Title ──
                    Text(
                      UserStorage.l10n.horizonteSetupHeadline,
                      style: HorizonteTokens.displayStyle(
                        fontSize: 28,
                        letterSpacing: -0.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      UserStorage.l10n.createUserIdToStart,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 32),

                    // ── Language Row (thin AMOLED dividers, no heavy card) ──
                    Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: AppColors.divider),
                          bottom: BorderSide(color: AppColors.divider),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _buildLanguageSelector(),
                    ),

                    const SizedBox(height: 24),

                    // ── User ID ──
                    Text(
                      UserStorage.l10n.userIdLabel,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _userIdController,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: UserStorage.l10n.userIdHint,
                        hintStyle: GoogleFonts.inter(
                          fontSize: 15,
                          color: AppColors.textTertiary,
                        ),
                        prefixIcon: const Icon(
                          Icons.person_outline,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.divider,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.divider,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return UserStorage.l10n.pleaseEnterUserId;
                        }
                        if (value.trim().length > 50) {
                          return UserStorage.l10n.userIdMaxLength;
                        }
                        return null;
                      },
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) {
                        if (!isBusy) {
                          _handleSubmit(skipAiSetup: true);
                        }
                      },
                      enabled: !isBusy,
                    ),

                    const SizedBox(height: 8),
                    Text(
                      UserStorage.l10n.userIdTip,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textTertiary,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ── Primary Action: Continue (local-first without forcing AI) ──
                    ElevatedButton(
                      onPressed: isBusy
                          ? null
                          : () => _handleSubmit(skipAiSetup: true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HorizonteTokens.copperSoft,
                        foregroundColor: HorizonteTokens.inkDark,
                        minimumSize: const Size(double.infinity, 52),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                        elevation: 0,
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  HorizonteTokens.inkDark,
                                ),
                              ),
                            )
                          : Text(
                              UserStorage.l10n.startUsing,
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      UserStorage.l10n.horizonteSetupLocalHint,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      key: const Key('user_setup_configure_ai_button'),
                      onPressed: isBusy
                          ? null
                          : () => _handleSubmit(skipAiSetup: false),
                      style: TextButton.styleFrom(
                        foregroundColor: HorizonteTokens.copper,
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      child: Text(
                        UserStorage.l10n.goToModelConfig,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Subtle "or" Divider ──
                    Row(
                      children: [
                        const Expanded(
                          child: Divider(
                            color: AppColors.divider,
                            height: 1,
                            thickness: 1,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            UserStorage.l10n.orDivider,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                        const Expanded(
                          child: Divider(
                            color: AppColors.divider,
                            height: 1,
                            thickness: 1,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ── Secondary Action: Restore Backup ──
                    OutlinedButton.icon(
                      onPressed: isBusy ? null : _handleRestoreBackup,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        minimumSize: const Size(double.infinity, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        side: const BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isRestoringBackup
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.textSecondary,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.history,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                      label: Text(
                        UserStorage.l10n.restoreBackup,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                    Text(
                      UserStorage.l10n.restoreBackupOnboardingHint,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.textTertiary,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showAvatarPicker() async {
    final picked = await showAvatarPicker(
      context,
      _selectedAvatar,
      onPickGallery: _pickUserAvatarFromGallery,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedAvatar = picked;
        _hasPickedAvatar = true;
      });
    }
  }

  Future<String?> _pickUserAvatarFromGallery() async {
    final pickedPath = await pickAvatarImageFromGallery();
    if (pickedPath == null) return null;

    _pendingAvatarImagePath = pickedPath;
    return pickedPath;
  }

  Future<String> _resolveAvatarForSave(String userId) async {
    final pendingAvatarImagePath = _pendingAvatarImagePath;
    if (pendingAvatarImagePath == null || pendingAvatarImagePath.isEmpty) {
      return _selectedAvatar;
    }

    final dataRoot = await UserStorage.resolveDataRoot(userId);
    await FileSystemService.init(dataRoot);

    final imported = await MediaService.instance.importImage(
      userId: userId,
      sourcePath: pendingAvatarImagePath,
    );

    if (mounted) {
      setState(() {
        _selectedAvatar = imported.relativePath;
      });
    }
    _pendingAvatarImagePath = null;
    return imported.relativePath;
  }

  Widget _buildLanguageSelector() {
    return Row(
      children: [
        const Icon(Icons.language, size: 18, color: AppColors.textTertiary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            UserStorage.l10n.chooseLanguage,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        LanguageValueButton(
          localeTag: _selectedLocaleTag,
          onTap: _showLanguagePicker,
          compact: true,
        ),
      ],
    );
  }
}
