import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Bottom sheet with the four supported sort options. Returns the picked
/// [CatalogSort] (or `null` for "default — let backend decide").
Future<CatalogSort?> showCatalogSortSheet(
  BuildContext context, {
  required CatalogSort? selected,
}) {
  return showModalBottomSheet<CatalogSort?>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _SortSheet(selected: selected),
  );
}

class _SortSheet extends StatelessWidget {
  const _SortSheet({required this.selected});

  final CatalogSort? selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadii.xl),
          topRight: Radius.circular(AppRadii.xl),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.mist,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Сортировка',
                style: AppTypography.headingLG.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final option in CatalogSort.values) ...[
                _SortRow(
                  label: option.label,
                  icon: _iconForSort(option),
                  selected: option == selected,
                  onTap: () => Navigator.pop(context, option),
                ),
                if (option != CatalogSort.values.last)
                  const SizedBox(height: 4),
              ],
              const SizedBox(height: AppSpacing.sm),
              if (selected != null)
                _ResetButton(onTap: () => Navigator.pop(context, null)),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconForSort(CatalogSort sort) {
    switch (sort) {
      case CatalogSort.newest:
        return Icons.fiber_new_rounded;
      case CatalogSort.priceAsc:
        return Icons.south_rounded;
      case CatalogSort.priceDesc:
        return Icons.north_rounded;
      case CatalogSort.popular:
        return Icons.local_fire_department_rounded;
    }
  }
}

class _SortRow extends StatelessWidget {
  const _SortRow({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.yellow : AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected ? AppColors.black : AppColors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                color: selected ? AppColors.yellow : AppColors.black,
                size: 18,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyMD.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.black,
                ),
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_rounded,
                color: AppColors.black,
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Text(
          'Сбросить сортировку',
          style: AppTypography.bodySM.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.darkGrey,
          ),
        ),
      ),
    );
  }
}
