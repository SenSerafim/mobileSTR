import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/core/network/api_exception.dart';

RequestOptions _req() => RequestOptions(path: '/test');

void main() {
  group('mapException / ApiException', () {
    test('401 → UnauthorizedFailure', () {
      final f = mapException(
        const ApiException(
          code: 'unauthorized',
          message: 'nope',
          httpStatus: 401,
        ),
      );
      expect(f, isA<UnauthorizedFailure>());
    });

    test('403 → ForbiddenFailure with code', () {
      final f = mapException(
        const ApiException(
          code: 'phone_not_verified',
          message: 'verify phone',
          httpStatus: 403,
        ),
      );
      expect(f, isA<ForbiddenFailure>());
      expect((f as ForbiddenFailure).code, 'phone_not_verified');
    });

    test('404 → NotFoundFailure', () {
      final f = mapException(
        const ApiException(
          code: 'not_found',
          message: '-',
          httpStatus: 404,
        ),
      );
      expect(f, isA<NotFoundFailure>());
    });

    test('422 with map details → ValidationFailure with errors', () {
      final f = mapException(
        const ApiException(
          code: 'validation',
          message: '-',
          httpStatus: 422,
          details: {
            'email': ['Invalid email'],
            'phone': 'required',
          },
        ),
      );
      expect(f, isA<ValidationFailure>());
      final errs = (f as ValidationFailure).errors;
      expect(errs['email'], ['Invalid email']);
      expect(errs['phone'], ['required']);
    });

    test('422 without details → empty ValidationFailure', () {
      final f = mapException(
        const ApiException(
          code: 'validation',
          message: '-',
          httpStatus: 422,
        ),
      );
      expect(f, isA<ValidationFailure>());
      expect((f as ValidationFailure).errors, isEmpty);
    });

    test('500 → ServerFailure carries code/message', () {
      final f = mapException(
        const ApiException(
          code: 'internal',
          message: 'boom',
          httpStatus: 500,
        ),
      );
      expect(f, isA<ServerFailure>());
      final s = f as ServerFailure;
      expect(s.code, 'internal');
      expect(s.message, 'boom');
    });
  });

  group('mapException / DioException', () {
    test('connectionTimeout → TimeoutFailure', () {
      final f = mapException(
        DioException(
          requestOptions: _req(),
          type: DioExceptionType.connectionTimeout,
        ),
      );
      expect(f, isA<TimeoutFailure>());
    });

    test('receiveTimeout → TimeoutFailure', () {
      final f = mapException(
        DioException(
          requestOptions: _req(),
          type: DioExceptionType.receiveTimeout,
        ),
      );
      expect(f, isA<TimeoutFailure>());
    });

    test('connectionError → NetworkFailure', () {
      final f = mapException(
        DioException(
          requestOptions: _req(),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(f, isA<NetworkFailure>());
    });

    test('unknown wrapping SocketException → NetworkFailure', () {
      final f = mapException(
        DioException(
          requestOptions: _req(),
          type: DioExceptionType.unknown,
          error: const SocketException('no net'),
        ),
      );
      expect(f, isA<NetworkFailure>());
    });

    test('badResponse wrapping ApiException → delegates', () {
      final f = mapException(
        DioException(
          requestOptions: _req(),
          type: DioExceptionType.badResponse,
          error: const ApiException(
            code: 'x',
            message: 'y',
            httpStatus: 401,
          ),
        ),
      );
      expect(f, isA<UnauthorizedFailure>());
    });
  });

  group('mapException / other', () {
    test('SocketException → NetworkFailure', () {
      expect(
        mapException(const SocketException('offline')),
        isA<NetworkFailure>(),
      );
    });

    test('TimeoutException → TimeoutFailure', () {
      expect(mapException(TimeoutException('late')), isA<TimeoutFailure>());
    });

    test('arbitrary → UnknownFailure', () {
      final f = mapException('garbage');
      expect(f, isA<UnknownFailure>());
      expect((f as UnknownFailure).cause, 'garbage');
    });

    test('already-Failure passes through', () {
      const original = NetworkFailure();
      expect(identical(mapException(original), original), isTrue);
    });
  });
}
