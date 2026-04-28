import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_config.dart';
import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/network/auth_cookie_extractor.dart';
import 'package:str_mobile/core/network/token_store.dart';

/// Stream surfaced to the router (Block 5) when refresh fails.
final authFailedProvider = Provider<StreamController<void>>(
  (ref) => StreamController<void>.broadcast(),
);

/// Adds Bearer token, and on 401 serializes `/auth/refresh` through a
/// separate non-intercepted Dio to avoid recursion. Retries the original
/// request after a successful refresh.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required TokenStore tokenStore,
    required AppConfig config,
    required StreamController<void> authFailed,
    Dio? refreshDio,
  })  : _store = tokenStore,
        _authFailed = authFailed,
        // Explicit timeouts on the bare refresh-Dio. Without them a hung
        // /auth/refresh stalls the original request indefinitely (and with
        // QueuedInterceptor — every subsequent 401-bearing call too).
        _refreshDio = refreshDio ??
            Dio(BaseOptions(
              baseUrl: config.baseUrl,
              connectTimeout: config.connectTimeout,
              sendTimeout: config.sendTimeout,
              receiveTimeout: config.receiveTimeout,
              contentType: 'application/json',
              responseType: ResponseType.json,
              headers: const {'Accept': 'application/json'},
            ));

  final TokenStore _store;
  final StreamController<void> _authFailed;
  final Dio _refreshDio;

  Completer<void>? _refreshing;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _store.readAccess();
    if (token != null && token.isNotEmpty) {
      options.headers[AppConstants.headerAuthorization] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    if (err.requestOptions.path == AuthEndpoints.refresh) {
      handler.next(err);
      return;
    }

    try {
      await _ensureRefreshed();
      final token = await _store.readAccess();
      final req = err.requestOptions;
      if (token != null && token.isNotEmpty) {
        req.headers[AppConstants.headerAuthorization] = 'Bearer $token';
      } else {
        req.headers.remove(AppConstants.headerAuthorization);
      }
      try {
        final response = await _refreshDio.fetch<dynamic>(req);
        handler.resolve(response);
      } on DioException catch (retryErr) {
        if (retryErr.response?.statusCode == 401) {
          _authFailed.add(null);
        }
        handler.next(retryErr);
      }
    } catch (_) {
      // Refresh failed — tokens are cleared and the router will redirect to
      // /auth/login. For *public* endpoints (catalog, geo, branding, content,
      // reviews etc.) the backend returns 401 only because we sent a stale
      // Authorization header; retrying once without it lets those screens
      // render anonymous data while the router swaps to /auth/login. If the
      // retry still 401s (truly private endpoint), we surface the error as
      // before.
      _authFailed.add(null);
      final req = err.requestOptions;
      req.headers.remove(AppConstants.headerAuthorization);
      try {
        final response = await _refreshDio.fetch<dynamic>(req);
        handler.resolve(response);
      } on DioException catch (retryErr) {
        handler.next(retryErr);
      }
    }
  }

  Future<void> _ensureRefreshed() async {
    final existing = _refreshing;
    if (existing != null) {
      await existing.future;
      return;
    }
    final completer = Completer<void>();
    _refreshing = completer;
    // Prevent "unhandled error in zone" when no one awaits the completer's
    // future (e.g. single in-flight refresh with no queued callers).
    completer.future.ignore();
    try {
      final refresh = await _store.readRefresh();
      if (refresh == null || refresh.isEmpty) {
        throw StateError('no_refresh_token');
      }
      final response = await _refreshDio.post<dynamic>(
        AuthEndpoints.refresh,
        data: {'refreshToken': refresh},
      );
      final body = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : null;
      if (body?['success'] == false) {
        throw StateError('refresh_failed');
      }
      // Backend etap-4 may emit tokens only via Set-Cookie; legacy shape
      // (raw `{accessToken, refreshToken}` or `{success, data:{…}}`) still
      // works as a fallback through the resolver.
      final payload = body != null && body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : body;
      final pair = resolveTokensOrThrow(response, body: payload);
      await _store.writeTokens(access: pair.access, refresh: pair.refresh);
      completer.complete();
    } catch (e, st) {
      await _store.clear();
      completer.completeError(e, st);
      rethrow;
    } finally {
      _refreshing = null;
    }
  }
}
