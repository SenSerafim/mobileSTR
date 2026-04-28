import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Describes one chip option passed to [CatalogFilterChipRow].
class CatalogFilterChipItem {
  const CatalogFilterChipItem({
    required this.id,
    required this.label,
  });
  final String id;
  final String label;
}

/// Horizontal scrollable row of pill filters with an active/dot style that
/// matches the mockup `.f-chip`. Currently stateless — selection is owned by
/// the parent (future iterations will drive actual filtering).
class CatalogFilterChipRow extends StatelessWidget {
  const CatalogFilterChipRow({
    required this.items,
    required this.activeId,
    this.onTap,
    super.key,
  });

  final List<CatalogFilterChipItem> items;
  final String activeId;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final item = items[i];
          return _Chip(
            label: item.label,
            active: item.id == activeId,
            onTap: onTap == null ? null : () => onTap!(item.id),
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.black : AppColors.cloud;
    final fg = active ? AppColors.yellow : AppColors.black;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (active) ...[
              DsLiveDot(color: fg, size: 5),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
