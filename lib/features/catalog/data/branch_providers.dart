import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/features/catalog/data/providers.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_branch.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/master_specialization.dart';
import 'package:str_mobile/features/masters/masters_feature.dart';
import 'package:str_mobile/shared/infinite_list/async_paginated_notifier.dart';
import 'package:str_mobile/shared/infinite_list/paged_state.dart';

/// Mixed catalog feed shown under the 4 direction tiles on `/catalog` root.
/// Returns popular in-stock offers across the whole city without category
/// filter. Pagination is handled by [AsyncPaginatedNotifier] — the UI just
/// renders an `InfinitePagedSliver` on top of the resulting state.
final mixedOffersProvider = StateNotifierProvider.autoDispose<
    AsyncPaginatedNotifier<CatalogOffer>, PagedState<CatalogOffer>>(
  (ref) {
    final ds = ref.watch(catalogRemoteDatasourceProvider);
    final notifier = AsyncPaginatedNotifier<CatalogOffer>(
      limit: 20,
      getId: (o) => o.id,
      fetch: (page, limit) => ds.offers(
        page: page,
        limit: limit,
        filter: const CatalogFilter(sort: 'popular', inStock: true),
      ),
    );
    Future.microtask(notifier.loadFirst);
    return notifier;
  },
);

/// Paged feed of masters for the `/catalog/masters` branch. Family key is
/// the active specialization (`null` = «все мастера»). When the user picks
/// a different specialization tile/chip, Riverpod creates a fresh notifier
/// — autoDispose collects the previous one.
final mastersBranchPagedProvider = StateNotifierProvider.autoDispose
    .family<AsyncPaginatedNotifier<MasterSummary>,
        PagedState<MasterSummary>, String?>(
  (ref, specialization) {
    final ds = ref.watch(mastersRemoteDatasourceProvider);
    final notifier = AsyncPaginatedNotifier<MasterSummary>(
      limit: 20,
      getId: (m) => m.id,
      fetch: (page, limit) => ds.list(
        page: page,
        limit: limit,
        specialization: specialization,
      ),
    );
    Future.microtask(notifier.loadFirst);
    return notifier;
  },
);

/// Server-driven specializations for the masters branch page. Pulls the
/// first up-to-100 active masters in the current city and aggregates
/// `master.specializations[]` into `(name → count)` pairs sorted by count
/// descending. Empty when the city has no active masters at all — the UI
/// falls back to `BranchEmptyState` in that case.
///
/// This is a temporary client-side aggregator. Once the backend exposes
/// `/users/masters/specializations?cityId=...`, swap the implementation
/// without touching the call site.
final mastersSpecializationsProvider =
    FutureProvider<List<MasterSpecialization>>((ref) async {
  final ds = ref.watch(mastersRemoteDatasourceProvider);
  final page = await ds.list(page: 1, limit: 100);
  final counts = <String, int>{};
  for (final m in page.data) {
    for (final raw in m.specializations) {
      final s = raw.trim();
      if (s.isEmpty) continue;
      counts.update(s, (v) => v + 1, ifAbsent: () => 1);
    }
  }
  final entries = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      if (byCount != 0) return byCount;
      return a.key.compareTo(b.key);
    });
  return entries
      .map((e) => MasterSpecialization(name: e.key, count: e.value))
      .toList();
});

/// Resolves the branch a slug belongs to using the categories tree. Falls
/// back to the keyword-based heuristic in [branchKindFromSlug] when the tree
/// is empty / loading.
final branchKindBySlugProvider =
    Provider.family<BranchKind?, String>((ref, slug) {
  final treeAsync = ref.watch(categoriesTreeProvider);
  final tree = treeAsync.valueOrNull ?? const [];
  // If the slug exactly matches a real root category — derive the kind from
  // that root's slug/name. Otherwise check the virtual `masters` slug + the
  // string heuristic.
  for (final c in tree) {
    if (c.parentId == null && c.slug == slug) {
      return branchKindFromSlug(c.slug);
    }
  }
  return branchKindFromSlug(slug);
});
