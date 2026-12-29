import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/data/services/persona_daily_message_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/app_time_picker.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';

enum _DailyDeliveryState {
  noPersona,
  routineOff,
  permissionDenied,
  channelBlocked,
  scheduled,
}

/// Settings card in Ajustes -> Personas for configuring the daily persona message.
class PersonaDailyMessageSettingsCard extends StatefulWidget {
  const PersonaDailyMessageSettingsCard({
    super.key,
    required this.characters,
    this.service,
    this.userIdLoader,
    this.nowProvider,
    this.onOpenConversation,
  });

  final List<CharacterModel> characters;
  final PersonaDailyMessageService? service;
  final Future<String?> Function()? userIdLoader;
  final DateTime Function()? nowProvider;
  final void Function(String characterId)? onOpenConversation;

  @override
  State<PersonaDailyMessageSettingsCard> createState() =>
      _PersonaDailyMessageSettingsCardState();
}

class _PersonaDailyMessageSettingsCardState
    extends State<PersonaDailyMessageSettingsCard> with WidgetsBindingObserver {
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
  _DailyDeliveryState? _lastAnnouncedState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshOnResume());
    }
  }

  Future<void> _load() async {
    final userId =
        await (widget.userIdLoader?.call() ?? UserStorage.getUserId());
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
      _lastAnnouncedState = _resolveDeliveryState();
    });
  }

  Future<void> _refreshOnResume() async {
    final userId = _userId;
    if (userId == null || _loading) return;
    final previousState = _resolveDeliveryState();
    final status = await _service.readNotificationStatus();
    final latest = await _service.loadLatestRecord(userId);
    if (!mounted) return;
    setState(() {
      _status = status;
      _latestRecord = latest;
    });
    final nextState = _resolveDeliveryState();
    if (nextState != previousState && nextState != _lastAnnouncedState) {
      _lastAnnouncedState = nextState;
      final l10n = UserStorage.l10n;
      final selectedCharacter = _selectedCharacter;
      final title = _stateTitle(
        l10n,
        nextState,
        selectedCharacter,
        _formatLocalTime(context, _settings.hour, _settings.minute),
      );
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          l10n.personaDailyStateUpdatedAnnouncement(title),
          Directionality.of(context),
        ),
      );
    }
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

  CharacterModel? get _selectedCharacter {
    final selectedId = _resolveSelectedCharacterId();
    if (selectedId == null) return null;
    return _enabledCharacters.where((c) => c.id == selectedId).firstOrNull;
  }

  _DailyDeliveryState _resolveDeliveryState() {
    if (_enabledCharacters.isEmpty) {
      return _DailyDeliveryState.noPersona;
    }
    if (!_settings.enabled) {
      return _DailyDeliveryState.routineOff;
    }
    if (_status.isSupported && !_status.notificationsEnabled) {
      return _DailyDeliveryState.permissionDenied;
    }
    if (_status.isSupported && !_status.channelEnabled) {
      return _DailyDeliveryState.channelBlocked;
    }
    return _DailyDeliveryState.scheduled;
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
    final previous = _settings;
    setState(() {
      _saving = true;
      _settings = updated;
    });
    try {
      await _service.updateSettings(userId, updated);
      final status = await _service.readNotificationStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _saving = false;
        _lastAnnouncedState = _resolveDeliveryState();
      });
    } catch (_) {
      if (!mounted) return;
      // Interruptor de luz: revert state when persistence fails.
      setState(() {
        _settings = previous;
        _saving = false;
      });
    }
  }

  Future<void> _pickTime() async {
    final userId = _userId;
    if (userId == null || _saving) return;
    final picked = await showAppTimePicker(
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

    final selectedCharacter = _selectedCharacter;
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

  CharacterModel? _characterById(String characterId) {
    return widget.characters.where((c) => c.id == characterId).firstOrNull;
  }

  void _openConversation(String characterId, {int? messageId}) {
    final handler = widget.onOpenConversation;
    if (handler != null) {
      handler(characterId);
      return;
    }
    final location = messageId == null
        ? '${AppRoutes.personaChat}/$characterId'
        : '${AppRoutes.personaChat}/$characterId?messageId=$messageId';
    unawaited(context.push(location));
  }

  String _formatLocalTime(BuildContext context, int hour, int minute) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: hour, minute: minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  bool _isScheduledForToday() {
    final now = widget.nowProvider?.call() ?? DateTime.now();
    final scheduledToday = DateTime(
      now.year,
      now.month,
      now.day,
      _settings.hour,
      _settings.minute,
    );
    return scheduledToday.isAfter(now);
  }

  String _stateTitle(
    dynamic l10n,
    _DailyDeliveryState state,
    CharacterModel? character,
    String formattedTime,
  ) {
    switch (state) {
      case _DailyDeliveryState.noPersona:
        return l10n.personaDailyStateNoPersonaTitle as String;
      case _DailyDeliveryState.routineOff:
        return l10n.personaDailyStateOffTitle as String;
      case _DailyDeliveryState.permissionDenied:
        return l10n.personaDailyStatePermissionDeniedTitle as String;
      case _DailyDeliveryState.channelBlocked:
        return l10n.personaDailyStateChannelBlockedTitle as String;
      case _DailyDeliveryState.scheduled:
        return l10n.personaDailyStateScheduledTitle(formattedTime) as String;
    }
  }

  String _stateDescription(
    dynamic l10n,
    _DailyDeliveryState state,
    CharacterModel? character,
  ) {
    final name = character?.name ?? '';
    switch (state) {
      case _DailyDeliveryState.noPersona:
        return l10n.personaDailyNoEnabledPersona as String;
      case _DailyDeliveryState.routineOff:
        return l10n.personaDailyStateOffDesc as String;
      case _DailyDeliveryState.permissionDenied:
        return l10n.personaDailyNotificationsBlocked as String;
      case _DailyDeliveryState.channelBlocked:
        return l10n.personaDailyStateChannelBlockedDesc(name) as String;
      case _DailyDeliveryState.scheduled:
        return _isScheduledForToday()
            ? l10n.personaDailyStateScheduledTodayDesc(name) as String
            : l10n.personaDailyStateScheduledTomorrowDesc(name) as String;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final enabledCharacters = _enabledCharacters;
    final selectedCharacter = _selectedCharacter;
    final selectedId = selectedCharacter?.id;
    final deliveryState = _resolveDeliveryState();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final fadeDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 160);
    final sizeDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 200);
    final formattedTime = _formatLocalTime(
      context,
      _settings.hour,
      _settings.minute,
    );
    final isBlockedState =
        deliveryState == _DailyDeliveryState.permissionDenied ||
            deliveryState == _DailyDeliveryState.channelBlocked;

    return Container(
      margin: const EdgeInsets.fromLTRB(22, 0, 22, 20),
      padding: const EdgeInsets.all(22),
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
          : LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final stackRows =
                    constraints.maxWidth <= 280 || textScale > 1.3;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.personaDailyTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _settings.enabled
                              ? ((Localizations.maybeLocaleOf(context)
                                              ?.languageCode ??
                                          'pt')
                                      .toLowerCase()
                                      .startsWith('pt')
                                  ? 'Ativo'
                                  : 'Active')
                              : ((Localizations.maybeLocaleOf(context)
                                              ?.languageCode ??
                                          'pt')
                                      .toLowerCase()
                                      .startsWith('pt')
                                  ? 'Pausado'
                                  : 'Paused'),
                          key: const ValueKey('persona_daily_switch_text'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _settings.enabled
                                ? AppColors.primary
                                : AppColors.textTertiary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Semantics(
                          label: l10n.personaDailyEnableLabel,
                          child: Switch(
                            key: const ValueKey('persona_daily_enable_switch'),
                            value: _settings.enabled,
                            onChanged: enabledCharacters.isEmpty || _saving
                                ? null
                                : _toggleEnabled,
                            activeThumbColor: AppColors.onPrimary,
                            activeTrackColor: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (disableAnimations)
                      Column(
                        key: ValueKey<_DailyDeliveryState>(deliveryState),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _stateTitle(
                              l10n,
                              deliveryState,
                              selectedCharacter,
                              formattedTime,
                            ),
                            key: const ValueKey('persona_daily_state_title'),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: isBlockedState
                                  ? AppColors.warning
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _stateDescription(
                              l10n,
                              deliveryState,
                              selectedCharacter,
                            ),
                            key: const ValueKey('persona_daily_state_desc'),
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      )
                    else
                      AnimatedSize(
                        duration: sizeDuration,
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topLeft,
                        child: AnimatedSwitcher(
                          duration: fadeDuration,
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: Column(
                            key: ValueKey<_DailyDeliveryState>(deliveryState),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _stateTitle(
                                  l10n,
                                  deliveryState,
                                  selectedCharacter,
                                  formattedTime,
                                ),
                                key:
                                    const ValueKey('persona_daily_state_title'),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: isBlockedState
                                      ? AppColors.warning
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _stateDescription(
                                  l10n,
                                  deliveryState,
                                  selectedCharacter,
                                ),
                                key: const ValueKey('persona_daily_state_desc'),
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (enabledCharacters.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: AppColors.divider),
                      _buildResponsiveSettingRow(
                        stackRows: stackRows,
                        label: l10n.personaDailySenderLabel,
                        control: DropdownButton<String>(
                          key: const ValueKey('persona_daily_sender_dropdown'),
                          value: selectedId,
                          isExpanded: stackRows,
                          dropdownColor: AppColors.cardBackground,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final c in enabledCharacters)
                              DropdownMenuItem<String>(
                                value: c.id,
                                child: Text(
                                  c.name,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 15,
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
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      InkWell(
                        key: const ValueKey('persona_daily_time_button'),
                        onTap: _saving ? null : _pickTime,
                        borderRadius: BorderRadius.circular(8),
                        child: _buildResponsiveSettingRow(
                          stackRows: stackRows,
                          label: l10n.personaDailyTimeLabel,
                          control: Text(
                            formattedTime,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      l10n.personaDailyLastMessageLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _statusSummaryText(l10n),
                      key: const ValueKey('persona_daily_delivery_status'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildActions(
                      l10n: l10n,
                      deliveryState: deliveryState,
                      selectedCharacter: selectedCharacter,
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildResponsiveSettingRow({
    required bool stackRows,
    required String label,
    required Widget control,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: stackRows
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    softWrap: true,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  control,
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      softWrap: true,
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(child: control),
                ],
              ),
      ),
    );
  }

  Widget _buildActions({
    required dynamic l10n,
    required _DailyDeliveryState deliveryState,
    required CharacterModel? selectedCharacter,
  }) {
    final latestRecord = _latestRecord;
    final hasBlockedSavedRecord = latestRecord != null &&
        latestRecord.historySaved &&
        latestRecord.notificationBlocked &&
        latestRecord.characterId.isNotEmpty;
    final blockedRecordCharacter =
        hasBlockedSavedRecord ? _characterById(latestRecord.characterId) : null;

    if (deliveryState == _DailyDeliveryState.permissionDenied ||
        deliveryState == _DailyDeliveryState.channelBlocked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const ValueKey('persona_daily_open_settings'),
            onPressed: () => _service.openAppNotificationSettings(),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            child: Text(l10n.personaDailyOpenAndroidSettings as String),
          ),
          if (hasBlockedSavedRecord) ...[
            const SizedBox(height: 8),
            TextButton(
              key: const ValueKey('persona_daily_view_chat'),
              onPressed: () => _openConversation(
                latestRecord.characterId,
                messageId: latestRecord.messageId,
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              child: Text(
                l10n.personaDailyViewChat(
                  blockedRecordCharacter?.name ?? latestRecord.characterId,
                ) as String,
              ),
            ),
          ],
        ],
      );
    }

    if (deliveryState == _DailyDeliveryState.scheduled &&
        selectedCharacter != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: const ValueKey('persona_daily_view_chat'),
            onPressed: () => _openConversation(selectedCharacter.id),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            child: Text(
              l10n.personaDailyViewChat(selectedCharacter.name) as String,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const ValueKey('persona_daily_test_button'),
            onPressed: _saving ? null : _sendTestNotice,
            style: TextButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
            ),
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: Text(l10n.personaDailyTestButton as String),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.personaDailyTestHint as String,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('persona_daily_test_button'),
          onPressed:
              _enabledCharacters.isEmpty || _saving ? null : _sendTestNotice,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
          ),
          icon: const Icon(Icons.notifications_active_outlined, size: 18),
          label: Text(l10n.personaDailyTestButton as String),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.personaDailyTestHint as String,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textTertiary,
          ),
        ),
      ],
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
