import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/app.dart';
import 'package:str_mobile/bootstrap.dart';
import 'package:str_mobile/core/firebase/firebase_options.dart';
import 'package:str_mobile/core/network/cache_store.dart';
import 'package:str_mobile/core/network/city_provider.dart';
import 'package:str_mobile/core/network/token_store.dart';
import 'package:str_mobile/core/notifications/fcm_background_handler.dart';
import 'package:str_mobile/core/observability/crash_reporter.dart';
import 'package:str_mobile/core/storage/hive_boxes.dart';
import 'package:str_mobile/core/storage/hive_cache_store.dart';
import 'package:str_mobile/core/storage/prefs.dart';
import 'package:str_mobile/core/storage/secure_storage.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Канонический порядок (per firebase_messaging docs):
      //   1. ensureInitialized
      //   2. Firebase.initializeApp
      //   3. FirebaseMessaging.onBackgroundMessage
      //   4. bootstrap + runApp
      // Без этого background-isolate не получит handler при cold-start push.
      const firebaseEnabled = bool.fromEnvironment('FIREBASE_ENABLED');
      if (firebaseEnabled) {
        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
          FirebaseMessaging.onBackgroundMessage(
            firebaseMessagingBackgroundHandler,
          );
          // Crashlytics: подцепляем всё, что ловит Flutter. Zone-ошибки уже
          // уходят в runZonedGuarded ниже; здесь — framework-level.
          FlutterError.onError =
              FirebaseCrashlytics.instance.recordFlutterFatalError;
          PlatformDispatcher.instance.onError = (error, stack) {
            FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
            return true;
          };
        } on Object catch (e, st) {
          // Не валим app если Firebase не сконфигурирован — дальше работаем
          // с ConsoleCrashReporter из bootstrap.
          if (kDebugMode) {
            debugPrintStack(stackTrace: st, label: 'Firebase init: $e');
          }
        }
      }

      final result = await bootstrap();
      runApp(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider
                .overrideWithValue(result.sharedPreferences),
            catalogCacheBoxProvider.overrideWithValue(result.catalogCacheBox),
            brandingCacheBoxProvider
                .overrideWithValue(result.brandingCacheBox),
            notificationsCacheBoxProvider
                .overrideWithValue(result.notificationsCacheBox),
            cartBoxProvider.overrideWithValue(result.cartBox),
            // Swap in-memory stubs for real implementations.
            tokenStoreProvider
                .overrideWith((ref) => ref.watch(secureTokenStoreProvider)),
            cacheStoreProvider
                .overrideWith((ref) => ref.watch(hiveCacheStoreProvider)),
            currentCityProvider
                .overrideWith((ref) => ref.watch(prefsCityProviderProvider)),
          ],
          child: const StrApp(),
        ),
      );
    },
    (error, stack) {
      // Zone-captured uncaught errors go through the same pipeline as
      // `PlatformDispatcher.instance.onError`. `bootstrap()` installs the
      // reporter before `runApp`, so by the time we hit this callback it is
      // guaranteed to be set.
      const ConsoleCrashReporter().recordError(
        error,
        stack,
        fatal: true,
        reason: 'zone',
      );
    },
  );
}
