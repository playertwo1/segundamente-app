import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/ui/character/widgets/character_config_screen.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/settings/widgets/debug_settings_screen.dart';
import 'package:memex/ui/settings/widgets/experimental_lab_page.dart';
import 'package:memex/ui/settings/widgets/system_authorization_page.dart';
import 'package:memex/ui/core/widgets/language_picker.dart';
import 'package:memex/ui/main_screen/widgets/speech_model_download_sheet.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/settings/widgets/backup_restore_page.dart';
import 'package:memex/ui/settings/widgets/journal_reminder_settings_page.dart';
import 'package:memex/ui/floating_chat/widgets/writing_templates_page.dart';
import 'package:memex/ui/settings/widgets/chat_bubble_setting.dart';
import 'package:memex/ui/settings/widgets/persona_discussion_setting.dart';
import 'package:memex/ui/settings/widgets/persona_voice_pilot_setting.dart';
import 'package:memex/ui/settings/widgets/data_import_page.dart';
import 'package:memex/ui/settings/widgets/data_storage_page.dart';
import 'package:memex/ui/settings/widgets/location_context_settings_page.dart';
import 'package:memex/ui/lumen/view_models/lumen_pairing_viewmodel.dart';
import 'package:memex/ui/lumen/widgets/lumen_pairing_page.dart';
import 'package:memex/ui/todo/view_models/todo_shortcut_settings_viewmodel.dart';
import 'package:memex/ui/todo/widgets/active_assistant_settings_page.dart';
import 'package:memex/ui/todo/widgets/todo_shortcut_settings_page.dart';
import 'package:memex/ui/settings/widgets/early_update_settings_card.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/ui/settings/widgets/persona_weekly_metrics_page.dart';
import 'package:memex/data/services/semantic_search_model_service.dart';
import 'package:memex/data/services/whisper_service.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/data/services/comment_settings_service.dart'
    show CommentSettings;
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/main.dart' show rootShellKey;
import 'package:memex/utils/result.dart';
import 'package:memex/utils/workspace_teardown_error.dart';

/// Groups of the settings (DESIGN.md, Configurações).
enum SettingsSection {
  general,
  personas,
  journal,
  tasks,
  voice,
  privacy,
  advanced,
  data;

  String get title => switch (this) {
        general => UserStorage.l10n.settingsGroupGeneral,
        personas => UserStorage.l10n.settingsGroupPersonas,
        journal => UserStorage.l10n.settingsGroupJournal,
        tasks => UserStorage.l10n.settingsGroupTasks,
        voice => UserStorage.l10n.settingsGroupVoice,
        privacy => UserStorage.l10n.settingsGroupPrivacy,
        advanced => UserStorage.l10n.settingsGroupAdvanced,
        data => UserStorage.l10n.settingsGroupData,
      };
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    this.section,
    this.semanticSearchManager,
    this.speechModel,
    this.deleteLocalAccount,
    this.onAccountDeleted,
  });

  /// Shows only this group. Null shows every group, one after the other.
  final SettingsSection? section;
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
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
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
    final section = widget.section;
    return PopScope(
      canPop: !_isDeletingAccount,
      child: EditorialScaffold(
        title: section?.title ?? UserStorage.l10n.settings,
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            for (final group in SettingsSection.values)
              if (section == null || section == group) ...[
                if (section == null) EditorialSectionLabel(group.title),
                ..._buildSection(group),
              ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSection(SettingsSection section) => switch (section) {
        SettingsSection.general => _generalRows(),
        SettingsSection.personas => _personaRows(),
        SettingsSection.journal => _journalRows(),
        SettingsSection.tasks => _taskRows(),
        SettingsSection.voice => _voiceRows(),
        SettingsSection.privacy => _privacyRows(),
        SettingsSection.advanced => _advancedRows(),
        SettingsSection.data => _dataRows(),
      };

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  Widget _pageRow({
    Key? key,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool external = false,
  }) =>
      EditorialRow(
        key: key,
        title: title,
        subtitle: subtitle,
        onTap: onTap,
        trailing: Icon(
          external ? Icons.open_in_new : Icons.chevron_right,
          size: 20,
          color: AppColors.textSecondary,
        ),
      );

  /// Open block with a hairline below, for a setting changed in place.
  Widget _block({Key? key, required Widget child}) => Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider)),
        ),
        child: child,
      );

  static const _titleStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );
  static const _bodyStyle = TextStyle(
    fontSize: 14,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  Widget _switchRow({
    Key? key,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
    Widget? below,
  }) =>
      _block(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              key: key,
              contentPadding: EdgeInsets.zero,
              title: Text(title, style: _titleStyle),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(subtitle, style: _bodyStyle),
              ),
              value: value,
              onChanged: onChanged,
            ),
            if (below != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: below),
          ],
        ),
      );

  List<Widget> _generalRows() {
    final l10n = UserStorage.l10n;
    return [
      _block(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.languageSettings, style: _titleStyle),
            const SizedBox(height: 4),
            Text(l10n.languageSettingsDesc, style: _bodyStyle),
            const SizedBox(height: 12),
            _buildLanguageValueRow(),
          ],
        ),
      ),
      _block(
        key: const ValueKey('content-notice-settings'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.contentNoticeCaption, style: _titleStyle),
            const SizedBox(height: 4),
            Text(l10n.contentNoticeSettingsDesc, style: _bodyStyle),
          ],
        ),
      ),
      const ChatBubbleSetting(),
      if (Platform.isAndroid && !AppFlavor.isDev)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: EarlyUpdateSettingsCard(),
        ),
      _pageRow(
        title: l10n.privacyPolicy,
        subtitle: l10n.privacyPolicyDesc,
        external: true,
        onTap: () => launchUrl(
          Uri.parse(
            'https://github.com/memex-lab/memex/blob/main/PRIVACY_POLICY.md',
          ),
          mode: LaunchMode.externalApplication,
        ),
      ),
    ];
  }

  List<Widget> _personaRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        key: const ValueKey('personas-settings'),
        title: l10n.personasMenu,
        subtitle: l10n.personasEmptyBody,
        onTap: () => _open(
          CharacterConfigScreen(
            viewModel: CharacterViewModel(router: MemexRouter()),
          ),
        ),
      ),
      const PersonaDiscussionSetting(),
      const PersonaVoicePilotSetting(),
      _switchRow(
        title: l10n.enableCharacterCommentTitle,
        subtitle: l10n.enableCharacterCommentDesc,
        value: _commentSettings.enableCharacterComment,
        onChanged: _updateEnableCharacterComment,
      ),
      // Only matters while personas may comment.
      if (_commentSettings.enableCharacterComment)
        _block(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.maxCommentCharactersTitle,
                      style: _titleStyle,
                    ),
                  ),
                  Text(
                    '${_commentSettings.maxCommentCharacters}',
                    style: _titleStyle,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(l10n.maxCommentCharactersDesc, style: _bodyStyle),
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
    ];
  }

  List<Widget> _journalRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        key: const ValueKey('journal-reminder-settings'),
        title: l10n.journalReminderTitle,
        subtitle: l10n.journalReminderDescription,
        onTap: () => _open(const JournalReminderSettingsPage()),
      ),
      _pageRow(
        key: const ValueKey('writing-templates-settings'),
        title: l10n.writingTemplatesTitle,
        subtitle: l10n.writingTemplatesDescription,
        onTap: () => _open(const WritingTemplatesPage()),
      ),
      _switchRow(
        title: l10n.showInsightTextTitle,
        subtitle: l10n.showInsightTextDesc,
        value: _commentSettings.showInsightText,
        onChanged: _updateShowInsightText,
      ),
    ];
  }

  List<Widget> _taskRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        key: const ValueKey('todo-shortcut-settings'),
        title: l10n.todoShortcutsTitle,
        subtitle: l10n.todoShortcutsDescription,
        onTap: () => _open(
          TodoShortcutSettingsPage(
            viewModel: TodoShortcutSettingsViewModel(router: MemexRouter()),
          ),
        ),
      ),
      _pageRow(
        key: const ValueKey('active-assistant-settings'),
        title: l10n.activeAssistantSettingsTitle,
        subtitle: l10n.activeAssistantSettingsDescription,
        onTap: () => _open(const ActiveAssistantSettingsPage()),
      ),
    ];
  }

  List<Widget> _voiceRows() {
    final l10n = UserStorage.l10n;
    return [
      // Local Whisper or cloud transcription; the local model downloads here.
      _switchRow(
        key: const ValueKey('local-speech-switch'),
        title: l10n.useLocalSpeechToTextTitle,
        subtitle: l10n.useLocalSpeechToTextDesc,
        value: _useLocalSpeechToText,
        onChanged: _updateUseLocalSpeechToText,
        below: _useLocalSpeechToText ? _buildSpeechModelStatus() : null,
      ),
    ];
  }

  List<Widget> _privacyRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        key: const ValueKey('system-authorization-settings'),
        title: l10n.systemAuthorization,
        subtitle: l10n.systemAuthorizationSubtitle,
        onTap: () => _open(const SystemAuthorizationPage()),
      ),
      _pageRow(
        title: l10n.location,
        subtitle: l10n.locationContextDescription,
        onTap: () => _open(const LocationContextSettingsPage()),
      ),
      // Link previews contact the linked site, so they start off.
      _switchRow(
        key: const ValueKey('link-preview-switch'),
        title: l10n.linkPreviewTitle,
        subtitle: l10n.linkPreviewDesc,
        value: _linkPreview,
        onChanged: _updateLinkPreview,
      ),
      _switchRow(
        key: const ValueKey('semantic-search-switch'),
        title: l10n.semanticSearchTitle,
        subtitle: l10n.semanticSearchDescription,
        value: _semanticSearchEnabled,
        onChanged: _semanticSearchBusy ? null : _updateSemanticSearch,
        below: _buildSemanticSearchStatus(),
      ),
    ];
  }

  Widget _buildSemanticSearchStatus() {
    final l10n = UserStorage.l10n;
    final state = _semanticSearch.state;
    final progress = _semanticSearch.progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          switch (state) {
            SemanticSearchModelState.off => l10n.semanticSearchStatusOff,
            SemanticSearchModelState.downloading =>
              l10n.semanticSearchStatusDownloading((progress * 100).round()),
            SemanticSearchModelState.ready => l10n.semanticSearchStatusReady,
            SemanticSearchModelState.error => l10n.semanticSearchStatusError,
          },
          style: _bodyStyle,
        ),
        if (state == SemanticSearchModelState.downloading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(
              value: progress == 0 ? null : progress,
            ),
          ),
        if (_semanticSearch.hasDownloadedFiles)
          TextButton.icon(
            onPressed: _semanticSearchBusy ? null : _deleteSemanticModel,
            icon: const Icon(Icons.delete_outline),
            label: Text(l10n.semanticSearchDeleteModel),
          ),
      ],
    );
  }

  List<Widget> _advancedRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        key: const ValueKey('persona-weekly-metrics-settings'),
        title: l10n.personaWeeklyMetricsTitle,
        subtitle: l10n.personaWeeklyMetricsSubtitle,
        onTap: () => _open(
          PersonaWeeklyMetricsPage(
            viewModel: PersonaWeeklyMetricsViewModel(router: MemexRouter()),
          ),
        ),
      ),
      _pageRow(
        key: const ValueKey('experimental-lab-settings'),
        title: l10n.experimentalLab,
        subtitle: l10n.experimentalLabDescription,
        onTap: () => _open(ExperimentalLabPage(router: MemexRouter())),
      ),
      _pageRow(
        key: const ValueKey('debug-settings'),
        title: l10n.debugging,
        subtitle: l10n.settingsDebugSummary,
        onTap: () =>
            _open(DebugSettingsScreen.forRouter(router: MemexRouter())),
      ),
    ];
  }

  List<Widget> _dataRows() {
    final l10n = UserStorage.l10n;
    return [
      _pageRow(
        title: l10n.backupAndRestore,
        subtitle: l10n.backupDescription,
        onTap: () => _open(const BackupRestorePage()),
      ),
      _pageRow(
        title: l10n.dataImportTitle,
        subtitle: l10n.dataImportSettingsDescription,
        onTap: () => _open(
          DataImportPage(viewModel: DataImportViewModel(router: MemexRouter())),
        ),
      ),
      _pageRow(
        key: const ValueKey('lumen-pairing-settings'),
        title: l10n.lumenPairingTitle,
        subtitle: l10n.lumenPairingSubtitle,
        onTap: () => _open(
          LumenPairingPage(
            viewModel: LumenPairingViewModel(router: MemexRouter()),
          ),
        ),
      ),
      // iOS only: Android has no storage options to choose.
      if (Platform.isIOS)
        _pageRow(
          title: l10n.dataStorage,
          subtitle: l10n.dataStorageDescriptionIOS,
          onTap: () => _open(const DataStoragePage()),
        ),
      const SizedBox(height: 24),
      EditorialRow(
        key: const ValueKey('delete-account-row'),
        title: l10n.deleteAccount,
        titleColor:
            _isDeletingAccount ? AppColors.textSecondary : AppColors.danger,
        subtitle: _isDeletingAccount
            ? l10n.deleteAccountBusySubtitle
            : l10n.deleteAccountDesc,
        onTap: _isDeletingAccount ? null : _showDeleteAccountDialog,
        trailing: _isDeletingAccount
            ? const SizedBox(
                key: ValueKey('delete-account-spinner'),
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : null,
      ),
    ];
  }

  Future<void> _showDeleteAccountDialog() async {
    if (!mounted || _isDeletingAccount) return;
    final userId = await UserStorage.getUserId() ?? '';
    if (!mounted || userId.trim().isEmpty) return;

    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(
        userId: userId,
        onDelete: () => _runDeleteLocalAccount(userId),
      ),
    );

    if (deleted != true || !mounted) return;

    if (widget.onAccountDeleted != null) {
      widget.onAccountDeleted!();
      return;
    }

    // Pop settings page first so we're back at the main screen
    Navigator.of(context).popUntil((route) => route.isFirst);
    // Then tell RootShell to re-check — it will find no user and show setup
    rootShellKey.currentState?.resetAndRecheck();
  }

  Future<void> _runDeleteLocalAccount(String userId) async {
    if (!mounted || _isDeletingAccount) return;
    setState(() => _isDeletingAccount = true);

    try {
      final deleteAction =
          widget.deleteLocalAccount ?? MemexRouter().deleteLocalAccount;
      await deleteAction(userId);
    } finally {
      if (mounted) {
        setState(() => _isDeletingAccount = false);
      }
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

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({
    required this.userId,
    required this.onDelete,
  });

  final String userId;
  final Future<void> Function() onDelete;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isDeleting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _executeDelete() async {
    if (_isDeleting) return;
    setState(() {
      _isDeleting = true;
      _errorMessage = null;
    });

    try {
      await widget.onDelete();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _errorMessage = formatWorkspaceTeardownError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final isMatch = _controller.text == widget.userId;
    final showMismatchError = _controller.text.isNotEmpty && !isMatch;
    final hasError = _errorMessage != null;

    return PopScope(
      canPop: !_isDeleting,
      child: AlertDialog(
        scrollable: true,
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.divider),
        ),
        title: Text(
          l10n.deleteAccountConfirmTitle,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: _buildContent(
          l10n: l10n,
          showMismatchError: showMismatchError,
        ),
        actions: [
          TextButton(
            onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: AppColors.textSecondary,
              disabledForegroundColor: AppColors.textTertiary,
            ),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: _isDeleting
                ? null
                : (hasError || isMatch)
                    ? _executeDelete
                    : null,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: hasError ? AppColors.primary : AppColors.danger,
              disabledForegroundColor: AppColors.textTertiary,
            ),
            child: Text(hasError ? l10n.retry : l10n.deleteAccount),
          ),
        ],
      ),
    );
  }

  Widget _buildContent({
    required dynamic l10n,
    required bool showMismatchError,
  }) {
    if (_isDeleting) {
      return Semantics(
        liveRegion: true,
        label: l10n.deleteAccountInProgress,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.deleteAccountInProgress,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.danger,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Text(
                l10n.deleteAccountNotRemovedHint,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.deleteAccountConfirmMessage,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.deleteAccountTypeName(widget.userId),
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: l10n.deleteAccountTypeHint,
            border: const OutlineInputBorder(),
            isDense: true,
            errorText: showMismatchError
                ? l10n.deleteAccountTypeName(widget.userId)
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }
}
