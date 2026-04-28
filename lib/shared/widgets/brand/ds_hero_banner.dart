import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Yellow hero banner with black heading + optional trailing image tile.
///
/// Used on the home page under the search bar (brandbook "Починил бы сам,
/// да чуть не улетел?").
class DsHeroBanner extends StatelessWidget {
  const DsHeroBanner({
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.onTap,
    this.logoLabel = 'ДОКТОР СТРОЙ',
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? imageUrl;
  final VoidCallback? onTap;
  final String logoLabel;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(AppRadii.xl2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTypography.headingXL.copyWith(
                    color: AppColors.black,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle!,
                    style: AppTypography.bodyMD
                        .copyWith(color: AppColors.black),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Text(
                    logoLabel,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.yellow,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (imageUrl != null) ...[
            const SizedBox(width: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.lg),
              child: SizedBox(
                width: 120,
                height: 120,
                child: Image.network(
                  imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Container(color: AppColors.yellowSoft),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return body;
    return DsPressable(onTap: onTap, child: body);
  }
}
