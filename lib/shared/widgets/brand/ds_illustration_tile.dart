import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_primary_button.dart';

/// Centered illustration tile with bold heading + body + optional CTA.
///
/// Used for empty states, error screens, status pages
/// ("Что-то не так с трубами", "Проблема с розеткой", "Пока ничего не
/// происходит"). Pass either [icon] or [iconWidget] for the visual slot.
class DsIllustrationTile extends StatelessWidget {
  const DsIllustrationTile({
    required this.title,
    this.body,
    this.icon,
    this.iconWidget,
    this.ctaLabel,
    this.onCtaTap,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.compact = false,
    super.key,
  });

  final String title;
  final String? body;
  final IconData? icon;
  final Widget? iconWidget;
  final String? ctaLabel;
  final VoidCallback? onCtaTap;
  final EdgeInsets padding;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;
    final iconSize = compact ? 80.0 : 120.0;

    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (iconWidget != null)
            iconWidget!
          else if (icon != null)
            Icon(icon, size: iconSize, color: AppColors.yellow),
          SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
          Text(
            title,
            textAlign: TextAlign.center,
            style: (compact ? AppTypography.headingLG : AppTypography.headingXL)
                .copyWith(color: textPrimary),
          ),
          if (body != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMD.copyWith(color: textSecondary),
            ),
          ],
          if (ctaLabel != null && onCtaTap != null) ...[
            const SizedBox(height: AppSpacing.xl),
            DsPrimaryButton(
              label: ctaLabel!,
              onPressed: onCtaTap,
              expanded: true,
            ),
          ],
        ],
      ),
    );
  }
}
