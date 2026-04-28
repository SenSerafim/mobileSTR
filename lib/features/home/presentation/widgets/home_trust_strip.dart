import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';

/// Trust signals under the category buttons. Small bar, high scan value:
/// mirror what Uber/Airbnb/Yandex Services use near the primary CTA to
/// reassure first-time users.
class HomeTrustStrip extends StatelessWidget {
  const HomeTrustStrip({super.key});

  static const _items = <_TrustItem>[
    _TrustItem(icon: Icons.verified_user_rounded, label: 'Все лицензированы'),
    _TrustItem(icon: Icons.shield_outlined, label: 'Гарантия 1 год'),
    _TrustItem(icon: Icons.payments_outlined, label: 'Оплата после работ'),
    _TrustItem(icon: Icons.access_time_rounded, label: 'Поддержка 24/7'),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final item = _items[i];
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: AppColors.yellowWash,
              borderRadius: AppRadii.borderFull,
              border: Border.all(color: AppColors.yellowSoft),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.icon, size: 14, color: AppColors.yellowDeep),
                const SizedBox(width: 6),
                Text(
                  item.label,
                  style: AppTypography.caption.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.black,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TrustItem {
  const _TrustItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}
