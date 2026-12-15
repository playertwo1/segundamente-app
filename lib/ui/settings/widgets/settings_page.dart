import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/language_picker.dart';
import 'package:memex/ui/main_screen/widgets/speech_model_download_sheet.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/settings/widgets/backup_restore_page.dart';
import 'package:memex/ui/settings/widgets/chat_bubble_setting.dart';
import 'package:memex/ui/settings/widgets/data_import_page.dart';
import 'package:memex/ui/settings/widgets/data_storage_page.dart';
import 'package:memex/ui/settings/widgets/location_context_settings_page.dart';
import 'package:memex/ui/lumen/view_models/lumen_pairing_viewmodel.dart';
import 'package:memex/ui/lumen/widgets/lumen_pairing_page.dart';
import 'package:memex/data/services/esp32_mqtt/esp32_mqtt_agent_alerts.dart';
import 'package:memex/data/services/esp32_mqtt/esp32_mqtt_notification_forwarder.dart';
import 'package:memex/data/services/esp32_mqtt/esp32_mqtt_service.dart';
import 'package:memex/data/services/esp32_mqtt/esp32_mqtt_task_sync.dart';
import 'package:memex/ui/esp32/view_models/esp32_board_viewmodel.dart';
import 'package:memex/ui/esp32/widgets/esp32_board_page.dart';
import 'package:memex/ui/todo/view_models/todo_shortcut_settings_viewmodel.dart';
import 'package:memex/ui/todo/widgets/active_assistant_settings_page.dart';
import 'package:memex/ui/todo/widgets/todo_shortcut_settings_page.dart';
import 'package:memex/ui/settings/widgets/early_update_settings_card.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/data/services/semantic_search_model_service.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/data/services/comment_settings_service.dart'
    show CommentSettings;
import 'package:memex/data/services/local_task_executor.dart'
    show ActiveTasksTimeoutException;
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/main.dart' show rootShellKey;
import 'package:memex/utils/result.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.semanticSearchManager,
    this.speechModel,
    this.deleteLocalAccount,
    this.onAccountDeleted,
  });

  final SemanticSearchModelManager? semanticSearchManager;
  final WhisperService? speechModel;
  final Future<void> Function(String userId)? deleteLocalAccount;
  final VoidCallback? onAccountDeleted;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final Logger _logger = getLogger('SettingsPage');
  String _currentLocaleTag = 'en';
  CommentSettings _commentSettings = const CommentSettings();
  bool _linkPreview = false;
  bool _useLocalSpeechToText = false;
  late final SemanticSearchModelManager _semanticSearch;
  bool _semanticSearchEnabled = false;
  bool _semanticSearchBusy = false;
  late final WhisperService _speechModel;
  bool _speechModelReady = false;
  bool _isDeletingAccount = false;

  @override
  void initState() {
    super.initState();
    _semanticSearch =
        widget.semanticSearchManager ?? SemanticSearchModelService.instance;
    _semanticSearch.addListener(_onSemanticSearchChanged);
    _speechModel = widget.speechModel ?? WhisperService.instance;
    _loadSettings();
  }

  @override
  void dispose() {
    _semanticSearch.removeListener(_onSemanticSearchChanged);
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final locale = await UserStorage.getLocale();
    final commentSettings = await MemexRouter().getCommentSettings();
    final linkPreview = await UserStorage.isLinkPreviewEnabled();
    final useLocalSpeechToText = await UserStorage.getUseLocalSpeechToText();
    final semanticSearch = await UserStorage.isSemanticSearchEnabled();
    await _semanticSearch.refreshModelAvailability();
    if (semanticSearch) {
      await _semanticSearch.ensureReady(allowDownload: false);
    }
    if (mounted) {
      setState(() {
        _linkPreview = linkPreview;
        _useLocalSpeechToText = useLocalSpeechToText;
        _semanticSearchEnabled = semanticSearch;
        _currentLocaleTag = UserStorage.localeTag(
          UserStorage.resolveToSupportedLocale(locale),
        );
        _commentSettings = commentSettings;
      });
    }
    await _refreshSpeechModel();
  }

  Future<void> _changeLanguage(String localeTag) async {
    if (_currentLocaleTag == localeTag) return;
    final locale = UserStorage.localeFromTag(localeTag);
    await UserStorage.setLocale(locale);
    if (mounted) {
      setState(() {
        _currentLocaleTag = UserStorage.localeTag(
          UserStorage.resolveToSupportedLocale(locale),
        );
      });
    }
  }

  Future<void> _showLanguagePicker() async {
    final localeTag = await showLanguagePickerSheet(
      context: context,
      selectedLocaleTag: _currentLocaleTag,
      title: UserStorage.l10n.chooseLanguage,
    );
    if (localeTag != null) {
      await _changeLanguage(localeTag);
    }
  }

  Future<void> _updateLinkPreview(bool value) async {
    await UserStorage.setLinkPreviewEnabled(value);
    if (mounted) setState(() => _linkPreview = value);
  }

  Future<void> _updateUseLocalSpeechToText(bool value) async {
    await UserStorage.setUseLocalSpeechToText(value);
    if (mounted) setState(() => _useLocalSpeechToText = value);
    await _refreshSpeechModel();
  }

  Future<void> _refreshSpeechModel() async {
    bool ready;
    try {
      ready = await _speechModel.isModelDownloaded();
    } catch (_) {
      ready = false; // no file access (tests); shows the download button
    }
    if (mounted) setState(() => _speechModelReady = ready);
  }

  /// Opens the shared cancellable download sheet for the local speech model.
  Future<void> _downloadSpeechModel() async {
    await showSpeechModelDownloadSheet(
      context,
      downloadModel: _speechModel.downloadModel,
      onOpenSettings: null,
    );
    if (!mounted) return;
    await _refreshSpeechModel();
  }

  Future<void> _deleteSpeechModel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.deleteSpeechModel),
        content: Text(UserStorage.l10n.confirmDeleteSpeechModelMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(UserStorage.l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _speechModel.deleteDownloadedModel();
      if (mounted) {
        ToastHelper.showSuccess(
          context,
          UserStorage.l10n.speechModelDeletedSuccess,
        );
      }
    } catch (e, stackTrace) {
      _logger.severe('Failed to delete speech model: $e', e, stackTrace);
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.speechModelDeleteError,
        );
      }
    }
    if (mounted) {
      await _refreshSpeechModel();
    }
  }

  void _onSemanticSearchChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _updateSemanticSearch(bool value) async {
    if (_semanticSearchBusy) return;
    setState(() => _semanticSearchBusy = true);
    if (value) {
      final result = await _semanticSearch.ensureReady(allowDownload: true);
      final enabled = result.isOk;
      await UserStorage.setSemanticSearchEnabled(enabled);
      if (mounted) {
        setState(() {
          _semanticSearchEnabled = enabled;
          _semanticSearchBusy = false;
        });
      }
      return;
    }

    await UserStorage.setSemanticSearchEnabled(false);
    await _semanticSearch.disable();
    if (mounted) {
      setState(() {
        _semanticSearchEnabled = false;
        _semanticSearchBusy = false;
      });
    }
  }

  Future<void> _deleteSemanticModel() async {
    if (_semanticSearchBusy) return;
    setState(() => _semanticSearchBusy = true);
    await UserStorage.setSemanticSearchEnabled(false);
    await _semanticSearch.deleteModel();
    if (mounted) {
      setState(() {
        _semanticSearchEnabled = false;
        _semanticSearchBusy = false;
      });
    }
  }

  Future<void> _updateShowInsightText(bool value) async {
    final updated = _commentSettings.copyWith(showInsightText: value);
    await MemexRouter().saveCommentSettings(updated);
    if (mounted) {
      setState(() => _commentSettings = updated);
    }
  }

  Future<void> _updateEnableCharacterComment(bool value) async {
    final updated = _commentSettings.copyWith(enableCharacterComment: value);
    await MemexRouter().saveCommentSettings(updated);
    if (mounted) {
      setState(() => _commentSettings = updated);
    }
  }

  Future<void> _updateMaxCommentCharacters(int value) async {
    final updated = _commentSettings.copyWith(maxCommentCharacters: value);
    await MemexRouter().saveCommentSettings(updated);
    if (mounted) {
      setState(() => _commentSettings = updated);
    }
  }

  Widget _buildSpeechModelStatus() {
    final l10n = UserStorage.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _speechModelReady ? l10n.speechModelReady : l10n.speechModelMissing,
          key: const ValueKey('speech-model-status'),
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: _speechModelReady
              ? TextButton.icon(
                  key: const ValueKey('speech-model-delete'),
                  onPressed: _deleteSpeechModel,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.deleteSpeechModel),
                )
              : TextButton.icon(
                  key: const ValueKey('speech-model-download'),
                  onPressed: _downloadSpeechModel,
                  icon: const Icon(Icons.download_outlined),
                  label: Text(l10n.speechModelDownloadButton(
                      WhisperService.modelSizeMB.toInt())),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPopRoute = Navigator.canPop(context);
    return PopScope(
      canPop: !_isDeletingAccount,
      child: Scaffold(
        appBar: AppBar(
          title: Text(UserStorage.l10n.settings),
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          automaticallyImplyLeading: false,
          leading: canPopRoute
              ? IconButton(
                  key: const ValueKey('settings-back-button'),
                  icon: Icon(
                    Icons.arrow_back,
                    color: _isDeletingAccount
                        ? AppColors.textTertiary
                        : AppColors.textPrimary,
                  ),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: _isDeletingAccount
                      ? null
                      : () => Navigator.of(context).maybePop(),
                )
              : null,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ChatBubbleSetting(),
            // Language
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.language,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.languageSettings,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.languageSettingsDesc,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildLanguageValueRow(),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              key: const ValueKey('content-notice-settings'),
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          UserStorage.l10n.contentNoticeCaption,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          UserStorage.l10n.contentNoticeSettingsDesc,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (Platform.isAndroid && !AppFlavor.isDev) ...[
              EarlyUpdateSettingsCard(),
              const SizedBox(height: 16),
            ],
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('todo-shortcut-settings'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TodoShortcutSettingsPage(
                      viewModel: TodoShortcutSettingsViewModel(
                        router: MemexRouter(),
                      ),
                    ),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_note_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.todoShortcutsTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.todoShortcutsDescription,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('active-assistant-settings'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ActiveAssistantSettingsPage(),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.assistant_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.activeAssistantSettingsTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage
                                  .l10n.activeAssistantSettingsDescription,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Show Insight Text toggle
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(
                  Icons.lightbulb_outline,
                  color: AppColors.primary,
                  size: 22,
                ),
                title: Text(
                  UserStorage.l10n.showInsightTextTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    UserStorage.l10n.showInsightTextDesc,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
                value: _commentSettings.showInsightText,
                onChanged: _updateShowInsightText,
              ),
            ),
            const SizedBox(height: 16),
            // Link previews contact the linked site, so they start off.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: SwitchListTile(
                key: const ValueKey('link-preview-switch'),
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(
                  Icons.link,
                  color: AppColors.primary,
                  size: 22,
                ),
                title: Text(
                  UserStorage.l10n.linkPreviewTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    UserStorage.l10n.linkPreviewDesc,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
                value: _linkPreview,
                onChanged: _updateLinkPreview,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const ValueKey('semantic-search-switch'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(
                      Icons.manage_search,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    title: Text(
                      UserStorage.l10n.semanticSearchTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        UserStorage.l10n.semanticSearchDescription,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    value: _semanticSearchEnabled,
                    onChanged:
                        _semanticSearchBusy ? null : _updateSemanticSearch,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 56, top: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          switch (_semanticSearch.state) {
                            SemanticSearchModelState.off =>
                              UserStorage.l10n.semanticSearchStatusOff,
                            SemanticSearchModelState.downloading =>
                              UserStorage.l10n.semanticSearchStatusDownloading(
                                (_semanticSearch.progress * 100).round(),
                              ),
                            SemanticSearchModelState.ready =>
                              UserStorage.l10n.semanticSearchStatusReady,
                            SemanticSearchModelState.error =>
                              UserStorage.l10n.semanticSearchStatusError,
                          },
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (_semanticSearch.state ==
                            SemanticSearchModelState.downloading)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(
                              value: _semanticSearch.progress == 0
                                  ? null
                                  : _semanticSearch.progress,
                            ),
                          ),
                        if (_semanticSearch.hasDownloadedFiles)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: _semanticSearchBusy
                                  ? null
                                  : _deleteSemanticModel,
                              icon: const Icon(Icons.delete_outline),
                              label: Text(
                                UserStorage.l10n.semanticSearchDeleteModel,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Local Whisper or cloud transcription; the local model downloads here.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const ValueKey('local-speech-switch'),
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(
                      Icons.mic_none,
                      color: AppColors.primary,
                      size: 22,
                    ),
                    title: Text(
                      UserStorage.l10n.useLocalSpeechToTextTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        UserStorage.l10n.useLocalSpeechToTextDesc,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    value: _useLocalSpeechToText,
                    onChanged: _updateUseLocalSpeechToText,
                  ),
                  if (_useLocalSpeechToText)
                    Padding(
                      padding: const EdgeInsets.only(left: 56, top: 4),
                      child: _buildSpeechModelStatus(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Enable Character Comment toggle
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(
                  Icons.chat_bubble_outline,
                  color: AppColors.primary,
                  size: 22,
                ),
                title: Text(
                  UserStorage.l10n.enableCharacterCommentTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    UserStorage.l10n.enableCharacterCommentDesc,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
                value: _commentSettings.enableCharacterComment,
                onChanged: _updateEnableCharacterComment,
              ),
            ),
            // Max comment characters slider (only visible when comments are enabled)
            if (_commentSettings.enableCharacterComment) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.divider)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.groups_outlined,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                UserStorage.l10n.maxCommentCharactersTitle,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                UserStorage.l10n.maxCommentCharactersDesc,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_commentSettings.maxCommentCharacters}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Slider(
                      value: _commentSettings.maxCommentCharacters
                          .clamp(1, CommentSettings.maxCommentCharactersLimit)
                          .toDouble(),
                      min: 1,
                      max: CommentSettings.maxCommentCharactersLimit.toDouble(),
                      divisions: CommentSettings.maxCommentCharactersLimit - 1,
                      activeColor: AppColors.primary,
                      onChanged: (v) => _updateMaxCommentCharacters(v.round()),
                    ),
                  ],
                ),
              ),
            ],
            // Data Storage (iOS only — Android has no storage options to choose)
            if (Platform.isIOS) ...[
              const SizedBox(height: 16),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DataStoragePage(),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      border:
                          Border(bottom: BorderSide(color: AppColors.divider)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.folder_outlined,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                UserStorage.l10n.dataStorage,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                UserStorage.l10n.dataStorageDescriptionIOS,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textTertiary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            color: AppColors.divider),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LocationContextSettingsPage(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.my_location_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.location,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.locationContextDescription,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  final viewModel = DataImportViewModel(router: MemexRouter());
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          DataImportPage(viewModel: viewModel),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.upload_file_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.dataImportTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.dataImportSettingsDescription,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('lumen-pairing-settings'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LumenPairingPage(
                      viewModel: LumenPairingViewModel(
                        router: MemexRouter(),
                      ),
                    ),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.devices_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.lumenPairingTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.lumenPairingSubtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('esp32-board-settings'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Esp32BoardPage(
                      viewModel: Esp32BoardViewModel(
                        service: Esp32MqttService.instance,
                        taskSync: Esp32MqttTaskSync.instance,
                        forwarder: Esp32MqttNotificationForwarder.instance,
                        agentAlerts: Esp32MqttAgentAlerts.instance,
                      ),
                    ),
                  ),
                ),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.watch_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.esp32BoardTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.esp32BoardSubtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Backup & Restore
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BackupRestorePage(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.backup_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.backupAndRestore,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.backupDescription,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Privacy Policy
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  launchUrl(
                    Uri.parse(
                      'https://github.com/memex-lab/memex/blob/main/PRIVACY_POLICY.md',
                    ),
                    mode: LaunchMode.externalApplication,
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.privacy_tip_outlined,
                        color: AppColors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.privacyPolicy,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              UserStorage.l10n.privacyPolicyDesc,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.open_in_new,
                        color: AppColors.divider,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            // Delete Account
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('delete-account-row'),
                onTap: _isDeletingAccount ? null : _showDeleteAccountDialog,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    border:
                        Border(bottom: BorderSide(color: AppColors.divider)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_forever_outlined,
                        color: _isDeletingAccount
                            ? AppColors.danger.withValues(alpha: 0.6)
                            : AppColors.danger,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              UserStorage.l10n.deleteAccount,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: _isDeletingAccount
                                    ? AppColors.textTertiary
                                    : AppColors.danger,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isDeletingAccount
                                  ? UserStorage.l10n.deleteAccountBusySubtitle
                                  : UserStorage.l10n.deleteAccountDesc,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (_isDeletingAccount)
                        const SizedBox(
                          key: ValueKey('delete-account-spinner'),
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      else
                        const Icon(Icons.chevron_right,
                            color: AppColors.divider),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeleteAccountDialog() async {
    if (_isDeletingAccount) return;
    final l10n = UserStorage.l10n;
    final userId = await UserStorage.getUserId() ?? '';
    if (!mounted || userId.trim().isEmpty) return;
    final controller = TextEditingController();
    Future<void>? routeCompleted;
    final bool? confirmed;
    try {
      confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          routeCompleted ??= ModalRoute.of(context)?.completed;
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final isMatch = controller.text == userId;
              final showError = controller.text.isNotEmpty && !isMatch;
              return AlertDialog(
                scrollable: true,
                backgroundColor: AppColors.cardBackground,
                title: Text(l10n.deleteAccountConfirmTitle),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.deleteAccountConfirmMessage),
                    const SizedBox(height: 16),
                    Text(
                      l10n.deleteAccountTypeName(userId),
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: l10n.deleteAccountTypeHint,
                        border: const OutlineInputBorder(),
                        isDense: true,
                        errorText: showError
                            ? l10n.deleteAccountTypeName(userId)
                            : null,
                      ),
                      onChanged: (_) => setDialogState(() {}),
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(UserStorage.l10n.cancel),
                  ),
                  TextButton(
                    onPressed:
                        isMatch ? () => Navigator.pop(context, true) : null,
                    child: Text(
                      l10n.deleteAccount,
                      style: TextStyle(
                        color:
                            isMatch ? AppColors.danger : AppColors.textTertiary,
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      if (routeCompleted != null) {
        unawaited(routeCompleted!.whenComplete(controller.dispose));
      } else {
        controller.dispose();
      }
    }

    if (confirmed != true || !mounted) return;

    await _runDeleteLocalAccount(userId);
  }

  Future<void> _runDeleteLocalAccount(String userId) async {
    if (_isDeletingAccount) return;
    setState(() => _isDeletingAccount = true);

    try {
      final deleteFn = widget.deleteLocalAccount ??
          (id) => MemexRouter().deleteLocalAccount(id);
      await deleteFn(userId);

      // Navigate back to home and let RootShell re-check user state
      if (!mounted) return;
      setState(() => _isDeletingAccount = false);
      // Pop settings page first so we're back at the main screen
      Navigator.of(context).popUntil((route) => route.isFirst);
      // Then tell RootShell to re-check — it will find no user and show setup
      if (widget.onAccountDeleted != null) {
        widget.onAccountDeleted!();
      } else {
        rootShellKey.currentState?.resetAndRecheck();
      }
    } on ActiveTasksTimeoutException catch (e, stack) {
      _logger.warning('Delete account timed out: $e', e, stack);
      if (!mounted) return;
      setState(() => _isDeletingAccount = false);
      ToastHelper.showError(
        context,
        UserStorage.l10n.activeTasksTimeoutError,
        action: SnackBarAction(
          label: UserStorage.l10n.retry,
          textColor: AppColors.primary,
          onPressed: () => _runDeleteLocalAccount(userId),
        ),
      );
    } catch (e, stack) {
      _logger.severe('Delete account failed: $e', e, stack);
      if (!mounted) return;
      setState(() => _isDeletingAccount = false);
      ToastHelper.showError(
        context,
        UserStorage.l10n.deleteAccountFailed,
        action: SnackBarAction(
          label: UserStorage.l10n.retry,
          textColor: AppColors.primary,
          onPressed: () => _runDeleteLocalAccount(userId),
        ),
      );
    }
  }

  Widget _buildLanguageValueRow() {
    return LanguageValueButton(
      localeTag: _currentLocaleTag,
      onTap: _showLanguagePicker,
      trailingIcon: Icons.chevron_right,
    );
  }
}
