import 'package:flutter/material.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/shared/widgets/app_skeleton.dart';

class DsListCardSkeleton extends StatelessWidget {
  const DsListCardSkeleton({this.hasLeading = true, super.key});

  final bool hasLeading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: AppColors.cloud),
      ),
      child: Row(
        children: [
          if (hasLeading) ...[
            AppSkeleton(
              width: 56,
              height: 56,
              borderRadius: BorderRadius.circular(28),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 160, height: 14),
                SizedBox(height: AppSpacing.xs),
                AppSkeleton(width: 120, height: 12),
                SizedBox(height: AppSpacing.xs),
                AppSkeleton(width: 80, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DsGridCardSkeleton extends StatelessWidget {
  const DsGridCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: AppRadii.borderLg,
        border: Border.all(color: AppColors.cloud),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AppSkeleton(width: 32, height: 32),
          SizedBox(height: AppSpacing.md),
          AppSkeleton(width: 120, height: 14),
          SizedBox(height: AppSpacing.xs),
          AppSkeleton(width: 80, height: 12),
        ],
      ),
    );
  }
}

class DsSkeletonList extends StatelessWidget {
  const DsSkeletonList({
    this.itemCount = 6,
    this.hasLeading = true,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    super.key,
  });

  final int itemCount;
  final bool hasLeading;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, i) => DsMotion.fadeUp(
        delay: DsMotion.stagger(i, ms: 40),
        child: DsListCardSkeleton(hasLeading: hasLeading),
      ),
    );
  }
}

class DsSkeletonGrid extends StatelessWidget {
  const DsSkeletonGrid({
    this.itemCount = 6,
    this.crossAxisCount = 2,
    this.childAspectRatio = 1.6,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    super.key,
  });

  final int itemCount;
  final int crossAxisCount;
  final double childAspectRatio;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // `shrinkWrap` is mandatory: this grid is routinely embedded inside a
    // `SliverToBoxAdapter` (catalog skeleton, category page) where the
    // outer scroll already provides unbounded height. Without
    // shrink-wrap the inner GridView tries to expand to fill that
    // infinite space and asserts "Vertical viewport was given unbounded
    // height" — see crash report from category_page.dart:174.
    return GridView.builder(
      padding: padding,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: childAspectRatio,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
      ),
      itemCount: itemCount,
      itemBuilder: (_, i) => DsMotion.fadeUp(
        delay: DsMotion.stagger(i, ms: 40),
        child: const DsGridCardSkeleton(),
      ),
    );
  }
}
