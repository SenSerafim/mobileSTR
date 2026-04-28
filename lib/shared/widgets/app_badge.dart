import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

enum AppBadgeTone { neutral, success, warning, danger, info, copper }

/// Rounded-pill status badge. Uses brand palette + status tokens.
class AppBadge extends StatelessWidget {
  const AppBadge({
    required this.label,
    this.tone = AppBadgeTone.neutral,
    super.key,
  });

  final String label;
  final AppBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (tone) {
      case AppBadgeTone.neutral:
        bg = AppColors.cloud;
        fg = AppColors.black;
      case AppBadgeTone.success:
        bg = AppColors.successBg;
        fg = AppColors.success;
      case AppBadgeTone.warning:
        bg = AppColors.warningBg;
        fg = AppColors.warning;
      case AppBadgeTone.danger:
        bg = AppColors.dangerBg;
        fg = AppColors.danger;
      case AppBadgeTone.info:
        bg = AppColors.infoBg;
        fg = AppColors.info;
      case AppBadgeTone.copper:
        bg = AppColors.yellow;
        fg = AppColors.black;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.borderFull,
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
