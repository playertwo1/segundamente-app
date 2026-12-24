import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/main.dart' show rootShellKey;
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';

/// Page to choose data storage.
/// Android: app storage or custom folder.
/// iOS: app storage or iCloud.
class DataStoragePage extends StatefulWidget {
  final bool onboardingMode;

  @visibleForTesting
  final bool? isIOSOverride;

  @visibleForTesting
  final bool showCustomFolderOption;

  @visibleForTesting
  final Future<String?> Function()? pickDirectoryPath;

  @visibleForTesting
  final Future<bool> Function(String path)? verifyPathWritable;

  @visibleForTesting
  final Future<bool> Function()? isICloudAvailable;

  @visibleForTesting
  final Future<void> Function()? createSafetySnapshot;

  @visibleForTesting
  final Future<void> Function(String userId)? setWorkspaceStorageToApp;

  @visibleForTesting
  final Future<void> Function(String userId, String path)?
      setWorkspaceStorageToCustom;

  @visibleForTesting
  final Future<void> Function(String userId)? setWorkspaceStorageToICloud;

  @visibleForTesting
  final Future<void> Function()? applyWorkspaceStorageChange;

  @visibleForTesting
  final VoidCallback? onResetAndRecheck;

  const DataStoragePage({
    super.key,
    this.onboardingMode = false,
    this.isIOSOverride,
    this.showCustomFolderOption = false,
    this.pickDirectoryPath,
    this.verifyPathWritable,
    this.isICloudAvailable,
    this.createSafetySnapshot,
    this.setWorkspaceStorageToApp,
    this.setWorkspaceStorageToCustom,
    this.setWorkspaceStorageToICloud,
    this.applyWorkspaceStorageChange,
    this.onResetAndRecheck,
  });

  @override
  State<DataStoragePage> createState() => _DataStoragePageState();
}

class _DataStoragePageState extends State<DataStoragePage> {
  static final _logger = getLogger('DataStoragePage');

  StorageLocation _location = StorageLocation.app;
  String? _customPath;
  bool _icloudAvailable = false;
  bool _loading = true;
  bool _isSwitching = false;
  StorageLocation? _switchingTarget;
  String? _userId;

  bool get _isIOS => widget.isIOSOverride ?? Platform.isIOS;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final userId = await UserStorage.getUserId();
    if (userId == null || userId.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _userId = null;
        });
      }
      return;
    }
    var location = await UserStorage.getWorkspaceStorageLocation(userId);
    if (_isIOS && location == StorageLocation.custom) {
      location = StorageLocation.app;
    }
    final customPath = await UserStorage.getCustomDataRootPath(userId);
    final icloudAvailable = widget.isICloudAvailable != null
        ? await widget.isICloudAvailable!()
        : await UserStorage.isICloudAvailable();
    if (mounted) {
      setState(() {
        _userId = userId;
        _location = location;
        _customPath = customPath;
        _icloudAvailable = icloudAvailable;
        _loading = false;
      });
    }
  }

  /// Verify we can read/write the path (create and delete a test file). Returns true if OK.
  Future<bool> _verifyPathWritable(String path) async {
    if (widget.verifyPathWritable != null) {
      return widget.verifyPathWritable!(path);
    }
    try {
      final dir = Directory(path);
      if (!await dir.exists()) await dir.create(recursive: true);
      final testFile = File('$path/.memex_write_test');
      await testFile.writeAsString('test');
      await testFile.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _applyWorkspaceStorageChange() async {
    if (widget.applyWorkspaceStorageChange != null) {
      await widget.applyWorkspaceStorageChange!();
      return;
    }
    await MemexRouter().applyWorkspaceStorageChange();
  }

  void _resetAndRecheck() {
    if (widget.onResetAndRecheck != null) {
      widget.onResetAndRecheck!();
      return;
    }
    rootShellKey.currentState?.resetAndRecheck();
  }

  Future<void> _runStorageSwitch({
    required StorageLocation target,
    required Future<void> Function() switchStorage,
    required VoidCallback onSuccessState,
    required Future<void> Function() onRetry,
  }) async {
    if (_isSwitching || !mounted) return;
    setState(() {
      _isSwitching = true;
      _switchingTarget = target;
    });

    var succeeded = false;
    try {
      if (!await _createSafetySnapshotBeforeSwitch()) {
        return;
      }
      await switchStorage();
      if (!widget.onboardingMode) {
        await _applyWorkspaceStorageChange();
      }
      succeeded = true;
    } catch (e, st) {
      _logger.warning(
        'Failed to switch workspace storage to $target: $e',
        e,
        st,
      );
      if (mounted) {
        ToastHelper.showError(
          context,
          UserStorage.l10n.storageSwitchFailed,
          action: SnackBarAction(
            label: UserStorage.l10n.retry,
            textColor: AppColors.primary,
            onPressed: () {
              if (!mounted || _isSwitching) return;
              unawaited(onRetry());
            },
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (succeeded) {
            onSuccessState();
          }
          _isSwitching = false;
          _switchingTarget = null;
        });
      }
    }

    if (succeeded && mounted && !widget.onboardingMode) {
      _resetAndRecheck();
    }
  }

  Future<void> _switchToCustomPath(String uid, String path) async {
    await _runStorageSwitch(
      target: StorageLocation.custom,
      switchStorage: () => widget.setWorkspaceStorageToCustom != null
          ? widget.setWorkspaceStorageToCustom!(uid, path)
          : UserStorage.setWorkspaceStorageToCustom(uid, path),
      onSuccessState: () {
        _location = StorageLocation.custom;
        _customPath = path;
      },
      onRetry: () => _switchToCustomPath(uid, path),
    );
  }

  Future<void> _pickFolder() async {
    final uid = _userId;
    if (uid == null || _isSwitching) return;
    if (_isIOS) {
      if (mounted) {
        ToastHelper.showInfo(
            context, UserStorage.l10n.customFolderAccessDenied);
      }
      return;
    }
    final path = widget.pickDirectoryPath != null
        ? await widget.pickDirectoryPath!()
        : await FilePicker.platform.getDirectoryPath();
    if (path == null || path.isEmpty || !mounted) return;
    final canWrite = await _verifyPathWritable(path);
    if (!canWrite && mounted) {
      ToastHelper.showInfo(context, UserStorage.l10n.customFolderAccessDenied);
      return;
    }
    if (!mounted) return;
    await _switchToCustomPath(uid, path);
  }

  Future<void> _selectApp() async {
    final uid = _userId;
    if (uid == null || _isSwitching) return;
    await _runStorageSwitch(
      target: StorageLocation.app,
      switchStorage: () => widget.setWorkspaceStorageToApp != null
          ? widget.setWorkspaceStorageToApp!(uid)
          : UserStorage.setWorkspaceStorageToApp(uid),
      onSuccessState: () {
        _location = StorageLocation.app;
        _customPath = null;
      },
      onRetry: _selectApp,
    );
  }

  Future<void> _selectICloud() async {
    final uid = _userId;
    if (uid == null || _isSwitching) return;
    if (!_icloudAvailable) {
      ToastHelper.showInfo(context, UserStorage.l10n.icloudRequiresCapability);
      return;
    }
    await _runStorageSwitch(
      target: StorageLocation.icloud,
      switchStorage: () => widget.setWorkspaceStorageToICloud != null
          ? widget.setWorkspaceStorageToICloud!(uid)
          : UserStorage.setWorkspaceStorageToICloud(uid),
      onSuccessState: () {
        _location = StorageLocation.icloud;
      },
      onRetry: _selectICloud,
    );
  }

  Future<bool> _createSafetySnapshotBeforeSwitch() async {
    if (widget.onboardingMode) return true;
    try {
      if (widget.createSafetySnapshot != null) {
        await widget.createSafetySnapshot!();
      } else {
        await BackupService.createSafetySnapshot(
          reason: 'before_storage_switch',
        );
      }
      return true;
    } catch (e, st) {
      _logger.warning(
        'Failed to create safety snapshot before storage switch: $e',
        e,
        st,
      );
      if (mounted) {
        ToastHelper.showError(
            context, UserStorage.l10n.backupFailed(e.toString()));
      }
      return false;
    }
  }

  String _locationLabel(StorageLocation loc) {
    switch (loc) {
      case StorageLocation.app:
        return UserStorage.l10n.storageLocationApp;
      case StorageLocation.custom:
        return UserStorage.l10n.storageLocationCustom;
      case StorageLocation.icloud:
        return UserStorage.l10n.storageLocationICloud;
    }
  }

  String get _dataStorageDescription => _isIOS
      ? UserStorage.l10n.dataStorageDescriptionIOS
      : UserStorage.l10n.dataStorageDescriptionAndroid;

  List<Widget> _buildStorageOptions(dynamic l10n) {
    final items = <Widget>[];

    void add(Widget item) {
      if (items.isNotEmpty) {
        items.add(const SizedBox(height: 12));
      }
      items.add(item);
    }

    final customCard = _buildOptionCard(
      title: l10n.storageLocationCustom,
      subtitle: l10n.storageLocationCustomDesc,
      icon: Icons.folder_outlined,
      selected: _location == StorageLocation.custom,
      onTap: () async {
        await _pickFolder();
      },
      trailing: _location == StorageLocation.custom && _customPath != null
          ? Text(
              _customPath!,
              style:
                  const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
    );

    final appCard = _buildOptionCard(
      title: l10n.storageLocationApp,
      subtitle: l10n.storageLocationAppDesc,
      icon: Icons.phone_android,
      selected: _location == StorageLocation.app,
      onTap: _selectApp,
    );

    final iCloudCard = _buildOptionCard(
      title: l10n.storageLocationICloud,
      subtitle: _icloudAvailable
          ? l10n.storageLocationICloudDesc
          : l10n.icloudRequiresCapability,
      icon: Icons.cloud_outlined,
      selected: _location == StorageLocation.icloud,
      onTap: _selectICloud,
      enabled: _icloudAvailable,
    );

    if (_isIOS) {
      // iOS priority: iCloud -> app storage
      add(iCloudCard);
      add(appCard);
    } else {
      // Android: only app storage (custom folder removed for Google Play policy compliance)
      if (widget.showCustomFolderOption) {
        add(customCard);
      }
      add(appCard);
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final canPopRoute = Navigator.canPop(context);
    return PopScope(
      canPop: !_isSwitching,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(
            l10n.dataStorage,
            style: HorizonteTokens.displayStyle(fontSize: 22),
          ),
          backgroundColor: AppColors.background,
          surfaceTintColor: AppColors.background,
          leading: _isSwitching && canPopRoute
              ? IconButton(
                  key: const ValueKey('data-storage-back-button'),
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(
                    Icons.arrow_back,
                    color: AppColors.textTertiary,
                  ),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: null,
                )
              : null,
        ),
        bottomNavigationBar: widget.onboardingMode
            ? Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  MediaQuery.of(context).padding.bottom + 16,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isSwitching
                        ? null
                        : () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      UserStorage.l10n.startUsing,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              )
            : null,
        body: _loading
            ? const Center(child: AgentLogoLoading())
            : _userId == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _dataStorageDescription,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textSecondary),
                      ),
                    ),
                  )
                : Stack(
                    children: [
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            _dataStorageDescription,
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 20),
                          // Current
                          Text(
                            l10n.storageLocationCurrent(
                                _locationLabel(_location)),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primary,
                            ),
                          ),
                          if (!_isIOS &&
                              _customPath != null &&
                              _customPath!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                _customPath!,
                                style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          const SizedBox(height: 24),
                          ..._buildStorageOptions(l10n),
                        ],
                      ),
                      if (_isSwitching)
                        Positioned.fill(
                          child: ColoredBox(
                            color: AppColors.background.withValues(alpha: 0.72),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AgentLogoLoading(),
                                  const SizedBox(height: 16),
                                  Text(
                                    _switchingTarget == StorageLocation.icloud
                                        ? UserStorage.l10n.switchingToICloud
                                        : UserStorage.l10n.switchingStorage,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildOptionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    bool enabled = true,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
              width: selected ? 2 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowLight,
                blurRadius: 16,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: enabled
                    ? (selected ? AppColors.primary : AppColors.textSecondary)
                    : AppColors.textTertiary,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: enabled
                            ? AppColors.textPrimary
                            : AppColors.textTertiary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (trailing != null) ...[
                      const SizedBox(height: 6),
                      trailing,
                    ],
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle,
                    color: AppColors.primary, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
