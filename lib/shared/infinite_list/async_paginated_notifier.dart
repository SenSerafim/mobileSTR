import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/shared/domain/pagination.dart';
import 'package:str_mobile/shared/infinite_list/paged_state.dart';

/// Signature for a paginated fetcher. Implementations hit the REST endpoint
/// and return a [Pagination] — notifier handles accumulation / dedupe.
typedef PageFetcher<T> = Future<Pagination<T>> Function(int page, int limit);

/// Reusable reactive controller for infinite-scroll lists.
///
/// Use it by creating a `StateNotifierProvider.autoDispose` that returns an
/// `AsyncPaginatedNotifier<T>` bound to a specific `PageFetcher`. The
/// notifier then exposes `loadFirst`, `loadNext`, `refresh` which mutate
/// [PagedState] — the UI layer renders items / skeletons / error-retry based
/// on that state.
///
/// Dedup strategy: if [getId] is provided, duplicate items (same id across
/// pages) are dropped on append. Otherwise items are appended as-is.
class AsyncPaginatedNotifier<T> extends StateNotifier<PagedState<T>> {
  AsyncPaginatedNotifier({
    required PageFetcher<T> fetch,
    this.limit = 20,
    this.getId,
  })  : _fetch = fetch,
        super(PagedState<T>.empty());

  final PageFetcher<T> _fetch;
  final int limit;
  final String Function(T item)? getId;

  /// Load first page (or refresh on error). Resets items.
  Future<void> loadFirst() async {
    if (!mounted) return;
    state = state.copyWith(
      isLoadingFirst: true,
      clearError: true,
    );
    try {
      final result = await _fetch(1, limit);
      if (!mounted) return;
      state = PagedState<T>(
        items: result.data,
        page: result.meta.page,
        hasMore: result.meta.hasMore,
        isLoadingFirst: false,
        fallback: result.fallback,
      );
    } catch (e, st) {
      if (!mounted) return;
      state = state.copyWith(
        isLoadingFirst: false,
        hasMore: false,
        error: e,
      );
      if (kDebugMode) {
        debugPrint('AsyncPaginatedNotifier loadFirst error: $e\n$st');
      }
    }
  }

  /// Append the next page. No-op if already loading, no more pages, or error
  /// present on current state.
  Future<void> loadNext() async {
    if (!mounted) return;
    if (state.isLoadingMore || state.isLoadingFirst || !state.hasMore) return;
    if (state.error != null) return;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final nextPage = state.page + 1;
      final result = await _fetch(nextPage, limit);
      if (!mounted) return;
      final merged = _mergeDedup(state.items, result.data);
      state = state.copyWith(
        items: merged,
        page: result.meta.page,
        hasMore: result.meta.hasMore,
        isLoadingMore: false,
        fallback: result.fallback,
      );
    } catch (e, st) {
      if (!mounted) return;
      state = state.copyWith(
        isLoadingMore: false,
        error: e,
      );
      if (kDebugMode) {
        debugPrint('AsyncPaginatedNotifier loadNext error: $e\n$st');
      }
    }
  }

  /// Pull-to-refresh: reload page 1 but preserve current items until new data
  /// arrives (unlike [loadFirst] which clears the list and shows skeleton).
  Future<void> refresh() async {
    if (!mounted) return;
    try {
      final result = await _fetch(1, limit);
      if (!mounted) return;
      state = PagedState<T>(
        items: result.data,
        page: result.meta.page,
        hasMore: result.meta.hasMore,
        fallback: result.fallback,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(error: e);
    }
  }

  /// Clear error so UI can retry loadNext after transient failure.
  void clearError() {
    if (!mounted) return;
    if (state.error == null) return;
    state = state.copyWith(clearError: true);
  }

  List<T> _mergeDedup(List<T> current, List<T> incoming) {
    if (getId == null) return [...current, ...incoming];
    final seen = {for (final it in current) getId!(it)};
    final merged = [...current];
    for (final it in incoming) {
      if (seen.add(getId!(it))) merged.add(it);
    }
    return merged;
  }
}
