import 'package:dio/dio.dart';

import 'package:str_mobile/core/network/api_exception.dart';

/// Unwraps backend envelope `{success, data, error}` into plain data on 2xx
/// or throws [ApiException] on envelope errors / non-2xx.
///
/// Note on the error shape: the backend's `AllExceptionsFilter`
/// (`libs/common/src/filters/http-exception.filter.ts`) **always** wraps
/// `error.message` in an array — single-string failures are flattened
/// to `[msg]`, class-validator failures stay as a `string[]`. Casting
/// `error['message'] as String?` would therefore throw a TypeError on
/// every backend error and the original 4xx status would be lost
/// (the throw breaks out of the interceptor chain, dio re-wraps it as
/// `type=unknown` with `response=null`). The helpers below normalise
/// the shape defensively.
class ErrorMappingInterceptor extends Interceptor {
  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final body = response.data;
    if (body is Map<String, dynamic>) {
      final success = body['success'];
      if (success == true) {
        response.data = body['data'];
        handler.next(response);
        return;
      }
      if (success == false) {
        handler.reject(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            type: DioExceptionType.badResponse,
            error: _toApiException(body, response.statusCode ?? 0),
          ),
        );
        return;
      }
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final body = err.response?.data;
    if (body is Map<String, dynamic> && body['success'] == false) {
      final apiEx = _toApiException(body, err.response?.statusCode ?? 0);
      handler.next(err.copyWith(error: apiEx));
      return;
    }
    handler.next(err);
  }

  ApiException _toApiException(Map<String, dynamic> body, int httpStatus) {
    final error = body['error'];
    final errorMap =
        error is Map<String, dynamic> ? error : const <String, dynamic>{};
    return ApiException(
      code: _asString(errorMap['code']) ?? 'unknown',
      message: _asMessage(errorMap['message']) ?? 'Unknown error',
      httpStatus: httpStatus,
      details: errorMap['details'],
    );
  }

  /// Tolerant String cast — handles primitives that arrive as numbers
  /// (e.g. statusCode echoed into `code` for built-in NestJS errors).
  String? _asString(Object? v) {
    if (v == null) return null;
    if (v is String) return v;
    if (v is num || v is bool) return v.toString();
    return null;
  }

  /// Backend always sends `error.message` as a `string[]` (see filter at
  /// the top of this file). Join with `; ` so the user sees every
  /// validation failure rather than just the first one.
  String? _asMessage(Object? v) {
    if (v == null) return null;
    if (v is String) return v;
    if (v is List) {
      final parts = v.whereType<Object>().map((e) => e.toString()).toList();
      if (parts.isEmpty) return null;
      return parts.join('; ');
    }
    return v.toString();
  }
}
