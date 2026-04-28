import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// Logs requests/responses in debug mode only. Masks sensitive fields in
/// headers, body and query parameters.
class LoggingInterceptor extends Interceptor {
  LoggingInterceptor()
      : _logger = Logger(printer: PrettyPrinter(methodCount: 0));

  final Logger _logger;

  static const _sensitiveHeaders = {
    'Authorization',
    'authorization',
    'Cookie',
    'cookie',
    'Set-Cookie',
    'set-cookie',
  };

  static const _sensitiveKeys = {
    'password',
    'newPassword',
    'oldPassword',
    'confirmPassword',
    'confirmNewPassword',
    'refreshToken',
    'accessToken',
    'token',
    'code',
    'otp',
    'smsCode',
    // Document numbers / personal IDs leaked through master-application.
    'passportSeries',
    'passportNumber',
    'innNumber',
  };

  Map<String, dynamic> _maskMap(Map<String, dynamic> src) {
    return {
      for (final e in src.entries)
        e.key: _sensitiveKeys.contains(e.key) ? '***' : e.value,
    };
  }

  Map<String, dynamic> _maskHeaders(Map<String, dynamic> src) {
    return {
      for (final e in src.entries)
        e.key: _sensitiveHeaders.contains(e.key) ? '***' : e.value,
    };
  }

  /// Rebuilds the URI with sensitive query keys masked.
  String _safeUri(RequestOptions options) {
    final query = options.queryParameters;
    if (query.isEmpty) return options.uri.toString();
    final masked = <String, String>{
      for (final e in query.entries)
        e.key: _sensitiveKeys.contains(e.key)
            ? '***'
            : (e.value?.toString() ?? ''),
    };
    final safe = options.uri.replace(queryParameters: masked);
    return safe.toString();
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      final body = options.data is Map<String, dynamic>
          ? _maskMap(options.data as Map<String, dynamic>)
          : options.data;
      _logger.d(
        '→ ${options.method} ${_safeUri(options)}\n'
        'headers=${_maskHeaders(options.headers)}\n'
        'body=$body',
      );
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (kDebugMode) {
      _logger.d(
        '← ${response.statusCode} ${_safeUri(response.requestOptions)}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      final status = err.response?.statusCode;
      final body = err.response?.data;
      final maskedBody = body is Map<String, dynamic> ? _maskMap(body) : body;
      // `err.error` is set by interceptors (e.g. our ErrorMappingInterceptor
      // wraps envelope failures as ApiException). Surface it so unknown-type
      // errors don't look empty in the logs.
      final inner = err.error;
      _logger.w(
        '✖ ${status ?? '-'} ${err.requestOptions.method} '
        '${_safeUri(err.requestOptions)}\n'
        'type=${err.type.name}\n'
        'message=${err.message ?? '-'}\n'
        'inner=${inner ?? '-'}\n'
        'response=${maskedBody ?? '-'}',
      );
    }
    handler.next(err);
  }
}
