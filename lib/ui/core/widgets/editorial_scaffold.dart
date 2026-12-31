import 'package:flutter/material.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/user_storage.dart';

/// Page frame of the inner screens (DESIGN.md, D-104): back arrow, optional
/// trailing actions, a large serif title with an optional subtitle, the body
/// and an optional fixed bottom bar for the main action.
class EditorialScaffold extends StatelessWidget {
  const EditorialScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.titleStyle,
    this.actions = const [],
    this.bottom,
    this.showBack = true,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final TextStyle? titleStyle;
  final Widget body;
  final List<Widget> actions;

  /// Fixed area under the body (primary action, secondary links).
  final Widget? bottom;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (showBack)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: UserStorage.l10n.lockBack,
                        icon: const Icon(
                          Icons.arrow_back,
                          size: 24,
                          color: AppColors.textPrimary,
                        ),
                        onPressed:
                            onBack ?? () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  if (actions.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: actions,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: titleStyle ??
                            HorizonteTokens.displayStyle(
                              fontSize: 32,
                              height: 1.12,
                            ),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(child: body),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

/// Small copper label that opens a group of rows.
class EditorialSectionLabel extends StatelessWidget {
  const EditorialSectionLabel(
    this.text, {
    super.key,
    this.horizontalPadding = 20,
  });

  final String text;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 20, horizontalPadding, 8),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: HorizonteTokens.copperSoft,
          ),
        ),
      ),
    );
  }
}

/// Open list row with a thin divider below: leading icon, title, optional
/// subtitle and a trailing widget. At least 48 dp tall.
class EditorialRow extends StatelessWidget {
  const EditorialRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.titleColor,
    this.divider = true,
    this.horizontalPadding = 20,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final Color? titleColor;
  final bool divider;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            border: divider
                ? const Border(
                    bottom: BorderSide(color: AppColors.divider, width: 1),
                  )
                : null,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                IconTheme(
                  data: const IconThemeData(
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                  child: leading!,
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: titleColor ?? AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check, color: AppColors.primary, size: 24)
              else if (trailing != null)
                trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded search field used at the top of the inner screens.
class EditorialSearchField extends StatelessWidget {
  const EditorialSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.textSecondary),
            filled: true,
            fillColor: HorizonteTokens.surfaceRaised,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    key: const ValueKey('editorial_search_clear'),
                    tooltip: UserStorage.l10n.globalSearchClearQuery,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
            enabledBorder: _border(Colors.transparent),
            focusedBorder: _border(HorizonteTokens.copperSoft),
          ),
        );
      },
    );
  }

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide(color: color, width: 2),
      );
}

/// Opens and closes [child] in place (DESIGN.md, Movimento). Closed content
/// leaves the tree, so it takes no touches and no screen reader focus.
class EditorialReveal extends StatelessWidget {
  const EditorialReveal({super.key, required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: open ? 1 : 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : HorizonteTokens.revealDuration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) => value == 0
          ? const SizedBox(width: double.infinity)
          : ClipRect(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                heightFactor: value,
                child: child,
              ),
            ),
    );
  }
}
