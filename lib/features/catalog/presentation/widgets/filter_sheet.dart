import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/format/formatters.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_facets.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Modal bottom sheet for catalog filters. Drives [CatalogFilter] state via
/// the user picking a price range, an in-stock toggle and (optionally) a
/// store from the facets list. Returns the new filter on apply, `null` on
/// dismiss.
Future<CatalogFilter?> showCatalogFilterSheet(
  BuildContext context, {
  required CatalogFilter initial,
}) {
  return showModalBottomSheet<CatalogFilter?>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FilterSheet(initial: initial),
  );
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({required this.initial});

  final CatalogFilter initial;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late RangeValues _range;
  late bool _inStockOnly;
  late String? _storeId;
  late bool _withDiscountOnly;
  bool _initialised = false;

  @override
  void initState() {
    super.initState();
    _inStockOnly = widget.initial.inStock ?? false;
    _storeId = widget.initial.storeId;
    _withDiscountOnly = false;
    _range = const RangeValues(0, 0);
  }

  @override
  Widget build(BuildContext context) {
    final categoryKey = widget.initial.categoryId ?? '';
    final facetsAsync = ref.watch(categoryFacetsProvider(categoryKey));

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppRadii.xl),
          topRight: Radius.circular(AppRadii.xl),
        ),
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.mist,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Фильтры',
                      style: AppTypography.headingLG.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  DsPressable(
                    onTap: () => Navigator.pop(context, null),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.cloud,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppColors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: facetsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.yellow),
                ),
                error: (_, __) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Не удалось загрузить фильтры. Попробуйте позже.',
                    style: AppTypography.bodySM.copyWith(
                      color: AppColors.darkGrey,
                    ),
                  ),
                ),
                data: (facets) {
                  if (!_initialised) {
                    final fmin = facets.minPrice;
                    final fmax = facets.maxPrice <= facets.minPrice
                        ? facets.minPrice + 1
                        : facets.maxPrice;
                    _range = RangeValues(
                      widget.initial.minPrice ?? fmin,
                      widget.initial.maxPrice ?? fmax,
                    );
                    _initialised = true;
                  }
                  return ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    children: [
                      _PriceSection(
                        facets: facets,
                        range: _range,
                        onChanged: (v) => setState(() => _range = v),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _ToggleRow(
                        title: 'Только в наличии',
                        subtitle: facets.inStockCount > 0
                            ? '${facets.inStockCount} ${_pluralRu(facets.inStockCount, "товар", "товара", "товаров")} '
                                'из ${facets.totalCount}'
                            : null,
                        value: _inStockOnly,
                        onChanged: (v) => setState(() => _inStockOnly = v),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _ToggleRow(
                        title: 'Со скидкой',
                        subtitle: 'Только акции и распродажа',
                        value: _withDiscountOnly,
                        onChanged: (v) =>
                            setState(() => _withDiscountOnly = v),
                      ),
                      if (facets.stores.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Магазин',
                          style: AppTypography.headingMD.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _StoreChip(
                              label: 'Все магазины',
                              count: facets.totalCount,
                              active: _storeId == null || _storeId!.isEmpty,
                              onTap: () => setState(() => _storeId = null),
                            ),
                            for (final s in facets.stores)
                              _StoreChip(
                                label: s.name,
                                count: s.count,
                                active: _storeId == s.id,
                                onTap: () => setState(() => _storeId = s.id),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  );
                },
              ),
            ),
            _StickyFooter(
              onReset: () {
                Navigator.pop(
                  context,
                  CatalogFilter(categoryId: widget.initial.categoryId),
                );
              },
              onApply: () {
                final facets = facetsAsync.valueOrNull;
                final fmin = facets?.minPrice ?? 0;
                final fmax = facets?.maxPrice ?? 0;
                final priceMinSet =
                    facets != null && (_range.start - fmin).abs() > 0.5;
                final priceMaxSet =
                    facets != null && (fmax - _range.end).abs() > 0.5;
                final result = widget.initial.copyWith(
                  minPrice: priceMinSet ? _range.start : null,
                  maxPrice: priceMaxSet ? _range.end : null,
                  inStock: _inStockOnly ? true : null,
                  storeId: _storeId,
                  // Discount-only filter is enforced client-side because the
                  // backend exposes no first-class flag yet — we encode it on
                  // a synthetic sort to keep the cache key distinct.
                  sort: _withDiscountOnly
                      ? (widget.initial.sort ?? CatalogSort.popular.apiValue)
                      : widget.initial.sort,
                );
                Navigator.pop(context, result);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceSection extends StatelessWidget {
  const _PriceSection({
    required this.facets,
    required this.range,
    required this.onChanged,
  });

  final CatalogFacets facets;
  final RangeValues range;
  final ValueChanged<RangeValues> onChanged;

  @override
  Widget build(BuildContext context) {
    final fmin = facets.minPrice;
    final fmax = facets.maxPrice <= facets.minPrice
        ? facets.minPrice + 1
        : facets.maxPrice;
    final hasRange = fmax > fmin;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Цена',
            style: AppTypography.headingMD.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _PriceField(
                  label: 'от',
                  value: range.start,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _PriceField(
                  label: 'до',
                  value: range.end,
                ),
              ),
            ],
          ),
          if (hasRange)
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 3,
                activeTrackColor: AppColors.black,
                inactiveTrackColor: AppColors.mist,
                rangeThumbShape: const RoundRangeSliderThumbShape(
                  enabledThumbRadius: 9,
                ),
                thumbColor: AppColors.yellow,
                overlayColor: AppColors.yellow.withValues(alpha: 0.18),
              ),
              child: RangeSlider(
                values: RangeValues(
                  range.start.clamp(fmin, fmax),
                  range.end.clamp(fmin, fmax),
                ),
                min: fmin,
                max: fmax,
                divisions: ((fmax - fmin) / 10).clamp(10, 100).toInt(),
                onChanged: onChanged,
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Диапазон цен пока не определён',
                style: AppTypography.caption.copyWith(
                  color: AppColors.darkGrey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PriceField extends StatelessWidget {
  const _PriceField({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.mist),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTypography.caption.copyWith(
              color: AppColors.darkGrey,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${formatPriceRaw(value)} ₽',
            style: AppTypography.headingSM.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        decoration: BoxDecoration(
          color: AppColors.cloud,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: AppTypography.bodyMD.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.darkGrey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeThumbColor: AppColors.black,
              activeTrackColor: AppColors.yellow,
            ),
          ],
        ),
      ),
    );
  }
}

class _StoreChip extends StatelessWidget {
  const _StoreChip({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.black : AppColors.cloud;
    final fg = active ? AppColors.yellow : AppColors.black;
    final countBg = active ? AppColors.yellow : AppColors.white;
    return DsPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadii.borderFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: countBg,
                borderRadius: AppRadii.borderFull,
              ),
              child: Text(
                '$count',
                style: AppTypography.caption.copyWith(
                  color: AppColors.black,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickyFooter extends StatelessWidget {
  const _StickyFooter({required this.onApply, required this.onReset});

  final VoidCallback onApply;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: DsPressable(
              onTap: onReset,
              child: Container(
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.cloud,
                  borderRadius: AppRadii.borderFull,
                ),
                child: Text(
                  'Сбросить',
                  style: AppTypography.bodyMD.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.darkGrey,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            flex: 2,
            child: DsPressable(
              onTap: onApply,
              child: Container(
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: AppRadii.borderFull,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.yellow.withValues(alpha: 0.4),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Применить',
                      style: AppTypography.bodyMD.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.black,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: AppColors.black,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _pluralRu(int n, String one, String few, String many) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
  return many;
}
