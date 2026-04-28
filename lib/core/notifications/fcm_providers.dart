import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/core/notifications/fcm_api.dart';
import 'package:str_mobile/core/notifications/fcm_service.dart';
import 'package:str_mobile/core/router/deep_link_handler.dart';

/// Manual Provider-стиль (без `@riverpod` annotation) — соответствует
/// существующей конвенции в lib/core/*.

final flutterLocalNotificationsProvider =
    Provider<FlutterLocalNotificationsPlugin>(
  (ref) => FlutterLocalNotificationsPlugin(),
);

final fcmApiProvider = Provider<FcmApi>(
  (ref) => FcmApi(ref.watch(dioProvider)),
);

final fcmServiceProvider = Provider<FcmService>(
  (ref) => FcmService(
    api: ref.watch(fcmApiProvider),
    localNotifications: ref.watch(flutterLocalNotificationsProvider),
    deepLinkHandler: ref.watch(deepLinkHandlerProvider),
  ),
);
