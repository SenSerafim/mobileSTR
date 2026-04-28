import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/cart/cart_feature.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/category.dart';
import 'package:str_mobile/features/catalog/presentation/utils/category_visual.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/related_offers_rail.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/shared/widgets/app_empty_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_loading_view.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Product detail screen — gallery + info + price card + specs + sticky cart
/// bar. Loaded via [offerByIdProvider].
class OfferDetailPage extends ConsumerWidget {
  const OfferDetailPage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(offerByIdProvider(id));
    return AppScaffold(
      body: async.when(
        loading: () => Column(
          children: [
            TransparentTopBar(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.goNamed(AppRoutes.catalogName),
            ),
            const Expanded(child: AppLoadingView()),
          ],
        ),
        error: (_, __) => Column(
          children: [
            TransparentTopBar(
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.goNamed(AppRoutes.catalogName),
            ),
            Expanded(
              child: AppErrorView(
                message: 'Не удалось загрузить товар',
                onRetry: () => ref.invalidate(offerByIdProvider(id)),
              ),
            ),
          ],
        ),
        data: (offer) {
          if (offer == null) {
            return Column(
              children: [
                TransparentTopBar(
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoutes.catalogName),
                ),
                const Expanded(
                  child: AppEmptyState(title: 'Товар не найден'),
                ),
              ],
            );
          }
          final tree =
              ref.watch(categoriesTreeProvider).valueOrNull ?? const [];
          final mode = _modeForOffer(offer, tree);
          return _ProductDetailView(offer: offer, mode: mode);
        },
      ),
    );
  }
}

/// Walks the catalog tree to resolve the root ancestor of the offer's
/// category, then derives [CategoryMode] from that ancestor's slug+name.
/// Falls back to `purchase` when we can't locate the category (older offers,
/// partial payloads).
CategoryMode _modeForOffer(CatalogOffer offer, List<Category> tree) {
  final cid = offer.categoryId;
  if (cid == null) return CategoryMode.purchase;
  Category? findRoot(List<Category> nodes, {Category? lastRoot}) {
    for (final c in nodes) {
      final root = lastRoot ?? c;
      if (c.id == cid) return root;
      final found = findRoot(c.children, lastRoot: root);
      if (found != null) return found;
    }
    return null;
  }

  final root = findRoot(tree);
  if (root == null) return CategoryMode.purchase;
  return categoryModeFromSlug(root.slug, root.name);
}

class _ProductDetailView extends ConsumerStatefulWidget {
  const _ProductDetailView({required this.offer, required this.mode});
  final CatalogOffer offer;
  final CategoryMode mode;

  @override
  ConsumerState<_ProductDetailView> createState() => _ProductDetailViewState();
}

class _ProductDetailViewState extends ConsumerState<_ProductDetailView> {
  late int _qty;
  int _imageIndex = 0;
  int _durationDays = 1;
  late final PageController _pageController;

  bool get _isRental =>
      widget.mode == CategoryMode.rentalTools ||
      widget.mode == CategoryMode.rentalEquipment;

  bool get _isService => widget.mode == CategoryMode.service;

  @override
  void initState() {
    super.initState();
    _qty = widget.offer.minOrder > 0 ? widget.offer.minOrder : 1;
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _setImage(int i) {
    setState(() => _imageIndex = i);
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _submit() async {
    if (_isRental) {
      _showWipSheet(
        title: 'Оформить аренду',
        subtitle:
            'Форма аренды откроется после выбора даты и адреса. Пока что мы добавим товар в корзину как заметку — позже вы заполните детали.',
      );
      return;
    }
    if (_isService) {
      _showWipSheet(
        title: 'Заказать услугу',
        subtitle:
            'Форма заявки на услугу ещё в разработке. Свяжитесь с нами любым удобным способом — соберём заявку за вас.',
      );
      return;
    }
    final offer = widget.offer;
    if (_qty <= 0 || _qty > offer.stock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Доступно только ${offer.stock} ${offer.unit}'),
        ),
      );
      return;
    }
    await ref.read(cartControllerProvider.notifier).add(
          CartItem(
            offerId: offer.id,
            productId: offer.productId,
            name: offer.name,
            price: offer.price,
            qty: _qty,
            unit: offer.unit,
            imageUrl: offer.images.isNotEmpty ? offer.images.first : null,
          ),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Добавлено: $_qty ${offer.unit}'),
        action: SnackBarAction(
          label: 'В корзину',
          onPressed: () => context.pushNamed(AppRoutes.cartName),
        ),
      ),
    );
  }

  void _showWipSheet({required String title, required String subtitle}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 12, height: 1.3)),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final cart = ref.watch(cartControllerProvider);
    final alreadyInCart = cart.items
        .where((i) => i.offerId == offer.id)
        .fold<int>(0, (sum, i) => sum + i.qty);

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Gallery(
                images: offer.images,
                controller: _pageController,
                activeIndex: _imageIndex,
                onPageChanged: (i) => setState(() => _imageIndex = i),
              ),
            ),
            if (offer.images.length > 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    0,
                  ),
                  child: _ThumbStrip(
                    images: offer.images,
                    activeIndex: _imageIndex,
                    onTap: _setImage,
                  ),
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (offer.hasDiscount) ...[
                          CatalogBadge(
                            label:
                                '−${discountPercent(offer.price, offer.priceOld!)}%',
                            bg: AppColors.danger,
                            fg: AppColors.white,
                          ),
                          const SizedBox(width: AppSpacing.xs2),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: offer.inStock
                                ? AppColors.successBg
                                : AppColors.dangerBg,
                            borderRadius: AppRadii.borderFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DsLiveDot(
                                color: offer.inStock
                                    ? AppColors.success
                                    : AppColors.danger,
                                size: 6,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                offer.inStock
                                    ? 'в наличии · ${offer.stock} ${offer.unit}'
                                    : 'нет в наличии',
                                style: AppTypography.caption.copyWith(
                                  color: offer.inStock
                                      ? AppColors.success
                                      : AppColors.danger,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      offer.name,
                      style: AppTypography.displayLG.copyWith(
                        fontSize: 24,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs2),
                    Text(
                      'Артикул ${offer.sku}',
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child: _PriceCard(offer: offer),
              ),
            ),
            if (_isRental)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: _DurationPicker(
                    selectedDays: _durationDays,
                    onChange: (days) => setState(() => _durationDays = days),
                  ),
                ),
              ),
            if (offer.description != null &&
                offer.description!.trim().isNotEmpty) ...[
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: CatalogSectionHead(title: 'Описание'),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Text(
                    offer.description!,
                    style: AppTypography.bodyMD.copyWith(
                      color: AppColors.darkGrey,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: CatalogSectionHead(title: 'Характеристики'),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                child: _SpecsList(offer: offer),
              ),
            ),
            SliverToBoxAdapter(
              child: RelatedOffersRail(offerId: offer.id),
            ),
            if (alreadyInCart > 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.yellowWash,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                      border: Border.all(color: AppColors.yellowSoft),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.shopping_basket_rounded,
                          size: 18,
                          color: AppColors.yellowDeep,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'В корзине уже $alreadyInCart ${offer.unit}',
                            style: AppTypography.bodySM.copyWith(
                              color: AppColors.yellowDeep,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 180)),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: TransparentTopBar(
            onBack: () => context.canPop()
                ? context.pop()
                : context.goNamed(AppRoutes.catalogName),
            trailing: [
              GlassIconBtn(icon: Icons.share_outlined, onTap: () {}),
              const SizedBox(width: AppSpacing.xs),
              GlassIconBtn(
                icon: Icons.favorite_border_rounded,
                onTap: () {},
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _StickyCartBar(
            offer: offer,
            qty: _qty,
            mode: widget.mode,
            durationDays: _durationDays,
            onDec: _qty > (offer.minOrder > 0 ? offer.minOrder : 1)
                ? () => setState(() => _qty -= 1)
                : null,
            onInc: _qty < offer.stock ? () => setState(() => _qty += 1) : null,
            onAdd: offer.inStock ? _submit : null,
            cartCount: cart.count,
            onOpenCart: cart.items.isNotEmpty
                ? () => context.pushNamed(AppRoutes.cartName)
                : null,
          ),
        ),
      ],
    );
  }
}

class _Gallery extends StatelessWidget {
  const _Gallery({
    required this.images,
    required this.controller,
    required this.activeIndex,
    required this.onPageChanged,
  });

  final List<String> images;
  final PageController controller;
  final int activeIndex;
  final ValueChanged<int> onPageChanged;

  void _openFullscreen(BuildContext context, int index) {
    if (images.isEmpty) return;
    Navigator.of(context).push<void>(
      PageRouteBuilder(
        opaque: false,
        barrierColor: AppColors.black.withValues(alpha: 0.95),
        pageBuilder: (_, __, ___) => _FullscreenGallery(
          images: images,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1 / 0.9,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (images.isEmpty)
            const DsProductImage(
              imageUrl: null,
              variant: DsProductImageVariant.hero,
            )
          else
            PageView.builder(
              controller: controller,
              itemCount: images.length,
              onPageChanged: onPageChanged,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _openFullscreen(context, i),
                child: DsProductImage(
                  imageUrl: images[i],
                  variant: DsProductImageVariant.hero,
                ),
              ),
            ),
          if (images.length > 1)
            Positioned(
              bottom: AppSpacing.md,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.black.withValues(alpha: 0.25),
                  borderRadius: AppRadii.borderFull,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < images.length; i++) ...[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: i == activeIndex ? 18 : 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i == activeIndex
                              ? AppColors.white
                              : AppColors.white.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      if (i != images.length - 1) const SizedBox(width: 5),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ThumbStrip extends StatelessWidget {
  const _ThumbStrip({
    required this.images,
    required this.activeIndex,
    required this.onTap,
  });

  final List<String> images;
  final int activeIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 62,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) {
          final active = i == activeIndex;
          return DsPressable(
            onTap: () => onTap(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                border: Border.all(
                  color: active ? AppColors.black : AppColors.mist,
                  width: active ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: DsProductImage(
                imageUrl: images[i],
                variant: DsProductImageVariant.thumb,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.offer});

  final CatalogOffer offer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment(-0.7, -1),
          end: Alignment(0.7, 1),
          colors: [Color(0xFF17181A), Color(0xFF0B0B0C)],
        ),
        borderRadius: BorderRadius.circular(AppRadii.lg),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -40,
            top: -60,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.yellow.withValues(alpha: 0.18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.12),
                    blurRadius: 80,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              formatPriceRaw(offer.price),
                              style: AppTypography.displayLG.copyWith(
                                color: AppColors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '₽ / ${offer.unit}',
                              style: AppTypography.bodyMD.copyWith(
                                color: AppColors.white.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        if (offer.hasDiscount)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${formatPriceRaw(offer.priceOld!)} ₽ / ${offer.unit}',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (offer.hasDiscount)
                    CatalogBadge(
                      label:
                          '−${discountPercent(offer.price, offer.priceOld!)}%',
                      bg: AppColors.danger,
                      fg: AppColors.white,
                    ),
                ],
              ),
              if (offer.minOrder > 1) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Минимальный заказ · ${offer.minOrder} ${offer.unit}',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.white.withValues(alpha: 0.55),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SpecsList extends StatelessWidget {
  const _SpecsList({required this.offer});

  final CatalogOffer offer;

  @override
  Widget build(BuildContext context) {
    final rows = <MapEntry<String, String>>[
      MapEntry('Артикул', offer.sku),
      MapEntry(
        'Цена',
        '${formatPriceRaw(offer.price)} ₽ / ${offer.unit}',
      ),
      if (offer.priceOld != null)
        MapEntry('Старая цена', '${formatPriceRaw(offer.priceOld!)} ₽'),
      MapEntry(
        'В наличии',
        offer.inStock ? '${offer.stock} ${offer.unit}' : 'нет',
      ),
      if (offer.minOrder > 1)
        MapEntry('Мин. заказ', '${offer.minOrder} ${offer.unit}'),
      MapEntry('Единица', offer.unit),
      // Dynamic characteristics from backend (JSONB). Only plain scalars.
      for (final entry in offer.characteristics.entries)
        if (entry.value is String || entry.value is num || entry.value is bool)
          MapEntry(entry.key, entry.value.toString()),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].key,
                      style: AppTypography.bodySM.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    rows[i].value,
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
            if (i != rows.length - 1)
              Container(
                height: 1,
                color: AppColors.black.withValues(alpha: 0.06),
              ),
          ],
        ],
      ),
    );
  }
}

class _StickyCartBar extends StatelessWidget {
  const _StickyCartBar({
    required this.offer,
    required this.qty,
    required this.cartCount,
    required this.mode,
    required this.durationDays,
    this.onDec,
    this.onInc,
    this.onAdd,
    this.onOpenCart,
  });

  final CatalogOffer offer;
  final int qty;
  final int cartCount;
  final CategoryMode mode;
  final int durationDays;
  final VoidCallback? onDec;
  final VoidCallback? onInc;
  final VoidCallback? onAdd;
  final VoidCallback? onOpenCart;

  bool get _isRental =>
      mode == CategoryMode.rentalTools || mode == CategoryMode.rentalEquipment;
  bool get _isService => mode == CategoryMode.service;

  String _ctaLabel() {
    if (!offer.inStock) return 'Нет в наличии';
    if (_isRental) return 'Оформить аренду';
    if (_isService) return 'Заказать услугу';
    return 'Добавить в корзину';
  }

  String _totalLabel() {
    final multiplier = _isRental ? durationDays : 1;
    final total = offer.price * qty * multiplier;
    return formatPrice(total);
  }

  String _metaLabel() {
    if (_isRental) {
      final nightsPlural = plural(durationDays, 'сутки', 'суток', 'суток');
      return 'АРЕНДА · $durationDays $nightsPlural';
    }
    if (_isService) return 'УСЛУГА';
    return 'ИТОГО · $qty ${offer.unit}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(AppRadii.xl),
          topRight: Radius.circular(AppRadii.xl),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _metaLabel(),
                        style: AppTypography.caption.copyWith(
                          color: AppColors.darkGrey,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _totalLabel(),
                        style: AppTypography.displayLG.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_isService)
                  _QtyStepper(qty: qty, onDec: onDec, onInc: onInc),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                if (cartCount > 0) ...[
                  DsPressable(
                    onTap: onOpenCart,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.cloud,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(
                            Icons.shopping_basket_outlined,
                            size: 22,
                            color: AppColors.black,
                          ),
                          Positioned(
                            top: -8,
                            right: -8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.yellow,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(AppRadii.full),
                                ),
                              ),
                              child: Text(
                                '$cartCount',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.black,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Expanded(
                  child: DsPressable(
                    onTap: onAdd,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color:
                            offer.inStock ? AppColors.yellow : AppColors.cloud,
                        borderRadius: AppRadii.borderFull,
                        boxShadow: offer.inStock
                            ? [
                                BoxShadow(
                                  color:
                                      AppColors.yellow.withValues(alpha: 0.4),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _ctaLabel(),
                            style: AppTypography.headingSM.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: offer.inStock
                                  ? AppColors.black
                                  : AppColors.darkGrey,
                            ),
                          ),
                          if (offer.inStock) ...[
                            const SizedBox(width: AppSpacing.xs),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: AppColors.black,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({
    required this.qty,
    required this.onDec,
    required this.onInc,
  });

  final int qty;
  final VoidCallback? onDec;
  final VoidCallback? onInc;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: AppRadii.borderFull,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperBtn(icon: Icons.remove_rounded, onTap: onDec),
          SizedBox(
            width: 32,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: AppTypography.headingSM.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          _StepperBtn(icon: Icons.add_rounded, onTap: onInc),
        ],
      ),
    );
  }
}

class _StepperBtn extends StatelessWidget {
  const _StepperBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return DsPressable(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled ? AppColors.white : AppColors.cloud,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppColors.black : AppColors.mist,
        ),
      ),
    );
  }
}

/// 4-button rental duration picker. Only shown for rental category modes.
/// Drives total price calculation in the sticky bottom bar.
class _DurationPicker extends StatelessWidget {
  const _DurationPicker({
    required this.selectedDays,
    required this.onChange,
  });

  final int selectedDays;
  final ValueChanged<int> onChange;

  static const _options = <({int days, String label})>[
    (days: 1, label: '1 сутки'),
    (days: 3, label: '3 суток'),
    (days: 7, label: 'Неделя'),
    (days: 30, label: 'Месяц'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'СРОК АРЕНДЫ',
          style: AppTypography.caption.copyWith(
            color: AppColors.darkGrey,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var i = 0; i < _options.length; i++) ...[
              Expanded(
                child: _DurationOption(
                  label: _options[i].label,
                  selected: _options[i].days == selectedDays,
                  onTap: () => onChange(_options[i].days),
                ),
              ),
              if (i != _options.length - 1)
                const SizedBox(width: AppSpacing.xs2),
            ],
          ],
        ),
      ],
    );
  }
}

class _DurationOption extends StatelessWidget {
  const _DurationOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.yellow : AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.yellow.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.bodySM.copyWith(
            fontWeight: FontWeight.w900,
            color: selected ? AppColors.black : AppColors.darkGrey,
          ),
        ),
      ),
    );
  }
}

/// Full-screen zoomable photo gallery (pinch-to-zoom + swipe between images).
/// Opened by tapping the main gallery on the offer detail screen.
class _FullscreenGallery extends StatefulWidget {
  const _FullscreenGallery({
    required this.images,
    required this.initialIndex,
  });

  final List<String> images;
  final int initialIndex;

  @override
  State<_FullscreenGallery> createState() => _FullscreenGalleryState();
}

class _FullscreenGalleryState extends State<_FullscreenGallery> {
  late int _index = widget.initialIndex;
  late final PageController _controller =
      PageController(initialPage: widget.initialIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          PhotoViewGallery.builder(
            pageController: _controller,
            itemCount: widget.images.length,
            backgroundDecoration: const BoxDecoration(color: Colors.black),
            onPageChanged: (i) => setState(() => _index = i),
            builder: (_, i) => PhotoViewGalleryPageOptions(
              imageProvider: CachedNetworkImageProvider(widget.images[i]),
              minScale: PhotoViewComputedScale.contained,
              maxScale: PhotoViewComputedScale.covered * 3,
              heroAttributes: PhotoViewHeroAttributes(
                tag: 'offer-image-$i',
              ),
            ),
            loadingBuilder: (_, __) => const Center(
              child: CircularProgressIndicator(color: AppColors.yellow),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  GlassIconBtn(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  if (widget.images.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.black.withValues(alpha: 0.4),
                        borderRadius: AppRadii.borderFull,
                      ),
                      child: Text(
                        '${_index + 1} / ${widget.images.length}',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
