import 'dart:async';
import 'package:flutter/material.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/search/pkm_file_scanner.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_file_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/core/widgets/back_button.dart';
import 'package:path/path.dart' as p;
import 'package:memex/ui/core/themes/app_colors.dart';

/// Search delegate for knowledge base files.
/// Greps file names and content in the PKM directory.
class KnowledgeSearchDelegate extends SearchDelegate<String?> {
  KnowledgeSearchDelegate({
    this.router,
    this.debounce = const Duration(milliseconds: 400),
  }) : super(
          searchFieldLabel: UserStorage.l10n.searchKnowledgeBase,
          searchFieldStyle: const TextStyle(fontSize: 16),
        );

  final MemexRouter? router;
  final Duration debounce;

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: UserStorage.l10n.clearSearchTooltip,
          icon: const Icon(Icons.clear),
          onPressed: () => query = '',
        ),
    ];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return AppBackButton(onTap: () => close(context, null));
  }

  @override
  Widget buildResults(BuildContext context) => _SearchResultsWidget(
        query: query,
        router: router,
        debounce: debounce,
      );

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.trim().isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search, size: 48, color: AppColors.divider),
            const SizedBox(height: 12),
            Text(UserStorage.l10n.searchKnowledgeHint,
                style: const TextStyle(
                    color: AppColors.textTertiary, fontSize: 14)),
          ],
        ),
      );
    }
    return _SearchResultsWidget(
      query: query,
      router: router,
      debounce: debounce,
    );
  }
}

/// Stateful widget that performs the actual search with debounce.
class _SearchResultsWidget extends StatefulWidget {
  const _SearchResultsWidget({
    required this.query,
    this.router,
    this.debounce = const Duration(milliseconds: 400),
  });
  final String query;
  final MemexRouter? router;
  final Duration debounce;

  @override
  State<_SearchResultsWidget> createState() => _SearchResultsWidgetState();
}

class _SearchResultsWidgetState extends State<_SearchResultsWidget> {
  Timer? _debounce;
  int _requestToken = 0;
  PkmScanCancellationToken? _scanToken;
  List<Map<String, dynamic>> _results = [];
  bool _isSearching = false;
  String _lastQuery = '';

  void _cancelActiveScan() {
    _scanToken?.cancel();
    _scanToken = null;
  }

  @override
  void initState() {
    super.initState();
    _triggerSearch();
  }

  @override
  void didUpdateWidget(_SearchResultsWidget old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) {
      _triggerSearch();
    }
  }

  void _triggerSearch() {
    _debounce?.cancel();
    _requestToken++;
    _cancelActiveScan();
    final q = widget.query.trim();
    if (q.isEmpty) {
      if (_results.isNotEmpty || _isSearching) {
        setState(() {
          _results = [];
          _isSearching = false;
        });
      }
      return;
    }
    final generation = _requestToken;
    _debounce = Timer(widget.debounce, () => _doSearch(q, generation));
  }

  Future<void> _doSearch(String q, int generation) async {
    if (!mounted || generation != _requestToken) return;
    _cancelActiveScan();
    final scanToken = PkmScanCancellationToken();
    _scanToken = scanToken;
    setState(() => _isSearching = true);
    final result = await (widget.router ?? MemexRouter()).searchPkmFiles(
      q,
      cancelToken: scanToken,
    );
    if (identical(_scanToken, scanToken)) {
      _scanToken = null;
    }
    if (!mounted || generation != _requestToken || scanToken.isCancelled) {
      return;
    }
    setState(() {
      _lastQuery = q;
      _results = result.when(
        onOk: (data) => data,
        onError: (_, __) => <Map<String, dynamic>>[],
      );
      _isSearching = false;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _requestToken++;
    _cancelActiveScan();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isSearching && _results.isEmpty) {
      return const Center(child: AgentLogoLoading());
    }

    if (!_isSearching && _results.isEmpty && _lastQuery.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 48, color: AppColors.divider),
            const SizedBox(height: 12),
            Text(UserStorage.l10n.noSearchResults(_lastQuery),
                style: const TextStyle(
                    color: AppColors.textTertiary, fontSize: 14)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: _results.length,
      itemBuilder: (context, index) => _buildResultItem(_results[index]),
    );
  }

  Widget _buildResultItem(Map<String, dynamic> item) {
    final name = item['name'] as String? ?? '';
    final filePath = item['path'] as String? ?? '';
    final snippet = item['snippet'] as String?;
    final isMd = p.extension(name).toLowerCase() == '.md';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.description_outlined,
                color: AppColors.textSecondary, size: 20),
          ),
          title: Text(name,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(filePath,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textTertiary)),
              if (snippet != null) ...[
                const SizedBox(height: 4),
                Text(snippet,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ],
          ),
          onTap: () {
            if (isMd) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => KnowledgeFilePage(filePath: filePath),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(UserStorage.l10n.onlyMarkdownPreview)));
            }
          },
        ),
      ),
    );
  }
}
