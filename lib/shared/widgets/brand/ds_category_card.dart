import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_shadows.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_icon.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Big square-ish card for home "Категории" grid.
///
/// Gradient (blue→beige) background by default, large centered illustration,
/// bottom-left label pill.
class DsCategoryCard extends StatelessWidget {
  const DsCategoryCard({
    required this.label,
    this.imageUrl,
    this.assetPath,
    this.iconAssetPath,
    this.icon,
    this.onTap,
    this.background = DsCategoryBackground.gradient,
    super.key,
  });

  final String label;
  final String? imageUrl;

  /// Local asset path — takes precedence over [imageUrl]. Use for brand
  /// category covers (see `BrandCategoryCovers.*`).
  final String? assetPath;

  /// Brand SVG icon path centered on the card. Use for data-driven
  /// categories where no matching cover photo exists (use paths from
  /// `BrandIcons`). Rendered on top of the gradient, no raster photo.
  final String? iconAssetPath;

  final IconData? icon;
  final VoidCallback? onTap;
  final DsCategoryBackground background;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: background == DsCategoryBackground.gradient
                ? AppColors.brandGradient
                : null,
            color: background == DsCategoryBackground.yellow
                ? AppColors.yellow
                : null,
            borderRadius: BorderRadius.circular(AppRadii.xl),
            boxShadow: AppShadows.sm,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.xl),
                  child: iconAssetPath != null
                      ? Center(
                          child: BrandIcon(
                            asset: iconAssetPath!,
                            size: 72,
                            color: AppColors.black,
                          ),
                        )
                      : assetPath != null
                          ? Image.asset(
                              assetPath!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Center(child: _fallbackIcon()),
                            )
                          : imageUrl != null
                              ? Image.network(
                                  imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      Center(child: _fallbackIcon()),
                                )
                              : Center(child: _fallbackIcon()),
                ),
              ),
              Positioned(
                left: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.yellow,
                    borderRadius: AppRadii.borderSm,
                  ),
                  child: Text(
                    label,
                    style: AppTypography.headingSM.copyWith(
                      color: AppColors.black,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallbackIcon() => Icon(
        icon ?? Icons.category_rounded,
        size: 72,
        color: AppColors.black.withValues(alpha: 0.3),
      );
}

enum DsCategoryBackground { gradient, yellow }
