import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/settings/view_models/settings_search_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

/// Full-screen settings search page.
class SettingsSearchScreen extends StatefulWidget {
  const SettingsSearchScreen({super.key, required this.viewModel});

  final SettingsSearchViewModel viewModel;

  @override
  State<SettingsSearchScreen> createState() => _SettingsSearchScreenState();
}

class _SettingsSearchScreenState extends State<SettingsSearchScreen> {
  final TextEditingController _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Trigger initial load (empty query shows all items)
    widget.viewModel.updateQuery('');
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
        leading: IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          tooltip: UserStorage.l10n.sendBack,
          icon: const Icon(Icons.arrow_back, color: HorizonteTokens.ivory),
          onPressed: () => Navigator.pop(context),
        ),
        title: _buildSearchField(),
      ),
      body: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          return _buildBody();
        },
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _textController,
      autofocus: true,
      decoration: InputDecoration(
        hintText: UserStorage.l10n.settingsSearchPlaceholder,
        hintStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 16,
        ),
        border: InputBorder.none,
        contentPadding: EdgeInsets.zero,
      ),
      style: const TextStyle(
        fontSize: 16,
        color: AppColors.textPrimary,
      ),
      onChanged: widget.viewModel.updateQuery,
    );
  }

  Widget _buildBody() {
    final results = widget.viewModel.results;

    if (widget.viewModel.query.trim().isNotEmpty && results.isEmpty) {
      return _buildEmptyState();
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final result in results)
          EditorialRow(
            title: result.item.title,
            subtitle: result.item.breadcrumb,
            onTap: () => widget.viewModel.navigateToItem(context, result.item),
            trailing: const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() =>
      EditorialStateView(message: UserStorage.l10n.settingsSearchEmpty);
}
