import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:memex/data/services/journal_reminder_service.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/app_time_picker.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

/// Settings sub-page for configuring local daily journaling reminders.
class JournalReminderSettingsPage extends StatefulWidget {
  const JournalReminderSettingsPage({
    super.key,
    this.service,
  });

  final JournalReminderService? service;

  @override
  State<JournalReminderSettingsPage> createState() =>
      _JournalReminderSettingsPageState();
}

class _JournalReminderSettingsPageState
    extends State<JournalReminderSettingsPage> with WidgetsBindingObserver {
  late final JournalReminderService _service =
      widget.service ?? JournalReminderService.instance;

  final TextEditingController _promptController = TextEditingController();
  JournalReminderSettings _settings = const JournalReminderSettings();
  JournalReminderPermissionStatus _permissionStatus =
      JournalReminderPermissionStatus.unknown;
  bool _isLoading = true;
  bool _loadError = false;
  bool _isSaving = false;
  bool _isPopping = false;
  Future<bool>? _pendingSave;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadInitialState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _promptController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissionOnResume());
    }
  }

  Future<void> _loadInitialState() async {
    if (!_isLoading || _loadError) {
      setState(() {
        _isLoading = true;
        _loadError = false;
      });
    }
    try {
      final settings = await _service.loadSettings();
      final permission = await _service.checkPermissionStatus();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _promptController.text = settings.customPrompt;
        _permissionStatus = permission;
        _isLoading = false;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = true;
      });
    }
  }

  Future<void> _refreshPermissionOnResume() async {
    if (_isLoading || _loadError) return;
    final status = await _service.checkPermissionStatus();
    if (!mounted) return;
    final transitionedToGranted =
        _permissionStatus != JournalReminderPermissionStatus.granted &&
            status == JournalReminderPermissionStatus.granted;
    if (_permissionStatus != status) {
      setState(() => _permissionStatus = status);
    }
    if (transitionedToGranted && _settings.enabled) {
      try {
        await _service.syncSchedule(_settings);
      } catch (_) {
        if (!mounted) return;
        ToastHelper.showError(
          context,
          UserStorage.l10n.journalReminderScheduleError,
        );
      }
    }
  }

  Future<bool> _persistSettings(JournalReminderSettings next) {
    final future = _runPersistSettings(next);
    _pendingSave = future;
    return future.whenComplete(() {
      if (identical(_pendingSave, future)) {
        _pendingSave = null;
      }
    });
  }

  Future<bool> _runPersistSettings(JournalReminderSettings next) async {
    final previous = _settings;
    setState(() {
      _settings = next;
      _isSaving = true;
    });
    try {
      await _service.saveAndSync(next);
      if (!mounted) return true;
      final permission = await _service.checkPermissionStatus();
      if (!mounted) return true;
      setState(() {
        _permissionStatus = permission;
        _isSaving = false;
      });
      return true;
    } catch (_) {
      if (!mounted) return false;
      setState(() {
        _settings = previous;
        if (next.customPrompt != previous.customPrompt &&
            _promptController.text != previous.customPrompt) {
          _promptController.text = previous.customPrompt;
        }
        _isSaving = false;
      });
      ToastHelper.showError(
        context,
        UserStorage.l10n.journalReminderScheduleError,
      );
      return false;
    }
  }

  Future<void> _toggleEnabled(bool value) async {
    if (value && _permissionStatus == JournalReminderPermissionStatus.denied) {
      final requested = await _service.requestPermission();
      if (!mounted) return;
      setState(() => _permissionStatus = requested);
    }
    await _persistSettings(_settings.copyWith(enabled: value));
  }

  Future<void> _pickTime() async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _settings.hour, minute: _settings.minute),
    );
    if (picked == null || !mounted) return;
    await _persistSettings(
      _settings.copyWith(hour: picked.hour, minute: picked.minute),
    );
  }

  Future<void> _toggleWeekday(int weekday) async {
    final updated = Set<int>.of(_settings.weekdays);
    if (updated.contains(weekday)) {
      if (updated.length <= 1) {
        ToastHelper.showInfo(
          context,
          UserStorage.l10n.journalReminderMinOneDaySelected,
        );
        return;
      }
      updated.remove(weekday);
    } else {
      updated.add(weekday);
    }
    await _persistSettings(_settings.copyWith(weekdays: updated));
  }

  Future<void> _saveCustomPrompt() async {
    final trimmed = _promptController.text.trim();
    if (trimmed == _settings.customPrompt) return;
    final saved =
        await _persistSettings(_settings.copyWith(customPrompt: trimmed));
    if (saved && mounted) {
      ToastHelper.showSuccess(
        context,
        UserStorage.l10n.journalReminderScheduleSaved,
      );
    }
  }

  Future<void> _handlePopInvoked(bool didPop, Object? result) async {
    if (didPop || _isPopping) return;
    _isPopping = true;
    try {
      if (!_isLoading &&
          !_loadError &&
          _promptController.text.trim() != _settings.customPrompt) {
        await _saveCustomPrompt();
      } else if (_pendingSave != null) {
        await _pendingSave;
      }
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } finally {
      _isPopping = false;
    }
  }

  Future<void> _requestPermission() async {
    final status = await _service.requestPermission();
    if (!mounted) return;
    setState(() => _permissionStatus = status);
    if (status == JournalReminderPermissionStatus.granted &&
        _settings.enabled) {
      await _persistSettings(_settings);
    }
  }

  Future<void> _openSystemSettings() async {
    await _service.openSystemSettings();
  }

  String _formatTime(BuildContext context, int hour, int minute) {
    final time = TimeOfDay(hour: hour, minute: minute);
    return MaterialLocalizations.of(context).formatTimeOfDay(
      time,
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  String _weekdayLabel(int weekday) {
    final l10n = UserStorage.l10n;
    return switch (weekday) {
      1 => l10n.journalReminderWeekdayMon,
      2 => l10n.journalReminderWeekdayTue,
      3 => l10n.journalReminderWeekdayWed,
      4 => l10n.journalReminderWeekdayThu,
      5 => l10n.journalReminderWeekdayFri,
      6 => l10n.journalReminderWeekdaySat,
      _ => l10n.journalReminderWeekdaySun,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePopInvoked,
      child: EditorialScaffold(
        title: l10n.journalReminderTitle,
        body: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              )
            : _loadError
                ? _buildLoadErrorState(l10n)
                : ListView(
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      if (_permissionStatus ==
                          JournalReminderPermissionStatus.denied)
                        _buildPermissionBanner(l10n),
                      SwitchListTile(
                        key: const ValueKey('journal-reminder-enable-switch'),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        activeThumbColor: AppColors.primary,
                        title: Text(
                          l10n.journalReminderEnableLabel,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          l10n.journalReminderEnableSubtitle,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        value: _settings.enabled,
                        onChanged: _isSaving ? null : _toggleEnabled,
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      EditorialRow(
                        key: const ValueKey('journal-reminder-time-row'),
                        title: l10n.journalReminderTimeLabel,
                        subtitle: _formatTime(
                            context, _settings.hour, _settings.minute),
                        trailing: const Icon(
                          Icons.schedule,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        onTap: _isSaving ? null : _pickTime,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                        child: Text(
                          l10n.journalReminderDaysLabel,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 8,
                          children: [
                            for (var weekday = 1; weekday <= 7; weekday++)
                              _buildWeekdayChip(weekday),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Divider(height: 1, color: AppColors.divider),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                        child: Text(
                          l10n.journalReminderCustomPromptLabel,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: TextField(
                          key: const ValueKey('journal-reminder-prompt-field'),
                          controller: _promptController,
                          maxLength: 140,
                          textInputAction: TextInputAction.done,
                          onEditingComplete: () {
                            FocusScope.of(context).unfocus();
                            unawaited(_saveCustomPrompt());
                          },
                          onTapOutside: (_) {
                            FocusScope.of(context).unfocus();
                            unawaited(_saveCustomPrompt());
                          },
                          style: const TextStyle(color: AppColors.textPrimary),
                          decoration: InputDecoration(
                            hintText: l10n.journalReminderCustomPromptHint,
                            hintStyle:
                                const TextStyle(color: AppColors.textTertiary),
                            filled: true,
                            fillColor: AppColors.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: AppColors.controlBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: AppColors.controlBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.primary),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildLoadErrorState(dynamic l10n) {
    return Center(
      key: const ValueKey('journal-reminder-load-error'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 36,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.journalReminderLoadError,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('journal-reminder-retry-button'),
              onPressed: _loadInitialState,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
              ),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekdayChip(int weekday) {
    final selected = _settings.weekdays.contains(weekday);
    final label = _weekdayLabel(weekday);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Material(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('journal-reminder-day-$weekday'),
            borderRadius: BorderRadius.circular(12),
            onTap: _isSaving ? null : () => _toggleWeekday(weekday),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? AppColors.primary : AppColors.controlBorder,
                ),
              ),
              child: Center(
                // Without the factors each day would fill the whole row.
                widthFactor: 1,
                heightFactor: 1,
                child: ExcludeSemantics(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.onPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionBanner(dynamic l10n) {
    return Padding(
      key: const ValueKey('journal-reminder-permission-banner'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.warningSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.warningBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notifications_off_outlined,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.journalReminderPermissionBlockedTitle,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.journalReminderPermissionBlockedBody,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const ValueKey('journal-reminder-request-permission'),
                  onPressed: _requestPermission,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                  ),
                  child: Text(l10n.journalReminderRequestPermission),
                ),
                OutlinedButton(
                  key: const ValueKey('journal-reminder-open-settings'),
                  onPressed: _openSystemSettings,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    side: const BorderSide(color: AppColors.warningBorder),
                    foregroundColor: AppColors.textPrimary,
                  ),
                  child: Text(l10n.journalReminderOpenSystemSettings),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
