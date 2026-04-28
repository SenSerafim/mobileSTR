import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/features/branding/presentation/providers/branding_provider.dart';
import 'package:str_mobile/features/catalog/data/branch_providers.dart';
import 'package:str_mobile/features/catalog/data/offer_list_providers.dart';
import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/data/root_providers.dart';
import 'package:str_mobile/features/catalog/data/search_providers.dart';
import 'package:str_mobile/features/home/data/providers.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';

/// App-wide listener that invalidates every city-scoped Riverpod provider
/// whenever the user picks a new city.
///
/// Why this exists: `dioProvider` injects an `X-City-Id` header on public
/// GETs from the live `CurrentCityProvider`. The header is correct on
/// the next request — but our cached provider state is not. Without a
/// central reset the user would keep seeing the previous city's catalog,
/// banners and master rails until they pull-to-refresh (or relaunch the
/// app). This provider closes that gap.
///
/// Mount it once at the top of the widget tree — see `StrApp`. The
/// provider itself only does `ref.listen`, so it doesn't trigger
/// rebuilds; reading it from any `Consumer` keeps it alive.
///
/// Coverage rule: every public-GET provider whose response varies by
/// `X-City-Id` MUST be listed here. When you add such a provider,
/// extend this file in the same commit. Family providers can be passed
/// to `ref.invalidate` directly to clear every keyed instance at once.
final cityChangeInvalidatorProvider = Provider<void>((ref) {
  ref.listen<String?>(selectedCityIdProvider, (prev, next) {
    if (prev == next) return;
    // The dio HTTP cache (`HiveCacheStore`) keys responses by the
    // `X-City-Id` header — see `cache_interceptor.dart:_key`. Stale
    // entries from an earlier session can be served silently for up
    // to `AppConfig.cacheTtl` (10 min) because `CacheInterceptor` sits
    // *before* `LoggingInterceptor` and short-circuits with
    // `handler.resolve` on hit, so we don't even see the request in
    // the network log. Without this flush, returning to a previously
    // visited city re-uses whatever was cached then — including the
    // empty-array races that caused "catalog stays empty after
    // restart, even after switching cities" in the field. Fire-and-
    // forget; clearing two Hive boxes is cheap.
    ref.read(cacheStoreProvider).clear();
    ref
      // Per-city branding (logos, copy, contact phone, theme accent).
      ..invalidate(brandingProvider)
      // Catalog: tree + paginated offers/search + entity-by-id detail.
      ..invalidate(categoriesTreeProvider)
      ..invalidate(categoryBySlugProvider)
      ..invalidate(offerByIdProvider)
      ..invalidate(mixedOffersProvider)
      ..invalidate(catalogMastersRailProvider)
      ..invalidate(categoryOffersProvider)
      ..invalidate(searchOffersProvider)
      ..invalidate(searchMastersProvider)
      // Public masters: list / by-id / portfolio / review feed.
      ..invalidate(masterByIdProvider)
      ..invalidate(masterPortfolioProvider)
      ..invalidate(masterPublicReviewsProvider)
      // Home: admin-authored content + every catalog carousel +
      // city-scoped franchise contacts plate.
      ..invalidate(bannersProvider)
      ..invalidate(storiesProvider)
      ..invalidate(cityContactsProvider)
      ..invalidate(homeMaterialsCarouselProvider)
      ..invalidate(homeMastersCarouselProvider)
      ..invalidate(homeToolsCarouselProvider)
      ..invalidate(homeEquipmentCarouselProvider)
      ..invalidate(homeTopMastersProvider)
      ..invalidate(publicReviewsCarouselProvider);
    // User-scoped data (active request, profile, chat, notifications,
    // cart) is keyed by JWT `sub`, not by city — leave it alone.
  });
});
