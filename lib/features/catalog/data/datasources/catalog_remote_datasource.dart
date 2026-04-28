import 'package:dio/dio.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_facets.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_offer.dart';
import 'package:str_mobile/features/catalog/domain/entities/catalog_suggest.dart';
import 'package:str_mobile/features/catalog/domain/entities/category.dart';
import 'package:str_mobile/shared/domain/pagination.dart';

/// Thin adapter over catalog-service public REST endpoints:
/// - `GET /catalog/categories` → tree
/// - `GET /catalog/categories/:slug` → single
/// - `GET /catalog/offers` → paginated list (fallback flag)
/// - `GET /catalog/offers/:id` → single offer with images + characteristics
/// - `GET /catalog/offers/:id/related` → 6 similar offers in the same category
/// - `GET /catalog/search` → paginated search
/// - `GET /catalog/suggest` → autocomplete (≤5 products, ≤3 categories)
/// - `GET /catalog/facets` → filter aggregates (price range, stock, stores)
class CatalogRemoteDatasource {
  CatalogRemoteDatasource(this._dio);
  final Dio _dio;

  Future<List<Category>> categories({String? scope}) async {
    final res = await _dio.get<dynamic>(
      CatalogEndpoints.categories,
      queryParameters: scope == null ? null : {'scope': scope},
    );
    final data = res.data;
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(Category.fromJson)
        .toList();
  }

  Future<Category?> categoryBySlug(String slug) async {
    final res =
        await _dio.get<dynamic>(CatalogEndpoints.categoryBySlug(slug));
    final data = res.data;
    if (data is Map<String, dynamic>) return Category.fromJson(data);
    return null;
  }

  Future<Pagination<CatalogOffer>> offers({
    required int page,
    required int limit,
    CatalogFilter filter = const CatalogFilter(),
  }) async {
    final res = await _dio.get<dynamic>(
      CatalogEndpoints.offers,
      queryParameters: {
        'page': page,
        'limit': limit,
        ...filter.toQuery(),
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => CatalogOffer.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  Future<CatalogOffer?> offerById(String id) async {
    final res = await _dio.get<dynamic>(CatalogEndpoints.offerById(id));
    final data = res.data;
    if (data is Map<String, dynamic>) return CatalogOffer.fromJson(data);
    return null;
  }

  Future<Pagination<CatalogOffer>> search({
    required String q,
    required int page,
    required int limit,
    String? categoryId,
  }) async {
    final res = await _dio.get<dynamic>(
      CatalogEndpoints.search,
      queryParameters: {
        'q': q,
        'page': page,
        'limit': limit,
        if (categoryId != null) 'categoryId': categoryId,
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      return Pagination.fromJson(
        data,
        (raw) => CatalogOffer.fromJson(raw! as Map<String, dynamic>),
      );
    }
    return Pagination(
      data: const [],
      meta: PageMeta(page: 1, limit: limit, total: 0, totalPages: 0),
    );
  }

  /// Live autocomplete. Returns empty result for queries shorter than 2 chars
  /// (the backend short-circuits early; we still gate it on the client to skip
  /// the network round-trip).
  Future<CatalogSuggest> suggest(String q) async {
    final query = q.trim();
    if (query.length < 2) return const CatalogSuggest();
    final res = await _dio.get<dynamic>(
      CatalogEndpoints.suggest,
      queryParameters: {'q': query},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) return CatalogSuggest.fromJson(data);
    return const CatalogSuggest();
  }

  /// Aggregates for the filter panel — price range, in-stock count, store
  /// counts. Backend caches the result for 5 minutes per (city, category, q).
  Future<CatalogFacets> facets({String? categoryId, String? search}) async {
    final res = await _dio.get<dynamic>(
      CatalogEndpoints.facets,
      queryParameters: {
        if (categoryId != null && categoryId.isNotEmpty)
          'categoryId': categoryId,
        if (search != null && search.isNotEmpty) 'search': search,
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) return CatalogFacets.fromJson(data);
    return const CatalogFacets(
      minPrice: 0,
      maxPrice: 0,
      inStockCount: 0,
      totalCount: 0,
    );
  }

  /// Up to 6 offers in the same category, ordered by minimum price. Drives the
  /// "Похожие товары" rail on the offer detail screen.
  Future<List<CatalogOffer>> related(String offerId) async {
    final res = await _dio.get<dynamic>(CatalogEndpoints.offerRelated(offerId));
    final data = res.data;
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(CatalogOffer.fromJson)
          .toList();
    }
    return const [];
  }
}
