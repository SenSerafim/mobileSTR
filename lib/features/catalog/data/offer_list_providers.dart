import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/shared/infinite_list/async_paginated_notifier.dart';
import 'package:str_mobile/shared/infinite_list/paged_state.dart';

/// Paginated offers feed for a given category id. Uses
/// [AsyncPaginatedNotifier] so the UI gets infinite scroll, fallback flag,
/// error state and dedup out of the box.
///
/// Family key is the category UUID. Pass `null` (encoded as empty string) to
/// list offers across all categories (unfiltered root feed).
final categoryOffersProvider = StateNotifierProvider.autoDispose
    .family<AsyncPaginatedNotifier<CatalogOffer>, PagedState<CatalogOffer>,
        String>(
  (ref, categoryId) {
    final ds = ref.watch(catalogRemoteDatasourceProvider);
    final notifier = AsyncPaginatedNotifier<CatalogOffer>(
      limit: 20,
      getId: (o) => o.id,
      fetch: (page, limit) => ds.offers(
        page: page,
        limit: limit,
        filter: CatalogFilter(
          categoryId: categoryId.isEmpty ? null : categoryId,
        ),
      ),
    );
    // Kick off the first load when the notifier is first listened to.
    Future.microtask(notifier.loadFirst);
    return notifier;
  },
);

/// Paginated offers feed driven by a full [CatalogFilter] — used by the filter
/// sheet to apply price range / stock / sort / store on top of the active
/// category. Family key is the entire filter (its `==` is structural via
/// `toCacheKey`).
final filteredOffersProvider = StateNotifierProvider.autoDispose
    .family<AsyncPaginatedNotifier<CatalogOffer>, PagedState<CatalogOffer>,
        CatalogFilter>(
  (ref, filter) {
    final ds = ref.watch(catalogRemoteDatasourceProvider);
    final notifier = AsyncPaginatedNotifier<CatalogOffer>(
      limit: 20,
      getId: (o) => o.id,
      fetch: (page, limit) => ds.offers(
        page: page,
        limit: limit,
        filter: filter,
      ),
    );
    Future.microtask(notifier.loadFirst);
    return notifier;
  },
);

/// Paginated search results. Family key is the query string + optional
/// categoryId (joined with `|`). Recreated on every distinct search.
final searchOffersProvider = StateNotifierProvider.autoDispose
    .family<AsyncPaginatedNotifier<CatalogOffer>, PagedState<CatalogOffer>,
        String>(
  (ref, key) {
    final parts = key.split('|');
    final q = parts.isNotEmpty ? parts[0] : '';
    final categoryId = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null;
    final ds = ref.watch(catalogRemoteDatasourceProvider);
    final notifier = AsyncPaginatedNotifier<CatalogOffer>(
      limit: 20,
      getId: (o) => o.id,
      fetch: (page, limit) => ds.search(
        q: q,
        page: page,
        limit: limit,
        categoryId: categoryId,
      ),
    );
    if (q.trim().length >= 2) {
      Future.microtask(notifier.loadFirst);
    }
    return notifier;
  },
);
