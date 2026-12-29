import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';

/// Lets the user choose how many extra persona model calls a collective chat
/// turn may spend (`UserStorage.personaExtraTurnOptions`).
class PersonaDiscussionSetting extends StatefulWidget {
  const PersonaDiscussionSetting({super.key});

  @override
  State<PersonaDiscussionSetting> createState() =>
      _PersonaDiscussionSettingState();
}

class _PersonaDiscussionSettingState extends State<PersonaDiscussionSetting> {
  int _selectedTurns = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final turns = await UserStorage.getPersonaExtraTurns();
    if (mounted) {
      setState(() => _selectedTurns = turns);
    }
  }

  Future<void> _selectTurns(int turns) async {
    setState(() => _selectedTurns = turns);
    await UserStorage.setPersonaExtraTurns(turns);
  }

  String _optionLabel(int turns) {
    final l10n = UserStorage.l10n;
    if (turns == 0) return l10n.personaDiscussionOptionSingle;
    return l10n.personaDiscussionOptionExtra(turns);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Container(
      key: const ValueKey('persona-discussion-setting'),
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
                Icons.forum_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.personaDiscussionSettingTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.personaDiscussionTokensNote,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final turns in UserStorage.personaExtraTurnOptions)
                _DiscussionOptionChip(
                  key: ValueKey('persona-discussion-option-$turns'),
                  label: _optionLabel(turns),
                  selected: _selectedTurns == turns,
                  onTap: () => _selectTurns(turns),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiscussionOptionChip extends StatelessWidget {
  const _DiscussionOptionChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.controlBorder,
            ),
          ),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? AppColors.onPrimary : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
