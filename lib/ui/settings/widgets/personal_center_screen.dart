import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/media_service.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/avatar_picker.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/lumen/view_models/lumen_pairing_viewmodel.dart';
import 'package:memex/ui/lumen/widgets/lumen_pairing_page.dart';
import 'package:memex/ui/settings/view_models/journaling_stats_viewmodel.dart';
import 'package:memex/ui/settings/view_models/settings_overview_viewmodel.dart';
import 'package:memex/ui/settings/view_models/settings_search_viewmodel.dart';
import 'package:memex/ui/settings/widgets/ai_service_setup_page.dart';
import 'package:memex/ui/settings/widgets/journaling_stats_screen.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/ui/settings/widgets/settings_search_screen.dart';
import 'package:memex/utils/user_storage.dart';

/// Settings home: who is using the app, a search and a few groups, each with
/// its current state on the second line (DESIGN.md, Configurações).
class PersonalCenterScreen extends StatefulWidget {
  const PersonalCenterScreen({super.key, this.viewModel});

  final SettingsOverviewViewModel? viewModel;

  @override
  State<PersonalCenterScreen> createState() => _PersonalCenterScreenState();
}

class _PersonalCenterScreenState extends State<PersonalCenterScreen> {
  final MemexRouter _router = MemexRouter();
  late final SettingsOverviewViewModel _viewModel =
      widget.viewModel ?? SettingsOverviewViewModel(router: _router);

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _changeAvatar() async {
    final picked = await showAvatarPicker(
      context,
      _viewModel.userAvatar ?? UserStorage.defaultAvatarSeed,
      onPickGallery: _pickUserAvatarFromGallery,
    );
    if (picked != null && mounted) await _viewModel.changeAvatar(picked);
  }

  Future<String?> _pickUserAvatarFromGallery() async {
    final userId = await UserStorage.getUserId();
    if (userId == null) return null;

    final pickedPath = await pickAvatarImageFromGallery();
    if (pickedPath == null) return null;

    final imported = await MediaService.instance.importImage(
      userId: userId,
      sourcePath: pickedPath,
    );
    return imported.relativePath;
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    // The states below may have changed in there.
    if (mounted) unawaited(_viewModel.load());
  }

  Future<void> _openSection(SettingsSection section) =>
      _open(SettingsPage(section: section));

  void _openStats() {
    if (GoRouter.maybeOf(context) != null) {
      context.push(AppRoutes.journalingStats);
      return;
    }
    _open(
      JournalingStatsScreen(
        viewModel: JournalingStatsViewModel(router: _router),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => EditorialScaffold(
        title: l10n.settings,
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            _buildSearch(),
            const SizedBox(height: 8),
            _buildProfile(),
            _row(
              title: l10n.journalingStatsTitle,
              onTap: _openStats,
            ),
            const SizedBox(height: 24),
            _row(
              title: l10n.settingsGroupModel,
              state: switch (_viewModel.modelId) {
                null => l10n.aiModelHubSubtitle,
                '' => l10n.settingsStateNoModel,
                final model => model,
              },
              onTap: () => _open(const AiServiceSetupPage()),
            ),
            _row(
              title: l10n.settingsGroupPersonas,
              state: switch (_viewModel.activePersonas) {
                null => null,
                final count => l10n.settingsStatePersonas(count),
              },
              onTap: () => _openSection(SettingsSection.personas),
            ),
            _row(
              title: l10n.settingsGroupJournal,
              state: _reminderState(),
              onTap: () => _openSection(SettingsSection.journal),
            ),
            _row(
              title: l10n.settingsGroupTasks,
              state: l10n.todoShortcutsDescription,
              onTap: () => _openSection(SettingsSection.tasks),
            ),
            _row(
              title: l10n.settingsGroupVoice,
              state: switch (_viewModel.transcribesOnDevice) {
                null => null,
                true => l10n.settingsStateTranscriptionLocal,
                false => l10n.settingsStateTranscriptionCloud,
              },
              onTap: () => _openSection(SettingsSection.voice),
            ),
            _row(
              title: l10n.settingsGroupPrivacy,
              state: _viewModel.fitnessGranted == false
                  ? l10n.settingsStatePermissionMissing
                  : switch (_viewModel.searchesByMeaning) {
                      null => null,
                      true => l10n.settingsStateSearchMeaning,
                      false => l10n.settingsStateSearchWords,
                    },
              onTap: () => _openSection(SettingsSection.privacy),
            ),
            _row(
              title: l10n.settingsGroupData,
              state: _backupState(),
              onTap: () => _openSection(SettingsSection.data),
            ),
            _row(
              title: l10n.settingsGroupLumen,
              state: switch (_viewModel.lumenPaired) {
                null => l10n.lumenPairingSubtitle,
                true => l10n.settingsStateLumenPaired,
                false => l10n.settingsStateLumenNotPaired,
              },
              onTap: () => _open(
                LumenPairingPage(
                  viewModel: LumenPairingViewModel(router: _router),
                ),
              ),
            ),
            _row(
              title: l10n.settingsGroupGeneral,
              state: _viewModel.languageName,
              onTap: () => _openSection(SettingsSection.general),
            ),
            const SizedBox(height: 24),
            _row(
              title: l10n.settingsGroupAdvanced,
              state: l10n.settingsAdvancedSummary,
              onTap: () => _openSection(SettingsSection.advanced),
            ),
            _row(
              title: l10n.openSourceLicenses,
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Segunda Mente',
                applicationLegalese: l10n.licenseLegalese,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _reminderState() {
    final reminder = _viewModel.journalReminder;
    if (reminder == null) return null;
    final l10n = UserStorage.l10n;
    if (!reminder.enabled) return l10n.settingsStateReminderOff;
    return l10n.settingsStateReminderOn(
      DateFormat('HH:mm')
          .format(DateTime(2000, 1, 1, reminder.hour, reminder.minute)),
    );
  }

  String? _backupState() {
    final l10n = UserStorage.l10n;
    return switch (_viewModel.autoBackup) {
      null => null,
      false => l10n.settingsStateBackupOff,
      true => _viewModel.lastBackupAt == null
          ? l10n.settingsStateBackupPending
          : l10n.settingsStateBackupLast(
              DateFormat('dd/MM/yyyy')
                  .format(_viewModel.lastBackupAt!.toLocal()),
            ),
    };
  }

  /// Looks like the field of the search screen, which it opens.
  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Semantics(
        button: true,
        child: Material(
          color: HorizonteTokens.surfaceRaised,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const ValueKey('settings_search_entry'),
            onTap: () => _open(
              SettingsSearchScreen(
                viewModel: SettingsSearchViewModel(router: _router),
              ),
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.search,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      UserStorage.l10n.settingsSearchPlaceholder,
                      style: const TextStyle(
                        fontSize: 16,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfile() {
    return EditorialRow(
      key: const ValueKey('settings_profile_row'),
      leading: CharacterAvatar(
        avatar: _viewModel.userAvatar ?? UserStorage.defaultAvatarSeed,
        name: _viewModel.userId ?? '',
        size: 48,
      ),
      title: _viewModel.userId ?? UserStorage.l10n.notSet,
      subtitle: UserStorage.l10n.settingsChangePhoto,
      onTap: _changeAvatar,
    );
  }

  Widget _row({
    required String title,
    required VoidCallback onTap,
    String? state,
  }) =>
      EditorialRow(
        title: title,
        subtitle: state,
        onTap: onTap,
        trailing: const Icon(
          Icons.chevron_right,
          size: 20,
          color: AppColors.textSecondary,
        ),
      );
}
