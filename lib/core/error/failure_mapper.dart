import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/network/api_exception.dart';

/// Maps any thrown [Object] into a canonical [Failure] for domain/UI layers.
Failure mapException(Object error) {
  if (error is Failure) return error;

  if (error is ApiException) {
    switch (error.httpStatus) {
      case 401:
        return const UnauthorizedFailure();
      case 403:
        return ForbiddenFailure(error.code);
      case 404:
        return const NotFoundFailure();
      case 422:
        final details = error.details;
        if (details is Map<String, dynamic>) {
          final errors = <String, List<String>>{};
          details.forEach((key, value) {
            if (value is List) {
              errors[key] = value.map((e) => e.toString()).toList();
            } else if (value is String) {
              errors[key] = [value];
            }
          });
          return ValidationFailure(errors);
        }
        return const ValidationFailure({});
      default:
        return ServerFailure(code: error.code, message: error.message);
    }
  }

  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const TimeoutFailure();
      case DioExceptionType.connectionError:
        return const NetworkFailure();
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        if (error.error is SocketException) return const NetworkFailure();
        if (error.error is ApiException) return mapException(error.error!);
        return UnknownFailure(error);
    }
  }

  if (error is SocketException) return const NetworkFailure();
  if (error is TimeoutException) return const TimeoutFailure();

  return UnknownFailure(error);
}
