/// Backend response envelope mirror of `libs/common/src/dto/api-response.dto.ts`.
///
/// Server always returns `{ success: bool, data?: T, error?: {...} }`.
sealed class ApiResponse<T> {
  const ApiResponse();

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(Object? data) fromJsonT,
  ) {
    final success = json['success'] == true;
    if (success) {
      return ApiSuccess<T>(fromJsonT(json['data']));
    }
    final raw = json['error'];
    final error =
        raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    final rawMessage = error['message'];
    final message = rawMessage is String
        ? rawMessage
        : rawMessage is List
            ? rawMessage.join('; ')
            : 'Unknown error';
    return ApiErrorResponse<T>(
      code: (error['code'] is String) ? error['code'] as String : 'unknown',
      message: message.isEmpty ? 'Unknown error' : message,
      details: error['details'],
    );
  }

  bool get isSuccess => this is ApiSuccess<T>;
  bool get isError => this is ApiErrorResponse<T>;
}

final class ApiSuccess<T> extends ApiResponse<T> {
  const ApiSuccess(this.data);
  final T data;
}

final class ApiErrorResponse<T> extends ApiResponse<T> {
  const ApiErrorResponse({
    required this.code,
    required this.message,
    this.details,
  });
  final String code;
  final String message;
  final Object? details;
}
