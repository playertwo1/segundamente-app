import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/local_task_executor.dart'
    show ActiveTasksTimeoutException;
import 'package:memex/routing/routes.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/view_models/debug_settings_viewmodel.dart';
import 'package:memex/ui/settings/widgets/debug_settings_page.dart';
import 'package:memex/ui/settings/widgets/reprocess_cards_dialog.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/utils/workspace_teardown_error.dart';
import 'package:provider/provider.dart';

class DebugSettingsActionScope extends InheritedWidget {
  const DebugSettingsActionScope({
    super.key,
    required this.dataController,
    required super.child,
  });

  final DebugSettingsDataController dataController;

  static DebugSettingsDataController? maybeControllerOf(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<DebugSettingsActionScope>();
    final scope = element?.widget as DebugSettingsActionScope?;
    return scope?.dataController;
  }

  @override
  bool updateShouldNotify(DebugSettingsActionScope oldWidget) {
    return dataController != oldWidget.dataController;
  }
}

class DebugSettingsScreen extends StatefulWidget {
  const DebugSettingsScreen({
    super.key,
    required this.dataController,
    this.scaffoldMessengerKey,
  });

  factory DebugSettingsScreen.forRouter({
    Key? key,
    required MemexRouter router,
  }) {
    return DebugSettingsScreen(
      key: key,
      dataController: MemexRouterDebugSettingsDataController(router),
    );
  }

  factory DebugSettingsScreen.fromContext(BuildContext context, {Key? key}) {
    final scopedController = DebugSettingsActionScope.maybeControllerOf(
      context,
    );
    return DebugSettingsScreen(
      key: key,
      dataController: scopedController ??
          MemexRouterDebugSettingsDataController(context.read<MemexRouter>()),
    );
  }

  final DebugSettingsDataController dataController;
  final GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey;

  @override
  State<DebugSettingsScreen> createState() => _DebugSettingsScreenState();
}

class _DebugSettingsScreenState extends State<DebugSettingsScreen> {
  final _logger = getLogger('DebugSettingsScreen');
  late DebugSettingsViewModel _viewModel;
  late GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey;

  @override
  void initState() {
    super.initState();
    _viewModel = DebugSettingsViewModel(dataController: widget.dataController);
    _scaffoldMessengerKey =
        widget.scaffoldMessengerKey ?? GlobalKey<ScaffoldMessengerState>();
  }

  @override
  void didUpdateWidget(DebugSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dataController != oldWidget.dataController) {
      _viewModel.dispose();
      _viewModel = DebugSettingsViewModel(
        dataController: widget.dataController,
      );
    }
    if (widget.scaffoldMessengerKey != oldWidget.scaffoldMessengerKey) {
      _scaffoldMessengerKey =
          widget.scaffoldMessengerKey ?? GlobalKey<ScaffoldMessengerState>();
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _clearToken() async {
    if (_viewModel.isClearingToken) return;

    final cleared = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ClearTokenDialog(
        onClear: () async {
          try {
            return await _viewModel.clearToken();
          } catch (e, stack) {
            _logger.severe('Clear token failed: $e', e, stack);
            rethrow;
          }
        },
      ),
    );

    if (cleared != true || !mounted) return;

    ToastHelper.showSuccessWithKey(
      _scaffoldMessengerKey,
      UserStorage.l10n.tokenCleared,
    );
    context.go(AppRoutes.userSetup);
  }

  Future<void> _clearData() async {
    if (_viewModel.isClearingData) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.clearData),
        content: Text(
          '${UserStorage.l10n.confirmClearDataMessage}\n'
          '${UserStorage.l10n.confirmClearDataDeletesWorkspaceMessage}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(UserStorage.l10n.confirmClear),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final cleared = await _viewModel.clearData();
      if (!mounted || !cleared) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.dataClearedSuccess,
      );
    } on DebugSettingsUserNotFoundException {
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.userIdNotFound,
      );
    } catch (e, stack) {
      _logger.severe('Clear data failed: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.clearDataFailed(e),
      );
    }
  }

  Future<void> _clearFailedAgentContexts() async {
    if (_viewModel.isClearingFailedAgentContexts) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(UserStorage.l10n.clearFailedAgentContexts),
        content: Text(UserStorage.l10n.confirmClearFailedAgentContextsMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(UserStorage.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(UserStorage.l10n.confirmClear),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final deletedCount = await _viewModel.clearFailedAgentContexts();
      if (!mounted || deletedCount == null) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.failedAgentContextsCleared(deletedCount),
      );
    } catch (e, stack) {
      _logger.severe('Error clearing failed agent contexts: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.clearFailedAgentContextsFailed(e),
      );
    }
  }

  Future<void> _cloneToTestUser() async {
    if (_viewModel.isCloningTestUser) return;

    final options = await _showCloneToTestUserDialog();
    if (options == null) return;

    try {
      final result = await _viewModel.cloneToTestUser(
        targetUserId: options.targetUserId,
        overwriteTarget: options.overwriteTarget,
      );
      if (!mounted || result == null) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.testUserCloneSuccess(result.targetUserId),
      );
      context.go(AppRoutes.home);
    } on DebugSettingsUserNotFoundException {
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.userIdNotFound,
      );
    } catch (e, stack) {
      _logger.severe('Clone to test user failed: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.testUserCloneFailed(e),
      );
    }
  }

  Future<void> _reprocessCards() async {
    if (_viewModel.isReprocessingCards) return;

    final options = await showReprocessCardsDialog(context);
    if (options == null) return;

    try {
      final created = await _viewModel.createReprocessCardsTask(options);
      if (!mounted || !created) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.reprocessCardsTaskCreated,
      );
    } on DebugSettingsUserNotFoundException {
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.userIdNotFound,
      );
    } catch (e, stack) {
      _logger.severe('Error reprocessing cards: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.createTaskFailed(e),
      );
    }
  }

  Future<void> _reprocessComments() async {
    if (_viewModel.isReprocessingComments) return;

    final options = await _showDateRangeTaskDialog(
      title: UserStorage.l10n.regenerateComments,
    );
    if (options == null) return;

    try {
      final created = await _viewModel.createReprocessCommentsTask(options);
      if (!mounted || !created) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.regenerateCommentsTaskCreated,
      );
    } on DebugSettingsUserNotFoundException {
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.userIdNotFound,
      );
    } catch (e, stack) {
      _logger.severe('Error reprocessing comments: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.createTaskFailed(e),
      );
    }
  }

  Future<void> _rebuildSearchIndex() async {
    if (_viewModel.isRebuildingSearchIndex) return;

    try {
      final rebuilt = await _viewModel.rebuildSearchIndex();
      if (!mounted || !rebuilt) return;
      ToastHelper.showSuccessWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.rebuildSearchIndexSuccess,
      );
    } catch (e, stack) {
      _logger.severe('Error rebuilding search index: $e', e, stack);
      if (!mounted) return;
      ToastHelper.showErrorWithKey(
        _scaffoldMessengerKey,
        UserStorage.l10n.rebuildSearchIndexFailed,
      );
    }
  }

  Future<_CloneToTestUserOptions?> _showCloneToTestUserDialog() {
    final formKey = GlobalKey<FormState>();
    final targetController = TextEditingController(text: 'test');
    var overwriteTarget = false;

    return showDialog<_CloneToTestUserOptions>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(UserStorage.l10n.cloneToTestUser),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(UserStorage.l10n.confirmCloneToTestUserMessage),
                const SizedBox(height: 16),
                TextFormField(
                  controller: targetController,
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.testUserIdLabel,
                    helperText: UserStorage.l10n.testUserIdHelper,
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(text)) {
                      return null;
                    }
                    return UserStorage.l10n.testUserIdInvalid;
                  },
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: overwriteTarget,
                  title: Text(UserStorage.l10n.overwriteExistingTestUser),
                  onChanged: (value) {
                    setDialogState(() => overwriteTarget = value ?? false);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(UserStorage.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                if (!(formKey.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop(
                  _CloneToTestUserOptions(
                    targetUserId: targetController.text.trim(),
                    overwriteTarget: overwriteTarget,
                  ),
                );
              },
              child: Text(UserStorage.l10n.confirm),
            ),
          ],
        ),
      ),
    ).whenComplete(targetController.dispose);
  }

  Future<DebugDateRangeTaskOptions?> _showDateRangeTaskDialog({
    required String title,
  }) {
    DateTime? dateFrom;
    DateTime? dateTo;
    int? limit;

    return showDialog<DebugDateRangeTaskOptions>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(UserStorage.l10n.selectDateRangeOptional),
                const SizedBox(height: 8),
                ListTile(
                  title: Text(UserStorage.l10n.startDate),
                  trailing: TextButton(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (date == null) return;
                      setDialogState(() {
                        dateFrom = date;
                        if (dateTo != null && dateTo!.isBefore(date)) {
                          dateTo = date;
                        }
                      });
                    },
                    child: Text(
                      dateFrom == null
                          ? UserStorage.l10n.select
                          : DebugDateRangeTaskOptions.formatDate(dateFrom!),
                    ),
                  ),
                ),
                ListTile(
                  title: Text(UserStorage.l10n.endDate),
                  trailing: TextButton(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: dateTo ?? DateTime.now(),
                        firstDate: dateFrom ?? DateTime(2020),
                        lastDate: DateTime.now(),
                      );
                      if (date == null) return;
                      setDialogState(() {
                        dateTo = date;
                      });
                    },
                    child: Text(
                      dateTo == null
                          ? UserStorage.l10n.select
                          : DebugDateRangeTaskOptions.formatDate(dateTo!),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    labelText: UserStorage.l10n.processLimitOptional,
                    hintText: UserStorage.l10n.leaveEmptyForAll,
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    limit = int.tryParse(value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(UserStorage.l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  DebugDateRangeTaskOptions(
                    dateFrom: dateFrom,
                    dateTo: dateTo,
                    limit: limit,
                  ),
                );
              },
              child: Text(UserStorage.l10n.startProcessing),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _scaffoldMessengerKey,
      child: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          return DebugSettingsPage(
            onClearToken: _clearToken,
            onClearData: _clearData,
            onClearFailedAgentContexts: _clearFailedAgentContexts,
            onCloneToTestUser: _cloneToTestUser,
            onReprocessCards: _reprocessCards,
            onReprocessComments: _reprocessComments,
            onRebuildSearchIndex: _rebuildSearchIndex,
            isClearingToken: _viewModel.isClearingToken,
            isClearingData: _viewModel.isClearingData,
            isClearingFailedAgentContexts:
                _viewModel.isClearingFailedAgentContexts,
            isCloningTestUser: _viewModel.isCloningTestUser,
            isReprocessingCards: _viewModel.isReprocessingCards,
            isReprocessingComments: _viewModel.isReprocessingComments,
            isRebuildingSearchIndex: _viewModel.isRebuildingSearchIndex,
          );
        },
      ),
    );
  }
}

class _ClearTokenDialog extends StatefulWidget {
  const _ClearTokenDialog({required this.onClear});

  final Future<bool> Function() onClear;

  @override
  State<_ClearTokenDialog> createState() => _ClearTokenDialogState();
}

class _ClearTokenDialogState extends State<_ClearTokenDialog> {
  bool _isClearing = false;
  String? _errorMessage;

  Future<void> _executeClear() async {
    if (_isClearing) return;
    setState(() {
      _isClearing = true;
      _errorMessage = null;
    });

    try {
      final cleared = await widget.onClear();
      if (!mounted) return;
      if (cleared) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _isClearing = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isClearing = false;
        _errorMessage = formatWorkspaceTeardownError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final hasError = _errorMessage != null;

    return PopScope(
      canPop: !_isClearing,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.divider),
        ),
        title: Text(
          l10n.confirmClear,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: _buildContent(l10n),
        actions: [
          TextButton(
            onPressed:
                _isClearing ? null : () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: AppColors.textSecondary,
              disabledForegroundColor: AppColors.textTertiary,
            ),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: _isClearing ? null : _executeClear,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: hasError ? AppColors.primary : AppColors.danger,
              disabledForegroundColor: AppColors.textTertiary,
            ),
            child: Text(hasError ? l10n.retry : l10n.confirm),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(dynamic l10n) {
    if (_isClearing) {
      return Semantics(
        liveRegion: true,
        label: l10n.clearTokenInProgress,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.clearTokenInProgress,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Semantics(
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.danger,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Text(
                l10n.clearTokenNotClearedHint,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Text(
      l10n.confirmClearTokenMessage,
      style: const TextStyle(color: AppColors.textPrimary),
    );
  }
}

class _CloneToTestUserOptions {
  const _CloneToTestUserOptions({
    required this.targetUserId,
    required this.overwriteTarget,
  });

  final String targetUserId;
  final bool overwriteTarget;
}
