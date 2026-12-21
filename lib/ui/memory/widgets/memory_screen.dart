import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/memory/view_models/memory_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';

@visibleForTesting
String formatMemoryListDate(dynamic isoValue) {
  if (isoValue == null) return '';
  try {
    final date = DateTime.parse(isoValue.toString()).toLocal();
    return '${date.month}/${date.day} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  } catch (_) {
    return '';
  }
}

/// Memory screen. Receives [viewModel] from parent (Compass-style).
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key, required this.viewModel});

  final MemoryViewModel viewModel;

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.loadMemory();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return EditorialScaffold(
          title: UserStorage.l10n.memoryTitle,
          titleStyle: HorizonteTokens.displayStyle(fontSize: 24),
          body: _buildBody(vm),
        );
      },
    );
  }

  Widget _buildBody(MemoryViewModel vm) {
    final l10n = UserStorage.l10n;
    if (vm.isLoading && vm.memoryData == null) {
      return const Center(child: AgentLogoLoading());
    }

    if (vm.loadFailed) {
      return EditorialStateView(
        message: l10n.memoryLoadFailed,
        actionLabel: l10n.retry,
        onAction: vm.loadMemory,
        onRefresh: vm.loadMemory,
      );
    }

    final archived = vm.memoryData?['archived_memory'] as String? ?? '';
    final buffer = (vm.memoryData?['recent_buffer'] as List?)
            ?.cast<Map<String, dynamic>>() ??
        [];

    return DefaultTabController(
      length: 2,
      animationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : HorizonteTokens.tabDuration,
      child: Column(
        children: [
          TabBar(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textTertiary,
            indicatorColor: AppColors.primary,
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: AppColors.divider,
            labelStyle: const TextStyle(fontWeight: FontWeight.w600),
            tabs: [
              Tab(text: l10n.longTermProfile),
              Tab(text: l10n.recentBuffer),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildArchivedView(vm, archived),
                _buildRecentView(vm, buffer),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArchivedView(MemoryViewModel vm, String content) {
    if (content.isEmpty) {
      return EditorialStateView(
        message: UserStorage.l10n.memoryNoLongTermYet,
        onRefresh: vm.loadMemory,
      );
    }

    return RefreshIndicator(
      onRefresh: vm.loadMemory,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: MarkdownBody(
          data: content,
          styleSheet: MarkdownStyleSheet(
            h1: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
            h2: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
            h3: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary),
            p: const TextStyle(
                fontSize: 15, color: AppColors.textSecondary, height: 1.5),
            listBullet: const TextStyle(color: AppColors.primary),
          ),
        ),
      ),
    );
  }

  Widget _buildRecentView(
    MemoryViewModel vm,
    List<Map<String, dynamic>> buffer,
  ) {
    if (buffer.isEmpty) {
      return EditorialStateView(
        message: UserStorage.l10n.memoryNoRecentBuffer,
        onRefresh: vm.loadMemory,
      );
    }

    final reversedBuffer = buffer.reversed.toList();

    return RefreshIndicator(
      onRefresh: vm.loadMemory,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: reversedBuffer.length,
        itemBuilder: (context, index) {
          final item = reversedBuffer[index];
          return EditorialRow(
            title: item['subject'] ?? UserStorage.l10n.memoryGeneralSubject,
            subtitle: item['content'] ?? '',
            trailing: Text(
              _formatDate(item['created_at']),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatDate(dynamic isoValue) => formatMemoryListDate(isoValue);
}
