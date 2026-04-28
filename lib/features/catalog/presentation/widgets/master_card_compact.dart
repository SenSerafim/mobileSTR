import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Compact master card for horizontal rails on home / catalog-root screens.
/// Shows avatar (gradient border), name, primary specialization, rating pill.
/// Width is fixed so it fits several items per viewport.
class MasterCardCompact extends StatelessWidget {
  const MasterCardCompact({
    required this.master,
    this.onTap,
    this.width = 164,
    super.key,
  });

  final MasterSummary master;
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final spec = master.specializations.isNotEmpty
        ? master.specializations.first
        : 'Мастер';
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _Avatar(url: master.photoUrl),
                const Spacer(),
                _RatingPill(rating: master.rating),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              master.name,
              style: AppTypography.bodySM.copyWith(
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              spec,
              style: AppTypography.caption.copyWith(
                color: AppColors.darkGrey,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${master.reviewsCount} отзыв${_pluralReviews(master.reviewsCount)}',
              style: AppTypography.caption.copyWith(
                color: AppColors.darkGrey,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _pluralReviews(int n) {
    final abs = n.abs();
    final m10 = abs % 10;
    final m100 = abs % 100;
    if (m10 == 1 && m100 != 11) return '';
    if (m10 >= 2 && m10 <= 4 && (m100 < 10 || m100 >= 20)) return 'а';
    return 'ов';
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({this.url});
  final String? url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.blue, AppColors.blueSoft],
        ),
      ),
      padding: const EdgeInsets.all(2),
      child: ClipOval(
        child: url != null && url!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, __) => const ColoredBox(color: AppColors.cloud),
                errorWidget: (_, __, ___) => const ColoredBox(
                  color: AppColors.cloud,
                  child: Icon(
                    Icons.person_rounded,
                    color: AppColors.darkGrey,
                    size: 22,
                  ),
                ),
              )
            : const ColoredBox(
                color: AppColors.cloud,
                child: Icon(
                  Icons.person_rounded,
                  color: AppColors.darkGrey,
                  size: 22,
                ),
              ),
      ),
    );
  }
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, color: AppColors.yellow, size: 11),
          const SizedBox(width: 2),
          Text(
            rating.toStringAsFixed(1),
            style: AppTypography.caption.copyWith(
              color: AppColors.yellow,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}
