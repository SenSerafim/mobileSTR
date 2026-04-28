import 'package:flutter/foundation.dart';

/// Aggregates returned by `GET /catalog/facets` for the filter sheet.
/// Mirrors the JSON shape produced by `facets.controller.ts`.
@immutable
class CatalogFacets {
  const CatalogFacets({
    required this.minPrice,
    required this.maxPrice,
    required this.inStockCount,
    required this.totalCount,
    this.stores = const [],
  });

  factory CatalogFacets.fromJson(Map<String, dynamic> json) {
    double parseDec(Object? v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    final pr = json['priceRange'];
    double min = 0;
    double max = 0;
    if (pr is Map<String, dynamic>) {
      min = parseDec(pr['min']);
      max = parseDec(pr['max']);
    }

    final storesRaw = json['stores'];
    final stores = storesRaw is List
        ? storesRaw
            .whereType<Map<String, dynamic>>()
            .map(StoreFacet.fromJson)
            .toList()
        : <StoreFacet>[];

    return CatalogFacets(
      minPrice: min,
      maxPrice: max,
      inStockCount: (json['inStockCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      stores: stores,
    );
  }

  final double minPrice;
  final double maxPrice;
  final int inStockCount;
  final int totalCount;
  final List<StoreFacet> stores;

  bool get isEmpty => totalCount == 0 || maxPrice <= 0;
}

@immutable
class StoreFacet {
  const StoreFacet({
    required this.id,
    required this.name,
    required this.count,
  });

  factory StoreFacet.fromJson(Map<String, dynamic> json) => StoreFacet(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Магазин',
        count: (json['count'] as num?)?.toInt() ??
            (json['cnt'] as num?)?.toInt() ??
            0,
      );

  final String id;
  final String name;
  final int count;
}
