import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/shared/widgets/brand/ds_chip.dart';

/// Horizontally scrolling row of [DsChip]s — used on home "Популярные
/// запросы" and as filter strips on catalog pages.
class DsChipRow extends StatelessWidget {
  const DsChipRow({
    required this.items,
    this.onSelected,
    this.selectedIndex,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    this.variant = DsChipVariant.dark,
    super.key,
  });

  final List<DsChipItem> items;
  final ValueChanged<int>? onSelected;
  final int? selectedIndex;
  final EdgeInsets padding;
  final DsChipVariant variant;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, i) {
          final item = items[i];
          return DsChip(
            label: item.label,
            icon: item.icon,
            selected: selectedIndex == i,
            variant: variant,
            onTap: () => onSelected?.call(i),
          );
        },
      ),
    );
  }
}

class DsChipItem {
  const DsChipItem({required this.label, this.icon});
  final String label;
  final IconData? icon;
}
