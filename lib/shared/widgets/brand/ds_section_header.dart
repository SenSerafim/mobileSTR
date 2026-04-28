import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Section title row with an optional "see all" trailing action.
class DsSectionHeader extends StatelessWidget {
  const DsSectionHeader({
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onActionTap,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.xl,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;

    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.headingLG.copyWith(color: textPrimary),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xs2),
                  Text(
                    subtitle!,
                    style:
                        AppTypography.bodySM.copyWith(color: textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (actionLabel != null && onActionTap != null)
            DsPressable(
              onTap: onActionTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      actionLabel!,
                      style: AppTypography.headingSM
                          .copyWith(color: textSecondary),
                    ),
                    const SizedBox(width: AppSpacing.xs2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: textSecondary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
