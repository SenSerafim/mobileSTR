import 'dart:math' as math;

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
import 'package:str_mobile/features/catalog/data/branch_providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/domain/entities/master_specialization.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/branch_empty_state.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/category_hero.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/master_grid_card.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/specialization_tile.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/features/requests/presentation/widgets/auto_match_cta.dart';
import 'package:str_mobile/shared/infinite_list/async_paginated_notifier.dart';
import 'package:str_mobile/shared/infinite_list/paged_state.dart';
import 'package:str_mobile/shared/widgets/app_error_view.dart';
import 'package:str_mobile/shared/widgets/app_skeleton.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Catalog branch page for `/catalog/masters` (virtual slug). Layout mirrors
/// `CategoryPage` for UX consistency:
///   - top bar
///   - hero (warm gradient, kicker «услуга»)
///   - server-driven specialization grid via [mastersSpecializationsProvider]
///   - tap on a spec → push `/specializations/:name` (separate filtered page)
///   - bottom: «Активные мастера» — random sample from the city pool, never
///     filtered (the deep filter view lives on its own page).
///
/// Specializations are **not hardcoded**. They come from active masters in
/// the city, deduplicated and sorted by frequency. Empty city → friendly
/// [BranchEmptyState] with phone + «Стать мастером».
class MastersBranchPage extends ConsumerWidget {
  const MastersBranchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final specsAsync = ref.watch(mastersSpecializationsProvider);
    final activeMasters = ref.watch(mastersBranchPagedProvider(null));
    final activeNotifier = ref.read(mastersBranchPagedProvider(null).notifier);

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(mastersSpecializationsProvider);
            await activeNotifier.refresh();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: CatalogTopBar(
                  title: 'Мастера',
                  subtitle: '03 · УСЛУГА',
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
                    name: 'Мастера на час\nи по графику',
                    kicker: 'услуга',
                    number: '03',
                    variant: DsCatVariant.warm,
                    svgAsset: 'assets/brand/icons/ui/icon_lightning.svg',
                    totalLabel: _heroLabel(activeMasters.items.length,
                        specsAsync.valueOrNull?.length),
                    subcategoriesCount: specsAsync.valueOrNull?.length ?? 0,
                  ),
                ),
              ),
              ..._buildSpecializationsSection(context, specsAsync),
              ..._buildActiveMastersSection(
                  context, activeMasters, activeNotifier),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        ),
      ),
    );
  }

  String? _heroLabel(int mastersCount, int? specCount) {
    if (mastersCount == 0) return null;
    final masters =
        '$mastersCount+ ${plural(mastersCount, "мастер", "мастера", "мастеров")}';
    if (specCount == null || specCount == 0) return masters;
    return '$masters · $specCount ${plural(specCount, "специальность", "специальности", "специальностей")}';
  }

  List<Widget> _buildSpecializationsSection(
    BuildContext context,
    AsyncValue<List<MasterSpecialization>> specsAsync,
  ) {
    return [
      // Auto-match CTA — entry point into the «describe a task, dispatcher
      // picks a master» flow for users who don't want to scroll the spec
      // grid. Sits above the grid header so it's the first thing the user
      // sees when they land here.
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: AutoMatchCta(),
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
          child: CatalogSectionHead(title: 'Выберите специализацию'),
        ),
      ),
      specsAsync.when(
        loading: () => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1,
            ),
            delegate: SliverChildBuilderDelegate(
              childCount: 6,
              (_, __) => AspectRatio(
                aspectRatio: 1,
                child: AppSkeleton(
                  borderRadius: BorderRadius.circular(AppRadii.lg),
                ),
              ),
            ),
          ),
        ),
        error: (_, __) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: AppErrorView(
              message: 'Не удалось загрузить специализации',
              onRetry: () {},
            ),
          ),
        ),
        data: (specs) {
          if (specs.isEmpty) {
            return const SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md,
              ),
              sliver: SliverToBoxAdapter(
                child: _NoSpecsHint(),
              ),
            );
          }
          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1,
              ),
              delegate: SliverChildBuilderDelegate(
                childCount: specs.length,
                (_, i) {
                  final s = specs[i];
                  return DsMotion.fadeUp(
                    delay: DsMotion.stagger(i, ms: 40),
                    child: SpecializationTile(
                      name: s.name,
                      count: s.count,
                      paletteIndex: i,
                      onTap: () => context.pushNamed(
                        AppRoutes.specializationName,
                        pathParameters: {
                          'name': Uri.encodeComponent(s.name),
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _buildActiveMastersSection(
    BuildContext context,
    PagedState<MasterSummary> state,
    AsyncPaginatedNotifier<MasterSummary> activeNotifier,
  ) {
    final all = state.items;
    if (state.isLoadingFirst) {
      return [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: CatalogSectionHead(title: 'Активные мастера'),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio: 0.62,
            ),
            delegate: SliverChildBuilderDelegate(
              childCount: 4,
              (_, __) => AppSkeleton(
                borderRadius: BorderRadius.circular(AppRadii.lg),
              ),
            ),
          ),
        ),
      ];
    }
    if (all.isEmpty) {
      // Empty city: the spec section already showed the hint, but if the
      // whole pool is empty we still want the friendly phone CTA below.
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: AppSpacing.lg),
            child: BranchEmptyState(kind: BranchKind.masters),
          ),
        ),
      ];
    }
    // Random sample (up to 6) — fresh order on every rebuild keeps the
    // section feeling alive without backing it with a real provider.
    final sample = _randomSample(all, 6);
    return [
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: CatalogSectionHead(title: 'Активные мастера в городе'),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 0.62,
          ),
          delegate: SliverChildBuilderDelegate(
            childCount: sample.length,
            (_, i) => DsMotion.fadeUp(
              delay: DsMotion.stagger(i, ms: 40),
              child: MasterGridCard(master: sample[i]),
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          child: _BecomeMasterCta(),
        ),
      ),
    ];
  }

  List<MasterSummary> _randomSample(List<MasterSummary> all, int n) {
    if (all.length <= n) return List.of(all);
    final copy = List<MasterSummary>.of(all)..shuffle(math.Random());
    return copy.take(n).toList();
  }
}

class _NoSpecsHint extends StatelessWidget {
  const _NoSpecsHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cloud,
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: AppColors.darkGrey,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Специализации появятся, как только в городе подключатся мастера.',
              style: AppTypography.bodySM.copyWith(
                color: AppColors.darkGrey,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BecomeMasterCta extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DsPressable(
      onTap: () => context.pushNamed(AppRoutes.becomeMasterName),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.black,
          borderRadius: BorderRadius.circular(AppRadii.lg),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.yellow,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.person_add_alt_rounded,
                size: 20,
                color: AppColors.black,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Хотите получать заказы?',
                    style: AppTypography.bodySM.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppColors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Зарегистрируйтесь как мастер — мы пришлём заявки',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: AppColors.yellow,
            ),
          ],
        ),
      ),
    );
  }
}
