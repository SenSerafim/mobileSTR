import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/theme/app_colors.dart';
import 'package:str_mobile/core/theme/app_spacing.dart';
import 'package:str_mobile/core/theme/app_typography.dart';
import 'package:str_mobile/core/widgets/app_scaffold.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/data/root_providers.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_active_order_section.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_banner_carousel.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_catalog_tiles.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_franchise_contacts.dart';
import 'package:str_mobile/features/home/presentation/widgets/home_top_bar.dart';
import 'package:str_mobile/features/notifications/notifications_feature.dart';
import 'package:str_mobile/shared/widgets/brand/ds_pressable.dart';

/// Home page (rev 4 — minimalist).
///
/// Vertical rhythm (top → bottom):
///   1. Top bar (logo + city + search + bell)
///   2. Hero carousel — yellow signature plaque + remote hero-slides
///   3. Active order plate (or empty-state plate)
///   4. 2 × 2 catalog grid (Стройматериалы / Аренда / Мастера / Инструмент)
///   5. Franchise contacts plate (phone + chat CTA)
///
/// The legacy 4 service quick-tiles (Электрик / Сантехник / …) were
/// dropped — same intent already lives in the catalog tiles below
/// (Мастера) and inside the request-create flow, so duplicating them
/// at the top added scroll fatigue without adding navigation value.
class HomeFeaturePage extends ConsumerWidget {
  const HomeFeaturePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    // Watch city id so the top bar's city label and any city-scoped
    // section rebuild whenever the user picks a different city.
    // Reading `prefs.cityName` alone is not reactive.
    ref.watch(selectedCityIdProvider);
    final cityName = prefs.cityName ?? 'Выбрать город';
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;

    return AppScaffold(
      body: RefreshIndicator(
        color: AppColors.black,
        backgroundColor: AppColors.yellow,
        onRefresh: () async {
          ref
            ..invalidate(bannersProvider)
            ..invalidate(activeRequestProvider)
            ..invalidate(categoriesTreeProvider)
            ..invalidate(catalogMastersRailProvider)
            ..invalidate(cityContactsProvider);
          await Future<void>.delayed(const Duration(milliseconds: 450));
        },
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          children: [
            SafeArea(
              bottom: false,
              child: HomeTopBar(
                cityName: cityName,
                hasUnread: unread > 0,
                onLogoTap: () => context.pushNamed(AppRoutes.profileName),
                onCityTap: () => context.pushNamed(AppRoutes.cityPickerName),
                onSearchTap: () => context.pushNamed(AppRoutes.searchName),
                onNotificationsTap: () =>
                    context.pushNamed(AppRoutes.notificationsName),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            const HomeBannerCarousel(),
            const SizedBox(height: AppSpacing.md),
            const HomeActiveOrderSection(),
            _HomeSectionHead(
              title: 'Каталог',
              actionLabel: 'Всё',
              onAction: () => context.goNamed(AppRoutes.catalogName),
            ),
            const HomeCatalogTiles(),
            const SizedBox(height: AppSpacing.lg),
            const HomeFranchiseContactsCard(),
            const SizedBox(height: AppSpacing.xl2),
          ],
        ),
      ),
    );
  }
}

/// Mockup `home-section-head`: bold title on the left, terse "Всё →"
/// link on the right. Acts as both a section divider and the visual
/// bridge between the active-order plate and the catalog grid, so we
/// don't need a tall empty spacer there.
class _HomeSectionHead extends StatelessWidget {
  const _HomeSectionHead({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Headline collapses against the active-order plate (top) and
      // sits flush with the tile content (bottom). Tile inner padding
      // already provides the visual breath under the heading text.
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: AppTypography.headingMD.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.black,
              letterSpacing: -0.3,
            ),
          ),
          DsPressable(
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    actionLabel,
                    style: AppTypography.caption.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.darkGrey,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: AppColors.darkGrey,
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
