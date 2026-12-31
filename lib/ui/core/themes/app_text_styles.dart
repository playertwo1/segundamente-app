import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Centralized text styles from the design system.
/// All UI code should reference these instead of inline TextStyle definitions.
class AppTextStyles {
  const AppTextStyles._();

  // ── Card Detail ──

  static const TextStyle cardListTitle = TextStyle(
    fontSize: 20, // uses GoogleFonts.inter() at call site
    fontWeight: FontWeight.w600,
    height: 23 / 20,
    letterSpacing: -0.45,
    color: AppColors.textPrimary,
  );

  // ── Comments ──

  static const TextStyle commentName = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 20 / 16,
    letterSpacing: -0.15,
    color: AppColors.textPrimary,
  );

  static const TextStyle commentContent = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
    letterSpacing: 0,
    color: AppColors.textSecondary,
  );

  static const TextStyle commentDate = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
    letterSpacing: -0.15,
    color: AppColors.textTertiary,
  );

  // ── Timeline ──

  static const TextStyle timestampHeader = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 20 / 12,
    letterSpacing: -0.15,
    color: AppColors.textTertiary,
  );
}
