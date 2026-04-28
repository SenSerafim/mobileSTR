import 'package:dio/dio.dart';

import 'package:str_mobile/core/config/app_constants.dart';
import 'package:str_mobile/core/network/city_provider.dart';

/// Adds `X-City-Id` for public GETs (catalog, content, public reviews, masters)
/// when no JWT `city_id` claim is available (guest mode).
class CityHeaderInterceptor extends Interceptor {
  CityHeaderInterceptor(this._city);

  final CurrentCityProvider _city;

  /// Endpoint prefixes that accept guest `X-City-Id`.
  static const Set<String> _publicPrefixes = {
    '/catalog',
    '/content/public',
    '/reviews/public',
    '/users/masters',
    '/config/branding',
  };

  bool _matches(String path) =>
      _publicPrefixes.any(path.startsWith);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.method.toUpperCase() == 'GET') {
      final id = _city.cityId;
      if (id != null && id.isNotEmpty && _matches(options.path)) {
        options.headers[AppConstants.headerXCityId] = id;
      }
    }
    handler.next(options);
  }
}
