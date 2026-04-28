import 'package:flutter/foundation.dart';

/// Mirrors `OfferEntity` from `services/catalog-service/src/entities/offer.entity.ts`.
///
/// Two response shapes are accepted:
/// - list / search: `{ id, productName, productSku, price, priceOld, unit, stock,
///   categoryId, characteristics, thumbnailUrl }` (fields denormalised onto offer).
/// - detail: `{ id, product: { name, sku, description }, images: [{ url }], ... }`
///   (product nested, full `images` array).
@immutable
class CatalogOffer {
  const CatalogOffer({
    required this.id,
    required this.productId,
    required this.name,
    required this.sku,
    required this.price,
    required this.unit,
    required this.minOrder,
    required this.stock,
    required this.status,
    this.categoryId,
    this.priceOld,
    this.description,
    this.images = const [],
    this.characteristics = const {},
    this.createdAt,
  });

  factory CatalogOffer.fromJson(Map<String, dynamic> json) {
    double parseDec(Object? v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0;
      return 0;
    }

    DateTime? parseDate(Object? v) {
      if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
      return null;
    }

    final imagesRaw = json['images'];
    final parsedImages = imagesRaw is List
        ? imagesRaw
            .map((m) {
              if (m is Map<String, dynamic>) return m['url'] as String?;
              if (m is String) return m;
              return null;
            })
            .whereType<String>()
            .toList()
        : <String>[];

    if (parsedImages.isEmpty) {
      final thumb = json['thumbnailUrl'] as String?;
      if (thumb != null && thumb.isNotEmpty) parsedImages.add(thumb);
    }

    final product = json['product'];
    final productMap = product is Map<String, dynamic> ? product : null;

    final rawCharacteristics =
        json['characteristics'] ?? productMap?['characteristics'];
    final characteristics = rawCharacteristics is Map<String, dynamic>
        ? Map<String, dynamic>.from(rawCharacteristics)
        : <String, dynamic>{};

    return CatalogOffer(
      id: json['id'] as String,
      productId: (json['productId'] ?? json['product_id'] ?? '') as String,
      name: (json['productName'] ??
              json['name'] ??
              productMap?['name'] ??
              '')
          as String,
      sku: (json['productSku'] ??
              json['sku'] ??
              productMap?['sku'] ??
              '')
          as String,
      categoryId: (json['categoryId'] ?? productMap?['categoryId']) as String?,
      price: parseDec(json['price']),
      priceOld: json['priceOld'] != null ? parseDec(json['priceOld']) : null,
      unit: (json['unit'] as String?) ?? 'шт',
      minOrder: (json['minOrder'] as num?)?.toInt() ?? 1,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? 'active',
      description:
          (json['description'] ?? productMap?['description']) as String?,
      images: parsedImages,
      characteristics: characteristics,
      createdAt: parseDate(json['createdAt'] ?? json['created_at']),
    );
  }

  final String id;
  final String productId;
  final String name;
  final String sku;
  final String? categoryId;
  final double price;
  final double? priceOld;
  final String unit;
  final int minOrder;
  final int stock;
  final String status;
  final String? description;
  final List<String> images;

  /// Free-form JSONB from backend (`Record<string, any>`). Rendered as a
  /// `label: value` table in offer detail.
  final Map<String, dynamic> characteristics;

  /// Offer creation timestamp. Drives the NEW badge for fresh listings.
  final DateTime? createdAt;

  bool get inStock => stock > 0;
  bool get hasDiscount => priceOld != null && priceOld! > price;

  /// Treat offers younger than 30 days as new.
  bool get isNewArrival {
    if (createdAt == null) return false;
    return DateTime.now().difference(createdAt!).inDays < 30;
  }
}

/// Sort options exposed to the UI. The string values match what the backend
/// expects on `/catalog/offers?sort=...`.
enum CatalogSort {
  newest('newest', 'Сначала новые'),
  priceAsc('price_asc', 'Сначала дешевле'),
  priceDesc('price_desc', 'Сначала дороже'),
  popular('popular', 'По популярности');

  const CatalogSort(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

/// Optional filter passed to `/catalog/offers`. Mirrors backend query DTO.
@immutable
class CatalogFilter {
  const CatalogFilter({
    this.categoryId,
    this.minPrice,
    this.maxPrice,
    this.inStock,
    this.sort,
    this.search,
    this.storeId,
  });

  final String? categoryId;
  final double? minPrice;
  final double? maxPrice;
  final bool? inStock;
  final String? sort;
  final String? search;
  final String? storeId;

  Map<String, dynamic> toQuery() => {
        if (categoryId != null) 'categoryId': categoryId,
        if (minPrice != null) 'minPrice': minPrice,
        if (maxPrice != null) 'maxPrice': maxPrice,
        if (inStock != null) 'inStock': inStock,
        if (sort != null) 'sort': sort,
        if (search != null && search!.isNotEmpty) 'search': search,
        if (storeId != null && storeId!.isNotEmpty) 'storeId': storeId,
      };

  CatalogFilter copyWith({
    Object? categoryId = _sentinel,
    Object? minPrice = _sentinel,
    Object? maxPrice = _sentinel,
    Object? inStock = _sentinel,
    Object? sort = _sentinel,
    Object? search = _sentinel,
    Object? storeId = _sentinel,
  }) {
    return CatalogFilter(
      categoryId: identical(categoryId, _sentinel)
          ? this.categoryId
          : categoryId as String?,
      minPrice: identical(minPrice, _sentinel)
          ? this.minPrice
          : minPrice as double?,
      maxPrice: identical(maxPrice, _sentinel)
          ? this.maxPrice
          : maxPrice as double?,
      inStock: identical(inStock, _sentinel) ? this.inStock : inStock as bool?,
      sort: identical(sort, _sentinel) ? this.sort : sort as String?,
      search: identical(search, _sentinel) ? this.search : search as String?,
      storeId: identical(storeId, _sentinel) ? this.storeId : storeId as String?,
    );
  }

  /// Stable cache key used by `categoryOffersProvider.family`. Encodes every
  /// filter bit so two filter combos resolve to two distinct providers.
  String toCacheKey() {
    final parts = <String>[
      categoryId ?? '',
      minPrice?.toStringAsFixed(2) ?? '',
      maxPrice?.toStringAsFixed(2) ?? '',
      inStock?.toString() ?? '',
      sort ?? '',
      storeId ?? '',
      (search ?? '').trim(),
    ];
    return parts.join('|');
  }

  /// Whether any filter beyond the category itself is active. Used to label
  /// the filter pill on category pages.
  bool get hasActiveExtras =>
      minPrice != null ||
      maxPrice != null ||
      inStock != null ||
      sort != null ||
      (storeId != null && storeId!.isNotEmpty);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CatalogFilter && toCacheKey() == other.toCacheKey();

  @override
  int get hashCode => toCacheKey().hashCode;

  static const _sentinel = Object();
}
