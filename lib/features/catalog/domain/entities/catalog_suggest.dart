import 'package:flutter/foundation.dart';

/// Result of `GET /catalog/suggest?q=...` — up to 5 product hits + 3 category
/// hits. Used by the search page for live autocomplete dropdowns.
@immutable
class CatalogSuggest {
  const CatalogSuggest({
    this.products = const [],
    this.categories = const [],
  });

  factory CatalogSuggest.fromJson(Map<String, dynamic> json) {
    final productsRaw = json['products'];
    final categoriesRaw = json['categories'];
    return CatalogSuggest(
      products: productsRaw is List
          ? productsRaw
              .whereType<Map<String, dynamic>>()
              .map(SuggestProduct.fromJson)
              .toList()
          : const [],
      categories: categoriesRaw is List
          ? categoriesRaw
              .whereType<Map<String, dynamic>>()
              .map(SuggestCategory.fromJson)
              .toList()
          : const [],
    );
  }

  final List<SuggestProduct> products;
  final List<SuggestCategory> categories;

  bool get isEmpty => products.isEmpty && categories.isEmpty;
}

@immutable
class SuggestProduct {
  const SuggestProduct({
    required this.offerId,
    required this.productId,
    required this.name,
    required this.sku,
    required this.price,
  });

  factory SuggestProduct.fromJson(Map<String, dynamic> json) {
    double parseDec(Object? v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    return SuggestProduct(
      offerId: (json['offerId'] as String?) ?? '',
      productId: (json['productId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      sku: (json['sku'] as String?) ?? '',
      price: parseDec(json['price']),
    );
  }

  final String offerId;
  final String productId;
  final String name;
  final String sku;
  final double price;
}

@immutable
class SuggestCategory {
  const SuggestCategory({
    required this.id,
    required this.name,
    required this.slug,
  });

  factory SuggestCategory.fromJson(Map<String, dynamic> json) =>
      SuggestCategory(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        slug: (json['slug'] as String?) ?? '',
      );

  final String id;
  final String name;
  final String slug;
}
