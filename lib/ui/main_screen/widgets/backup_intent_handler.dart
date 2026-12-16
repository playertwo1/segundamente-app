import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/backup_import_intent_service.dart';
import 'package:memex/data/services/backup_service.dart';
import 'package:memex/utils/toast_helper.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:share_handler/share_handler.dart';

/// Handles external `.memex` backup intents (Android `ACTION_VIEW` via
/// [BackupImportIntentService] and OS share sheets via [ShareHandlerPlatform])
/// at the root shell level so returning users can restore before onboarding.
class BackupIntentHandler {
  BackupIntentHandler({
    required this.logger,
    required this.scaffoldMessengerKey,
    required this.onBackupFileShared,
    Future<String?> Function()? consumeInitialBackupPath,
    Stream<String>? backupPathStream,
    ShareHandlerPlatform? shareHandler,
  }) : _consumeInitialBackupPath =
           consumeInitialBackupPath ??
           BackupImportIntentService.instance.consumeInitialBackupPath,
       _backupPathStream =
           backupPathStream ??
           BackupImportIntentService.instance.backupPathStream,
       _shareHandler = shareHandler ?? ShareHandlerPlatform.instance;

  final Logger logger;
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;
  final Future<void> Function(String backupFilePath) onBackupFileShared;
  final Future<String?> Function() _consumeInitialBackupPath;
  final Stream<String> _backupPathStream;
  final ShareHandlerPlatform _shareHandler;

  StreamSubscription<String>? _backupPathSubscription;
  StreamSubscription<SharedMedia>? _mediaSubscription;
  bool _isHandlingBackupFile = false;

  void init() {
    _consumeInitialBackupPath()
        .then((path) {
          if (path != null) {
            _handleBackupFile(path);
          }
        })
        .catchError((err, stack) {
          logger.warning('Error reading initial backup import intent: $err');
        });

    _backupPathSubscription = _backupPathStream.listen(
      _handleBackupFile,
      onError: (err) {
        logger.warning('Error in backupPathStream: $err');
      },
    );

    _shareHandler
        .getInitialSharedMedia()
        .then((media) {
          if (media != null) {
            _handleSharedMedia(media, resetInitialIfHandled: true);
          }
        })
        .catchError((err, stack) {
          logger.warning('Error reading initial shared backup media: $err');
        });

    _mediaSubscription = _shareHandler.sharedMediaStream.listen(
      (media) => _handleSharedMedia(media, resetInitialIfHandled: false),
      onError: (err) {
        logger.warning('Error in sharedMediaStream for backup intents: $err');
      },
    );
  }

  Future<void> _handleSharedMedia(
    SharedMedia media, {
    required bool resetInitialIfHandled,
  }) async {
    final backupFilePath = _firstBackupFilePath(media.attachments ?? const []);
    if (backupFilePath == null) return;

    if (resetInitialIfHandled) {
      unawaited(
        _shareHandler.resetInitialSharedMedia().catchError((err, stack) {
          logger.warning('Error resetting initial shared media: $err');
        }),
      );
    }

    await _handleBackupFile(backupFilePath);
  }

  Future<void> _handleBackupFile(String rawPath) async {
    if (_isHandlingBackupFile) return;
    final backupFilePath = _normalizeFilePath(rawPath);
    if (!BackupService.isMemexBackupFile(backupFilePath)) {
      ToastHelper.showErrorWithKey(
        scaffoldMessengerKey,
        UserStorage.l10n.invalidBackupFile,
      );
      return;
    }

    _isHandlingBackupFile = true;
    try {
      await onBackupFileShared(backupFilePath);
    } catch (e, stackTrace) {
      logger.severe('Error handling backup file: $e', e, stackTrace);
      ToastHelper.showErrorWithKey(scaffoldMessengerKey, e);
    } finally {
      _isHandlingBackupFile = false;
    }
  }

  @visibleForTesting
  Future<void> handleSharedMediaForTesting(
    SharedMedia media, {
    bool resetInitialIfHandled = false,
  }) => _handleSharedMedia(media, resetInitialIfHandled: resetInitialIfHandled);

  @visibleForTesting
  Future<void> handleBackupFileForTesting(String rawPath) =>
      _handleBackupFile(rawPath);

  void dispose() {
    _backupPathSubscription?.cancel();
    _mediaSubscription?.cancel();
  }

  static String? _firstBackupFilePath(List<SharedAttachment?> attachments) {
    for (final attachment in attachments) {
      if (attachment == null) continue;
      final path = attachment.path;
      if (path.isEmpty) continue;
      final normalizedPath = _normalizeFilePath(path);
      if (attachment.type == SharedAttachmentType.file &&
          BackupService.isMemexBackupFile(normalizedPath)) {
        return normalizedPath;
      }
    }
    return null;
  }

  static String _normalizeFilePath(String filePath) {
    if (filePath.startsWith('file://')) {
      try {
        return Uri.parse(filePath).toFilePath();
      } catch (_) {
        return filePath.replaceFirst('file://', '');
      }
    }
    return filePath;
  }
}
