import 'package:flutter/material.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/knowledge/widgets/knowledge/knowledge_file_card.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

class KnowledgeDirectoryPage extends StatefulWidget {
  final String path;

  /// Defaults to the app router; tests pass a fake.
  final MemexRouter? router;

  const KnowledgeDirectoryPage({
    super.key,
    required this.path,
    this.router,
  });

  @override
  State<KnowledgeDirectoryPage> createState() => _KnowledgeDirectoryPageState();
}

class _KnowledgeDirectoryPageState extends State<KnowledgeDirectoryPage> {
  late final MemexRouter _memexRouter = widget.router ?? MemexRouter();
  final _logger = getLogger('KnowledgeDirectoryPage');
  bool _isLoading = true;
  bool _loadFailed = false;
  List<Map<String, dynamic>> _files = [];
  List<Map<String, dynamic>> _folders = [];

  @override
  void initState() {
    super.initState();
    _fetchResult();
  }

  Future<void> _fetchResult() async {
    if (mounted && _files.isEmpty && _folders.isEmpty) {
      setState(() {
        _isLoading = true;
        _loadFailed = false;
      });
    }
    final dataResult = await _memexRouter.listPkmDirectory(path: widget.path);
    if (dataResult.isError) {
      dataResult.when(
        onOk: (_) {},
        onError: (e, st) {
          _logger.warning(
            'Failed to load knowledge directory ${widget.path}',
            e,
            st,
          );
        },
      );
      if (mounted) {
        setState(() {
          _files = [];
          _folders = [];
          _loadFailed = true;
          _isLoading = false;
        });
      }
      return;
    }

    final data = dataResult.when(
      onOk: (d) => d,
      onError: (_, __) => <String, dynamic>{},
    );
    final items = data['items'] as List<dynamic>? ?? [];
    final List<Map<String, dynamic>> files = [];
    final List<Map<String, dynamic>> folders = [];

    for (final item in items) {
      if (item is Map<String, dynamic>) {
        final isDirectory = item['is_directory'] == true;
        if (isDirectory) {
          folders.add(Map<String, dynamic>.from(item));
        } else {
          files.add(item);
        }
      }
    }

    // Fetch counts for folders
    if (folders.isNotEmpty) {
      final folderPaths = folders.map((f) => f['path'] as String).toList();
      final countResult = await _memexRouter.countPkmItems(folderPaths);
      final counts = countResult.when(
        onOk: (c) => c,
        onError: (e, st) {
          _logger.warning('Failed to count PKM folder items', e, st);
          return <String, int>{};
        },
      );
      for (var f in folders) {
        f['item_count'] = counts[f['path']] ?? 0;
      }
    }

    if (mounted) {
      setState(() {
        _files = files;
        _folders = folders;
        _loadFailed = false;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.path,
            style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700)),
        centerTitle: false,
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: const AppBackButton(),
      ),
      body: _isLoading && _files.isEmpty && _folders.isEmpty
          ? const Center(child: AgentLogoLoading())
          : RefreshIndicator(
              onRefresh: _fetchResult,
              child: _loadFailed
                  ? EditorialStateView(
                      message: l10n.knowledgeDirectoryLoadFailed,
                      actionLabel: l10n.retry,
                      onAction: _fetchResult,
                      scrollable: true,
                    )
                  : KnowledgeDirectoryBody(
                      folders: _folders,
                      files: _files,
                      folderBuilder: _buildFolderCard,
                    ),
            ),
    );
  }

  Widget _buildFolderCard(Map<String, dynamic> item) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => KnowledgeDirectoryPage(
              path: item['path'],
              router: widget.router,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: AppColors.textSecondary.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.iconBgLight, // Blue 50
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.folder_rounded,
                  color: Color(0xFF3B82F6), size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item['name'] ?? '',
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text('${item['item_count'] ?? 0} items',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textTertiary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.divider),
          ],
        ),
      ),
    );
  }
}

class KnowledgeDirectoryBody extends StatelessWidget {
  const KnowledgeDirectoryBody({
    super.key,
    required this.folders,
    required this.files,
    required this.folderBuilder,
  });

  final List<Map<String, dynamic>> folders;
  final List<Map<String, dynamic>> files;
  final Widget Function(Map<String, dynamic> item) folderBuilder;

  @override
  Widget build(BuildContext context) {
    if (folders.isEmpty && files.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(40),
            alignment: Alignment.center,
            child: Text(UserStorage.l10n.emptyFolder,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      itemCount: folders.length + files.length,
      itemBuilder: (context, index) {
        if (index < folders.length) {
          return folderBuilder(folders[index]);
        }
        return KnowledgeFileCard(item: files[index - folders.length]);
      },
    );
  }
}
