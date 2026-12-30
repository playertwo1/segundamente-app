import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';

/// Device-local reversible switch for the F21 persona voice pilot (D-103).
class PersonaVoicePilotSetting extends StatefulWidget {
  const PersonaVoicePilotSetting({super.key});

  @override
  State<PersonaVoicePilotSetting> createState() =>
      _PersonaVoicePilotSettingState();
}

class _PersonaVoicePilotSettingState extends State<PersonaVoicePilotSetting> {
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await UserStorage.isPersonaVoicePilotEnabled();
    if (mounted) {
      setState(() => _enabled = enabled);
    }
  }

  Future<void> _setEnabled(bool value) async {
    setState(() => _enabled = value);
    await UserStorage.setPersonaVoicePilotEnabled(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Container(
      key: const ValueKey('persona-voice-pilot-setting'),
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Semantics(
        container: true,
        enabled: true,
        toggled: _enabled,
        label:
            '${l10n.personaVoicePilotTitle}, ${l10n.personaVoicePilotDescription}',
        excludeSemantics: true,
        onTap: () => _setEnabled(!_enabled),
        child: SwitchListTile(
          key: const ValueKey('persona-voice-pilot-switch'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(
            Icons.record_voice_over_outlined,
            color: AppColors.primary,
            size: 22,
          ),
          title: Text(
            l10n.personaVoicePilotTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l10n.personaVoicePilotDescription,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
          value: _enabled,
          onChanged: _setEnabled,
        ),
      ),
    );
  }
}
