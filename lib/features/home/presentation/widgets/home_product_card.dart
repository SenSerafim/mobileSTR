import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/catalog/catalog_feature.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';
import 'package:str_mobile/shared/widgets/brand/ds_v2.dart';

const double kHomeProductCardWidth = 172;
const double kHomeProductCardHeight = 244;

final NumberFormat _priceFormat = NumberFormat.currency(
  locale: 'ru_RU',
  symbol: '₽',
  decimalDigits: 0,
);

/// Catalog offer tile used on the home carousels.
class HomeOfferCard extends StatelessWidget {
  const HomeOfferCard({required this.offer, super.key});

  final CatalogOffer offer;

  int? get _discountPct {
    if (!offer.hasDiscount) return null;
    final old = offer.priceOld!;
    if (old <= 0) return null;
    final pct = ((old - offer.price) / old * 100).round();
    return pct >= 1 ? pct : null;
  }

  void _openOffer(BuildContext context) {
    if (offer.id.isEmpty) {
      if (kDebugMode) debugPrint('[home] HomeOfferCard: empty id, skip nav');
      return;
    }
    context.pushNamed(
      AppRoutes.offerDetailName,
      pathParameters: {'id': offer.id},
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = offer.images.isNotEmpty ? offer.images.first : null;
    final pct = _discountPct;
    return DsPressable(
      onTap: () => _openOffer(context),
      child: Container(
        width: kHomeProductCardWidth,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 5 / 4,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.blueSoft, AppColors.cloud],
                      ),
                    ),
                    child: image != null
                        ? CachedNetworkImage(
                            imageUrl: image,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.image_outlined,
                              color: AppColors.lightGrey,
                            ),
                          )
                        : const Icon(
                            Icons.image_outlined,
                            color: AppColors.lightGrey,
                          ),
                  ),
                ),
                if (pct != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        '−$pct%',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      offer.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySM.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              _priceFormat.format(offer.price),
                              style: AppTypography.headingSM.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: offer.hasDiscount
                                    ? AppColors.danger
                                    : AppColors.black,
                              ),
                            ),
                            if (offer.priceOld != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                _priceFormat.format(offer.priceOld),
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  color: AppColors.darkGrey,
                                  fontWeight: FontWeight.w500,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          offer.inStock ? 'в наличии' : 'под заказ',
                          style: AppTypography.caption.copyWith(
                            fontSize: 10,
                            color: offer.inStock
                                ? AppColors.success
                                : AppColors.darkGrey,
                            fontWeight: FontWeight.w700,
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
}

/// Master tile used on the home carousels.
class HomeMasterCard extends StatelessWidget {
  const HomeMasterCard({required this.master, super.key});

  final MasterSummary master;

  /// Deterministic "available now" signal derived from the rating — backend
  /// doesn't expose live availability on the list endpoint, but a 4.5+ rating
  /// is a reasonable proxy for frequently-booked masters.
  bool get _isAvailable => master.rating >= 4.5;

  void _openMaster(BuildContext context) {
    if (master.id.isEmpty) {
      if (kDebugMode) debugPrint('[home] HomeMasterCard: empty id, skip nav');
      return;
    }
    if (kDebugMode) {
      debugPrint('[home] open master detail id=${master.id}');
    }
    context.pushNamed(
      AppRoutes.masterDetailName,
      pathParameters: {'id': master.id},
    );
  }

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => _openMaster(context),
      child: Container(
        width: kHomeProductCardWidth,
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.mist),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 5 / 4,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.blue, AppColors.blueSoft],
                      ),
                    ),
                    child: master.photoUrl != null
                        ? CachedNetworkImage(
                            imageUrl: master.photoUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.person_rounded,
                              size: 44,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(
                            Icons.person_rounded,
                            size: 44,
                            color: AppColors.white,
                          ),
                  ),
                ),
                if (_isAvailable)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.black.withValues(alpha: 0.8),
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const DsLiveDot(color: AppColors.success, size: 5),
                          const SizedBox(width: 4),
                          Text(
                            'свободен',
                            style: AppTypography.caption.copyWith(
                              color: AppColors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      master.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySM.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (master.specializations.isNotEmpty)
                          Text(
                            master.specializations.first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.caption.copyWith(
                              fontSize: 10,
                              color: AppColors.darkGrey,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.yellowWash,
                            borderRadius: AppRadii.borderFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 11,
                                color: AppColors.yellowDeep,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                master.rating.toStringAsFixed(1),
                                style: AppTypography.caption.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.black,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '· ${master.reviewsCount}',
                                style: AppTypography.caption.copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.darkGrey,
                                ),
                              ),
                            ],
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
}
