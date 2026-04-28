import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/catalog/presentation/utils/category_visual.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Square sub-category tile shown in category-page 2×2 grids. Matches
/// `.sc` block from the mockup with 9+ gradient variants.
///
/// When [coverUrl] is non-null, the gradient palette is pushed behind a
/// network image (admin-authored cover from `category.coverUrl`), with a
/// dark scrim on top to keep title/count readable. Without a cover the
/// tile falls back to the icon-disc style.
class SubcategoryTile extends StatelessWidget {
  const SubcategoryTile({
    required this.name,
    required this.iconAsset,
    required this.itemCount,
    required this.variant,
    this.onTap,
    this.coverUrl,
    super.key,
  });

  final String name;
  final String iconAsset;
  final int itemCount;
  final DsSubVariant variant;
  final VoidCallback? onTap;
  final String? coverUrl;

  ({Gradient bg, Color fg, Color iconBg, Color iconFg}) get _colors {
    switch (variant) {
      case DsSubVariant.cool:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFBCD5EA), Color(0xFFE7EEF5)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.warm:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFFE39B), Color(0xFFECE4DC)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.violet:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFF1DBFF), Color(0xFFE6D3F5)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.yellow:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFDFAAC), Color(0xFFEDE939)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.green:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFB9EBC8), Color(0xFFDEF5E3)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.sand:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFF0EADE), Color(0xFFE0D9CC)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.dark:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
          ),
          fg: AppColors.white,
          iconBg: AppColors.yellow,
          iconFg: AppColors.black,
        );
      case DsSubVariant.rose:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFBCBCD), Color(0xFFFDDDE0)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
      case DsSubVariant.peach:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFFFDDAD), Color(0xFFFFE8C4)],
          ),
          fg: AppColors.black,
          iconBg: AppColors.black,
          iconFg: AppColors.yellow,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _colors;
    final hasCover = coverUrl != null && coverUrl!.isNotEmpty;
    // When the admin sets a cover image we override the gradient text colour
    // to white — assets vary in luminance, the dark scrim guarantees contrast.
    final textColor = hasCover ? AppColors.white : c.fg;
    final mutedColor =
        hasCover ? AppColors.white.withValues(alpha: 0.7) : c.fg.withValues(alpha: 0.55);
    return DsPressable(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          child: Container(
            decoration: BoxDecoration(gradient: c.bg),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasCover)
                  CachedNetworkImage(
                    imageUrl: coverUrl!,
                    fit: BoxFit.cover,
                    fadeInDuration: const Duration(milliseconds: 180),
                    placeholder: (_, __) => const SizedBox.shrink(),
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  ),
                if (hasCover)
                  // Bottom scrim so text/icon stay readable on bright photos.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            AppColors.black.withValues(alpha: 0.55),
                          ],
                          stops: const [0.45, 1],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Spacer(),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  name,
                                  style: AppTypography.headingSM.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: textColor,
                                    height: 1.1,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (itemCount > 0) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    '$itemCount товар${plural(itemCount, "", "а", "ов")}',
                                    style: AppTypography.caption.copyWith(
                                      color: mutedColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: hasCover ? AppColors.yellow : c.iconBg,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: BrandIcon(
                              asset: iconAsset,
                              size: 20,
                              color: hasCover ? AppColors.black : c.iconFg,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
