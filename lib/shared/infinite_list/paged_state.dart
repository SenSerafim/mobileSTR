import 'package:flutter/foundation.dart';

import 'package:str_mobile/shared/domain/pagination.dart';

/// Immutable snapshot of a paged list. Used by `AsyncPaginatedNotifier`. UI
/// rebuilds when a new [PagedState] is emitted.
@immutable
class PagedState<T> {
  const PagedState({
    required this.items,
    required this.page,
    required this.hasMore,
    this.isLoadingFirst = false,
    this.isLoadingMore = false,
    this.error,
    this.fallback = false,
  });

  factory PagedState.empty() => PagedState<T>(
        items: const [],
        page: 0,
        hasMore: true,
        isLoadingFirst: true,
      );

  final List<T> items;
  final int page;
  final bool hasMore;
  final bool isLoadingFirst;
  final bool isLoadingMore;

  /// Last error from `loadFirst` / `loadNext`. Cleared on next successful load.
  final Object? error;

  /// Backend `fallback: true` flag propagated from [Pagination.fromJson].
  final bool fallback;

  bool get isEmpty => items.isEmpty && !isLoadingFirst;

  PagedState<T> copyWith({
    List<T>? items,
    int? page,
    bool? hasMore,
    bool? isLoadingFirst,
    bool? isLoadingMore,
    Object? error,
    bool? fallback,
    bool clearError = false,
  }) {
    return PagedState<T>(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoadingFirst: isLoadingFirst ?? this.isLoadingFirst,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      fallback: fallback ?? this.fallback,
    );
  }
}
