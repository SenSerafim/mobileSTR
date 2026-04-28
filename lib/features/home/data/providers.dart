import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/features/catalog/catalog_feature.dart';
import 'package:str_mobile/features/geo/geo_feature.dart';
import 'package:str_mobile/features/home/data/datasources/content_remote_datasource.dart';
import 'package:str_mobile/features/home/domain/entities/category_preview.dart';
import 'package:str_mobile/features/home/domain/entities/home_banner.dart';
import 'package:str_mobile/features/home/domain/entities/home_public_review.dart';
import 'package:str_mobile/features/home/domain/entities/home_story.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/features/requests/requests_feature.dart';

// ═══════════════════════════════════════════════════════════════════
// CONTENT (admin-authored) — banners, stories, public reviews.
// ═══════════════════════════════════════════════════════════════════

/// Banners are city-scoped: the franchise-service returns banners
/// authored by the city's lead franchisee when one is configured, and
/// falls back to superadmin banners otherwise. The provider re-fetches
/// automatically whenever the user picks a different city.
///
/// Why URL resolution: the admin panel (Next.js web) saves
/// `imageUrl` as a web-relative path like
/// `/brand/illustrations-3d/cones_blocks.png` — these are static
/// assets served by the same nginx that fronts the API. The mobile
/// `CachedNetworkImage` can't fetch a path-only URL; we prepend the
/// API origin (baseUrl minus the trailing `/api/v1`) so the image
/// resolves to e.g. `https://dev.doctorstroy.ru/brand/...`.
final bannersProvider = FutureProvider<List<HomeBanner>>((ref) async {
  ref.keepAlive();
  final cityId = ref.watch(selectedCityIdProvider);
  final raw =
      await ref.watch(contentRemoteDatasourceProvider).banners(cityId: cityId);
  final origin = _apiOrigin(ref.watch(appConfigProvider).baseUrl);
  return raw
      .map((b) => b.copyWith(imageUrl: _absolutize(b.imageUrl, origin)))
      .toList();
});

/// Strips the trailing `/api/v1` (or any `/api/vN`) from the API
/// `baseUrl` to recover the bare origin used for static assets.
String _apiOrigin(String baseUrl) =>
    baseUrl.replaceFirst(RegExp(r'/api/v\d+/?$'), '');

/// Promotes web-relative or protocol-relative URLs to absolute against
/// [origin]. Already-absolute (`http(s)://...`) URLs and empty values
/// are returned untouched.
String _absolutize(String url, String origin) {
  if (url.isEmpty) return url;
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  if (url.startsWith('//')) return 'https:$url';
  if (url.startsWith('/')) return '$origin$url';
  return url;
}

final storiesProvider = FutureProvider<List<HomeStory>>((ref) {
  ref.keepAlive();
  return ref.watch(contentRemoteDatasourceProvider).stories();
});

/// City franchise contacts (phone, address, hours, social) used by the
/// home page's "контакты франчайзи" plate. City-scoped: re-fetches
/// whenever the user picks a different city. `null` when no city has
/// been selected yet — the widget collapses gracefully in that case.
final cityContactsProvider = FutureProvider<CityContacts?>((ref) async {
  final cityId = ref.watch(selectedCityIdProvider);
  if (cityId == null || cityId.isEmpty) return null;
  return ref.watch(geoRemoteDatasourceProvider).cityContacts(cityId);
});

/// Flattened category list sourced from the catalog tree — kept for feature
/// parity with the old home screen (not actively used in the redesign, but
/// other surfaces may consume it).
final categoriesPreviewProvider =
    FutureProvider<List<CategoryPreview>>((ref) async {
  ref.keepAlive();
  final tree = await ref.watch(categoriesTreeProvider.future);
  return tree
      .map((c) => CategoryPreview(id: c.id, name: c.name, slug: c.slug))
      .toList();
});

// ═══════════════════════════════════════════════════════════════════
// ACTIVE ORDER — first non-terminal request for the current user.
// ═══════════════════════════════════════════════════════════════════

/// Resolves the most recent open request the user has. `null` when there is
/// no active work and the section should hide entirely.
final activeRequestProvider = FutureProvider<ServiceRequest?>((ref) async {
  final ds = ref.watch(requestsRemoteDatasourceProvider);
  final page = await ds.myRequests(page: 1, limit: 10);
  for (final r in page.data) {
    if (r.isActive) return r;
  }
  return null;
});

// ═══════════════════════════════════════════════════════════════════
// CATEGORY SLUG MATCHING — find canonical categories for the 4 rails.
// ═══════════════════════════════════════════════════════════════════

/// Walks the category tree (including nested children) and returns the first
/// node whose slug or name contains any of [needles] (case-insensitive).
Category? _findCategory(List<Category> tree, List<String> needles) {
  bool matches(Category c) {
    final slug = c.slug.toLowerCase();
    final name = c.name.toLowerCase();
    for (final n in needles) {
      if (slug.contains(n) || name.contains(n)) return true;
    }
    return false;
  }

  for (final c in tree) {
    if (matches(c)) return c;
    for (final child in c.children) {
      if (matches(child)) return child;
    }
  }
  return null;
}

final materialsCategoryProvider = FutureProvider<Category?>((ref) async {
  final tree = await ref.watch(categoriesTreeProvider.future);
  return _findCategory(tree, const ['stroymaterial', 'stroy', 'материал']);
});

final toolsCategoryProvider = FutureProvider<Category?>((ref) async {
  final tree = await ref.watch(categoriesTreeProvider.future);
  return _findCategory(tree, const ['instrument', 'tool', 'инструм']);
});

final equipmentCategoryProvider = FutureProvider<Category?>((ref) async {
  final tree = await ref.watch(categoriesTreeProvider.future);
  return _findCategory(
    tree,
    const ['spectekhnika', 'equipment', 'спецтех', 'аренд'],
  );
});

// ═══════════════════════════════════════════════════════════════════
// CAROUSEL PROVIDERS — first page of offers/masters per rail.
// ═══════════════════════════════════════════════════════════════════

const _carouselLimit = 10;

Future<List<CatalogOffer>> _fetchOffersForCategory(
  Ref ref,
  Category? cat,
) async {
  if (cat == null) return const [];
  final ds = ref.watch(catalogRemoteDatasourceProvider);
  final page = await ds.offers(
    page: 1,
    limit: _carouselLimit,
    filter: CatalogFilter(categoryId: cat.id),
  );
  return page.data;
}

final homeMaterialsCarouselProvider =
    FutureProvider<List<CatalogOffer>>((ref) async {
  final cat = await ref.watch(materialsCategoryProvider.future);
  return _fetchOffersForCategory(ref, cat);
});

final homeToolsCarouselProvider =
    FutureProvider<List<CatalogOffer>>((ref) async {
  final cat = await ref.watch(toolsCategoryProvider.future);
  return _fetchOffersForCategory(ref, cat);
});

final homeEquipmentCarouselProvider =
    FutureProvider<List<CatalogOffer>>((ref) async {
  final cat = await ref.watch(equipmentCategoryProvider.future);
  return _fetchOffersForCategory(ref, cat);
});

/// First page of masters, unsorted (backend orders by rating desc already).
/// Used by the upper "Мастера" rail on the home screen.
final homeMastersCarouselProvider =
    FutureProvider<List<MasterSummary>>((ref) async {
  final ds = ref.watch(mastersRemoteDatasourceProvider);
  final page = await ds.list(page: 1, limit: _carouselLimit);
  return page.data;
});

/// Same data as [homeMastersCarouselProvider] but client-sorted by rating
/// descending. Powers the "Топ мастеров недели" rail in the footer area.
final homeTopMastersProvider =
    FutureProvider<List<MasterSummary>>((ref) async {
  final masters = [...await ref.watch(homeMastersCarouselProvider.future)]
    ..sort((a, b) => b.rating.compareTo(a.rating));
  return masters.take(10).toList();
});

// ═══════════════════════════════════════════════════════════════════
// PUBLIC REVIEWS — social-proof carousel.
// ═══════════════════════════════════════════════════════════════════

final publicReviewsCarouselProvider =
    FutureProvider<List<HomePublicReview>>((ref) async {
  ref.keepAlive();
  return ref.watch(contentRemoteDatasourceProvider).publicReviews();
});
