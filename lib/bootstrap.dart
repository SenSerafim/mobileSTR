import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:str_mobile/core/observability/crash_reporter.dart';
import 'package:str_mobile/core/storage/hive_boxes.dart';
import 'package:str_mobile/core/theme/app_colors.dart';

/// Synchronously-accessible handles returned from [bootstrap]. Passed into
/// `ProviderScope.overrides` so no runtime code reads async singletons.
class BootstrapResult {
  const BootstrapResult({
    required this.sharedPreferences,
    required this.catalogCacheBox,
    required this.brandingCacheBox,
    required this.notificationsCacheBox,
    required this.cartBox,
  });

  final SharedPreferences sharedPreferences;
  final Box<Map<dynamic, dynamic>> catalogCacheBox;
  final Box<Map<dynamic, dynamic>> brandingCacheBox;
  final Box<Map<dynamic, dynamic>> notificationsCacheBox;
  final Box<Map<dynamic, dynamic>> cartBox;
}

/// Runs before `runApp`. Initializes Flutter bindings, crash reporter,
/// Hive, prefs. **Firebase init moved to main.dart** — там он происходит
/// до `onBackgroundMessage` согласно канонической последовательности FCM:
/// https://firebase.google.com/docs/cloud-messaging/flutter/client.
Future<BootstrapResult> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Install crash hooks as early as possible so any error raised while
  // booting the app (Hive init, plugin registration) still reaches the
  // reporter. Crashlytics-хуки устанавливаются в main.dart после
  // Firebase.initializeApp — до этого момента ошибки ловит этот reporter.
  const CrashReporter reporter = ConsoleCrashReporter();
  // ignore: cascade_invocations
  reporter.install();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Platform-channel init (Hive.initFlutter, SharedPreferences) stays
  // sequential — parallel channel calls right after ensureInitialized() can
  // deadlock on some Android emulators. Locale data is pure Dart and runs
  // concurrently to shave cold-start time off the main isolate. Without the
  // locale load DateFormat('d MMM', 'ru') throws LocaleDataException
  // mid-navigation, so we still await it before returning.
  final SharedPreferences prefs;
  try {
    final localeFuture = initializeDateFormatting('ru');
    await HiveBoxes.init();
    prefs = await SharedPreferences.getInstance();
    await localeFuture;
  } on Object catch (e, st) {
    if (kDebugMode) {
      debugPrintStack(stackTrace: st, label: 'bootstrap init: $e');
    }
    rethrow;
  }

  return BootstrapResult(
    sharedPreferences: prefs,
    catalogCacheBox: HiveBoxes.catalog,
    brandingCacheBox: HiveBoxes.branding,
    notificationsCacheBox: HiveBoxes.notifications,
    cartBox: HiveBoxes.cart,
  );
}
