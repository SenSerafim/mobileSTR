import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/theme/brand_assets.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_product_card.dart';
import 'package:str_mobile/shared/widgets/brand/ds_section_header.dart';

/// Reusable horizontal carousel scaffold used for products, masters and any
/// rail-style lists on the home page. Takes an async list and an item
/// builder, and handles loading/empty/error uniformly.
class HomeProductsCarouselSection<T> extends ConsumerWidget {
  const HomeProductsCarouselSection({
    required this.title,
    required this.async,
    required this.itemBuilder,
    this.actionLabel,
    this.onActionTap,
    this.emptyMessage = 'Скоро появится',
    this.itemExtent = kHomeProductCardWidth,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final AsyncValue<List<T>> async;
  final Widget Function(T) itemBuilder;
  final String emptyMessage;
  final double itemExtent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DsSectionHeader(
          title: title,
          actionLabel: actionLabel,
          onActionTap: onActionTap,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.sm,
          ),
        ),
        SizedBox(
          height: kHomeProductCardHeight,
          child: async.when(
            loading: () => _LoadingRow(itemExtent: itemExtent),
            error: (_, __) => const _EmptyRow(message: 'Не удалось загрузить'),
            data: (items) {
              if (items.isEmpty) return _EmptyRow(message: emptyMessage);
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: items.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.xs),
                itemBuilder: (_, i) => itemBuilder(items[i]),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LoadingRow extends StatelessWidget {
  const _LoadingRow({required this.itemExtent});

  final double itemExtent;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
      itemBuilder: (_, __) => Container(
        width: itemExtent,
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
      ),
    );
  }
}

class _EmptyRow extends StatelessWidget {
  const _EmptyRow({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Image.asset(
              BrandMascots.neutral,
              width: 72,
              height: 72,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    message,
                    style: AppTypography.headingSM.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Загляните чуть позже или выберите другой раздел',
                    style: AppTypography.caption.copyWith(
                      fontSize: 11,
                      color: AppColors.darkGrey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
