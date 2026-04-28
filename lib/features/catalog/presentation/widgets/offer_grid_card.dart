import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Compact 2-column offer tile: image cover with discount/stock/favorite
/// badges, name, meta, price, circular "+" add-to-cart.
class OfferGridCard extends ConsumerWidget {
  const OfferGridCard({
    required this.offer,
    required this.categorySlug,
    super.key,
  });

  final CatalogOffer offer;
  final String categorySlug;

  Future<void> _addToCart(BuildContext context, WidgetRef ref) async {
    if (!offer.inStock) return;
    final qty = offer.minOrder > 0 ? offer.minOrder : 1;
    await ref.read(cartControllerProvider.notifier).add(
          CartItem(
            offerId: offer.id,
            productId: offer.productId,
            name: offer.name,
            price: offer.price,
            qty: qty,
            unit: offer.unit,
            imageUrl: offer.images.isNotEmpty ? offer.images.first : null,
          ),
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Добавлено в корзину: ${offer.name}'),
        action: SnackBarAction(
          label: 'В корзину',
          onPressed: () => context.pushNamed(AppRoutes.cartName),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DsPressable(
      onTap: () => context.push(
        AppRoutes.catalogProduct(categorySlug, offer.id),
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
                  DsProductImage(
                    imageUrl:
                        offer.images.isNotEmpty ? offer.images.first : null,
                  ),
                  Positioned(
                    top: AppSpacing.xs,
                    left: AppSpacing.xs,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (offer.hasDiscount) ...[
                          CatalogBadge(
                            label:
                                '−${discountPercent(offer.price, offer.priceOld!)}%',
                            bg: AppColors.danger,
                            fg: AppColors.white,
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (offer.isNewArrival) ...[
                          const CatalogBadge(
                            label: 'NEW',
                            bg: AppColors.black,
                            fg: AppColors.yellow,
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (!offer.inStock)
                          const CatalogBadge(
                            label: 'нет',
                            bg: AppColors.darkGrey,
                            fg: AppColors.white,
                          ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_border_rounded,
                        size: 16,
                        color: AppColors.black,
                      ),
                    ),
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
                          offer.name,
                          style: AppTypography.bodySM.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            fontSize: 13,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          offer.inStock
                              ? 'В наличии · ${offer.stock} ${offer.unit}'
                              : 'Нет в наличии',
                          style: AppTypography.caption.copyWith(
                            color: offer.inStock
                                ? AppColors.darkGrey
                                : AppColors.danger,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formatPrice(offer.price),
                                style: AppTypography.headingSM.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (offer.hasDiscount)
                                Text(
                                  formatPriceRaw(offer.priceOld!),
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.darkGrey,
                                    fontSize: 10,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        DsPressable(
                          onTap: offer.inStock
                              ? () => _addToCart(context, ref)
                              : null,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: offer.inStock
                                  ? AppColors.black
                                  : AppColors.cloud,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: offer.inStock
                                  ? AppColors.yellow
                                  : AppColors.darkGrey,
                            ),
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
