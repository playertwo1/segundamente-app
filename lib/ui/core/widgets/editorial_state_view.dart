import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';

/// Shared editorial empty/error state following DESIGN.md:
/// one explanatory sentence in warm gray and an optional amber text action
/// with at least a 48dp touch target, on a pure black background.
class EditorialStateView extends StatelessWidget {
  const EditorialStateView({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.onRefresh,
    this.scrollable = false,
    this.messageKey,
    this.actionKey,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// When provided, wraps the view in a [RefreshIndicator] with
  /// [AlwaysScrollableScrollPhysics] so users can pull down to retry.
  final Future<void> Function()? onRefresh;

  /// When true (or when [onRefresh] is provided), wraps the content in a
  /// scrollable view with [AlwaysScrollableScrollPhysics] so it works inside
  /// a [RefreshIndicator] even when shorter than the viewport.
  final bool scrollable;

  final Key? messageKey;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            message,
            key: messageKey,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            TextButton(
              key: actionKey,
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!scrollable && onRefresh == null) {
      return Center(child: content);
    }

    final scrollableContent = LayoutBuilder(
      builder: (context, constraints) {
        final child = constraints.hasBoundedHeight
            ? ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(child: content),
              )
            : Center(child: content);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: child,
        );
      },
    );

    if (onRefresh != null) {
      return RefreshIndicator(
        onRefresh: onRefresh!,
        child: scrollableContent,
      );
    }

    return scrollableContent;
  }
}
