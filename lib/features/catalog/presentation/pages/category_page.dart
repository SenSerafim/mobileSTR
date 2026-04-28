import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/data/offer_list_providers.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/category.dart';
import 'package:str_mobile/features/catalog/presentation/pages/masters_branch_page.dart';
import 'package:str_mobile/features/catalog/presentation/utils/category_visual.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/branch_empty_state.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_filter_chip_row.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/category_hero.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/fallback_city_banner.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/filter_sheet.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/helper_cta.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/offer_grid_card.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/sort_sheet.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/subcategory_tile.dart';
import 'package:str_mobile/shared/infinite_list/infinite_paged_list.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_skeleton.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Category page: hero + subcategories grid + infinite-scroll offers list with
/// price/stock/store filters and a sort selector. Filter state is local to the
/// page; the offers feed switches between [categoryOffersProvider] (no extra
/// filters) and [filteredOffersProvider] (full [CatalogFilter]).
class CategoryPage extends ConsumerWidget {
  const CategoryPage({required this.slug, super.key});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryAsync = ref.watch(categoryBySlugProvider(slug));
    final treeAsync = ref.watch(categoriesTreeProvider);

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: categoryAsync.when(
          loading: () => _Scaffold(
            slug: slug,
            category: null,
            tree: const [],
            body: const _LoadingBody(),
          ),
          error: (_, __) => _Scaffold(
            slug: slug,
            category: null,
            tree: const [],
            body: AppErrorView(
              message: 'Не удалось загрузить категорию',
              onRetry: () => ref.invalidate(categoryBySlugProvider(slug)),
            ),
          ),
          data: (category) {
            // Virtual masters branch: when the slug is `masters` and the
            // backend has no real category with that slug, render the
            // dedicated masters branch page. A real `masters` category in
            // future seed data wins automatically because `category != null`
            // skips this branch.
            if (category == null && slug == kMastersBranchSlug) {
              return const MastersBranchPage();
            }
            if (category == null) {
              return _Scaffold(
                slug: slug,
                category: null,
                tree: const [],
                body: AppErrorView(
                  message: 'Категория не найдена',
                  onRetry: () =>
                      ref.invalidate(categoryBySlugProvider(slug)),
                ),
              );
            }
            final roots = treeAsync.maybeWhen(
              data: (t) => t.where((c) => c.parentId == null).toList()
                ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
              orElse: () => const <Category>[],
            );
            return _CategoryContent(
              category: category,
              roots: roots,
              slug: slug,
            );
          },
        ),
      ),
    );
  }
}

class _Scaffold extends StatelessWidget {
  const _Scaffold({
    required this.slug,
    required this.category,
    required this.tree,
    required this.body,
  });

  final String slug;
  final Category? category;
  final List<Category> tree;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CatalogTopBar(
          title: category?.name ?? 'Категория',
          onBack: () => context.canPop()
              ? context.pop()
              : context.goNamed(AppRoutes.catalogName),
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          AppSkeleton(
            height: 168,
            borderRadius: BorderRadius.circular(28),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Row(
            children: [
              Expanded(child: AppSkeleton(height: 140)),
              SizedBox(width: AppSpacing.sm),
              Expanded(child: AppSkeleton(height: 140)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryContent extends ConsumerStatefulWidget {
  const _CategoryContent({
    required this.category,
    required this.roots,
    required this.slug,
  });

  final Category category;
  final List<Category> roots;
  final String slug;

  @override
  ConsumerState<_CategoryContent> createState() => _CategoryContentState();
}

class _CategoryContentState extends ConsumerState<_CategoryContent> {
  CatalogFilter _filter = const CatalogFilter();

  @override
  void initState() {
    super.initState();
    _filter = CatalogFilter(categoryId: widget.category.id);
  }

  @override
  void didUpdateWidget(covariant _CategoryContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category.id != widget.category.id) {
      _filter = CatalogFilter(categoryId: widget.category.id);
    }
  }

  bool get _hasExtras => _filter.hasActiveExtras;

  Future<void> _openFilters() async {
    final result = await showCatalogFilterSheet(
      context,
      initial: _filter,
    );
    if (result != null && mounted) setState(() => _filter = result);
  }

  Future<void> _openSort() async {
    final current = _filter.sort == null
        ? null
        : CatalogSort.values.firstWhere(
            (s) => s.apiValue == _filter.sort,
            orElse: () => CatalogSort.newest,
          );
    final picked = await showCatalogSortSheet(context, selected: current);
    if (!mounted) return;
    setState(() {
      _filter = _filter.copyWith(sort: picked?.apiValue);
    });
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final roots = widget.roots;
    final slug = widget.slug;
    final rootIndex = roots.indexWhere((c) => c.slug == slug).clamp(0, 3);
    final normalizedRootIndex = rootIndex == -1 ? 0 : rootIndex;
    final mode = categoryModeFromSlug(slug, category.name);
    final kicker = modeLabel(mode);
    final variant = heroVariantForMode(mode);
    final subcats = category.children;

    // Pick provider depending on whether the user has active extras. Using the
    // simple categoryOffersProvider when no filters are set keeps cache hot
    // when the user just browses.
    final useFiltered = _hasExtras;
    final state = useFiltered
        ? ref.watch(filteredOffersProvider(_filter))
        : ref.watch(categoryOffersProvider(category.id));
    final notifier = useFiltered
        ? ref.read(filteredOffersProvider(_filter).notifier)
        : ref.read(categoryOffersProvider(category.id).notifier);

    final totalLabel = state.items.isEmpty
        ? null
        : '${state.items.length}+ ${plural(state.items.length, "товар", "товара", "товаров")} · доставка 2–24 часа';

    // Branch-level empty state: when the user lands on a top-level branch
    // (materials/equipment/tools) and the city has no offers yet, show the
    // friendly «позвоните нам» card with the franchise phone instead of the
    // bland generic empty.
    final branchKind = branchKindFromSlug(slug);
    final branchEmptyAvailable = branchKind != null &&
        !useFiltered &&
        state.items.isEmpty &&
        !state.isLoadingFirst &&
        state.error == null;

    Widget listBody;
    if (state.isLoadingFirst) {
      listBody = const SliverPadding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        sliver: SliverToBoxAdapter(
          child: DsSkeletonGrid(childAspectRatio: 0.74),
        ),
      );
    } else if (branchEmptyAvailable) {
      listBody = SliverToBoxAdapter(
        child: BranchEmptyState(kind: branchKind),
      );
    } else {
      listBody = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        sliver: InfinitePagedSliver(
          state: state,
          onLoadMore: notifier.loadNext,
          onRetry: notifier.loadFirst,
          emptyTitle: useFiltered
              ? 'По вашим фильтрам ничего нет'
              : 'В этой категории пока нет товаров',
          emptyMessage: useFiltered
              ? 'Попробуйте сбросить фильтры или поменять цену.'
              : 'Категория «${category.name}» скоро пополнится',
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 0.62,
          ),
          itemBuilder: (_, offer, i) => DsMotion.fadeUp(
            delay: DsMotion.stagger(i, ms: 40),
            child: OfferGridCard(
              offer: offer,
              categorySlug: slug,
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(categoryBySlugProvider(slug))
          ..invalidate(categoryFacetsProvider(category.id));
        await notifier.refresh();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: CatalogTopBar(
              title: category.name,
              subtitle:
                  '${(normalizedRootIndex + 1).toString().padLeft(2, "0")} · $kicker',
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.goNamed(AppRoutes.catalogName),
              trailing: CatalogIconBtn(
                icon: Icons.search_rounded,
                onTap: () => context.pushNamed(AppRoutes.searchName),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                0,
              ),
              child: CategoryHero(
                name: category.name,
                kicker: kicker,
                number: (normalizedRootIndex + 1).toString().padLeft(2, '0'),
                variant: variant,
                svgAsset: categoryBrandIcon(slug, category.name),
                totalLabel: totalLabel,
                subcategoriesCount: subcats.length,
              ),
            ),
          ),
          if (state.fallback)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: FallbackCityBanner(),
              ),
            ),
          if (subcats.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: _CategoryFilterRow(
                  rootCategory: category,
                  subcategories: subcats,
                ),
              ),
            ),
          if (subcats.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: CatalogSectionHead(
                  title: 'Подкатегории',
                  count:
                      '${subcats.length} раздел${plural(subcats.length, "", "а", "ов")}',
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
              ),
              sliver: SliverGrid(
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 1,
                ),
                delegate: SliverChildBuilderDelegate(
                  childCount: subcats.length,
                  (_, i) {
                    final sc = subcats[i];
                    return DsMotion.fadeUp(
                      delay: DsMotion.stagger(i, ms: 40),
                      child: SubcategoryTile(
                        name: sc.name,
                        iconAsset: categoryBrandIcon(sc.slug, sc.name),
                        itemCount: sc.children.length,
                        variant: subVariantForIndex(i),
                        coverUrl: sc.coverUrl,
                        onTap: () =>
                            context.push(AppRoutes.catalogCategory(sc.slug)),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: CatalogSectionHead(
                title: subcats.isEmpty ? 'Все товары' : 'Популярное в разделе',
                count: state.items.isNotEmpty ? '${state.items.length}+' : null,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _FilterToolbar(
              filter: _filter,
              onFilterTap: _openFilters,
              onSortTap: _openSort,
              onResetTap: () => setState(
                () => _filter = CatalogFilter(categoryId: category.id),
              ),
            ),
          ),
          listBody,
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
                0,
              ),
              child: _CategoryCtaBlock(mode: mode),
            ),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: AppSpacing.xl),
          ),
        ],
      ),
    );
  }
}

/// Sticky toolbar above the offer grid: filter pill + sort pill. The reset
/// button only appears when extras are active to keep the bar minimal.
class _FilterToolbar extends StatelessWidget {
  const _FilterToolbar({
    required this.filter,
    required this.onFilterTap,
    required this.onSortTap,
    required this.onResetTap,
  });

  final CatalogFilter filter;
  final VoidCallback onFilterTap;
  final VoidCallback onSortTap;
  final VoidCallback onResetTap;

  String get _sortLabel {
    final sort = filter.sort;
    if (sort == null) return 'Сортировка';
    return CatalogSort.values
        .firstWhere(
          (s) => s.apiValue == sort,
          orElse: () => CatalogSort.newest,
        )
        .label;
  }

  int get _activeFilterCount {
    var n = 0;
    if (filter.minPrice != null || filter.maxPrice != null) n++;
    if (filter.inStock ?? false) n++;
    if (filter.storeId != null && filter.storeId!.isNotEmpty) n++;
    return n;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: _ToolbarPill(
              icon: Icons.tune_rounded,
              label: _activeFilterCount == 0
                  ? 'Фильтры'
                  : 'Фильтры · $_activeFilterCount',
              active: _activeFilterCount > 0,
              onTap: onFilterTap,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: _ToolbarPill(
              icon: Icons.swap_vert_rounded,
              label: _sortLabel,
              active: filter.sort != null,
              onTap: onSortTap,
            ),
          ),
          if (filter.hasActiveExtras) ...[
            const SizedBox(width: AppSpacing.xs),
            DsPressable(
              onTap: onResetTap,
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.cloud,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.darkGrey,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToolbarPill extends StatelessWidget {
  const _ToolbarPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.black : AppColors.cloud;
    final fg = active ? AppColors.yellow : AppColors.black;
    return DsPressable(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTypography.bodySM.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w800,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryFilterRow extends StatelessWidget {
  const _CategoryFilterRow({
    required this.rootCategory,
    required this.subcategories,
  });

  final Category rootCategory;
  final List<Category> subcategories;

  @override
  Widget build(BuildContext context) {
    final items = <CatalogFilterChipItem>[
      CatalogFilterChipItem(
        id: rootCategory.id,
        label: 'Все ${subcategories.length}',
      ),
      for (final sc in subcategories)
        CatalogFilterChipItem(id: sc.id, label: sc.name),
    ];
    return CatalogFilterChipRow(
      items: items,
      activeId: rootCategory.id,
      onTap: (id) {
        if (id == rootCategory.id) return;
        final sc = subcategories.firstWhere((c) => c.id == id);
        context.push(AppRoutes.catalogCategory(sc.slug));
      },
    );
  }
}

class _CategoryCtaBlock extends StatelessWidget {
  const _CategoryCtaBlock({required this.mode});

  final CategoryMode mode;

  ({String title, String subtitle}) get _copy {
    switch (mode) {
      case CategoryMode.purchase:
        return (
          title: 'Не знаете, что взять?',
          subtitle: 'Подберём список и привезём за 2 часа',
        );
      case CategoryMode.rentalTools:
        return (
          title: 'Бесплатная доставка',
          subtitle: 'При заказе инструмента от 2 суток',
        );
      case CategoryMode.rentalEquipment:
        return (
          title: 'Нужен оператор?',
          subtitle: 'Пришлём машину со специалистом на смену',
        );
      case CategoryMode.service:
        return (
          title: 'Мастер в пути за 30 мин',
          subtitle: 'В пределах МКАД, без выходных',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _copy;
    return HelperCta(
      title: c.title,
      subtitle: c.subtitle,
    );
  }
}
