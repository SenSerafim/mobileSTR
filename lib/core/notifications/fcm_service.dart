import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:str_mobile/core/notifications/fcm_api.dart';
import 'package:str_mobile/core/router/deep_link_handler.dart';

/// Центральная точка работы с FCM на устройстве.
///
/// Жизненный цикл:
///  - [init] вызывается при переходе auth-state в `authenticated`
///    (см. `FcmLifecycleGate`).
///  - [onLogout] — при обратном переходе.
///
/// Ветка `Platform.isIOS` оставлена ради кросс-платформенного кода, но пока
/// не активируется (iOS-сборка недоступна до Apple Developer аккаунта,
/// см. firebase_setup/12-ios-final-steps.md).
class FcmService {
  FcmService({
    required FcmApi api,
    required FlutterLocalNotificationsPlugin localNotifications,
    required DeepLinkHandler deepLinkHandler,
  })  : _api = api,
        _localNotifications = localNotifications,
        _deepLinkHandler = deepLinkHandler;

  final FcmApi _api;
  final FlutterLocalNotificationsPlugin _localNotifications;
  final DeepLinkHandler _deepLinkHandler;

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  bool _initialized = false;

  static const AndroidNotificationChannel _defaultChannel =
      AndroidNotificationChannel(
    'str_default_channel',
    'Уведомления Доктор Строй',
    description: 'Статусы заявок, заказов и сообщения мастеров',
    importance: Importance.high,
  );

  /// Вызывать после логина. Повторные вызовы — no-op.
  Future<void> init() async {
    if (_initialized) return;

    // 1. Permission (на Android 13+ это же триггерит POST_NOTIFICATIONS).
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      if (kDebugMode) debugPrint('[FCM] permission denied');
      return;
    }

    // 2. iOS-only: дождаться APNs-токена. Без него getToken() вернёт null
    //    на iOS. На Android не применимо.
    if (Platform.isIOS) {
      final apns = await _messaging.getAPNSToken();
      if (apns == null) {
        if (kDebugMode) debugPrint('[FCM] APNs token unavailable (simulator?)');
        return;
      }
    }

    // 3. Инициализация flutter_local_notifications + Android channel.
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_defaultChannel);

    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

    // 4. Получить FCM-токен и отправить на бэкенд.
    final token = await _messaging.getToken();
    if (token != null) {
      if (kDebugMode) debugPrint('[FCM] token: $token');
      await _safeRegister(token);
    }

    // 5. Ротация токена (Play Services update, reinstall, смена аккаунта).
    _messaging.onTokenRefresh.listen(_safeRegister);

    // 6. Foreground: на iOS баннер без local_notifications не появится;
    //    на Android без `notification` payload — тоже. Поэтому рисуем локально.
    FirebaseMessaging.onMessage.listen(_showLocal);

    // 7. Тапы по пушу — cold start и background resume.
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) _handleTap(initialMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    _initialized = true;
  }

  /// Вызывать при logout. Удаляет запись в БД и стирает локальный токен.
  Future<void> onLogout() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        try {
          await _api.unregisterDevice(token);
        } on Object catch (e) {
          if (kDebugMode) debugPrint('[FCM] unregister failed (ignored): $e');
        }
      }
      await _messaging.deleteToken();
    } on Object catch (e) {
      if (kDebugMode) debugPrint('[FCM] onLogout error: $e');
    } finally {
      _initialized = false;
    }
  }

  Future<void> _safeRegister(String token) async {
    try {
      await _api.registerDevice(
        token: token,
        platform: Platform.isIOS ? 'ios' : 'android',
      );
    } on Object catch (e) {
      // 401 до refresh-flow, либо сеть — просто логируем. При следующем
      // onTokenRefresh / повторном init() попытка повторится.
      if (kDebugMode) debugPrint('[FCM] registerDevice failed: $e');
    }
  }

  Future<void> _showLocal(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _defaultChannel.id,
          _defaultChannel.name,
          channelDescription: _defaultChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: message.data['deeplink'] as String?,
    );
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      _deepLinkHandler.handleDeeplink(payload);
    }
  }

  void _handleTap(RemoteMessage message) {
    final deeplink = message.data['deeplink'];
    if (deeplink is String && deeplink.isNotEmpty) {
      _deepLinkHandler.handleDeeplink(deeplink);
    }
  }
}
