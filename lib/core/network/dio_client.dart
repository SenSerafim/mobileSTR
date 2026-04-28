import 'dart:async';

import 'package:dio/dio.dart';
import 'package:dio_smart_retry/dio_smart_retry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/network/city_provider.dart';
import 'package:str_mobile/core/network/connectivity/connectivity_service.dart';
import 'package:str_mobile/core/network/interceptors/auth_interceptor.dart';
import 'package:str_mobile/core/network/interceptors/cache_interceptor.dart';
import 'package:str_mobile/core/network/interceptors/city_header_interceptor.dart';
import 'package:str_mobile/core/network/interceptors/client_header_interceptor.dart';
import 'package:str_mobile/core/network/interceptors/error_mapping_interceptor.dart';
import 'package:str_mobile/core/network/interceptors/logging_interceptor.dart';
import 'package:str_mobile/core/network/token_store.dart';

/// Builds the app-wide [Dio] instance with the canonical interceptor chain.
Dio buildDio({
  required AppConfig config,
  required TokenStore tokenStore,
  required CacheStore cacheStore,
  required ConnectivityService connectivity,
  required CurrentCityProvider cityProvider,
  required StreamController<void> authFailed,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      sendTimeout: config.sendTimeout,
      contentType: 'application/json',
      responseType: ResponseType.json,
      headers: {'Accept': 'application/json'},
    ),
  );

  // Order (audited per Phase R2):
  //  1. Client header       — adds X-Client: mobile
  //  2. City header         — adds X-City-Id for public GETs
  //  3. Auth                — adds Bearer + handles 401 refresh gating
  //  4. Error mapping       — unwraps envelope {success,data,error} → data
  //  5. Cache               — stores/returns unwrapped data (not envelope)
  //  6. Retry               — transient errors, idempotent methods only
  //  7. Logging             — masked debug-only
  dio.interceptors.addAll([
    ClientHeaderInterceptor(),
    CityHeaderInterceptor(cityProvider),
    AuthInterceptor(
      tokenStore: tokenStore,
      config: config,
      authFailed: authFailed,
    ),
    ErrorMappingInterceptor(),
    CacheInterceptor(
      store: cacheStore,
      config: config,
      connectivity: connectivity,
    ),
    RetryInterceptor(
      dio: dio,
      retries: 2,
      retryDelays: const [
        Duration(milliseconds: 400),
        Duration(milliseconds: 1200),
      ],
      // Retry only safe/idempotent methods. A silent duplicate POST/PATCH
      // is worse than a user-visible error — never auto-retry writes.
      retryEvaluator: (error, attempt) {
        final method = error.requestOptions.method.toUpperCase();
        const idempotent = {'GET', 'HEAD', 'OPTIONS', 'PUT', 'DELETE'};
        if (!idempotent.contains(method)) return false;
        return DefaultRetryEvaluator(const {
          408, 429, 500, 502, 503, 504,
        }).evaluate(error, attempt);
      },
    ),
    LoggingInterceptor(),
  ]);

  return dio;
}

/// Riverpod provider used by all feature datasources.
final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokens = ref.watch(tokenStoreProvider);
  final cache = ref.watch(cacheStoreProvider);
  final connectivity = ref.watch(connectivityServiceProvider);
  final city = ref.watch(currentCityProvider);
  final authFailed = ref.watch(authFailedProvider);
  return buildDio(
    config: config,
    tokenStore: tokens,
    cacheStore: cache,
    connectivity: connectivity,
    cityProvider: city,
    authFailed: authFailed,
  );
});
