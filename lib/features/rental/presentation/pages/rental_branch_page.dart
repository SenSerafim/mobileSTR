import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/motion/ds_motion.dart';
import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/theme/app_radii.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/catalog_top_bar.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/category_hero.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/section_head.dart';
import 'package:str_mobile/features/rental/presentation/widgets/rental_type_tile.dart';
import 'package:str_mobile/features/rental/rental_feature.dart';
import 'package:str_mobile/features/requests/presentation/widgets/auto_match_cta.dart';
import 'package:str_mobile/shared/widgets/app_skeleton.dart';
import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Unified rental hub — shows tiles for tools and heavy equipment in two
/// sections, plus an auto-match CTA above for the «I don't know what I need»
/// case. Replaces the old direct-to-form entries (`/rentals/equipment`,
/// `/rentals/tools`) with a single landing page that mirrors the masters
/// branch UX (browse → tap a tile → form opens with type locked).
class RentalBranchPage extends ConsumerWidget {
  const RentalBranchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = resolveRentalTypes(
      ref,
      slugKeywords: const ['instrument', 'tool', 'инструм'],
    );
    final equipment = resolveRentalTypes(
      ref,
      slugKeywords: const [
        'spectekhnika',
        'equipment',
        'спецтех',
        'техник',
      ],
    );
    final loading = tools.isEmpty && equipment.isEmpty;

    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: CatalogTopBar(
                title: 'Аренда',
                subtitle: 'ИНСТРУМЕНТ И ТЕХНИКА',
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.goNamed(AppRoutes.catalogName),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  0,
                ),
                child: CategoryHero(
                  name: 'Аренда',
                  kicker: 'инструмент и техника',
                  number: '02',
                  variant: DsCatVariant.dark,
                  svgAsset: BrandIcons.drill,
                  totalLabel: 'Доставка включена · оператор для техники',
                  subcategoriesCount: 0,
                ),
              ),
            ),
            // Auto-match CTA for «describe the task, dispatcher picks the
            // tool/equipment» — opens the rental general form.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  0,
                ),
                child: AutoMatchCta(
                  titleOverride: 'Опишите задачу — подберём инструмент',
                  subtitleOverride:
                      'Привезём свободный комплект — обычно в течение часа',
                  onTap: () => context.pushNamed(AppRoutes.rentalGeneralName),
                ),
              ),
            ),
            if (loading)
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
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
              )
            else ...[
              if (tools.isNotEmpty) ..._section(context, 'Инструмент', tools),
              if (equipment.isNotEmpty)
                ..._section(
                  context,
                  'Спецтехника',
                  equipment,
                  paletteOffset: tools.length,
                ),
            ],
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.xl),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<RentalTypeOption> items, {
    int paletteOffset = 0,
  }) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: CatalogSectionHead(
            title: title,
            count: items.isNotEmpty ? '${items.length}' : null,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1,
          ),
          delegate: SliverChildBuilderDelegate(
            childCount: items.length,
            (_, i) {
              final opt = items[i];
              return DsMotion.fadeUp(
                delay: DsMotion.stagger(i, ms: 40),
                child: RentalTypeTile(
                  name: opt.label,
                  eyebrow: title.toUpperCase(),
                  icon: opt.icon ?? iconForRentalCategory('', opt.label),
                  paletteIndex: i + paletteOffset,
                  onTap: () => context.pushNamed(
                    AppRoutes.rentalTypeName,
                    pathParameters: {
                      'type': Uri.encodeComponent(opt.value),
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ];
  }
}
