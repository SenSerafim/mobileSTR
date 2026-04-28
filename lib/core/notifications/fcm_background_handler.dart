import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'package:str_mobile/core/firebase/firebase_options.dart';

/// Top-level background handler для FCM.
///
/// Android: запускается в отдельном Dart-isolate, когда приложение убито или
/// в фоне. Нет доступа к UI, Riverpod-провайдерам, навигации или общим
/// синглтонам main-isolate'а. Лимит работы: ~30 сек до системного kill.
///
/// Важное:
/// - Функция обязана быть top-level (не методом класса) и отмеченной
///   `@pragma('vm:entry-point')`, иначе tree-shaking в release-build'е её
///   выбросит.
/// - `Firebase.initializeApp` должен быть вызван внутри каждого нового
///   isolate'а. В main-isolate это уже сделано через bootstrap(), но здесь
///   isolate новый.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  if (kDebugMode) {
    debugPrint(
      '[FCM bg] ${message.messageId} data=${message.data} '
      'notification=${message.notification?.title}',
    );
  }
  // TODO(observability): можно обновить бейдж непрочитанных в Hive. Hive
  // доступен в отдельном isolate'е, но нужно вызывать Hive.initFlutter тут же.
  // Сейчас мы просто доверяем системному баннеру (FCM сам его рисует при
  // наличии `notification` payload + default channel в манифесте).
}
