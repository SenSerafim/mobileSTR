import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Dark pill with optional leading icon + label.
///
/// Brandbook "Популярные запросы": black background, yellow icon bubble,
/// white label.
class DsChip extends StatelessWidget {
  const DsChip({
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.variant = DsChipVariant.dark,
    super.key,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final DsChipVariant variant;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, iconBg, iconFg) = _colors;

    return DsPressable(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: EdgeInsets.fromLTRB(
          icon == null ? AppSpacing.md : AppSpacing.xs,
          AppSpacing.xs2,
          AppSpacing.md,
          AppSpacing.xs2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.borderFull,
          border: variant == DsChipVariant.outlined
              ? Border.all(color: AppColors.black, width: 1.5)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: iconFg),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            Text(
              label,
              style: AppTypography.headingSM.copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }

  (Color bg, Color fg, Color iconBg, Color iconFg) get _colors {
    switch (variant) {
      case DsChipVariant.dark:
        return (
          AppColors.black,
          AppColors.white,
          AppColors.yellow,
          AppColors.black
        );
      case DsChipVariant.yellow:
        return (
          AppColors.yellow,
          AppColors.black,
          AppColors.black,
          AppColors.yellow
        );
      case DsChipVariant.outlined:
        return (
          Colors.transparent,
          AppColors.black,
          AppColors.black,
          AppColors.yellow
        );
      case DsChipVariant.grey:
        return (
          AppColors.cloud,
          AppColors.black,
          AppColors.black,
          AppColors.yellow
        );
    }
  }
}

enum DsChipVariant { dark, yellow, outlined, grey }
