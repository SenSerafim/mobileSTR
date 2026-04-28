import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_env.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/network/connectivity/connectivity_service.dart';
import 'package:str_mobile/core/network/interceptors/cache_interceptor.dart';

class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity({required this.online});
  bool online;

  @override
  Future<bool> isOnline() async => online;
}

class _CapturingResp extends ResponseInterceptorHandler {
  Response<dynamic>? next_;
  @override
  void next(Response<dynamic> response) => next_ = response;
}

class _CapturingReq extends RequestInterceptorHandler {
  Response<dynamic>? resolved;
  RequestOptions? nexted;

  @override
  void resolve(
    Response<dynamic> response, [
    bool callFollowingResponseInterceptor = false,
  ]) =>
      resolved = response;

  @override
  void next(RequestOptions opts) => nexted = opts;
}

const _config = AppConfig(
  env: AppEnv.dev,
  baseUrl: 'http://test',
  cacheTtl: Duration(minutes: 5),
  brandingCacheTtl: Duration(hours: 1),
);

RequestOptions _get(String path, {Map<String, dynamic>? query, String? city}) {
  return RequestOptions(
    path: path,
    method: 'GET',
    queryParameters: query ?? const {},
    headers: {
      if (city != null) 'X-City-Id': city,
    },
  );
}

void main() {
  group('onRequest cache lookup', () {
    test('miss → forwards request', () async {
      final interceptor = CacheInterceptor(
        store: InMemoryCacheStore(),
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      final handler = _CapturingReq();
      await interceptor.onRequest(_get('/catalog/products'), handler);
      expect(handler.nexted, isNotNull);
      expect(handler.resolved, isNull);
    });

    test('fresh hit → resolves from cache with from_cache extra', () async {
      final store = InMemoryCacheStore();
      final interceptor = CacheInterceptor(
        store: store,
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      final opts = _get('/catalog/products', query: {'page': 1});
      final respHandler = _CapturingResp();
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: opts,
          data: {'data': 'fresh-payload'},
          statusCode: 200,
        ),
        respHandler,
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(
        _get('/catalog/products', query: {'page': 1}),
        reqHandler,
      );
      expect(reqHandler.resolved, isNotNull);
      expect(reqHandler.resolved!.data, {'data': 'fresh-payload'});
      expect(reqHandler.resolved!.extra['from_cache'], true);
    });

    test('stale + offline → still serves cache', () async {
      final store = InMemoryCacheStore();
      const tinyConfig = AppConfig(
        env: AppEnv.dev,
        baseUrl: 'http://test',
        cacheTtl: Duration.zero,
      );
      final interceptor = CacheInterceptor(
        store: store,
        config: tinyConfig,
        connectivity: _FakeConnectivity(online: false),
      );
      final opts = _get('/catalog/products');
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: opts,
          data: 'stale',
          statusCode: 200,
        ),
        _CapturingResp(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(_get('/catalog/products'), reqHandler);
      expect(reqHandler.resolved?.data, 'stale');
    });

    test('stale + online → skips cache, forwards', () async {
      const tinyConfig = AppConfig(
        env: AppEnv.dev,
        baseUrl: 'http://test',
        cacheTtl: Duration.zero,
      );
      final interceptor = CacheInterceptor(
        store: InMemoryCacheStore(),
        config: tinyConfig,
        connectivity: _FakeConnectivity(online: true),
      );
      final opts = _get('/catalog/products');
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: opts,
          data: 'old',
          statusCode: 200,
        ),
        _CapturingResp(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(_get('/catalog/products'), reqHandler);
      expect(reqHandler.resolved, isNull);
      expect(reqHandler.nexted, isNotNull);
    });

    test('non-cacheable path skips cache', () async {
      final interceptor = CacheInterceptor(
        store: InMemoryCacheStore(),
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(_get('/orders/me'), reqHandler);
      expect(reqHandler.nexted, isNotNull);
      expect(reqHandler.resolved, isNull);
    });

    test('POST is never cached', () async {
      final interceptor = CacheInterceptor(
        store: InMemoryCacheStore(),
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(
        RequestOptions(path: '/catalog/products', method: 'POST'),
        reqHandler,
      );
      expect(reqHandler.nexted, isNotNull);
      expect(reqHandler.resolved, isNull);
    });

    test('city header isolates cache keys', () async {
      final store = InMemoryCacheStore();
      final interceptor = CacheInterceptor(
        store: store,
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: _get('/catalog/products', city: 'msk'),
          data: 'moscow',
          statusCode: 200,
        ),
        _CapturingResp(),
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(
        _get('/catalog/products', city: 'spb'),
        reqHandler,
      );
      expect(reqHandler.resolved, isNull);
      expect(reqHandler.nexted, isNotNull);
    });
  });

  group('onResponse cache write', () {
    test('2xx on cacheable path is stored', () async {
      final store = InMemoryCacheStore();
      final interceptor = CacheInterceptor(
        store: store,
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: _get('/content/public/home'),
          data: 'x',
          statusCode: 200,
        ),
        _CapturingResp(),
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(_get('/content/public/home'), reqHandler);
      expect(reqHandler.resolved?.data, 'x');
    });

    test('5xx is NOT stored', () async {
      final store = InMemoryCacheStore();
      final interceptor = CacheInterceptor(
        store: store,
        config: _config,
        connectivity: _FakeConnectivity(online: true),
      );
      await interceptor.onResponse(
        Response<dynamic>(
          requestOptions: _get('/catalog/products'),
          data: 'err',
          statusCode: 500,
        ),
        _CapturingResp(),
      );
      final reqHandler = _CapturingReq();
      await interceptor.onRequest(_get('/catalog/products'), reqHandler);
      expect(reqHandler.resolved, isNull);
    });
  });
}
