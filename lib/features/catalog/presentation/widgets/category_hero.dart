import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Hero banner at the top of a category page. Gradient background, numbered
/// kicker, large title, stock+count chips, brand SVG circle on the right.
class CategoryHero extends StatelessWidget {
  const CategoryHero({
    required this.name,
    required this.kicker,
    required this.number,
    required this.variant,
    required this.svgAsset,
    required this.subcategoriesCount,
    this.totalLabel,
    super.key,
  });

  final String name;
  final String kicker;
  final String number;
  final DsCatVariant variant;
  final String svgAsset;
  final int subcategoriesCount;
  final String? totalLabel;

  ({Gradient bg, Color fg, Color iconBg, Color iconFg}) get _colors {
    switch (variant) {
      case DsCatVariant.coolBlue:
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
      case DsCatVariant.dark:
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
      case DsCatVariant.warm:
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
      case DsCatVariant.yellow:
        return (
          bg: const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [Color(0xFFF9F56B), Color(0xFFEDE939)],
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
    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: c.bg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -20,
            bottom: -20,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: c.iconBg.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: c.iconBg,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: BrandIcon(
                  asset: svgAsset,
                  size: 34,
                  color: c.iconFg,
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: c.fg.withValues(alpha: 0.08),
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  '$number · ${kicker.toUpperCase()}',
                  style: AppTypography.caption.copyWith(
                    color: c.fg.withValues(alpha: 0.75),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: MediaQuery.of(context).size.width * 0.6,
                child: Text(
                  name,
                  style: AppTypography.displayLG.copyWith(
                    color: c.fg,
                    fontSize: 28,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (totalLabel != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  totalLabel!,
                  style: AppTypography.caption.copyWith(
                    color: c.fg.withValues(alpha: 0.65),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.black.withValues(alpha: 0.85),
                      borderRadius: AppRadii.borderFull,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const DsLiveDot(
                          color: AppColors.success,
                          size: 6,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'в наличии',
                          style: AppTypography.caption.copyWith(
                            color: AppColors.yellow,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (subcategoriesCount > 0) ...[
                    const SizedBox(width: AppSpacing.xs2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: c.fg.withValues(alpha: 0.08),
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        '$subcategoriesCount подкатегори${plural(subcategoriesCount, "я", "и", "й")}',
                        style: AppTypography.caption.copyWith(
                          color: c.fg,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
