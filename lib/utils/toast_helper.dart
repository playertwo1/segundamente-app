import 'package:flutter/material.dart';
import 'package:memex/data/services/api_exception.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Helper class for showing toast notifications
class ToastHelper {
  /// Show error toast from exception
  static void showError(
    BuildContext? context,
    dynamic error, {
    SnackBarAction? action,
  }) {
    if (context == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      _buildErrorSnackBar(error, action: action),
    );
  }

  /// Show success toast
  static void showSuccess(BuildContext? context, String message) {
    if (context == null) return;

    ScaffoldMessenger.of(context).showSnackBar(_buildSuccessSnackBar(message));
  }

  /// Show success toast using GlobalKey
  static void showSuccessWithKey(
    GlobalKey<ScaffoldMessengerState> key,
    String message,
  ) {
    key.currentState?.showSnackBar(_buildSuccessSnackBar(message));
  }

  /// Show error toast using GlobalKey
  static void showErrorWithKey(
    GlobalKey<ScaffoldMessengerState> key,
    dynamic error, {
    SnackBarAction? action,
  }) {
    key.currentState?.showSnackBar(_buildErrorSnackBar(error, action: action));
  }

  /// Show info toast
  static void showInfo(BuildContext? context, String message) {
    if (context == null) return;

    ScaffoldMessenger.of(context).showSnackBar(_buildInfoSnackBar(message));
  }

  /// Show info toast using GlobalKey
  static void showInfoWithKey(
    GlobalKey<ScaffoldMessengerState> key,
    String message,
  ) {
    key.currentState?.showSnackBar(_buildInfoSnackBar(message));
  }

  static SnackBar _buildInfoSnackBar(String message) => _buildNoticeSnackBar(
      message, Icons.info_outline, AppColors.textSecondary);

  static SnackBar _buildSuccessSnackBar(String message) =>
      _buildNoticeSnackBar(message, Icons.check, AppColors.primary);

  static SnackBar _buildNoticeSnackBar(
    String message,
    IconData icon,
    Color iconColor,
  ) {
    return SnackBar(
      content: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style:
                  const TextStyle(color: AppColors.textPrimary, fontSize: 14),
            ),
          ),
        ],
      ),
      duration: const Duration(seconds: 2),
      backgroundColor: HorizonteTokens.surfaceRaised,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.all(16),
      shape: _shape,
    );
  }

  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
    side: const BorderSide(color: AppColors.divider),
  );

  static SnackBar _buildErrorSnackBar(dynamic error, {SnackBarAction? action}) {
    return SnackBar(
      content: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              formatErrorMessage(error),
              style:
                  const TextStyle(color: AppColors.textPrimary, fontSize: 14),
            ),
          ),
        ],
      ),
      action: action,
      duration: Duration(seconds: action != null ? 5 : 3),
      backgroundColor: HorizonteTokens.surfaceRaised,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: 130, // above submit button to avoid overlap
      ),
      shape: _shape,
    );
  }

  @visibleForTesting
  static String formatErrorMessage(dynamic error) {
    String errorMessage;
    if (error is ApiException) {
      errorMessage = error.message;
    } else if (error is Exception) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    } else {
      errorMessage = error.toString();
    }
    if (errorMessage.trim().isEmpty) {
      return UserStorage.l10n.unknownError;
    }
    return errorMessage;
  }
}
