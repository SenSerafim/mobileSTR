import 'package:flutter/foundation.dart';

/// Mirror of `libs/common/src/dto/pagination.dto.ts`:
/// `{ data: T[], meta: { page, limit, total, totalPages } }`
@immutable
class PageMeta {
  const PageMeta({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
  });

  factory PageMeta.fromJson(Map<String, dynamic> json) => PageMeta(
        page: (json['page'] as num?)?.toInt() ?? 1,
        limit: (json['limit'] as num?)?.toInt() ?? 20,
        total: (json['total'] as num?)?.toInt() ?? 0,
        totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
      );

  final int page;
  final int limit;
  final int total;
  final int totalPages;

  Map<String, dynamic> toJson() => {
        'page': page,
        'limit': limit,
        'total': total,
        'totalPages': totalPages,
      };

  bool get hasMore => page < totalPages;
}

@immutable
class Pagination<T> {
  const Pagination({
    required this.data,
    required this.meta,
    this.fallback = false,
  });

  /// Catalog offers endpoint (and potentially others) may include a top-level
  /// `fallback: true` flag meaning the backend served data from a fallback
  /// franchise (by default Krasnodar) because the selected city has none. UI
  /// should surface this so the user can switch city.
  factory Pagination.fromJson(
    Map<String, dynamic> json,
    T Function(Object? item) fromJsonT,
  ) {
    final rawList = json['data'] as List<dynamic>? ?? const [];
    final rawMeta = json['meta'];
    final items = rawList.map(fromJsonT).toList();
    final meta = rawMeta is Map<String, dynamic>
        ? PageMeta.fromJson(rawMeta)
        : PageMeta(
            page: 1,
            limit: items.length,
            total: items.length,
            totalPages: items.isEmpty ? 0 : 1,
          );
    final fallback = json['fallback'] == true;
    return Pagination(data: items, meta: meta, fallback: fallback);
  }

  final List<T> data;
  final PageMeta meta;
  final bool fallback;
}
