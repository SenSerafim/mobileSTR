import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/data/branch_providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/presentation/utils/plural.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/branch_empty_state.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/category_hero.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/master_grid_card.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/specialization_tile.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/features/requests/presentation/widgets/auto_match_cta.dart';
import 'package:str_mobile/shared/infinite_list/infinite_paged_list.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Standalone page for a single master specialization. Reached via
/// `/specializations/:name` (URL-encoded). Renders:
///   - top bar with the specialization name + back button to masters branch,
///   - hero card with the spec icon and a master-count badge,
///   - infinite-scroll grid of [MasterGridCard] for that spec,
///   - friendly empty state with the franchise phone and a «Стать мастером»
///     CTA when the city has no masters with this spec.
class MastersBySpecializationPage extends ConsumerWidget {
  const MastersBySpecializationPage({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mastersBranchPagedProvider(name));
    final notifier = ref.read(mastersBranchPagedProvider(name).notifier);

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: notifier.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: CatalogTopBar(
                  title: name,
                  subtitle: 'СПЕЦИАЛИЗАЦИЯ · МАСТЕРА',
                  onBack: () => context.canPop()
                      ? context.pop()
                      : context.goNamed(AppRoutes.catalogName),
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
                    name: name,
                    kicker: 'мастера',
                    number: '03',
                    variant: DsCatVariant.warm,
                    svgAsset: iconForSpecialization(name),
                    totalLabel: state.items.isEmpty
                        ? null
                        : '${state.items.length}+ ${plural(state.items.length, "мастер", "мастера", "мастеров")} в городе',
                    subcategoriesCount: 0,
                  ),
                ),
              ),
              // Auto-match CTA for users who don't want to scroll the master
              // grid — opens the create-general flow with this spec locked
              // so the backend dispatcher picks a matching master.
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    0,
                  ),
                  child: AutoMatchCta(specialization: name),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: CatalogSectionHead(
                    title: 'Все мастера',
                    count: state.items.isNotEmpty
                        ? '${state.items.length}+'
                        : null,
                  ),
                ),
              ),
              if (state.items.isEmpty &&
                  !state.isLoadingFirst &&
                  state.error == null)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: BranchEmptyState(kind: BranchKind.masters),
                )
              else
                SliverPadding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  sliver: InfinitePagedSliver<MasterSummary>(
                    state: state,
                    onLoadMore: notifier.loadNext,
                    onRetry: notifier.loadFirst,
                    emptyTitle: 'Мастера по этой специализации не найдены',
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 0.62,
                    ),
                    itemBuilder: (_, master, i) => DsMotion.fadeUp(
                      delay: DsMotion.stagger(i, ms: 40),
                      child: MasterGridCard(master: master),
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
