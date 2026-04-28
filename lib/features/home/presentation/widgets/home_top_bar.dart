import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Home-screen top bar featuring the wordmark (no enclosing square), the
/// city dropdown, search and notifications. Intentionally a home-feature
/// widget, not a shared DS component: the rest of the app keeps using the
/// stock `DsHomeTopBar` with the app-icon tile.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({
    required this.cityName,
    required this.hasUnread,
    this.onLogoTap,
    this.onCityTap,
    this.onSearchTap,
    this.onNotificationsTap,
    super.key,
  });

  final String cityName;
  final bool hasUnread;
  final VoidCallback? onLogoTap;
  final VoidCallback? onCityTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          DsPressable(
            onTap: onLogoTap,
            child: SizedBox(
              height: 28,
              child: Image.asset(
                BrandLogos.wordmark1LineBlack,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
                errorBuilder: (_, __, ___) => Text(
                  'Доктор Строй',
                  style: AppTypography.headingSM.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: DsPressable(
              onTap: onCityTap,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.place_rounded,
                    size: 14,
                    color: AppColors.darkGrey,
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      cityName,
                      style: AppTypography.headingSM.copyWith(
                        fontSize: 13,
                        color: AppColors.black,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 14,
                    color: AppColors.darkGrey,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          _TopIconButton(icon: Icons.search_rounded, onTap: onSearchTap),
          const SizedBox(width: AppSpacing.xs2),
          _TopIconButton(
            icon: Icons.notifications_none_rounded,
            onTap: onNotificationsTap,
            hasDot: hasUnread,
          ),
        ],
      ),
    );
  }
}

class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.icon,
    this.onTap,
    this.hasDot = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool hasDot;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.cloud,
              borderRadius: BorderRadius.circular(AppRadii.sm),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AppColors.black),
          ),
          if (hasDot)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
