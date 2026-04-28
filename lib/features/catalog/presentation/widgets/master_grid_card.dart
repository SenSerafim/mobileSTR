import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// 2-column master tile mirroring `OfferGridCard`'s footprint: square photo
/// cover, name, primary specialization, rating pill, tap → master detail.
///
/// Used inside `MastersBranchPage` under the specialization tiles. Keeps the
/// masters branch visually homogeneous with the materials/equipment branches
/// where users see `OfferGridCard`s in the same grid slot.
class MasterGridCard extends StatelessWidget {
  const MasterGridCard({required this.master, super.key});

  final MasterSummary master;

  String get _primarySpec =>
      master.specializations.isNotEmpty ? master.specializations.first : 'Мастер';

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.pushNamed(
        AppRoutes.masterDetailName,
        pathParameters: {'id': master.id},
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-0.7, -1),
                        end: Alignment(0.7, 1),
                        colors: [Color(0xFF65ACE0), Color(0xFFECE4DC)],
                      ),
                    ),
                  ),
                  if (master.photoUrl != null && master.photoUrl!.isNotEmpty)
                    Positioned.fill(
                      child: CachedNetworkImage(
                        imageUrl: master.photoUrl!,
                        fit: BoxFit.cover,
                        fadeInDuration: const Duration(milliseconds: 180),
                        placeholder: (_, __) => const SizedBox.shrink(),
                        errorWidget: (_, __, ___) => const Center(
                          child: Icon(
                            Icons.person_rounded,
                            color: AppColors.white,
                            size: 56,
                          ),
                        ),
                      ),
                    )
                  else
                    const Center(
                      child: Icon(
                        Icons.person_rounded,
                        color: AppColors.white,
                        size: 56,
                      ),
                    ),
                  // Soft bottom scrim: keeps text legible on bright photos.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            AppColors.black.withValues(alpha: 0.35),
                          ],
                          stops: const [0.65, 1],
                        ),
                      ),
                    ),
                  ),
                  if (master.rating > 0)
                    Positioned(
                      top: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: _RatingPill(rating: master.rating),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          master.name,
                          style: AppTypography.bodySM.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            fontSize: 13,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _primarySpec,
                          style: AppTypography.caption.copyWith(
                            color: AppColors.darkGrey,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            master.reviewsCount > 0
                                ? '${master.reviewsCount} отзыв${_plural(master.reviewsCount, "", "а", "ов")}'
                                : 'Без отзывов',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.darkGrey,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: AppColors.black,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.yellow,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _plural(int n, String one, String few, String many) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return one;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
    return many;
  }
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 11, color: AppColors.yellow),
          const SizedBox(width: 3),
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
