import 'package:flutter/foundation.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/shared/domain/pagination.dart';

typedef PageLoader<T> = Future<Pagination<T>> Function(int page, int limit);

@immutable
class PaginatorState<T> {
  const PaginatorState({
    this.items = const [],
    this.page = 0,
    this.hasMore = true,
    this.loading = false,
    this.error,
  });

  final List<T> items;
  final int page;
  final bool hasMore;
  final bool loading;
  final Object? error;

  PaginatorState<T> copyWith({
    List<T>? items,
    int? page,
    bool? hasMore,
    bool? loading,
    Object? error,
    bool clearError = false,
  }) {
    return PaginatorState<T>(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Thin paginator helper to keep feature Notifiers terse. Stateless by itself
/// — callers keep the [PaginatorState] in their own notifier.
class Paginator<T> {
  Paginator({required this.loader, required this.config});

  final PageLoader<T> loader;
  final AppConfig config;

  Future<PaginatorState<T>> loadFirst() async {
    try {
      final res = await loader(1, config.defaultPageSize);
      return PaginatorState<T>(
        items: res.data,
        page: res.meta.page,
        hasMore: res.meta.hasMore,
      );
    } catch (e) {
      return PaginatorState<T>(error: e, hasMore: false);
    }
  }

  Future<PaginatorState<T>> loadMore(PaginatorState<T> current) async {
    if (current.loading || !current.hasMore) return current;
    final next = current.copyWith(loading: true, clearError: true);
    try {
      final res = await loader(current.page + 1, config.defaultPageSize);
      return next.copyWith(
        items: [...current.items, ...res.data],
        page: res.meta.page,
        hasMore: res.meta.hasMore,
        loading: false,
      );
    } catch (e) {
      return next.copyWith(loading: false, error: e);
    }
  }

  Future<PaginatorState<T>> refresh() => loadFirst();
}
