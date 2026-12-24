import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

class SharePreviewDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final VoidCallback onShare;
  final VoidCallback onCancel;

  /// Callback to toggle between card style and detail style.
  /// If null, the toggle button is hidden.
  final VoidCallback? onToggleStyle;

  /// Whether the current preview is in detail (long image) style.
  final bool isDetailStyle;

  /// Callback to toggle branding (Memex watermark).
  final VoidCallback? onToggleBranding;

  /// Whether branding is currently shown.
  final bool showBranding;

  const SharePreviewDialog({
    super.key,
    required this.imageBytes,
    required this.onShare,
    required this.onCancel,
    this.onToggleStyle,
    this.isDetailStyle = false,
    this.onToggleBranding,
    this.showBranding = true,
  });

  @override
  State<SharePreviewDialog> createState() => _SharePreviewDialogState();
}

class _SharePreviewDialogState extends State<SharePreviewDialog> {
  bool _obscured = false;

  @override
  Widget build(BuildContext context) {
    final l10n = UserStorage.l10n;
    final isPt = l10n.localeName.startsWith('pt');
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return Dialog.fullscreen(
      backgroundColor: AppColors.background,
      child: EditorialScaffold(
        title: l10n.sharePreviewTitle,
        titleStyle: HorizonteTokens.displayStyle(fontSize: 24),
        onBack: widget.onCancel,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: PrivacyCurtain(
            key: const ValueKey('share_preview_privacy_curtain'),
            obscured: _obscured,
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 210),
            label: isPt
                ? 'Prévia oculta por privacidade'
                : 'Preview hidden for privacy',
            child: Image.memory(
              widget.imageBytes,
              fit: BoxFit.contain,
              semanticLabel: l10n.sharePreviewTitle,
            ),
          ),
        ),
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EditorialRow(
              key: const ValueKey('share_preview_privacy_toggle'),
              title: isPt
                  ? (_obscured
                      ? 'Mostrar prévia'
                      : 'Ocultar prévia (privacidade)')
                  : (_obscured
                      ? 'Show preview'
                      : 'Hide preview (privacy)'),
              subtitle: isPt
                  ? 'Cobrir a imagem antes de compartilhar'
                  : 'Mask the image before sharing',
              leading: Icon(
                _obscured
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              selected: _obscured,
              onTap: () => setState(() => _obscured = !_obscured),
            ),
            if (widget.onToggleStyle != null)
              EditorialRow(
                title: l10n.sharePosterFormat(
                  widget.isDetailStyle
                      ? l10n.shareDetailStyle
                      : l10n.shareCardStyle,
                ),
                subtitle: widget.isDetailStyle
                    ? l10n.shareCardStyle
                    : l10n.shareDetailStyle,
                leading: const Icon(Icons.article_outlined),
                trailing: const Icon(Icons.swap_horiz_outlined),
                selected: widget.isDetailStyle,
                onTap: widget.onToggleStyle,
              ),
            if (widget.onToggleBranding != null)
              EditorialRow(
                title: l10n.sharePosterBranding(
                  widget.showBranding
                      ? l10n.sharePosterVisible
                      : l10n.sharePosterHidden,
                ),
                subtitle: widget.showBranding
                    ? l10n.shareHideBranding
                    : l10n.shareShowBranding,
                leading: const Icon(Icons.branding_watermark_outlined),
                trailing: const Icon(Icons.swap_horiz_outlined),
                selected: widget.showBranding,
                onTap: widget.onToggleBranding,
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: widget.onCancel,
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: HorizonteTokens.copper,
                        foregroundColor: AppColors.onPrimary,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: widget.onShare,
                      icon: const Icon(Icons.ios_share_outlined),
                      label: Text(l10n.shareNow),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
