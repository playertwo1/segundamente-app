import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/event_trail_indicator.dart';

@visibleForTesting
String asyncTaskLoadErrorMessage(Object error) =>
    UserStorage.l10n.operationFailed('$error');

class AsyncTaskListPage extends StatefulWidget {
  const AsyncTaskListPage({super.key});

  @override
  State<AsyncTaskListPage> createState() => _AsyncTaskListPageState();
}

class _AsyncTaskListPageState extends State<AsyncTaskListPage> {
  final List<Task> _tasks = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _offset = 0;
  static const int _limit = 10;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadTasks(refresh: true);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent * 0.8) {
      if (!_isLoading && _hasMore) {
        _loadTasks();
      }
    }
  }

  Future<void> _loadTasks({bool refresh = false}) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
    });

    try {
      if (refresh) {
        _offset = 0;
        _tasks.clear();
        _hasMore = true;
      }

      final newTasks = await MemexRouter().getTasks(
        limit: _limit,
        offset: _offset,
      );

      setState(() {
        _tasks.addAll(newTasks);
        _offset += newTasks.length;
        if (newTasks.length < _limit) {
          _hasMore = false;
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(asyncTaskLoadErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return AppColors.success;
      case 'processing':
        return AppColors.primary;
      case 'failed':
        return AppColors.danger;
      case 'retrying':
        return AppColors.warning;
      case 'pending':
      default:
        return AppColors.textSecondary;
    }
  }

  String _formatDate(int? timestamp) {
    if (timestamp == null) return '-';
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(
      DateTime.fromMillisecondsSinceEpoch(timestamp * 1000),
    );
  }

  void _showTaskDetail(Task task) {
    showDialog(
      context: context,
      builder: (context) => AsyncTaskDetailDialog(task: task),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          UserStorage.l10n.asyncTaskList,
          style: HorizonteTokens.displayStyle(fontSize: 22),
        ),
        backgroundColor: AppColors.background,
        surfaceTintColor: AppColors.background,
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadTasks(refresh: true),
        child: _tasks.isEmpty && !_isLoading
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  Center(child: Text(UserStorage.l10n.noTaskData)),
                ],
              )
            : ListView.separated(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: _tasks.length + (_hasMore ? 1 : 0),
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == _tasks.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }

                  final task = _tasks[index];
                  // Only show error if status is failed
                  final hasError = task.status == 'failed' &&
                      task.error != null &&
                      task.error!.isNotEmpty;

                  // Calculate duration
                  String? durationStr;
                  if ((task.status == 'completed' || task.status == 'failed') &&
                      task.completedAt != null) {
                    final start = task.scheduledAt ?? task.createdAt;
                    if (start != null) {
                      final duration = task.completedAt! - start;
                      durationStr = '${duration}s';
                    }
                  }

                  return InkWell(
                    onTap: () => _showTaskDetail(task),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: hasError
                                ? AppColors.dangerBorder
                                : AppColors.divider),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: EventTrailIndicator(
                              key: ValueKey('async_task_trail_${task.id}'),
                              stages:
                                  UserStorage.l10n.localeName.startsWith('pt')
                                      ? const ['Fila', 'Execução', 'Resultado']
                                      : const ['Queued', 'Running', 'Result'],
                              activeIndex: switch (task.status) {
                                'completed' || 'failed' => 2,
                                'processing' || 'running' => 1,
                                _ => 0,
                              },
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  task.type,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _getStatusColor(task.status)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  task.status,
                                  style: TextStyle(
                                    color: _getStatusColor(task.status),
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (task.bizId != null) ...[
                            Text(
                              UserStorage.l10n.taskBizIdLabel(task.bizId!),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          Text(
                            UserStorage.l10n.taskIdLabel(task.id),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.access_time,
                                      size: 14, color: AppColors.textTertiary),
                                  const SizedBox(width: 4),
                                  Text(
                                    UserStorage.l10n.createdAtDate(
                                        _formatDate(task.createdAt)),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                              if (task.updatedAt != null) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    const Icon(Icons.update,
                                        size: 14,
                                        color: AppColors.textTertiary),
                                    const SizedBox(width: 4),
                                    Text(
                                      UserStorage.l10n.updatedAtDate(
                                          _formatDate(task.updatedAt)),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (durationStr != null ||
                                  task.retryCount > 0) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    if (durationStr != null) ...[
                                      const Icon(Icons.timer_outlined,
                                          size: 14,
                                          color: AppColors.textTertiary),
                                      const SizedBox(width: 4),
                                      Text(
                                        UserStorage.l10n
                                            .durationLabel(durationStr),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textTertiary,
                                        ),
                                      ),
                                      if (task.retryCount > 0)
                                        const SizedBox(width: 12),
                                    ],
                                    if (task.retryCount > 0) ...[
                                      const Icon(Icons.refresh,
                                          size: 14,
                                          color: AppColors.textTertiary),
                                      const SizedBox(width: 4),
                                      Text(
                                        UserStorage.l10n
                                            .retryCount(task.retryCount),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                          if (hasError) ...[
                            const SizedBox(height: 8),
                            const Row(
                              children: [
                                Icon(Icons.error_outline,
                                    size: 16, color: AppColors.danger),
                                SizedBox(width: 4),
                                Text(
                                  'Failed with error (tap to see details)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class AsyncTaskDetailDialog extends StatelessWidget {
  const AsyncTaskDetailDialog({super.key, required this.task});

  final Task task;

  String _formatDate(int? timestamp) {
    if (timestamp == null) return '-';
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(
      DateTime.fromMillisecondsSinceEpoch(timestamp * 1000),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: Text('${task.type} Details'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(UserStorage.l10n.taskIdLabel(task.id)),
            const SizedBox(height: 8),
            SelectableText(
              UserStorage.l10n.taskBizIdLabel(task.bizId ?? 'N/A'),
            ),
            const SizedBox(height: 8),
            SelectableText(UserStorage.l10n.taskStatusLabel(task.status)),
            const SizedBox(height: 8),
            SelectableText(
              UserStorage.l10n.createdAtDate(_formatDate(task.createdAt)),
            ),
            SelectableText(
              UserStorage.l10n
                  .taskScheduledLabel(_formatDate(task.scheduledAt)),
            ),
            SelectableText(
              UserStorage.l10n.updatedAtDate(_formatDate(task.updatedAt)),
            ),
            SelectableText(
              UserStorage.l10n
                  .taskCompletedLabel(_formatDate(task.completedAt)),
            ),
            const SizedBox(height: 12),
            const Text(
              'Payload:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              color: AppColors.surface,
              child: SelectableText(task.payload ?? 'null'),
            ),
            if (task.error != null && task.error!.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Last error:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.danger,
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.dangerSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.dangerBorder),
                ),
                child: SelectableText(
                  task.error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            ],
            if (task.result != null && task.result!.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Result:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.successSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.successBorder),
                ),
                child: SelectableText(
                  task.result!,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(UserStorage.l10n.close),
        ),
      ],
    );
  }
}
