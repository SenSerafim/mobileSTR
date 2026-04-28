import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Shown above offer lists when backend returned `fallback: true` — i.e. the
/// selected city has no franchises yet and we're serving Krasnodar's catalog
/// as a fallback. Tapping opens the city picker.
class FallbackCityBanner extends StatelessWidget {
  const FallbackCityBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.pushNamed(AppRoutes.cityPickerName),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.yellowWash,
          borderRadius: BorderRadius.circular(AppRadii.md),
          border: Border.all(color: AppColors.yellowSoft),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: AppColors.yellowDeep,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Показываем товары из Краснодара',
                    style: AppTypography.bodySM.copyWith(
                      color: AppColors.black,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'В вашем городе пока нет предложений. Выберите другой',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.darkGrey,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.black,
            ),
          ],
        ),
      ),
    );
  }
}
