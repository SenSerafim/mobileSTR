import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:str_mobile/core/network/api_exception.dart';
import 'package:str_mobile/core/network/interceptors/error_mapping_interceptor.dart';

class _CapturingResponseHandler extends ResponseInterceptorHandler {
  Response<dynamic>? captured;

  @override
  void next(Response<dynamic> response) {
    captured = response;
  }
}

class _CapturingErrorHandler extends ErrorInterceptorHandler {
  DioException? captured;

  @override
  void next(DioException err) {
    captured = err;
  }
}

RequestOptions _req([String path = '/x']) => RequestOptions(path: path);

Response<dynamic> _resp(dynamic body, {int status = 200}) => Response<dynamic>(
      requestOptions: _req(),
      data: body,
      statusCode: status,
    );

void main() {
  late ErrorMappingInterceptor interceptor;

  setUp(() {
    interceptor = ErrorMappingInterceptor();
  });

  group('onResponse', () {
    test('success:true envelope unwraps to data', () {
      final handler = _CapturingResponseHandler();
      interceptor.onResponse(
        _resp({
          'success': true,
          'data': {'id': '42', 'name': 'Widget'},
        }),
        handler,
      );
      expect(handler.captured, isNotNull);
      expect(
        handler.captured!.data,
        equals({'id': '42', 'name': 'Widget'}),
      );
    });

    test('success:true with list data unwraps preserving list', () {
      final handler = _CapturingResponseHandler();
      interceptor.onResponse(
        _resp({
          'success': true,
          'data': [1, 2, 3],
        }),
        handler,
      );
      expect(handler.captured!.data, [1, 2, 3]);
    });

    test('success:false throws ApiException with code/message/status', () {
      final handler = _CapturingResponseHandler();
      expect(
        () => interceptor.onResponse(
          _resp(
            {
              'success': false,
              'error': {
                'code': 'review_already_exists',
                'message': 'You already reviewed this request',
                'details': {'reviewId': 'r1'},
              },
            },
            status: 409,
          ),
          handler,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'review_already_exists')
              .having((e) => e.httpStatus, 'status', 409)
              .having((e) => e.details, 'details', {'reviewId': 'r1'}),
        ),
      );
      expect(handler.captured, isNull);
    });

    test('success:false with missing error object falls back to unknown', () {
      final handler = _CapturingResponseHandler();
      expect(
        () => interceptor.onResponse(
          _resp({'success': false}, status: 500),
          handler,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'unknown')
              .having((e) => e.message, 'message', 'Unknown error'),
        ),
      );
    });

    test('non-envelope body passes through untouched', () {
      final handler = _CapturingResponseHandler();
      final raw = [1, 2, 3];
      interceptor.onResponse(_resp(raw), handler);
      expect(handler.captured!.data, same(raw));
    });

    test('body without success key passes through', () {
      final handler = _CapturingResponseHandler();
      interceptor.onResponse(_resp({'id': 'x'}), handler);
      expect(handler.captured!.data, {'id': 'x'});
    });
  });

  group('onError', () {
    test('envelope error body wraps original DioException', () {
      final handler = _CapturingErrorHandler();
      final err = DioException(
        requestOptions: _req(),
        response: Response<dynamic>(
          requestOptions: _req(),
          statusCode: 401,
          data: {
            'success': false,
            'error': {
              'code': 'invalid_credentials',
              'message': 'Неверный логин или пароль',
            },
          },
        ),
        type: DioExceptionType.badResponse,
      );
      interceptor.onError(err, handler);
      expect(handler.captured, isNotNull);
      expect(handler.captured!.error, isA<ApiException>());
      final apiEx = handler.captured!.error! as ApiException;
      expect(apiEx.code, 'invalid_credentials');
      expect(apiEx.httpStatus, 401);
    });

    test('non-envelope error body passes through unmodified', () {
      final handler = _CapturingErrorHandler();
      final err = DioException(
        requestOptions: _req(),
        response: Response<dynamic>(
          requestOptions: _req(),
          statusCode: 500,
          data: '<html>500</html>',
        ),
        type: DioExceptionType.badResponse,
      );
      interceptor.onError(err, handler);
      expect(handler.captured, same(err));
    });

    test('error with no response passes through', () {
      final handler = _CapturingErrorHandler();
      final err = DioException(
        requestOptions: _req(),
        type: DioExceptionType.connectionError,
      );
      interceptor.onError(err, handler);
      expect(handler.captured, same(err));
    });
  });

  group('ApiException.knownCodes coverage', () {
    test('13 known backend codes are enumerated', () {
      expect(ApiException.knownCodes.length, 13);
      expect(
        ApiException.knownCodes,
        containsAll([
          'rating_step_invalid',
          'comment_required',
          'edit_window_expired',
          'request_not_reviewable',
          'no_master_on_request',
          'review_already_exists',
          'city_required',
          'phone_required',
          'no_masters_in_city',
          'banner_limit_exceeded',
          'story_limit_exceeded',
          'phone_not_verified',
          'invalid_credentials',
        ]),
      );
    });
  });
}
