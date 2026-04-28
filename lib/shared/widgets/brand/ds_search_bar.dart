import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Rounded search field — grey fill, leading filter button, search icon,
/// placeholder. Pure display widget: provide [onTap] for a tap-through, or
/// [controller] + [onChanged] for a live-typing input.
class DsSearchBar extends StatelessWidget {
  const DsSearchBar({
    this.controller,
    this.hint = 'Поиск товаров и мастеров',
    this.onChanged,
    this.onTap,
    this.onFilterTap,
    this.showFilter = true,
    this.readOnly = false,
    super.key,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final VoidCallback? onFilterTap;
  final bool showFilter;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final ext = Theme.of(context).extension<AppColorsExt>();
    final textPrimary = ext?.textPrimary ?? AppColors.black;
    final textSecondary = ext?.textSecondary ?? AppColors.darkGrey;

    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.pageBg,
        borderRadius: AppRadii.borderFull,
        border: Border.all(color: AppColors.mist, width: 1.5),
      ),
      child: Row(
        children: [
          if (showFilter)
            DsPressable(
              onTap: onFilterTap,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(Icons.tune_rounded, size: 20, color: textPrimary),
              ),
            ),
          const SizedBox(width: AppSpacing.sm),
          Icon(Icons.search_rounded, size: 22, color: textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: readOnly || onTap != null
                ? DsPressable(
                    onTap: onTap,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        (controller?.text.isNotEmpty ?? false)
                            ? controller!.text
                            : hint,
                        style: AppTypography.bodyMD.copyWith(
                          color: (controller?.text.isNotEmpty ?? false)
                              ? textPrimary
                              : textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                : TextField(
                    controller: controller,
                    onChanged: onChanged,
                    cursorColor: textPrimary,
                    style: AppTypography.bodyMD.copyWith(color: textPrimary),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isCollapsed: true,
                      hintText: hint,
                      hintStyle:
                          AppTypography.bodyMD.copyWith(color: textSecondary),
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
    );
  }
}
