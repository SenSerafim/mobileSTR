import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:str_mobile/core/router/app_routes.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/presentation/widgets/branch_tiles_grid.dart';

/// Home-page facade over [BranchTilesGrid]. Routes the four tile taps to
/// `/catalog/:slug` (using slugs resolved by the grid itself), with a
/// fallback to the catalog root when the categories tree is still loading.
class HomeCatalogTiles extends ConsumerWidget {
  const HomeCatalogTiles({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BranchTilesGrid(
      onTap: (kind, slug) {
        if (slug != null && slug.isNotEmpty) {
          context.go(AppRoutes.catalogCategory(slug));
          return;
        }
        // Slug not yet resolved (tree loading) — fall back to catalog root,
        // user can re-tap once it's loaded. Materials/equipment/tools fall
        // here when the seed root is missing in the city scope.
        if (kind == BranchKind.masters) {
          context.go(AppRoutes.catalogCategory(kMastersBranchSlug));
        } else {
          context.goNamed(AppRoutes.catalogName);
        }
      },
    );
  }
}
