import 'dart:async';

import 'package:dio/dio.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/network/connectivity/connectivity_service.dart';

/// Caches GET responses for whitelisted public prefixes. TTL:
/// - [ConfigEndpoints.branding] → `AppConfig.brandingCacheTtl`
/// - others → `AppConfig.cacheTtl`
///
/// On offline, returns stale cached value if available.
class CacheInterceptor extends Interceptor {
  CacheInterceptor({
    required CacheStore store,
    required AppConfig config,
    required ConnectivityService connectivity,
  })  : _store = store,
        _config = config,
        _connectivity = connectivity;

  final CacheStore _store;
  final AppConfig _config;
  final ConnectivityService _connectivity;

  static const Set<String> _cacheablePrefixes = {
    '/catalog',
    '/content/public',
    '/config/branding',
  };

  bool _cacheable(RequestOptions opts) {
    if (opts.method.toUpperCase() != 'GET') return false;
    return _cacheablePrefixes.any(opts.path.startsWith);
  }

  Duration _ttlFor(RequestOptions opts) {
    if (opts.path.startsWith(ConfigEndpoints.branding)) {
      return _config.brandingCacheTtl;
    }
    return _config.cacheTtl;
  }

  String _key(RequestOptions opts) {
    final sortedQuery = Map.fromEntries(
      opts.queryParameters.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key)),
    );
    final city = opts.headers['X-City-Id'] ?? '';
    return '${opts.method}|${opts.path}|$sortedQuery|$city';
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_cacheable(options)) {
      handler.next(options);
      return;
    }
    final entry = await _store.get(_key(options));
    if (entry == null) {
      handler.next(options);
      return;
    }
    final ttl = _ttlFor(options);
    final online = await _connectivity.isOnline();
    if (entry.isFresh(ttl) || !online) {
      handler.resolve(
        Response<dynamic>(
          requestOptions: options,
          data: entry.value,
          statusCode: 200,
          extra: const {'from_cache': true},
        ),
      );
      return;
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (_cacheable(response.requestOptions) &&
        (response.statusCode ?? 0) >= 200 &&
        (response.statusCode ?? 0) < 300 &&
        !_isEmpty(response.data)) {
      await _store.set(_key(response.requestOptions), response.data);
    }
    handler.next(response);
  }

  /// Empty payloads cause the "catalog stays empty after restart" trap:
  /// if a request happens to race a transient backend-empty response
  /// (e.g. franchise-not-yet-resolved for the city), we'd otherwise
  /// freeze that emptiness for the full TTL — even after the city
  /// gains content. Skip caching anything that contains no data; the
  /// next read still goes to the network and gets the fresh payload.
  bool _isEmpty(Object? data) {
    if (data == null) return true;
    if (data is List) return data.isEmpty;
    if (data is Map) {
      if (data.isEmpty) return true;
      // Backend envelope `{success, data}` — the meaningful payload is
      // under `data`. Treat empty/missing inner data as empty.
      if (data.containsKey('success') && data.containsKey('data')) {
        final inner = data['data'];
        if (inner == null) return true;
        if (inner is List && inner.isEmpty) return true;
        if (inner is Map && inner.isEmpty) return true;
      }
    }
    return false;
  }
}
