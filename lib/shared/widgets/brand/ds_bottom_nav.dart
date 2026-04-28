import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_durations.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Brand bottom navigation — 5 tabs with filled icons and an animated
/// yellow pill indicator under the active tab.
///
/// Default tab order per brandbook: Главная / Каталог / Корзина / Контакты /
/// Профиль.
class DsBottomNav extends StatelessWidget {
  const DsBottomNav({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final List<DsBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final bg = ext?.cardBg ?? AppColors.white;
    final border = ext?.border ?? AppColors.mist;
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    item: items[i],
                    active: i == currentIndex,
                    activeColor: textPrimary,
                    inactiveColor: textSecondary,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DsBottomNavItem {
  /// Legacy path — Material icon family. Prefer [DsBottomNavItem.brand] for
  /// new screens so the icon comes from the brand SVG set.
  const DsBottomNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.badgeCount,
  }) : brandAsset = null;

  /// Preferred path — renders the brand SVG (see
  /// `BrandIcons.*` paths in `lib/core/theme/brand_assets.dart`) tinted with
  /// the active/inactive colour from theme.
  const DsBottomNavItem.brand({
    required this.label,
    required String this.brandAsset,
    this.badgeCount,
  })  : icon = Icons.error_outline,
        activeIcon = null;

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final String? brandAsset;
  final int? badgeCount;
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.active,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final DsBottomNavItem item;
  final bool active;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? activeColor : inactiveColor;
    final icon = active ? (item.activeIcon ?? item.icon) : item.icon;
    final iconWidget = item.brandAsset != null
        ? SvgPicture.asset(
            item.brandAsset!,
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
          )
        : Icon(icon, size: 24, color: color);

    return DsPressable(
      onTap: onTap,
      haptic: false,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AnimatedScale(
                  scale: active ? 1.08 : 1,
                  duration: dsDuration(context, AppDurations.normal),
                  curve: AppCurves.spring,
                  child: iconWidget,
                ),
                if ((item.badgeCount ?? 0) > 0)
                  Positioned(
                    top: -4,
                    right: -10,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: const BoxDecoration(
                        color: AppColors.yellow,
                        borderRadius: BorderRadius.all(Radius.circular(9)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        item.badgeCount! > 99 ? '99+' : '${item.badgeCount}',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.black,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs2),
            Text(
              item.label,
              style: AppTypography.caption.copyWith(color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs2),
            AnimatedContainer(
              duration: dsDuration(context, AppDurations.normal),
              curve: AppCurves.smooth,
              height: 3,
              width: active ? 20 : 0,
              decoration: BoxDecoration(
                color: AppColors.yellow,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
