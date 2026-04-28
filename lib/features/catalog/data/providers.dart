import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/features/catalog/data/datasources/catalog_remote_datasource.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_facets.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_suggest.dart';
import 'package:str_mobile/features/catalog/domain/entities/category.dart';

final catalogRemoteDatasourceProvider = Provider<CatalogRemoteDatasource>(
  (ref) => CatalogRemoteDatasource(ref.watch(dioProvider)),
);

/// Long-lived tree of categories (Redis-cached for ~10 min on backend in
/// city-scope, ~1h in admin-scope). The mobile app always uses the **public**
/// city-scoped variant — subcategories without active offers in the user's
/// city are hidden. As soon as the backend wires offers to a subcategory's
/// id, the tile appears here automatically; nothing on the client needs to
/// change.
///
/// Kept alive so tapping between catalog tabs doesn't refetch.
final categoriesTreeProvider = FutureProvider<List<Category>>((ref) {
  ref.keepAlive();
  return ref.watch(catalogRemoteDatasourceProvider).categories();
});

/// Load a single offer by id (used by detail page). Family key = offer id.
final offerByIdProvider =
    FutureProvider.family<CatalogOffer?, String>((ref, id) {
  return ref.watch(catalogRemoteDatasourceProvider).offerById(id);
});

/// Single category by slug, for category page (hero + subcategories).
///
/// Resolution order:
///   1. Walk the public city-scoped [categoriesTreeProvider] — `children`
///      come from there pre-filtered by the backend (occupied subcategories
///      only). This is the source of truth for what the user can browse.
///   2. Fall back to `GET /catalog/categories/:slug` when the slug isn't in
///      the public tree (e.g. partner-private subcategory in another city).
///      That endpoint returns the row without `children`, but the page can
///      still render the hero + offers list.
///
/// Why we don't use `?scope=admin`: it would surface subcategories with no
/// offers in the city as empty plates — at best confusing, at worst broken
/// (taps lead to «пусто, позвоните»). The truthful answer is «no products in
/// this leaf yet» which is exactly what the public tree already encodes.
final categoryBySlugProvider =
    FutureProvider.family<Category?, String>((ref, slug) async {
  final tree = await ref.watch(categoriesTreeProvider.future);
  Category? walk(List<Category> nodes) {
    for (final c in nodes) {
      if (c.slug == slug) return c;
      final r = walk(c.children);
      if (r != null) return r;
    }
    return null;
  }

  final fromTree = walk(tree);
  if (fromTree != null) return fromTree;
  return ref.watch(catalogRemoteDatasourceProvider).categoryBySlug(slug);
});

/// Filter facets for a given category (or the whole catalog when the family
/// key is empty). Drives the price-range slider, in-stock toggle and the
/// store list inside the filter sheet. Backend caches for ~5 minutes.
final categoryFacetsProvider =
    FutureProvider.family<CatalogFacets, String>((ref, categoryId) async {
  return ref
      .watch(catalogRemoteDatasourceProvider)
      .facets(categoryId: categoryId.isEmpty ? null : categoryId);
});

/// Live autocomplete for the search page. Family key is the trimmed query.
/// Empty/short queries return an empty `CatalogSuggest` without hitting the
/// network.
final catalogSuggestProvider =
    FutureProvider.autoDispose.family<CatalogSuggest, String>((ref, q) async {
  return ref.watch(catalogRemoteDatasourceProvider).suggest(q);
});

/// Up to 6 related offers shown on the offer detail screen rail. Family key is
/// the source offer id.
final relatedOffersProvider =
    FutureProvider.family<List<CatalogOffer>, String>((ref, id) async {
  return ref.watch(catalogRemoteDatasourceProvider).related(id);
});
