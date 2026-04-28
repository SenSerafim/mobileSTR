/// Thrown by `error_mapping_interceptor` when backend returns `success:false`
/// or non-2xx status with envelope body.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    required this.httpStatus,
    this.details,
  });

  final String code;
  final String message;
  final int httpStatus;
  final Object? details;

  @override
  String toString() => 'ApiException($httpStatus $code): $message';

  /// Known backend error codes. Collected from:
  /// - `order-service/reviews/reviews.controller.ts`
  /// - `order-service/requests/requests.service.ts`
  /// - `franchise-service/content/*`
  /// - `auth-service/*`
  static const Set<String> knownCodes = {
    // reviews
    'rating_step_invalid',
    'comment_required',
    'edit_window_expired',
    'request_not_reviewable',
    'no_master_on_request',
    'review_already_exists',
    // requests
    'city_required',
    'phone_required',
    'no_masters_in_city',
    // content
    'banner_limit_exceeded',
    'story_limit_exceeded',
    // auth
    'phone_not_verified',
    'invalid_credentials',
  };
}
