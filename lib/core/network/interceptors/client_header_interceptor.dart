import 'package:dio/dio.dart';

import 'package:str_mobile/core/config/app_constants.dart';

/// Always sends `X-Client: mobile` — used by the gateway for rate-limit and
/// analytics segmentation.
class ClientHeaderInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers[AppConstants.headerXClient] = AppConstants.xClientValue;
    handler.next(options);
  }
}
