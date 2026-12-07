import 'dart:async';

import 'package:flutter/material.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

/// Settings card in Ajustes -> Personas for configuring the daily persona message.
class PersonaDailyMessageSettingsCard extends StatefulWidget {
  const PersonaDailyMessageSettingsCard({
    super.key,
    required this.characters,
    this.service,
    this.userIdLoader,
  });

  final List<CharacterModel> characters;
  final PersonaDailyMessageService? service;
  final Future<String?> Function()? userIdLoader;

  @override
  State<PersonaDailyMessageSettingsCard> createState() =>
      _PersonaDailyMessageSettingsCardState();
}

class _PersonaDailyMessageSettingsCardState
    extends State<PersonaDailyMessageSettingsCard> {
  PersonaDailyMessageService get _service =>
      widget.service ?? PersonaDailyMessageService.instance;

  String? _userId;
  PersonaDailyMessageSettings _settings = const PersonaDailyMessageSettings();
  PersonaDailyNotificationStatus _status = const PersonaDailyNotificationStatus(
    notificationsEnabled: true,
    channelEnabled: true,
  );
  PersonaDailyDeliveryRecord? _latestRecord;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final userId = await (widget.userIdLoader?.call() ?? UserStorage.getUserId());
    if (!mounted) return;
    if (userId == null || userId.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    final settings = await _service.loadSettings(userId);
    final status = await _service.readNotificationStatus();
    final latest = await _service.loadLatestRecord(userId);
    if (!mounted) return;
    setState(() {
      _userId = userId;
      _settings = settings;
      _status = status;
      _latestRecord = latest;
      _loading = false;
    });
  }

  List<CharacterModel> get _enabledCharacters =>
      widget.characters.where((c) => c.enabled).toList(growable: false);

  String? _resolveSelectedCharacterId() {
    final enabled = _enabledCharacters;
    if (enabled.isEmpty) return null;
    final current = _settings.characterId;
    if (current != null && enabled.any((c) => c.id == current)) {
      return current;
    }
    final primary = enabled.where((c) => c.isPrimaryCompanion).firstOrNull;
    return (primary ?? enabled.first).id;
  }

  Future<void> _toggleEnabled(bool value) async {
    final userId = _userId;
    if (userId == null || _saving) return;

    if (value) {
      await _ensureContextualPermission();
      if (!mounted) return;
    }

    final resolvedCharacterId = _resolveSelectedCharacterId();
    final updated = _settings.copyWith(
      enabled: value,
      characterId: resolvedCharacterId,
    );
    await _persistSettings(userId, updated);
  }

  Future<void> _ensureContextualPermission() async {
    final status = await _service.readNotificationStatus();
    if (!mounted) return;
    setState(() => _status = status);
    if (!status.isSupported || status.notificationsEnabled) return;

    final asked = await _service.wasPermissionAsked();
    if (asked || !mounted) return;

    final l10n = UserStorage.l10n;
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(l10n.personaDailyPermissionExplanationTitle),
        content: Text(l10n.personaDailyPermissionExplanationBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.personaDailyPermissionAllow),
          ),
        ],
      ),
    );
    if (allow == true) {
      final updatedStatus = await _service.requestNotificationPermission();
      if (mounted) {
        setState(() => _status = updatedStatus);
      }
    }
  }

  Future<void> _persistSettings(
    String userId,
    PersonaDailyMessageSettings updated,
  ) async {
    setState(() {
      _saving = true;
      _settings = updated;
    });
    await _service.updateSettings(userId, updated);
    final status = await _service.readNotificationStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _saving = false;
    });
  }

  Future<void> _pickTime() async {
    final userId = _userId;
    if (userId == null || _saving) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _settings.hour, minute: _settings.minute),
    );
    if (picked == null || !mounted) return;
    await _persistSettings(
      userId,
      _settings.copyWith(hour: picked.hour, minute: picked.minute),
    );
  }

  Future<void> _sendTestNotice() async {
    final userId = _userId;
    if (userId == null || _saving) return;

    await _ensureContextualPermission();
    if (!mounted) return;

    final selectedId = _resolveSelectedCharacterId();
    final selectedCharacter = _enabledCharacters
        .where((c) => c.id == selectedId)
        .firstOrNull;
    final sent = await _service.sendTestNotification(
      userId: userId,
      character: selectedCharacter,
    );
    final status = await _service.readNotificationStatus();
    if (!mounted) return;
    setState(() => _status = status);

    final l10n = UserStorage.l10n;
    if (sent) {
      ToastHelper.showSuccess(context, l10n.personaDailyTestSent);
    } else {
      ToastHelper.showError(context, l10n.personaDailyTestBlocked);
    }
  }

  String _formatTime(int hour, int minute) {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final enabledCharacters = _enabledCharacters;
    final selectedId = _resolveSelectedCharacterId();

    return Container(
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: _loading
          ? const SizedBox(
              height: 48,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.personaDailyTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.personaDailyDesc,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Semantics(
                      label: l10n.personaDailyEnableLabel,
                      child: Switch(
                        key: const ValueKey('persona_daily_enable_switch'),
                        value: _settings.enabled,
                        onChanged: enabledCharacters.isEmpty || _saving
                            ? null
                            : _toggleEnabled,
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                if (enabledCharacters.isEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.personaDailyNoEnabledPersona,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.personaDailySenderLabel,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      DropdownButton<String>(
                        key: const ValueKey('persona_daily_sender_dropdown'),
                        value: selectedId,
                        dropdownColor: AppColors.cardBackground,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final c in enabledCharacters)
                            DropdownMenuItem<String>(
                              value: c.id,
                              child: Text(
                                c.name,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                        ],
                        onChanged: _saving || _userId == null
                            ? null
                            : (value) {
                                if (value == null) return;
                                unawaited(
                                  _persistSettings(
                                    _userId!,
                                    _settings.copyWith(characterId: value),
                                  ),
                                );
                              },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    key: const ValueKey('persona_daily_time_button'),
                    onTap: _saving ? null : _pickTime,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.personaDailyTimeLabel,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            _formatTime(_settings.hour, _settings.minute),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_status.isSupported &&
                    (!_status.notificationsEnabled ||
                        !_status.channelEnabled)) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const ValueKey('persona_daily_blocked_banner'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          !_status.notificationsEnabled
                              ? l10n.personaDailyNotificationsBlocked
                              : l10n.personaDailyChannelBlocked,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const ValueKey('persona_daily_open_settings'),
                          onPressed: () =>
                              _service.openAppNotificationSettings(),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 32),
                          ),
                          child: Text(l10n.personaDailyOpenSettings),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  _statusSummaryText(l10n),
                  key: const ValueKey('persona_daily_delivery_status'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    key: const ValueKey('persona_daily_test_button'),
                    onPressed: enabledCharacters.isEmpty || _saving
                        ? null
                        : _sendTestNotice,
                    icon: const Icon(Icons.notifications_active_outlined,
                        size: 18),
                    label: Text(l10n.personaDailyTestButton),
                  ),
                ),
              ],
            ),
    );
  }

  String _statusSummaryText(dynamic l10n) {
    final record = _latestRecord;
    if (record == null) return l10n.personaDailyNoDeliveryYet as String;
    if (record.notificationPosted) {
      return l10n.personaDailyLastPosted(record.localDateKey) as String;
    }
    if (record.historySaved && record.notificationBlocked) {
      return l10n.personaDailySavedNotNotified(record.localDateKey) as String;
    }
    return l10n.personaDailyNoDeliveryYet as String;
  }
}
