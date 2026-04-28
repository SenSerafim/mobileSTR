import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/data/branch_providers.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/data/root_providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/branch_tiles_grid.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/offer_grid_card.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/shared/infinite_list/infinite_paged_list.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Root `/catalog` page. New layout (top→bottom):
///   sticky top bar → search bar (read-only, taps → `/search`) →
///   `BranchTilesGrid` (4 direction tiles, same as home) →
///   «Сейчас покупают» section header →
///   infinite-scroll grid of offers (mixedOffersProvider).
///
/// City-change invalidation is handled centrally by
/// `cityChangeInvalidatorProvider` (mounted in `StrApp`). Watching
/// [selectedCityIdProvider] here makes the page rebuild when the user picks
/// a different city; the providers it depends on are already invalidated.
class CatalogRootPage extends ConsumerWidget {
  const CatalogRootPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cityId = ref.watch(selectedCityIdProvider);
    if (cityId == null || cityId.isEmpty) {
      return _NoCityState(
        onPickCity: () => context.pushNamed(AppRoutes.cityPickerName),
      );
    }
    return const _CatalogRootContent();
  }
}

class _CatalogRootContent extends ConsumerWidget {
  const _CatalogRootContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mixedOffersProvider);
    final notifier = ref.read(mixedOffersProvider.notifier);

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(categoriesTreeProvider)
              ..invalidate(catalogMastersRailProvider);
            await notifier.refresh();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: CatalogTopBar(
                  title: 'Каталог',
                  subtitle: 'Товары, мастера и аренда',
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoutes.homeName),
                  trailing: CatalogIconBtn(
                    icon: Icons.favorite_border_rounded,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Избранное скоро откроется'),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: DsSearchBar(
                    hint: 'Найти товар, мастера или услугу',
                    readOnly: true,
                    showFilter: false,
                    onTap: () => context.pushNamed(AppRoutes.searchName),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: CatalogEyebrow(
                    eyebrow: '4 НАПРАВЛЕНИЯ',
                    title: 'Что нужно сегодня?',
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: BranchTilesGrid(
                  onTap: (kind, slug) {
                    // Rental branches land on the unified hub
                    // ([rentalBranchPath]) — that page resolves both tools
                    // and equipment categories from the catalog tree and
                    // adds the auto-match CTA. Materials/masters stick to
                    // the catalog category route.
                    if (kind == BranchKind.equipment ||
                        kind == BranchKind.tools) {
                      context.push(AppRoutes.rentalBranchPath);
                      return;
                    }
                    if (slug != null && slug.isNotEmpty) {
                      context.push(AppRoutes.catalogCategory(slug));
                      return;
                    }
                    // Tree still loading or root absent: for masters we
                    // can still navigate (virtual slug is constant).
                    if (kind == BranchKind.masters) {
                      context.push(
                        AppRoutes.catalogCategory(kMastersBranchSlug),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Каталог ещё загружается, повторите попытку'),
                        ),
                      );
                    }
                  },
                ),
              ),
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xl,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: CatalogSectionHead(title: 'Сейчас покупают'),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: InfinitePagedSliver<CatalogOffer>(
                  state: state,
                  onLoadMore: notifier.loadNext,
                  onRetry: notifier.loadFirst,
                  emptyTitle: 'Свежих предложений пока нет',
                  emptyMessage:
                      'Загляните позже — каталог пополняется каждый день',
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
                      categorySlug: 'catalog',
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown on `/catalog` when the user hasn't picked a city yet. Tapping the
/// CTA routes to the standard city picker; the global city-change listener
/// invalidates everything and the normal catalog renders next frame.
class _NoCityState extends StatelessWidget {
  const _NoCityState({required this.onPickCity});

  final VoidCallback onPickCity;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const DsMascot(emotion: DsMascotEmotion.neutral, size: 96),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Выберите город',
                  textAlign: TextAlign.center,
                  style: AppTypography.displayLG.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Покажем мастеров и товары, которые доступны именно у вас',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySM.copyWith(
                    color: AppColors.darkGrey,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                DsPrimaryButton(
                  label: 'Выбрать город',
                  onPressed: onPickCity,
                  trailingIcon: Icons.arrow_forward_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
