import 'package:dio/dio.dart';

/// Тонкий HTTP-клиент для регистрации/отзыва устройства в notification-service.
///
/// Использует общий [Dio] из `dioProvider` — у него уже настроены
/// AuthInterceptor (Bearer JWT), CityHeaderInterceptor (X-City-Id) и
/// ErrorMappingInterceptor (envelope unwrap).
class FcmApi {
  FcmApi(this._dio);

  final Dio _dio;

  /// POST /notifications/register-device — upsert device token.
  /// Backend: services/notification-service/src/modules/inbox/inbox.controller.ts.
  Future<void> registerDevice({
    required String token,
    required String platform, // 'ios' | 'android' | 'web'
  }) async {
    await _dio.post<void>(
      '/notifications/register-device',
      data: {'token': token, 'platform': platform},
    );
  }

  /// DELETE /notifications/device/:token — удаляет запись устройства (logout).
  /// Ошибки игнорируем в вызывающем коде: сервер может 401 если JWT уже
  /// инвалидирован, но токен всё равно не будет получать пуши — при
  /// следующем login мы обновим запись upsert'ом.
  Future<void> unregisterDevice(String token) async {
    await _dio.delete<void>('/notifications/device/$token');
  }
}
